#!/bin/sh
# Compara a nota de substituicao de fonte do wordcraft-nightly-cli antes e
# depois de instalar as fontes e a regra. Roda na imagem beta-lab:layout.
# Uso: FONTES_DIR=... CORPUS_DOCX=... teste/wordcraft_antes_depois.sh 0008 0055 0042
#   IMAGEM (padrao beta-lab:layout), PREFIXO (padrao beta-fontes)
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
: "${FONTES_DIR:?}" "${CORPUS_DOCX:?}"
IMAGEM=${IMAGEM:-beta-lab:layout}
PREFIXO=${PREFIXO:-beta-fontes}
docker run --rm --name "$PREFIXO-wc-$$" \
  -v "$FONTES_DIR":/fontes:ro -v "$AQUI/conf.d":/conf:ro -v "$AQUI/teste":/teste:ro \
  -v "$CORPUS_DOCX":/docx:ro "$IMAGEM" sh /teste/wc_dentro.sh "$@"
