#!/bin/sh
# Chama "lb config" com as opcoes da Estacao Beta. Roda dentro da pasta de trabalho do live-build.
# Uso: lb-config.sh [--firmware]     (--firmware inclui o componente non-free-firmware: blobs nao livres; padrao: so main)
set -eu
AREAS="main"
[ "${1:-}" = "--firmware" ] && AREAS="main non-free-firmware"
exec lb config \
  --distribution trixie \
  --architectures amd64 \
  --archive-areas "$AREAS" \
  --binary-image tar \
  --bootloaders grub-efi \
  --uefi-secure-boot enable \
  --linux-flavours amd64 \
  --apt-recommends false \
  --debian-installer none \
  --memtest none \
  --win32-loader false \
  --chroot-squashfs-compression-type xz \
  --bootappend-live "boot=live components quiet console=tty0 console=ttyS0,115200 locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo live-media=/dev/disk/by-label/BETA-LIVE live-media-path=/live noeject nopersistence" \
  --iso-volume "BETA-LIVE" \
  --image-name beta-live
