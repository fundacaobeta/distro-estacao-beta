#!/bin/sh
# Testes do módulo rastreio (CA2, CA5 e CA6 da spec laboratorio/avaliacao-de-qualidade).
# Fixtures próprias em diretório temporário, sem rede, sem Docker e sem tocar no repositório real.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
if [ -n "${PY:-}" ]; then PYC=$PY
elif [ -x "$RAIZ/.venv/bin/python" ]; then PYC="$RAIZ/.venv/bin/python"
else PYC=python3; fi
cd "$AQUI"
"$PYC" -m unittest test_rastreio 2>&1
