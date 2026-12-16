#!/bin/sh
# Roda dentro do conteiner Debian. Mostra fc-match antes e depois.
set -eu
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null
apt-get install -y -qq --no-install-recommends fontconfig fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation2 fonts-croscore >/dev/null
NOMES="Calibri Cambria Arial|Times New Roman|Courier New|Tahoma|Segoe UI|Verdana|Trebuchet MS|Century Gothic|Aptos|Impact|Calibri Light"
NOMES="Calibri|Cambria|Arial|Times New Roman|Courier New|Tahoma|Segoe UI|Verdana|Trebuchet MS|Century Gothic|Aptos|Impact|Calibri Light"
tabela() {
  echo "$NOMES" | tr '|' '\n' | while IFS= read -r n; do
    printf '%s\t%s\n' "$n" "$(fc-match "$n" family style file | head -1)"
  done
}
echo "### ANTES (so fontes Debian, regra do Debian)"; tabela
for d in /fontes/*/; do
  id=$(basename "$d"); mkdir -p "/usr/share/fonts/truetype/beta/$id"
  cp "$d"*.ttf "/usr/share/fonts/truetype/beta/$id/"
done
cp /conf/30-beta-metric-aliases.conf /etc/fonts/conf.d/
fc-cache -f
echo "### DEPOIS (fontes aprovadas + 30-beta-metric-aliases.conf)"; tabela
