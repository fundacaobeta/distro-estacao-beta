#!/bin/sh
# T10: Keycloak 26.4 (dev) com realm "beta", cliente SAML do Fleet e usuário "auditor"; liga o SSO no Fleet Free.
# Senhas geradas na hora em segredos/ (fora do git).
set -eu
cd "$(dirname "$0")/.."
K() { docker exec beta-control-keycloak /opt/keycloak/bin/kcadm.sh "$@"; }
[ -f segredos/keycloak-admin-senha ] || { openssl rand -hex 12 > segredos/keycloak-admin-senha; chmod 600 segredos/keycloak-admin-senha; }
docker ps --format '{{.Names}}' | grep -qx beta-control-keycloak || docker run -d --name beta-control-keycloak --network beta-control-fleet \
  -p 127.0.0.1:8413:8080 -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD="$(cat segredos/keycloak-admin-senha)" \
  -e KC_HOSTNAME=http://localhost:8413 quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504 start-dev >/dev/null
until curl -fs localhost:8413/realms/master >/dev/null; do sleep 3; done
K config credentials --server http://localhost:8080 --realm master --user admin --password "$(cat segredos/keycloak-admin-senha)"
K get realms/beta >/dev/null 2>&1 || K create realms -s realm=beta -s enabled=true
K get clients -r beta -q clientId=fleet-beta | grep -q fleet-beta || K create clients -r beta -s clientId=fleet-beta -s protocol=saml -s enabled=true \
  -s 'redirectUris=["http://localhost:8412/*"]' \
  -s 'attributes={"saml_name_id_format":"email","saml.force.name.id.format":"true","saml.client.signature":"false","saml.server.signature":"true","saml.assertion.signature":"true","saml_assertion_consumer_url_post":"http://localhost:8412/api/v1/fleet/sso/callback","saml.authnstatement":"true"}'
if ! K get users -r beta -q username=auditor | grep -q auditor; then
  printf '%sAa1\n' "$(openssl rand -hex 10)" > segredos/keycloak-auditor-senha; chmod 600 segredos/keycloak-auditor-senha
  K create users -r beta -s username=auditor -s email=auditor@beta.lab -s emailVerified=true -s firstName=Auditor -s lastName=Beta -s enabled=true
  K set-password -r beta --username auditor --new-password "$(cat segredos/keycloak-auditor-senha)"
fi
# Fleet: SSO SAML com metadados pela URL interna da rede Docker; usuário observer (papel global, sem JIT, que é Premium)
T=$(awk '/token:/{print $2}' segredos/fleetctl.yml); U=http://localhost:8412/api/latest/fleet
# metadata_url para IP privado é barrado pela proteção SSRF do Fleet 5 (pkg/fleethttp); colamos o XML em "metadata"
# para não precisar de FLEET_SERVER_ALLOW_PRIVATE_NETWORK_INTEGRATIONS=true (que abre todas as integrações).
curl -fs localhost:8413/realms/beta/protocol/saml/descriptor | python3 -c 'import sys,json;print(json.dumps({"server_settings":{"server_url":"http://localhost:8412"},"sso_settings":{"enable_sso":True,"entity_id":"fleet-beta","idp_name":"Keycloak Beta","metadata_url":"","metadata":sys.stdin.read()}}))' > segredos/sso-config.json
curl -fs -X PATCH -H "Authorization: Bearer $T" -H 'Content-Type: application/json' $U/config -d @segredos/sso-config.json >/dev/null
curl -s -X POST -H "Authorization: Bearer $T" -H 'Content-Type: application/json' $U/users/admin -d '{"name":"Auditor","email":"auditor@beta.lab","sso_enabled":true,"global_role":"observer"}' >/dev/null || true
echo "SAML configurado"
