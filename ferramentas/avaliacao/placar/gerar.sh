#!/bin/sh
# Gera docs/PLACAR.md a partir dos resultados versionados. E o que `make placar` chama.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=python3; [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python"
exec "$PY" "$AQUI/gerar.py" --raiz "$RAIZ" "$@"
