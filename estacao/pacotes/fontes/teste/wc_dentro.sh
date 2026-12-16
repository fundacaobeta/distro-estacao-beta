#!/bin/sh
# Roda dentro de beta-lab:layout. Tres estados:
#  A) imagem como esta; B) so fontes metricas do Debian; C) B + Zorin + regra.
set -u
rodar() {
  etiqueta=$1; shift
  for n in "$@"; do
    echo "--- [$etiqueta] $n.docx"
    wordcraft-nightly-cli convert /docx/$n.docx /tmp/$n-$etiqueta.pdf 2>&1 | grep -v '^wrote'
    printf 'paginas: '; wordcraft-nightly-cli info /docx/$n.docx 2>&1 | grep -o '"pages": *[0-9]*'
  done
}
mostrar() { for f in Calibri Tahoma "Segoe UI" Verdana Arial; do printf '%s -> ' "$f"; fc-match "$f" family; done; }
echo "### A) imagem como esta"; mostrar; rodar A "$@"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq --no-install-recommends fonts-crosextra-carlito fonts-crosextra-caladea fonts-croscore >/dev/null 2>&1
fc-cache -f
echo "### B) + fontes metricas do Debian"; mostrar; rodar B "$@"
for d in /fontes/*/; do id=$(basename "$d"); mkdir -p /usr/share/fonts/truetype/beta/$id; cp "$d"*.ttf /usr/share/fonts/truetype/beta/$id/; done
cp /conf/30-beta-metric-aliases.conf /etc/fonts/conf.d/; fc-cache -f
echo "### C) + Zorin + 30-beta-metric-aliases.conf"; mostrar; rodar C "$@"
