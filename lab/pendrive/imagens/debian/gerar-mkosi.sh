#!/bin/sh
# Gera a pasta de configuracao do mkosi para a candidata Debian 13 a partir do Containerfile da edicao,
# para a lista de pacotes nunca divergir da imagem de contêiner.
# Uso: gerar-mkosi.sh EDICAO SAIDA_DIR      (EDICAO = lite | comum)
# Resultado: SAIDA_DIR/mkosi.conf e SAIDA_DIR/mkosi.postinst.chroot. Depois: mkosi --directory SAIDA_DIR build
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../../.." && pwd)
ED=${1:?edicao lite|comum}; OUT=${2:?pasta}
case "$ED" in lite) CF=Containerfile ;; comum) CF=Containerfile.comum ;; *) echo "edicao invalida: $ED" >&2; exit 2 ;; esac
ARQ="$RAIZ/estacao/imagens/debian/$CF"
[ -f "$ARQ" ] || { echo "nao achei $ARQ" >&2; exit 1; }
mkdir -p "$OUT"
PACOTES=$(python3 - "$ARQ" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read().replace("\\\n", " ")
m = re.search(r"apt-get install -y --no-install-recommends\s+(.*?)\s+&&", t, re.S)
if not m:
    sys.exit("lista de pacotes nao encontrada em " + sys.argv[1])
print(" ".join(p for p in m.group(1).split() if not p.startswith("-")))
PY
)
{
cat <<CONF
# Gerado por lab/pendrive/imagens/debian/gerar-mkosi.sh a partir de estacao/imagens/debian/$CF. Nao edite.
[Distribution]
Distribution=debian
Release=trixie
Architecture=x86-64

[Output]
Format=disk
Output=beta-debian-$ED
ImageId=beta-debian-$ED

[Content]
Bootable=yes
Bootloader=systemd-boot
Hostname=beta-debian
WithDocs=no
KernelCommandLine=console=tty0 console=ttyS0,115200
# Mesma lista da imagem de contêiner, mais o necessario para ter kernel, boot e acesso de teste (sshd).
Packages=$(echo "$PACOTES" | sed 's/ /\n          /g')
          linux-image-amd64
          initramfs-tools
          openssh-server
          systemd-boot
          systemd-resolved
          udev
ExtraTrees=$RAIZ/estacao/imagens/comum/rootfs:/
CONF
} > "$OUT/mkosi.conf"
cat > "$OUT/mkosi.postinst.chroot" <<'POST'
#!/bin/sh
# Mesmo fecho da imagem de contêiner (ver Containerfile): fapolicyd permissivo, servicos e verificacao da camada comum.
set -e
sed -i 's/^permissive *=.*/permissive = 1/' /etc/fapolicyd/fapolicyd.conf
DM=lightdm.service
[ -e /usr/lib/systemd/system/sddm.service ] && DM=sddm.service
systemctl enable "$DM" pcscd.socket fapolicyd.service beta-noexec-home.service ssh.service systemd-networkd.service systemd-resolved.service
systemctl set-default graphical.target
/usr/libexec/beta/verificar-camada-comum
POST
chmod +x "$OUT/mkosi.postinst.chroot"
echo "mkosi: $OUT (pacotes: $(echo "$PACOTES" | wc -w))"
