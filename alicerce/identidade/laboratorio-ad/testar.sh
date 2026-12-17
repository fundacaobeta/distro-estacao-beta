#!/bin/sh
# Testes do laboratório de identidade. Sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 só confere a sintaxe dos scripts e que o Docker responde; o roteiro completo ainda não existe (ver ESTUDO.md).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=${PY:-}
[ -n "$PY" ] || { [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python" || PY=python3; }
"$PY" -c 'import yaml' 2>/dev/null || { echo "identidade-lab: falta PyYAML (config/ferramentas/requirements.txt)" >&2; exit 1; }
"$PY" -m unittest discover -s "$AQUI/testes" -q
A=$(mktemp -d); B=$(mktemp -d); trap 'rm -rf "$A" "$B"' EXIT
"$PY" "$AQUI/render/render_identidade.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$A" >/dev/null
"$PY" "$AQUI/render/render_identidade.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$B" >/dev/null
diff -r "$A" "$B" >/dev/null || { echo "identidade-lab: renderização não determinística" >&2; exit 1; }
for f in "$AQUI"/scripts/*.sh "$AQUI"/dc/entrada.sh; do sh -n "$f"; done
if [ "${BETA_COM_DOCKER:-}" = 1 ]; then docker info >/dev/null; fi
echo "identidade-lab: ok"
