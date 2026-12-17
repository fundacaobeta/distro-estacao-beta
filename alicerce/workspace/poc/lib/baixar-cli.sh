#!/bin/sh
# Baixa o stalwart-cli (musl, aarch64) da release do GitHub com gh e confere o sha256.
set -eu
cd "$(dirname "$0")/.."
V=v2.0.1; A=stalwart-cli-aarch64-unknown-linux-musl
[ -x "estado/bin/$A/stalwart-cli" ] && exit 0
mkdir -p estado/bin; cd estado/bin
gh release download -R stalwartlabs/cli "$V" -p "$A.tar.xz*" --clobber
esperado=$(cut -d' ' -f1 "$A.tar.xz.sha256"); obtido=$(shasum -a 256 "$A.tar.xz" | cut -d' ' -f1)
[ "$esperado" = "$obtido" ] || { echo "sha256 do stalwart-cli não confere"; exit 1; }
tar xJf "$A.tar.xz"
