#!/bin/sh
# Prepara segredos, realm e Keycloak. Idempotente.
set -eu
cd "$(dirname "$0")/.."
RAIZ=$(cd ../../.. && pwd)
sh lib/gerar-env.sh
set -a; . ./.env; set +a
mkdir -p estado resultados
PY="${PYTHON:-$RAIZ/.venv/bin/python}"; [ -x "$PY" ] || PY=python3
# Tenant de laboratório: o de exemplo com o domínio trocado (linhas `dominio:` do órgão e da máquina e o realm Kerberos), para os clientes OIDC
# renderizados caírem em *.teste.beta.test, onde o laboratório responde. O realm NÃO é editado à mão.
mkdir -p estado/tenant-lab
cp -R "$RAIZ/config/tenants/exemplo-betim/." estado/tenant-lab/
sed -e "s/^dominio: .*/dominio: $MAIL_DOMAIN/" -e "s/^    dominio: .*/    dominio: ad.$MAIL_DOMAIN/" -e "s/^    kerberos_realm: .*/    kerberos_realm: AD.TESTE.BETA.TEST/" "$RAIZ/config/tenants/exemplo-betim/tenant.yaml" > estado/tenant-lab/tenant.yaml
"$PY" "$RAIZ/config/renderizadores/renderizar.py" --tenant estado/tenant-lab --saida estado/renderizado --so keycloak >/dev/null
python3 lib/preparar-realm.py "estado/renderizado/keycloak/realm-$REALM.json" estado/realm.json
sh lib/baixar-cli.sh
docker compose --profile base up -d keycloak
. lib/rede.sh
i=0; until cx -s -m 5 -o /dev/null -w '%{http_code}' "http://beta-workspace-keycloak:8080/realms/$REALM/.well-known/openid-configuration" | grep -q 200; do
  i=$((i+1)); [ $i -gt 40 ] && { echo "Keycloak não subiu"; exit 1; }; sleep 4; done
echo "base pronta (Keycloak, realm $REALM)"
