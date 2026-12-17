#!/bin/sh
# Constroi o live Debian 13 x86-64 do pendrive universal. Roda como root numa maquina Debian 13 x86-64
# (no CI: dentro de um contêiner debian:13 privilegiado). NAO e para rodar no Mac: o live-build precisa de chroot
# com a arquitetura do alvo. A validacao local so cobre "lb config" e a lista de pacotes (ver testar.sh).
#
# Uso: live/construir.sh SAIDA_DIR [--firmware]
# Saidas em SAIDA_DIR:
#   beta-live-fat.img.zst   a particao BETA-LIVE (FAT32) comprimida em zstd
#   beta-live.meta          tamanho_particao e sha256_particao (para o manifesto)
#   beta-live.manifest      lista de pacotes do live (para auditoria de licencas)
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
SAIDA=${1:?informe a pasta de saida}; shift || true
[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root (o live-build usa chroot)" >&2; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "ERRO: construa em x86-64 (esta maquina e $(uname -m)); use o CI ou uma maquina x86" >&2; exit 1; }
VERSAO=${BETA_LIVE_VERSAO:-dev-$(date -u +%Y%m%d)}
mkdir -p "$SAIDA"

apt-get update -qq
apt-get install -y -qq --no-install-recommends live-build mtools dosfstools zstd rsync ca-certificates >/dev/null

W=$(mktemp -d /var/tmp/beta-live.XXXXXX)
trap 'rm -rf "$W"' EXIT
cd "$W"
sh "$AQUI/lb-config.sh" "$@" >/dev/null
cp "$AQUI"/package-lists/*.list.chroot config/package-lists/
mkdir -p config/hooks/live config/includes.chroot_after_packages
cp "$AQUI"/hooks/*.hook.chroot config/hooks/live/
cp -a "$AQUI"/includes.chroot/. config/includes.chroot_after_packages/
# bancada e arquivos do repositorio embarcados
mkdir -p config/includes.chroot_after_packages/opt/beta/repo
grep -v '^#' "$AQUI/inclusao.txt" | grep -v '^$' | while read -r c; do
  mkdir -p "config/includes.chroot_after_packages/opt/beta/repo/$(dirname "$c")"
  rsync -a --exclude 'saida/' --exclude 'resultados/' --exclude '__pycache__/' --exclude 'target/' --exclude '.venv/' --exclude 'node_modules/' \
    --exclude '*.qcow2' --exclude '*.raw' --exclude '*.img' "$RAIZ/$c" "config/includes.chroot_after_packages/opt/beta/repo/$(dirname "$c")/"
done
echo "$VERSAO" > config/includes.chroot_after_packages/opt/beta/versao

lb build 2>&1 | tail -n 40
TAR=$(ls ./*.tar* 2>/dev/null | head -1)
[ -n "$TAR" ] || { echo "ERRO: o live-build nao gerou o tar da arvore binaria" >&2; ls -la >&2; exit 1; }
mkdir -p "$W/arvore"
tar -xf "$TAR" -C "$W/arvore"
ARV="$W/arvore/binary"; [ -d "$ARV" ] || ARV="$W/arvore"
# Secure Boot: o carregador da pendrive tem de ser o shim assinado do Debian (bootx64.efi) e o grub assinado.
[ -f "$ARV/EFI/boot/bootx64.efi" ] || [ -f "$ARV/EFI/BOOT/BOOTX64.EFI" ] || { echo "ERRO: sem EFI/boot/bootx64.efi na arvore" >&2; exit 1; }
sh "$AQUI/montar-fat.sh" "$ARV" "$W/beta-live.fat" > "$W/tam-sha.txt"
read -r TAM SHA < "$W/tam-sha.txt"
zstd -q -3 -T0 -f "$W/beta-live.fat" -o "$SAIDA/beta-live-fat.img.zst"
printf '{"tamanho_particao": %s, "sha256_particao": "%s", "versao": "%s"}\n' "$TAM" "$SHA" "$VERSAO" > "$SAIDA/beta-live.meta"
cp binary/live/filesystem.packages "$SAIDA/beta-live.manifest" 2>/dev/null || cp chroot.packages.live "$SAIDA/beta-live.manifest" 2>/dev/null || true
ls -la "$SAIDA"
