#!/bin/sh
# Lista versao, licenca declarada e sha256 dos arquivos das fontes do Debian 13.
set -eu
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null
P="fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation2 fonts-croscore"
apt-get install -y -qq --no-install-recommends $P >/dev/null
for p in $P; do
  echo "## $p $(dpkg-query -W -f='${Version}' $p)"
  grep -E '^(License:|Source:|Upstream-Name:)' /usr/share/doc/$p/copyright | sort | uniq -c
  dpkg -L $p | grep -E '\.ttf$' | xargs sha256sum
done
