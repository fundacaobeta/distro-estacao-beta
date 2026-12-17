#!/usr/bin/env bash
# Roda os testes do gravador num contêiner Debian 13 privilegiado (Linux de verdade: losetup, exFAT, minisign).
# Precisa de Docker. Cria so um contêiner efemero (--rm, nome beta-pendrive-teste); nao deixa imagem nem volume.
set -eu
AQUI=$(cd "$(dirname "$0")/../../.." && pwd)
docker run --rm --privileged --name beta-pendrive-teste -v "$AQUI/lab/pendrive:/repo/lab/pendrive:ro" debian:13 bash -c '
  set -e
  apt-get update -qq >/dev/null
  apt-get install -y -qq --no-install-recommends python3 zstd exfatprogs minisign util-linux mount parted procps >/dev/null 2>&1
  modprobe exfat 2>/dev/null || true
  cd /repo/lab/pendrive && bash testes/gravador.sh
'
