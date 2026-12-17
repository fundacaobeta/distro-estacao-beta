#!/bin/sh
# Valida o live SEM construi-lo: "lb config" aceita as opcoes e todos os pacotes resolvem em Debian 13 amd64.
# Precisa de Docker. Contêineres efemeros (--rm, nomes beta-pendrive-*); baixa debian:13 amd64 (~50 MB) e indices apt.
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
docker run --rm --name beta-pendrive-cfg -v "$AQUI/live:/live:ro" debian:13 sh -c '
  apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends live-build >/dev/null 2>&1
  mkdir /w && cd /w && sh /live/lb-config.sh >/dev/null 2>&1 || { echo "FALHA: lb config recusou as opcoes"; exit 1; }
  grep -q "LB_UEFI_SECURE_BOOT=\"enable\"" config/binary && grep -q "LB_BOOTLOADERS=\"grub-efi\"" config/binary && echo "lb config: ok (grub-efi, Secure Boot habilitado, tar)"'
docker run --rm --platform linux/amd64 --name beta-pendrive-pkg -v "$AQUI/live:/live:ro" debian:13 sh -c '
  apt-get update -qq >/dev/null 2>&1
  P=$(grep -v "^#" /live/package-lists/beta.list.chroot | grep -v "^$" | tr "\n" " ")
  apt-get install -s --no-install-recommends $P grub-efi-amd64-signed shim-signed 2>&1 | grep -E "^E:|newly installed"'
