#!/bin/sh
# Avisa quando docs/PLACAR.md esta desatualizado em relacao aos resultados. Nunca bloqueia.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=python3; [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python"
if "$PY" "$AQUI/gerar.py" --raiz "$RAIZ" --verificar; then :; else
  echo "AVISO placar: rode make placar (ou sh ferramentas/avaliacao/placar/gerar.sh) e revise o diff de docs/PLACAR.md"
fi
exit 0
