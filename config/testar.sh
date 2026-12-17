#!/bin/sh
# Testes do contrato do tenant para `make test-config`.
# Requer as dependências de config/ferramentas/requirements.txt (PyYAML, jsonschema).
# Se PY não for informado, usa .venv/ na raiz do repositório quando existir.
set -eu
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
PY=${PY:-}
if [ -z "$PY" ]; then
  if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
fi
if ! "$PY" -c 'import yaml, jsonschema' 2>/dev/null; then
  echo "config: faltam dependências. Rode: python3 -m venv .venv && .venv/bin/pip install -r config/ferramentas/requirements.txt" >&2
  exit 1
fi
cd "$RAIZ/config/ferramentas"
"$PY" -m unittest discover -s tests -q
"$PY" validar.py --tenant "$RAIZ/config/tenants/exemplo-betim"
for t in exemplo-p exemplo-m exemplo-g; do "$PY" validar.py --tenant "$RAIZ/config/tenants/$t"; done
