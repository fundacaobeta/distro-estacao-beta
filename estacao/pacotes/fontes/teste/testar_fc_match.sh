#!/bin/sh
# Testa as regras de fontconfig num conteiner Debian.
# Uso: FONTES_DIR=/caminho/das/fontes teste/testar_fc_match.sh
#   FONTES_DIR  saida de scripts/baixar_fontes.py --dest (obrigatorio)
#   IMAGEM_DEBIAN  imagem base (padrao: debian:trixie-slim)
#   PREFIXO     prefixo do nome do conteiner (padrao: beta-fontes)
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
: "${FONTES_DIR:?defina FONTES_DIR}"
IMAGEM_DEBIAN=${IMAGEM_DEBIAN:-debian:trixie-slim}
PREFIXO=${PREFIXO:-beta-fontes}
docker run --rm --name "$PREFIXO-teste-$$" \
  -v "$FONTES_DIR":/fontes:ro -v "$AQUI/conf.d":/conf:ro -v "$AQUI/teste":/teste:ro \
  "$IMAGEM_DEBIAN" sh /teste/dentro.sh
