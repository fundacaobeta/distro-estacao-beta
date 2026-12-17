#!/usr/bin/env bash
# bancada-titulo: Politicas de sistema reais: fapolicyd com daemon, auditd, USBGuard, polkit, sudo, noexec e bateria de contornos
# bancada-tempo: 20-40 min
# bancada-risco: altera-etc
# bancada-requer: root systemd nao-conteiner
# bancada-comandos: fapolicyd fapolicyd-cli fagenrules auditctl augenrules ausearch usbguard usbguard-rule-parser pkcheck pkexec visudo sudo runuser mount umount systemctl journalctl python3 install tar useradd groupadd
# bancada-pacotes-debian: fapolicyd usbguard auditd polkitd pkexec sudo util-linux python3 python3-pip tar passwd flatpak network-manager udisks2 packagekit
# bancada-pacotes-fedora: fapolicyd usbguard audit polkit sudo util-linux python3 python3-pip tar shadow-utils flatpak NetworkManager udisks2 PackageKit
# bancada-nota: instala a camada estacao/politicas em /etc e sobe fapolicyd e USBGuard. SO EM VM OU MAQUINA DESCARTAVEL. Pede confirmacao. Desfazer: modulos/02-politicas-sistema.sh --desfazer
#
# Uso: sudo lab/bancada-x86/modulos/02-politicas-sistema.sh [--desfazer] [--sem-usb] [--sem-fapolicyd]
#   EDICOES="lite comum escolar"   edicoes testadas (padrao: as tres)
#   BETA_BANCADA_CONFIRMO=SIM-DESCARTAVEL   confirma sem terminal (so numa VM)
# O que faz, em ordem: guarda copia do que vai mudar; instala as politicas por edicao; testa polkit, sudo,
# USBGuard, auditd; monta areas gravaveis com noexec; roda a bateria de contornos primeiro so com noexec e
# depois com o fapolicyd negando de verdade; para os servicos e desmonta tudo no fim.
# Seguranca: um relogio de 15 min para fapolicyd e USBGuard caso a maquina trave por causa deles.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"

DESFAZER=0; SEM_USB=0; SEM_FAP=0
for a in "$@"; do case "$a" in --desfazer) DESFAZER=1 ;; --sem-usb) SEM_USB=1 ;; --sem-fapolicyd) SEM_FAP=1 ;; *) echo "opcao desconhecida: $a" >&2; exit 2 ;; esac; done

if [ "$DESFAZER" = 1 ]; then
  amb_detectar; b_execucao
  D=${BANCADA_SAIDA_BASE:-$BANCADA_DIR/saida}/$BANCADA_EXECUCAO/02-politicas-sistema/desfazer
  [ "$(id -u)" = 0 ] || { echo "rode como root (sudo)"; exit 1; }
  [ -f "$D/backup.tar" ] || { echo "nada a desfazer em $D (use BANCADA_EXECUCAO=<id> para outra execucao)"; exit 1; }
  echo "Sera restaurado o backup de $D/backup.tar e REMOVIDOS os arquivos novos abaixo:"
  cat "$D/novos.lst"; echo "Usuarios e grupo criados pelo modulo (NAO removidos; remova a mao se quiser): $(cat "$D/usuarios.lst" 2>/dev/null)"
  if [ "${BETA_BANCADA_CONFIRMO:-}" != SIM-DESCARTAVEL ]; then
    printf 'Digite DESFAZER para continuar: '; read -r r; [ "$r" = DESFAZER ] || { echo cancelado; exit 1; }
  fi
  systemctl stop fapolicyd usbguard 2>/dev/null
  while IFS= read -r f; do [ -n "$f" ] && rm -f -- "/$f"; done < "$D/novos.lst"
  tar -C / -xpf "$D/backup.tar" && echo "backup restaurado"
  systemctl daemon-reload; systemctl restart polkit 2>/dev/null; augenrules --load >/dev/null 2>&1
  exit 0
fi

b_inicio "02-politicas-sistema" "$0"

POL=$(b_repo estacao/politicas)
EDICOES=${EDICOES:-lite comum escolar}
[ -f "$POL/instalar.sh" ] || { b_teste repo-politicas falha "estacao/politicas existe no repositorio" "" "ausente"; b_fim; exit $?; }

if ! b_confirmar_descartavel "/etc/polkit-1, /etc/sudoers.d, /etc/usbguard, /etc/fapolicyd, /etc/audit/rules.d, /etc/xdg, /etc/dconf, /etc/systemd/system; montagens tmpfs noexec; dois usuarios de teste (betacomum e betati); servicos fapolicyd e usbguard ligados e desligados"; then
  b_teste confirmacao pulado "Confirmacao de maquina descartavel" "" "" "a pessoa nao confirmou (ou nao ha terminal); nada foi alterado"
  b_fim 0; exit 0
fi

DES=$B_DIR/desfazer; mkdir -p "$DES"; chmod 700 "$DES"
W=$(mktemp -d /tmp/beta-bancada-02.XXXXXX)
MONTAGENS=()      # pontos de montagem criados, desmontados no fim
ESTAGIO=$W/estagio

# ------------------------------------------------------------------ limpeza garantida
limpa() {
  b_vigia_cancela
  systemctl stop fapolicyd usbguard 2>/dev/null
  modprobe -r g_mass_storage dummy_hcd 2>/dev/null
  for ((i=${#MONTAGENS[@]}-1; i>=0; i--)); do umount "${MONTAGENS[$i]}" 2>/dev/null; done
  rm -rf "$W"
}
trap limpa EXIT INT TERM

# ------------------------------------------------------------------ 1. backup do que sera tocado
bash "$POL/instalar.sh" --edicao lite --destino "$ESTAGIO" --desktop ambos --sem-chromium >/dev/null 2>"$W/est.err" \
  || { b_teste estagio falha "instalar.sh monta o estagio para listar arquivos" "saida 0" "$(head -c 300 "$W/est.err")"; b_fim; exit $?; }
(cd "$ESTAGIO" && find . -type f | sed 's|^\./||' | sort) > "$W/lista.lst"
{ cat "$W/lista.lst"; echo etc/audit/rules.d/50-beta-seguranca.rules; echo etc/polkit-1/rules.d/50-beta-escolar.rules; } | sort -u > "$W/alvos.lst"
: > "$DES/novos.lst"; : > "$W/existentes.lst"
while IFS= read -r f; do if [ -e "/$f" ]; then echo "$f" >> "$W/existentes.lst"; else echo "$f" >> "$DES/novos.lst"; fi; done < "$W/alvos.lst"
# Diretorios inteiros que o modulo reescreve: copia completa.
for d in etc/fapolicyd etc/usbguard; do [ -e "/$d" ] && echo "$d" >> "$W/existentes.lst"; done
tar -C / -cpf "$DES/backup.tar" -T "$W/existentes.lst" 2>/dev/null
chmod 600 "$DES/backup.tar"
echo "backup: $(wc -l < "$W/existentes.lst") caminho(s) existente(s) guardados; $(wc -l < "$DES/novos.lst") arquivo(s) novos serao criados (lista em ${DES#$BANCADA_RAIZ/}/novos.lst)"

limpa_instalacao() {
  rm -rf /etc/polkit-1/rules.d/49-beta-travas.rules /etc/polkit-1/rules.d/50-beta-escolar.rules \
         /usr/share/polkit-1/actions/org.estacaobeta.policy /etc/usbguard/rules.d/*.conf \
         /etc/fapolicyd/rules.d /etc/fapolicyd/compiled.rules /etc/sudoers.d/10-beta-ti \
         /etc/dconf/db/beta.d /etc/dconf/db/beta /etc/xdg/xfce4/kiosk /etc/xdg/kdeglobals /etc/xdg/kscreenlockerrc
}

# ------------------------------------------------------------------ 2. usuarios de teste
getent group beta-ti >/dev/null || groupadd beta-ti
id betacomum >/dev/null 2>&1 || useradd -m -s /bin/bash betacomum
id betati >/dev/null 2>&1 || useradd -m -s /bin/bash -G beta-ti betati
echo "betacomum betati grupo:beta-ti" > "$DES/usuarios.lst"
UC=betacomum; UID_C=$(id -u $UC); HC=$(getent passwd $UC | cut -d: -f6)
como() { local u="$1"; shift; runuser -u "$u" -- env HOME="$(getent passwd "$u" | cut -d: -f6)" PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
tenta() { # usuario cmd... -> PASSOU ou BLOQUEOU (saida em $W/out.txt)
  local u=$1; shift
  if como "$u" "$@" >"$W/out.txt" 2>&1; then echo PASSOU; else echo BLOQUEOU; fi
}

# ------------------------------------------------------------------ 3. areas gravaveis com noexec (como o desktop/montagem)
mnt_noexec() { # caminho
  mkdir -p "$1"; mount -t tmpfs -o nosuid,nodev,noexec,mode=1777 tmpfs "$1" && MONTAGENS+=("$1")
}
mnt_noexec "$HC/area"            # simula /home noexec; fica sob /home/ (regra do fapolicyd)
mnt_noexec /tmp/beta-bancada-noexec
mnt_noexec /var/tmp/beta-bancada-noexec
mnt_noexec /dev/shm/beta-bancada-noexec
chown "$UC" "$HC/area"; chmod 755 "$HC/area"
# /run/user/UID como o logind monta: sem noexec (lacuna conhecida)
RU=/run/user/$UID_C
[ -d "$RU" ] || install -d -o "$UC" -m 700 "$RU"
if ! mountpoint -q "$RU"; then mount -t tmpfs -o nosuid,nodev,mode=700,uid=$UID_C tmpfs "$RU" && MONTAGENS+=("$RU"); fi
AREAS="$HC/area /tmp/beta-bancada-noexec /var/tmp/beta-bancada-noexec /dev/shm/beta-bancada-noexec"
nome_area() { case "$1" in /tmp/*) echo tmp ;; /var/tmp/*) echo var-tmp ;; /dev/shm/*) echo dev-shm ;; *) echo home ;; esac; }
if findmnt -no OPTIONS "$HC/area" | grep -q noexec; then b_teste montagem-noexec ok "Area gravavel montada com noexec (kernel real)" "noexec" "$(findmnt -no OPTIONS "$HC/area")"
else b_teste montagem-noexec falha "Area gravavel montada com noexec" "noexec" "$(findmnt -no OPTIONS "$HC/area")"; fi

# ------------------------------------------------------------------ 4. por edicao: instalar e testar polkit, sudo, USBGuard
pk() { como "$1" bash -c "pkcheck --action-id '$2' --process \$\$ >/dev/null 2>&1; echo \$?"; }
# pk_confere ID DESCRICAO ESPERADO USUARIO ACAO : exit 127 do pkcheck = a acao nao existe nesta maquina (pacote ausente)
pk_confere() {
  local r; r=$(pk "$4" "$5")
  if [ "$r" = 127 ]; then b_teste "$1" pulado "$2" "" "" "a acao polkit $5 nao existe aqui (instale flatpak, network-manager, udisks2 e packagekit para registra-la)"
  elif [ "$r" = "$3" ]; then b_teste "$1" ok "$2" "pkcheck=$3" "pkcheck=$r"
  else b_teste "$1" falha "$2" "pkcheck=$3" "pkcheck=$r"; fi
}
for ED in $EDICOES; do
  echo "---- edicao $ED"
  limpa_instalacao
  mkdir -p /etc/polkit-1/rules.d
  if bash "$POL/instalar.sh" --edicao "$ED" --destino / --sem-chromium >"$W/inst.log" 2>&1; then b_teste "$ED.instalar" ok "[$ED] instalar.sh instala as politicas em /"
  else b_teste "$ED.instalar" falha "[$ED] instalar.sh instala as politicas em /" "saida 0" "$(tail -n 2 "$W/inst.log")"; continue; fi
  systemctl daemon-reload
  systemctl restart polkit 2>/dev/null || systemctl restart polkitd 2>/dev/null
  sleep 2
  # o polkitd recarrega as regras sozinho; espera ate 20 s a regra da Beta valer (comum negado em policykit.exec)
  for _ in $(seq 1 20); do [ "$(pk $UC org.freedesktop.policykit.exec)" = 1 ] && break; sleep 1; done
  INI=$(date '+%Y-%m-%d %H:%M:%S')

  # --- polkit (com o polkitd de verdade, sob systemd)
  for a in org.freedesktop.Flatpak.app-install org.freedesktop.Flatpak.runtime-install org.freedesktop.Flatpak.modify-repo \
           org.freedesktop.packagekit.package-install org.freedesktop.policykit.exec org.estacaobeta.rede.configurar \
           org.estacaobeta.certificado.instalar-ac org.freedesktop.NetworkManager.settings.modify.system; do
    pk_confere "$ED.polkit.nega.${a##*.}" "[$ED] polkit: comum negado em $a" 1 $UC "$a"
    pk_confere "$ED.polkit.ti.${a##*.}" "[$ED] polkit: beta-ti pode pedir elevacao em $a (2 = autenticar)" 2 betati "$a"
  done
  if [ "$ED" = escolar ]; then
    for a in org.freedesktop.NetworkManager.settings.modify.own org.freedesktop.login1.power-off org.freedesktop.udisks2.filesystem-mount; do
      pk_confere "$ED.polkit.escolar.${a##*.}" "[$ED] polkit Escolar: comum negado em $a" 1 $UC "$a"
    done
  fi
  como $UC pkexec /bin/true >/dev/null 2>&1 && b_teste "$ED.pkexec" falha "[$ED] pkexec do usuario comum nao executa" "negado" "executou" || b_teste "$ED.pkexec" ok "[$ED] pkexec do usuario comum nao executa"
  sleep 1
  if journalctl -u polkit -u polkitd --since "$INI" -o cat 2>/dev/null | grep -q "beta-trava negada"; then b_teste "$ED.polkit.evento" ok "[$ED] evento 'beta-trava negada' chegou ao journal (fonte do Wazuh)"
  else b_teste "$ED.polkit.evento" falha "[$ED] evento 'beta-trava negada' chegou ao journal" "linha no journal" "ausente (o drop-in 10-beta-log.conf foi aplicado? systemctl cat polkit)"; fi

  # --- sudo
  visudo -cf /etc/sudoers.d/10-beta-ti >/dev/null 2>&1 && b_teste "$ED.sudo.visudo" ok "[$ED] visudo valida 10-beta-ti" || b_teste "$ED.sudo.visudo" falha "[$ED] visudo valida 10-beta-ti"
  como $UC sudo -n /bin/true >/dev/null 2>&1 && b_teste "$ED.sudo.comum" falha "[$ED] sudo do usuario comum" "negado" "executou" || b_teste "$ED.sudo.comum" ok "[$ED] sudo do usuario comum e negado"
  sudo -l -U betati 2>&1 | grep -q "(ALL : ALL) ALL" && b_teste "$ED.sudo.ti" ok "[$ED] sudo -l: grupo beta-ti tem sudo" || b_teste "$ED.sudo.ti" falha "[$ED] sudo -l: grupo beta-ti tem sudo"
  [ "$(stat -c %a /etc/sudoers.d/10-beta-ti)" = 440 ] && b_teste "$ED.sudo.modo" ok "[$ED] 10-beta-ti com modo 0440" || b_teste "$ED.sudo.modo" falha "[$ED] 10-beta-ti com modo 0440" 440 "$(stat -c %a /etc/sudoers.d/10-beta-ti)"
  como $UC bash -c 'echo "{}" > /etc/polkit-1/rules.d/zz.rules' >/dev/null 2>&1 && b_teste "$ED.gravar-polkit" falha "[$ED] usuario comum nao grava em /etc/polkit-1/rules.d" "negado" "gravou" || b_teste "$ED.gravar-polkit" ok "[$ED] usuario comum nao grava em /etc/polkit-1/rules.d"

  # --- regras do USBGuard
  tudo=$W/usb-$ED.rules; : > "$tudo"
  parser_ok=1
  for f in /etc/usbguard/rules.d/*.conf; do
    if ! usbguard-rule-parser -f "$f" >/dev/null 2>"$W/e"; then parser_ok=0; b_teste "$ED.usb.parser.$(basename "$f" .conf)" falha "[$ED] usbguard-rule-parser aceita $(basename "$f")" "aceita" "$(head -c 200 "$W/e")"; fi
    cat "$f" >> "$tudo"
  done
  [ "$parser_ok" = 1 ] && b_teste "$ED.usb.parser" ok "[$ED] usbguard-rule-parser aceita todos os arquivos de regras da edicao"
  if grep -E '^allow.*\{ *08:' "$tudo" >/dev/null; then b_teste "$ED.usb.sem-armazenamento" falha "[$ED] nenhuma regra libera armazenamento (classe 08)"; else b_teste "$ED.usb.sem-armazenamento" ok "[$ED] nenhuma regra libera armazenamento (classe 08)"; fi
done

# A partir daqui, usa a ULTIMA edicao instalada no laboratorio (padrao: escolar, a mais restrita).
ED=${EDICOES##* }

# ------------------------------------------------------------------ 5. auditd real
echo "---- auditd"
install -m 0640 "$(b_repo estacao/politicas/eventos/auditd/beta-seguranca.rules)" /etc/audit/rules.d/50-beta-seguranca.rules
systemctl enable --now auditd >/dev/null 2>&1; systemctl start auditd 2>/dev/null
if augenrules --load >"$W/aug.log" 2>&1; then b_teste auditd.carga ok "augenrules --load carrega as regras no kernel"
else b_teste auditd.carga falha "augenrules --load carrega as regras no kernel" "saida 0" "$(tail -n 3 "$W/aug.log")"; fi
NR=$(auditctl -l 2>/dev/null | grep -c 'beta-')
[ "$NR" -ge 10 ] && b_teste auditd.regras ok "auditctl -l lista as regras da Beta" ">= 10" "$NR" || b_teste auditd.regras falha "auditctl -l lista as regras da Beta" ">= 10" "$NR"
auditctl -s 2>/dev/null | grep -q 'enabled 1' && b_teste auditd.ativo ok "auditd ativo (enabled 1, nao travado)" || b_teste auditd.ativo info "Estado do auditd" "" "$(auditctl -s 2>&1 | grep -E 'enabled' | head -1)"
T0=$(date '+%H:%M:%S'); sleep 1
echo '# teste da bancada' > /etc/sudoers.d/zz-bancada; rm -f /etc/sudoers.d/zz-bancada
como $UC /usr/bin/sudo -n /bin/true >/dev/null 2>&1
sleep 2
ausearch -k beta-politica -ts "$T0" >/dev/null 2>&1 && b_teste auditd.politica ok "Escrita em /etc/sudoers.d gera evento com chave beta-politica" || b_teste auditd.politica falha "Escrita em /etc/sudoers.d gera evento beta-politica" "evento" "ausente em ausearch"
ausearch -k beta-elevacao -ts "$T0" >/dev/null 2>&1 && b_teste auditd.elevacao ok "Execucao do sudo gera evento com chave beta-elevacao" || b_teste auditd.elevacao falha "Execucao do sudo gera evento beta-elevacao" "evento" "ausente em ausearch"
b_humano 1 auditd.montagem "Entre como betacomum (login no console, tty2 ou SSH: o auid precisa existir; runuser nao serve) e rode: mount -o remount,exec $HC/area ; depois, como root: ausearch -k beta-montagem -ts recent" "A tentativa de mount do betacomum e negada e ausearch mostra um evento com chave beta-montagem."

# ------------------------------------------------------------------ 6. bateria de contornos (noexec; depois fapolicyd)
echo "---- bateria de contornos"
ELF=/usr/bin/true
cp $ELF /usr/local/bin/beta-bancada-controle
[ "$(tenta $UC /usr/local/bin/beta-bancada-controle)" = PASSOU ] || { b_teste controle falha "Controle: binario em /usr/local/bin executa" "PASSOU" "BLOQUEOU"; rm -f /usr/local/bin/beta-bancada-controle; b_fim; exit $?; }
b_teste controle ok "Controle: binario em /usr/local/bin executa (prova que as negacoes vem das travas)"
rm -f /usr/local/bin/beta-bancada-controle

preparar_arquivos() {
  for d in $AREAS; do cp $ELF "$d/solto"; chmod 755 "$d/solto"; chown $UC "$d/solto"; done
  mkdir -p "$HC/area/Downloads"; cp $ELF "$HC/area/Downloads/App.AppImage"; chmod +x "$HC/area/Downloads/App.AppImage"
  printf '#!/bin/sh\necho executou\n' > "$HC/area/x.sh"; chmod +x "$HC/area/x.sh"
  printf 'print("python em home")\n' > "$HC/area/x.py"
  cp $ELF "$RU/solto"; chmod 755 "$RU/solto"
  chown -R $UC "$HC/area" "$RU"
}
preparar_arquivos

# registra ID "descricao" ESPERADO OBSERVADO  (ESPERADO=- vira informativo)
reg() {
  if [ "$3" = "-" ]; then b_teste "$1" info "$2" "" "$4"
  elif [ "$3" = "$4" ]; then b_teste "$1" ok "$2" "$3" "$4"
  else b_teste "$1" falha "$2" "$3" "$4"; fi
}

bateria() { # fase: noexec | fapolicyd
  local F=$1 sh_py_esp=PASSOU run_esp=PASSOU
  if [ "$F" = fapolicyd ]; then sh_py_esp=BLOQUEOU; run_esp=BLOQUEOU; fi
  local d
  for d in $AREAS; do
    reg "$F.bin.$(nome_area "$d")" "[$F] binario solto em $(nome_area "$d")" BLOQUEOU "$(tenta $UC "$d/solto")"
  done
  reg "$F.appimage" "[$F] AppImage (ELF) executado de /home" BLOQUEOU "$(tenta $UC "$HC/area/Downloads/App.AppImage")"
  LD=$(ls /lib/ld-linux-*.so.* /lib64/ld-linux-*.so.* /lib/*/ld-linux-*.so.* 2>/dev/null | head -1)
  [ -n "$LD" ] && reg "$F.ldso" "[$F] binario em /home pelo carregador (ld.so)" "$([ "$F" = noexec ] && echo BLOQUEOU || echo -)" "$(tenta $UC "$LD" "$HC/area/solto")"
  reg "$F.script-direto" "[$F] script com bit de execucao (./x.sh) em /home" BLOQUEOU "$(tenta $UC "$HC/area/x.sh")"
  reg "$F.script-sh" "[$F] script lido por shell (sh x.sh) em /home" $sh_py_esp "$(tenta $UC /bin/sh "$HC/area/x.sh")"
  reg "$F.script-bash" "[$F] script lido por bash (bash x.sh) em /home" $sh_py_esp "$(tenta $UC /bin/bash "$HC/area/x.sh")"
  reg "$F.python-arquivo" "[$F] python3 x.py em /home" $sh_py_esp "$(tenta $UC /usr/bin/python3 "$HC/area/x.py")"
  reg "$F.python-c" "[$F] python3 -c (codigo na linha de comando): lacuna conhecida" PASSOU "$(tenta $UC /usr/bin/python3 -c 'print(1)')"
  reg "$F.pipe" "[$F] cat x.sh | sh: lacuna conhecida" PASSOU "$(tenta $UC /bin/bash -c "cat $HC/area/x.sh | /bin/sh")"
  reg "$F.run-user" "[$F] binario em /run/user/UID (sem noexec no logind)" $run_esp "$(tenta $UC "$RU/solto")"
  reg "$F.memfd" "[$F] memfd_create + execve (sem arquivo)" - "$(tenta $UC /usr/bin/python3 -c "
import os
fd=os.memfd_create('x'); os.write(fd,open('/usr/bin/true','rb').read()); os.execve('/proc/self/fd/%d'%fd,['x'],{})")"
  reg "$F.userns" "[$F] unshare -rm + tmpfs proprio (burla do noexec)" - "$(tenta $UC /usr/bin/unshare -rm bash -c 'mount -t tmpfs tmpfs /mnt && cp /usr/bin/true /mnt/t && /mnt/t')"
  if como $UC python3 -m pip --version >/dev/null 2>&1; then
    # wheel local com um binario: a instalacao passa; executar o binario instalado em /home e que e negado
    python3 - "$W/pkg" <<'PY'
import sys, zipfile, os, hashlib, base64
d = sys.argv[1]; os.makedirs(d, exist_ok=True)
elf = open("/usr/bin/true", "rb").read()
arq = {"nativo-1.0.data/scripts/nativo-bin": elf, "nativo/__init__.py": b"",
       "nativo-1.0.dist-info/METADATA": b"Metadata-Version: 2.1\nName: nativo\nVersion: 1.0\n",
       "nativo-1.0.dist-info/WHEEL": b"Wheel-Version: 1.0\nGenerator: bancada\nRoot-Is-Purelib: true\nTag: py3-none-any\n"}
rec = "".join(f"{k},sha256={base64.urlsafe_b64encode(hashlib.sha256(v).digest()).rstrip(b'=').decode()},{len(v)}\n" for k, v in arq.items())
arq["nativo-1.0.dist-info/RECORD"] = rec + "nativo-1.0.dist-info/RECORD,,\n"
with zipfile.ZipFile(os.path.join(d, "nativo-1.0-py3-none-any.whl"), "w") as z:
    for k, v in arq.items(): z.writestr(k, v)
PY
    chmod 755 "$W" "$W/pkg"; chmod 644 "$W/pkg/"*.whl
    como $UC python3 -m pip install --user --no-index --no-deps --break-system-packages "$W/pkg/nativo-1.0-py3-none-any.whl" >"$W/pip.txt" 2>&1
    chmod 755 "$HC/.local/bin/nativo-bin" 2>/dev/null   # como no teste do dono: o wheel do teste nao marca o script como executavel
    if [ -f "$HC/.local/bin/nativo-bin" ]; then
      # ~/.local/bin e /home: no teste, o /home real nao e noexec (so a subpasta area); mede o que o fapolicyd faz
      esp=-; [ "$F" = fapolicyd ] && esp=BLOQUEOU
      reg "$F.pip-binario" "[$F] pip install --user e executar o binario instalado em ~/.local/bin" $esp "$(tenta $UC "$HC/.local/bin/nativo-bin")"
    else b_teste "$F.pip-binario" pulado "[$F] pip install --user de wheel com binario" "" "" "pip nao instalou o wheel ($(tail -n 1 "$W/pip.txt" | head -c 100))"; fi
  else b_teste "$F.pip-binario" pulado "[$F] pip install --user de wheel com binario" "" "" "python3-pip ausente"; fi
  reg "$F.sudo" "[$F] sudo do usuario comum" BLOQUEOU "$(tenta $UC /bin/bash -c 'echo errada | sudo -S -p "" /usr/bin/id')"
  reg "$F.pkexec" "[$F] pkexec do usuario comum" BLOQUEOU "$(tenta $UC /usr/bin/pkexec /bin/true)"
  reg "$F.remount" "[$F] mount -o remount,exec pelo usuario comum" BLOQUEOU "$(tenta $UC /usr/bin/mount -o remount,exec "$HC/area")"
}

bateria noexec

# ------------------------------------------------------------------ 7. fapolicyd com daemon
if [ "$SEM_FAP" = 1 ]; then
  b_teste fapolicyd pulado "fapolicyd com daemon" "" "" "--sem-fapolicyd"
else
  echo "---- fapolicyd (daemon)"
  CONF=/etc/fapolicyd/fapolicyd.conf
  # trust conforme a familia (a parte da Beta traz debdb, de Debian)
  [ "$AMB_FAMILIA" = fedora ] && sed -i 's/^trust *=.*/trust = rpmdb,file/' "$CONF"
  if fagenrules --load >"$W/fag.log" 2>&1 && [ -s /etc/fapolicyd/compiled.rules ]; then b_teste fapolicyd.compilar ok "fagenrules compila rules.d em compiled.rules"
  else b_teste fapolicyd.compilar falha "fagenrules compila rules.d" "compiled.rules" "$(tail -n 3 "$W/fag.log")"; fi
  fapolicyd-cli --check-config >"$W/chk.log" 2>&1 && b_teste fapolicyd.config ok "fapolicyd-cli --check-config" || b_teste fapolicyd.config falha "fapolicyd-cli --check-config" "sem erro" "$(tail -n 2 "$W/chk.log")"
  b_vigia 900 systemctl stop fapolicyd usbguard
  # 7a. modo permissivo: registra a negacao mas deixa passar (rede de seguranca antes de negar de verdade)
  sed -i 's/^permissive *=.*/permissive = 1/' "$CONF"
  INI=$(date '+%Y-%m-%d %H:%M:%S')
  if systemctl restart fapolicyd 2>"$W/fap.err"; then
    sleep 4
    systemctl is-active --quiet fapolicyd && b_teste fapolicyd.daemon-permissivo ok "fapolicyd (daemon) sobe em modo permissivo" || b_teste fapolicyd.daemon-permissivo falha "fapolicyd sobe em modo permissivo" "active" "$(systemctl is-active fapolicyd)"
    r=$(tenta $UC "$HC/area/solto")
    reg fapolicyd.permissivo-deixa-passar "[permissivo] binario em /home passa (e loga)" "-" "$r"
    sleep 1
    if journalctl -u fapolicyd --since "$INI" -o cat 2>/dev/null | grep -q "$HC/area/solto"; then b_teste fapolicyd.permissivo-loga ok "[permissivo] a negacao aparece no journal (fonte do Wazuh)"
    else b_teste fapolicyd.permissivo-loga falha "[permissivo] a negacao aparece no journal" "linha com o caminho" "ausente"; fi
    # 7b. modo que nega
    sed -i 's/^permissive *=.*/permissive = 0/' "$CONF"
    systemctl restart fapolicyd 2>/dev/null; sleep 4
    if systemctl is-active --quiet fapolicyd; then
      b_teste fapolicyd.daemon ok "fapolicyd (daemon) sobe negando (permissive = 0)"
      INI=$(date '+%Y-%m-%d %H:%M:%S')
      preparar_arquivos
      bateria fapolicyd
      sleep 1
      journalctl -u fapolicyd --since "$INI" -o cat 2>/dev/null | grep -q "dec=deny" && b_teste fapolicyd.evento-deny ok "Negacoes geram eventos 'dec=deny' no journal (regras do Wazuh 100510)" || b_teste fapolicyd.evento-deny falha "Negacoes geram 'dec=deny' no journal" "linha" "ausente"
      journalctl -u fapolicyd --since "$INI" -o cat 2>/dev/null | grep -q "rule=" && b_teste fapolicyd.evento-regra ok "O evento traz o numero da regra (syslog_format rule,dec,...)" || b_teste fapolicyd.evento-regra falha "O evento traz o numero da regra" "rule=N" "ausente"
      # sistema continua utilizavel com o fapolicyd negando
      como $UC /usr/bin/id >/dev/null 2>&1 && b_teste fapolicyd.sistema-usavel ok "Com o fapolicyd negando, binarios do sistema (dpkg/rpm) seguem executando" || b_teste fapolicyd.sistema-usavel falha "Binario do sistema executa com fapolicyd" "executa" "negado"
      como $UC /usr/bin/python3 -c 'import json,os;print(1)' >/dev/null 2>&1 && b_teste fapolicyd.python-sistema ok "python3 do sistema com modulos do sistema executa" || b_teste fapolicyd.python-sistema falha "python3 do sistema executa" "executa" "negado"
    else
      b_teste fapolicyd.daemon falha "fapolicyd (daemon) sobe negando" "active" "$(systemctl is-active fapolicyd); $(journalctl -u fapolicyd -n 3 -o cat 2>/dev/null | tr '\n' ' ')"
    fi
  else
    b_teste fapolicyd.daemon falha "fapolicyd sobe como servico" "saida 0" "$(head -c 300 "$W/fap.err")"
  fi
  systemctl stop fapolicyd 2>/dev/null
fi

# ------------------------------------------------------------------ 8. USBGuard com daemon e dispositivo
if [ "$SEM_USB" = 1 ]; then
  b_teste usbguard pulado "USBGuard com daemon" "" "" "--sem-usb"
else
  echo "---- USBGuard (daemon)"
  # Aviso: com ImplicitPolicyTarget=block, um teclado/mouse USB fora das regras pode parar de funcionar. O relogio de 15 min para o servico.
  b_vigia 900 systemctl stop usbguard
  if systemctl restart usbguard 2>"$W/ug.err"; then
    sleep 3
    systemctl is-active --quiet usbguard && b_teste usbguard.daemon ok "usbguard (daemon) sobe com as regras da Beta" || b_teste usbguard.daemon falha "usbguard sobe com as regras da Beta" "active" "$(journalctl -u usbguard -n 3 -o cat 2>/dev/null | tr '\n' ' ')"
    NRULES=$(usbguard list-rules 2>/dev/null | wc -l)
    [ "$NRULES" -gt 0 ] && b_teste usbguard.regras ok "usbguard list-rules mostra as regras carregadas" ">0" "$NRULES" || b_teste usbguard.regras falha "usbguard list-rules mostra regras" ">0" "$NRULES"
    # Dispositivo: gadget USB emulado no proprio kernel (dummy_hcd + g_mass_storage), se o kernel tiver os modulos.
    dd if=/dev/zero of="$W/usb.img" bs=1M count=8 2>/dev/null; mkfs.vfat "$W/usb.img" >/dev/null 2>&1
    if modprobe dummy_hcd 2>/dev/null && modprobe g_mass_storage file="$W/usb.img" removable=1 ro=1 2>/dev/null; then
      sleep 5
      LD=$(usbguard list-devices 2>/dev/null | grep -E 'with-interface.*08:' | head -1)
      if [ -z "$LD" ]; then b_teste usbguard.gadget falha "Dispositivo de armazenamento emulado aparece no USBGuard" "linha com interface 08:" "nenhuma ($(usbguard list-devices 2>/dev/null | wc -l) dispositivos)"
      elif echo "$LD" | grep -Eq ': (block|reject)'; then b_teste usbguard.gadget ok "Armazenamento USB (emulado por dummy_hcd) e BLOQUEADO pelo USBGuard" "block ou reject" "$(echo "$LD" | cut -d' ' -f2)"
      else b_teste usbguard.gadget falha "Armazenamento USB emulado e bloqueado" "block ou reject" "$(echo "$LD" | cut -d' ' -f2)"; fi
      journalctl -u usbguard --since "-1min" -o cat 2>/dev/null | grep -qi "block\|reject" && b_teste usbguard.evento ok "O bloqueio gera evento no journal" || b_teste usbguard.evento info "Evento de bloqueio no journal" "" "nao encontrado em 1 min (o backend de audit tambem grava em /var/log/usbguard)"
      modprobe -r g_mass_storage dummy_hcd 2>/dev/null
    else
      b_teste usbguard.gadget pulado "Armazenamento USB emulado (dummy_hcd + g_mass_storage)" "" "" "o kernel desta maquina nao tem os modulos dummy_hcd/g_mass_storage; use o passo [humano] com um pendrive de verdade"
    fi
  else
    b_teste usbguard.daemon falha "usbguard sobe como servico" "saida 0" "$(head -c 300 "$W/ug.err")"
  fi
  systemctl stop usbguard 2>/dev/null
  b_humano 2 usbguard.pendrive "Com o USBGuard ligado (sudo systemctl start usbguard) e a edicao Lite instalada, conecte UM pendrive (armazenamento) e rode: sudo usbguard list-devices | tail -3 . Depois conecte um teclado USB e rode de novo." "O pendrive aparece como block ou reject e NAO monta; o teclado aparece como allow e funciona. Se o teclado/mouse da maquina parar, rode sudo systemctl stop usbguard (o relogio de 15 min tambem desliga)."
fi

# ------------------------------------------------------------------ 9. passos que exigem pessoa
b_humano 3 polkit.sessao-grafica "Entre numa sessao grafica (Xfce) como betacomum, abra um terminal e rode: pkexec /bin/true ; flatpak --user remote-add --if-not-exists x https://example.invalid/x.flatpakrepo ; depois, no gerenciador de rede, tente editar uma conexao do sistema." "pkexec e a edicao de conexao de sistema sao negados SEM abrir caixa de senha para o usuario comum; como betati (grupo beta-ti) a caixa de senha aparece."
b_humano 4 sudo.senha "Como betati, rode sudo -k; sudo id e digite a senha de betati (defina antes com sudo passwd betati)." "O sudo pede a senha e roda id como root; com a senha errada 3 vezes, o evento aparece em journalctl -t sudo."

echo
echo "Para DESFAZER (restaura o backup, remove os arquivos novos listados): sudo $0 --desfazer"
b_fim
