#!/bin/sh
# Testes das politicas da estacao (navegador, desktop, travas).
# Padrao: so validacao estatica e render.py; sem rede e sem Docker.
# BETA_COM_DOCKER=1 roda tambem os testes em conteiner (Chromium real, polkit, USBGuard,
# fapolicyd, dconf). Imagem: BETA_IMAGEM_TESTE (padrao pol-estacao-beta:debian13);
# se nao existir, e construida de testes/Dockerfile.debian13 (cerca de 1,6 GB).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
python3 "$AQUI/testes/validar_estatico.py" "$AQUI"
[ "${BETA_COM_DOCKER:-0}" = 1 ] || { echo "testes em conteiner pulados (BETA_COM_DOCKER=1 para rodar)"; exit 0; }
IMG=${BETA_IMAGEM_TESTE:-pol-estacao-beta:debian13}
docker image inspect "$IMG" >/dev/null 2>&1 || docker build -q -t "$IMG" -f "$AQUI/testes/Dockerfile.debian13" "$AQUI/testes"
docker run --rm -v "$AQUI":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" python3 /politicas/testes/test_chromium.py
docker run --rm --privileged -v "$AQUI":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" bash /politicas/testes/test_sistema.sh
