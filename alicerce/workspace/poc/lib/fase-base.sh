#!/bin/sh
# Prepara segredos, realm e Keycloak. Idempotente.
set -eu
cd "$(dirname "$0")/.."
RAIZ=$(cd ../../.. && pwd)
sh lib/gerar-env.sh
set -a; . ./.env; set +a
mkdir -p estado resultados
PY="${PYTHON:-$RAIZ/.venv/bin/python}"; [ -x "$PY" ] || PY=python3
"$PY" "$RAIZ/config/renderizadores/renderizar.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida estado/renderizado --so keycloak >/dev/null
python3 lib/preparar-realm.py "estado/renderizado/keycloak/realm-$REALM.json" estado/realm.json
sh lib/baixar-cli.sh
docker compose --profile base up -d keycloak
. lib/rede.sh
i=0; until cx -s -m 5 -o /dev/null -w '%{http_code}' "http://beta-workspace-keycloak:8080/realms/$REALM/.well-known/openid-configuration" | grep -q 200; do
  i=$((i+1)); [ $i -gt 40 ] && { echo "Keycloak não subiu"; exit 1; }; sleep 4; done
echo "base pronta (Keycloak, realm $REALM)"
