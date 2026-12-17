#!/bin/sh
# Prova, DENTRO de um conteiner privilegiado, o que o instalador deixou no arquivo de imagem:
# monta a particao root do arquivo (losetup), abre a implantacao com `bootc install mount`, confere
# arquivos, modos e unidade, e roda o beta-firstboot DA IMAGEM INSTALADA (chroot na implantacao),
# incluindo a recusa do manifesto adulterado. So mexe no arquivo de imagem informado.
# Uso: prova-disco.sh /out/disco.img SHA256_DO_MANIFESTO_ORIGINAL
set -eu
IMG=${1:?imagem}; SHA=${2:?sha256 do manifesto original}
SYS=/run/beta-prova/sys; DEP=/run/beta-prova/dep
mkdir -p "$SYS" "$DEP"
L=$(losetup -fP --show "$IMG")
limpar() { umount -R "$DEP" 2>/dev/null || true; umount "$SYS" 2>/dev/null || true; losetup -d "$L" 2>/dev/null || true; }
trap limpar EXIT
for _ in 1 2 3 4 5; do P=$(sfdisk -d "$L" 2>/dev/null | awk '/name="root"/{print $1; exit}'); [ -b "${P:-/nada}" ] && break; sleep 1; done
mount "$P" "$SYS"
bootc install mount --sysroot "$SYS" --latest "$DEP"
# chroot precisa de /dev (instalar.sh usa /dev/null) e /proc; os pontos de montagem existem na imagem
mount --bind /dev "$DEP/dev"; mount -t proc proc "$DEP/proc"
ok=0; falhas=0
confere() { if [ "$2" = "$3" ]; then echo "  ok   $1 ($3)"; ok=$((ok+1)); else echo "  FALHA $1: esperado '$3', veio '$2'"; falhas=$((falhas+1)); fi; }
modo() { stat -c %a "$1"; }
E=$DEP/etc/estacao-beta
echo "== sistema instalado (implantacao montada por bootc install mount)"
confere "manifesto existe"            "$(test -f $E/instalacao.json && echo sim)" sim
confere "manifesto sha256 = original" "$(sha256sum $E/instalacao.json | cut -d' ' -f1)" "$SHA"
confere "selo = sha256 do manifesto"  "$(cut -d' ' -f1 $E/instalacao.sha256)" "$SHA"
confere "modo do manifesto"           "$(modo $E/instalacao.json)" 644
confere "modo do selo"                "$(modo $E/instalacao.sha256)" 644
confere "modo da config composta"     "$(modo $E/config-composta.json)" 600
confere "modo do perfil.json"         "$(modo $DEP/var/lib/estacao-beta/inventario/perfil.json)" 644
confere "dono do manifesto"           "$(stat -c %u:%g $E/instalacao.json)" 0:0
confere "pacote do tenant em /var"    "$(find $DEP/var/lib/estacao-beta/pacote -maxdepth 1 -name 'pacote-*.tar.*' | wc -l | tr -d ' ')" 1
confere "unidade na imagem"           "$(test -f $DEP/usr/lib/systemd/system/beta-firstboot.service && echo sim)" sim
confere "unidade habilitada (symlink)" "$(readlink $DEP/etc/systemd/system/sysinit.target.wants/beta-firstboot.service)" /usr/lib/systemd/system/beta-firstboot.service
confere "script na imagem (0755)"     "$(modo $DEP/usr/libexec/beta/beta-firstboot)" 755
confere "politica NAO copiada pelo instalador" "$(test -e $DEP/etc/usbguard/usbguard-daemon.conf && echo existe || echo nao)" nao
confere "/usr somente leitura"        "$(touch $DEP/usr/x 2>/dev/null && echo gravavel || echo ro)" ro

echo "== beta-firstboot da imagem instalada (chroot), manifesto adulterado"
cp "$E/instalacao.json" /run/beta-prova/original.json
sed 's/"escolar"/"comum"/' /run/beta-prova/original.json > /run/beta-prova/adulterado.json   # mexe em configuracao, sem refazer hash nem selo
cp /run/beta-prova/adulterado.json "$E/instalacao.json"
set +e; chroot "$DEP" /usr/libexec/beta/beta-firstboot > /run/beta-prova/saida1.txt 2>&1; rc=$?; set -e
cat /run/beta-prova/saida1.txt | sed 's/^/    /'
confere "adulterado: saida 1 (recusado)" "$rc" 1
confere "adulterado: nada aplicado"      "$(test -e $DEP/etc/usbguard/usbguard-daemon.conf && echo aplicou || echo nao)" nao
confere "adulterado: sem marca de conclusao" "$(test -e $DEP/var/lib/estacao-beta/firstboot.concluido && echo sim || echo nao)" nao
confere "adulterado: motivo gravado"     "$(grep -c 'selo sha256' $DEP/var/lib/estacao-beta/firstboot.recusado)" 1

echo "== beta-firstboot da imagem instalada, manifesto original restaurado"
cp /run/beta-prova/original.json "$E/instalacao.json"
set +e; chroot "$DEP" /usr/libexec/beta/beta-firstboot > /run/beta-prova/saida2.txt 2>&1; rc=$?; set -e
cat /run/beta-prova/saida2.txt | sed 's/^/    /'
confere "original: saida 0"              "$rc" 0
confere "concluido marcado"              "$(test -f $DEP/var/lib/estacao-beta/firstboot.concluido && echo sim)" sim
confere "recusa antiga removida"         "$(test -e $DEP/var/lib/estacao-beta/firstboot.recusado && echo sim || echo nao)" nao
confere "perfil no inventario"           "$(grep -c '"perfil": "escola"' $DEP/var/lib/estacao-beta/inventario/perfil.json)" 1
confere "esquema do registro"            "$(grep -c 'beta.inventario.perfil/v1' $DEP/var/lib/estacao-beta/inventario/perfil.json)" 1
confere "politica: usbguard 0600"        "$(modo $DEP/etc/usbguard/usbguard-daemon.conf)" 600
confere "politica: sudoers 0440"         "$(modo $DEP/etc/sudoers.d/10-beta-ti)" 440
confere "politica: chromium 0644"        "$(modo $DEP/etc/chromium/policies/managed/50-edicao.json)" 644
confere "politica: regra escolar"        "$(test -f $DEP/etc/polkit-1/rules.d/50-beta-escolar.rules && echo sim)" sim
echo "  /usr pendente na imagem: $(grep -A2 usr_pendente $DEP/var/lib/estacao-beta/firstboot.concluido | tr -d ' \n')"
confere "/usr ro: polkit action pendente" "$(grep -c 'org.estacaobeta.policy' $DEP/var/lib/estacao-beta/firstboot.concluido)" 1
confere "segunda execucao e no-op"       "$(chroot $DEP /usr/libexec/beta/beta-firstboot | grep -c 'ja concluido')" 1
sync
echo "== resultado: $ok ok, $falhas falhas"
[ "$falhas" = 0 ]
