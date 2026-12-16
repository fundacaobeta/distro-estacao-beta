#!/bin/sh
# Testes dos renderizadores para `make test-config`. Sem rede e sem Docker.
# Requer as dependencias de config/ferramentas/requirements.txt (PyYAML, jsonschema).
set -eu
RAIZ=$(cd "$(dirname "$0")/../.." && pwd)
PY=${PY:-}
if [ -z "$PY" ]; then
  if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
fi
if ! "$PY" -c 'import yaml, jsonschema' 2>/dev/null; then
  echo "renderizadores: faltam dependencias. Rode: python3 -m venv .venv && .venv/bin/pip install -r config/ferramentas/requirements.txt" >&2
  exit 1
fi
cd "$RAIZ/config/renderizadores"
"$PY" -m unittest discover -s tests -q
SAIDA=$(mktemp -d)
trap 'rm -rf "$SAIDA"' EXIT
"$PY" renderizar.py --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$SAIDA" --tema-id 00000000000000000000000000000000 >/dev/null
echo "renderizadores: ok"
