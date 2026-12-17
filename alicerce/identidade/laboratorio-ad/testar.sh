#!/bin/sh
# Testes do laboratório de identidade. Sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 só confere que o Docker responde; o roteiro em contêiner está em README.md.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=${PY:-}
[ -n "$PY" ] || { [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python" || PY=python3; }
"$PY" -c 'import yaml' 2>/dev/null || { echo "identidade-lab: falta PyYAML (config/ferramentas/requirements.txt)" >&2; exit 1; }
# os testes do renderizador moraram aqui; agora estao em config/renderizadores/tests (make test-config)
(cd "$RAIZ/config/renderizadores" && "$PY" -m unittest discover -s tests -p "test_identidade.py" -q)
A=$(mktemp -d); B=$(mktemp -d); trap 'rm -rf "$A" "$B"' EXIT
"$PY" "$RAIZ/config/renderizadores/renderizar.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$A" --so identidade >/dev/null
"$PY" "$RAIZ/config/renderizadores/renderizar.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$B" --so identidade >/dev/null
diff -r "$A" "$B" >/dev/null || { echo "identidade-lab: renderização não determinística" >&2; exit 1; }
for f in "$AQUI"/scripts/*.sh "$AQUI"/dc/entrada.sh; do sh -n "$f"; done
if [ "${BETA_COM_DOCKER:-}" = 1 ]; then docker info >/dev/null; fi
echo "identidade-lab: ok"
