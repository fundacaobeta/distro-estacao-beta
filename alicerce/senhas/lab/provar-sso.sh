#!/bin/sh
# Prova o login por SSO (OIDC) do Vaultwarden contra o Keycloak 26.4. Precisa do servidor de provar-servidor.sh
# em pe (beta-senhas-vw). Recursos: beta-senhas-kc. Uso: BETA_COM_DOCKER=1 sh provar-sso.sh
set -eu
[ "${BETA_COM_DOCKER:-}" = 1 ] || { echo "defina BETA_COM_DOCKER=1"; exit 0; }
DIR=$(cd "$(dirname "$0")" && pwd)
REDE=beta-senhas-rede; KC=beta-senhas-kc; VW=beta-senhas-vw
KCV=${KC_IMG:-quay.io/keycloak/keycloak:26.4}
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
KCADM_SENHA=$(openssl rand -hex 10); USR_SENHA=$(openssl rand -hex 10); MP=$(openssl rand -hex 10); SEGREDO=$(openssl rand -hex 16)
docker inspect $VW >/dev/null 2>&1 || { echo "suba antes: provar-servidor.sh"; exit 1; }

docker rm -f $KC >/dev/null 2>&1 || true
docker run -d --name $KC --network $REDE --memory 1g -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD="$KCADM_SENHA" \
  -e KC_HOSTNAME="http://$KC:8080" -e KC_HTTP_ENABLED=true "$KCV" start-dev >/dev/null
i=0; until docker exec $KC /opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080 --realm master --user admin --password "$KCADM_SENHA" >/dev/null 2>&1; do
  i=$((i+1)); [ $i -lt 90 ] || { docker logs $KC | tail; exit 1; }; sleep 3; done
K="docker exec $KC /opt/keycloak/bin/kcadm.sh"
echo "== Keycloak: $(docker exec $KC /opt/keycloak/bin/kc.sh --version 2>/dev/null | head -1)"
$K create realms -s realm=beta -s enabled=true -s accessTokenLifespan=900 >/dev/null
$K create groups -r beta -s name=sec-saude >/dev/null
$K create clients -r beta -s clientId=vaultwarden -s enabled=true -s publicClient=false -s secret="$SEGREDO" \
  -s 'redirectUris=["https://'$VW'/identity/connect/oidc-signin"]' -s standardFlowEnabled=true >/dev/null
$K create users -r beta -s username=carla -s email=carla@teste.beta.local -s emailVerified=true -s enabled=true -s firstName=Carla -s lastName=Teste >/dev/null
$K set-password -r beta --username carla --new-password "$USR_SENHA"
CID=$($K get clients -r beta -q clientId=vaultwarden --fields id --format csv --noquotes)
# garante offline_access como escopo opcional do cliente (a doc do Vaultwarden pede)
OID=$($K get client-scopes -r beta --fields id,name --format csv --noquotes | grep offline_access | cut -d, -f1)
$K update clients/$CID/optional-client-scopes/$OID -r beta >/dev/null 2>&1 || true
echo "realm beta, cliente vaultwarden, usuario carla (grupo sec-saude) criados"

# conta de Carla no Vaultwarden (senha mestra propria: o SSO nao a substitui)
docker run --rm --network $REDE -v "$DIR:/lab:ro" -v beta-senhas-ca:/ssl:ro -e NODE_EXTRA_CA_CERTS=/ssl/ca.pem beta-senhas-bw:1 true >/dev/null 2>&1 || true
CA=$(docker exec $VW sh -c 'echo /ssl/cert.pem')
docker cp $VW:/ssl/cert.pem "$TMP/cert.pem" >/dev/null
# o certificado do servidor e assinado pela AC temporaria; para o cliente Node basta confiar nele
BW="docker run --rm --network $REDE -v $TMP:/ssl:ro -e NODE_EXTRA_CA_CERTS=/ssl/cert.pem -v $DIR:/lab:ro beta-senhas-bw:1"
$BW node /lab/api.mjs "https://$VW" registrar carla@teste.beta.local "$MP"

# reinicia o Vaultwarden com SSO ligado, mantendo os dados e o TLS
ENVS=$(docker inspect $VW --format '{{range .Config.Env}}-e {{printf "%q" .}} {{end}}')
MNT=$(docker inspect $VW --format '{{range .Mounts}}{{if eq .Type "bind"}}{{.Source}}{{end}}{{end}}')
docker stop $VW >/dev/null
docker rm $VW >/dev/null
eval docker run -d --name $VW --network $REDE -v beta-senhas-dados:/data -v "$MNT:/ssl:ro" $ENVS \
  -e SSO_ENABLED=true -e SSO_AUTHORITY="http://$KC:8080/realms/beta" -e SSO_CLIENT_ID=vaultwarden -e SSO_CLIENT_SECRET="$SEGREDO" \
  -e SSO_SCOPES='"openid profile email offline_access"' -e SSO_PKCE=true vaultwarden/server:1.37.5 >/dev/null
sleep 8
$BW node /lab/sso.mjs "https://$VW" carla "$USR_SENHA"
