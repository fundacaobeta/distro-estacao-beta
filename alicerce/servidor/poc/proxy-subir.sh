#!/bin/sh
# Prepara o Keycloak 26.4 do laboratório e, salvo SO_KEYCLOAK=1, põe o oauth2-proxy na frente do painel do Dokploy.
# No realm `beta` cria: cliente confidencial `painel-apps` (PKCE S256), grupo `beta-ti`, mapper de grupos,
# usuária `maria` (no grupo) e usuário `joao` (fora do grupo). Cria o Keycloak e o realm se não existirem.
# Segredos são gerados na hora e ficam em $BETA_DOKPLOY_ESTADO (padrão /tmp/beta-dokploy/estado), fora do repositório.
# Nunca remove nada: o que já existe é reaproveitado ou apenas iniciado.
# Variáveis: BETA_DOKPLOY_DIND (contêiner dind, padrão beta-dokploy-dind), REDE_KC (rede do Keycloak dentro do dind,
#   padrão dokploy-network), PROXY (nome do contêiner do proxy, padrão beta-dokploy-proxy), SO_KEYCLOAK=1.
# Uso: sh proxy-subir.sh
set -eu
E=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
DIND=${BETA_DOKPLOY_DIND:-beta-dokploy-dind}
REDE_KC=${REDE_KC:-dokploy-network}
IMG=${OAUTH2_PROXY_IMAGEM:-quay.io/oauth2-proxy/oauth2-proxy:v7.15.6}
KCIMG=${KEYCLOAK_IMAGEM:-quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504}
KC=beta-dokploy-keycloak
PROXY=${PROXY:-beta-dokploy-proxy}
URL_PROXY=http://$PROXY:4180
ISSUER=http://$KC:8080/realms/beta
dx() { docker exec "$DIND" docker "$@"; }
kc() { dx exec "$KC" /opt/keycloak/bin/kcadm.sh "$@"; }
gerar() { [ -s "$E/$1" ] || { umask 077; openssl rand -hex "${2:-16}" > "$E/$1"; }; }
mkdir -p "$E"; gerar proxy-client.secret 16; gerar proxy-cookie.secret 16; gerar joao.pw 8; gerar keycloak.pw 10; gerar oidc-user.pw 8

if ! dx ps -a --format '{{.Names}}' | grep -qx "$KC"; then
  dx network inspect "$REDE_KC" >/dev/null 2>&1 || dx network create "$REDE_KC" >/dev/null
  dx run -d --name "$KC" --network "$REDE_KC" -e KC_BOOTSTRAP_ADMIN_USERNAME=admin \
    -e "KC_BOOTSTRAP_ADMIN_PASSWORD=$(cat "$E/keycloak.pw")" -e "KC_HOSTNAME=http://$KC:8080" \
    -e KC_HTTP_ENABLED=true -e KC_HOSTNAME_STRICT=false "$KCIMG" start-dev >/dev/null
else
  dx start "$KC" >/dev/null
fi
ADMIN_PW=$(dx inspect "$KC" --format '{{range .Config.Env}}{{println .}}{{end}}' | sed -n 's/^KC_BOOTSTRAP_ADMIN_PASSWORD=//p')

i=0; until kc config credentials --server http://localhost:8080 --realm master --user admin --password "$ADMIN_PW" >/dev/null 2>&1; do
  i=$((i+1)); [ $i -lt 90 ] || { echo "Keycloak não respondeu" >&2; exit 1; }; sleep 3; done
kc get realms/beta --fields realm >/dev/null 2>&1 || kc create realms -s realm=beta -s enabled=true >/dev/null
if [ -z "$(kc get users -r beta -q username=maria --fields id --format csv --noquotes)" ]; then
  kc create users -r beta -s username=maria -s enabled=true -s email=maria@beta.local -s emailVerified=true -s firstName=Maria -s lastName=Teste >/dev/null
  kc set-password -r beta --username maria --new-password "$(cat "$E/oidc-user.pw")"
fi

CID=$(kc get clients -r beta -q clientId=painel-apps --fields id --format csv --noquotes | head -1)
if [ -z "$CID" ]; then
  kc create clients -r beta -s clientId=painel-apps -s enabled=true -s protocol=openid-connect \
    -s publicClient=false -s "secret=$(cat "$E/proxy-client.secret")" -s standardFlowEnabled=true \
    -s directAccessGrantsEnabled=false -s implicitFlowEnabled=false \
    -s "redirectUris=[\"$URL_PROXY/oauth2/callback\"]" \
    -s 'attributes."pkce.code.challenge.method"=S256' >/dev/null
  CID=$(kc get clients -r beta -q clientId=painel-apps --fields id --format csv --noquotes | head -1)
  kc create "clients/$CID/protocol-mappers/models" -r beta -s name=groups -s protocol=openid-connect \
    -s protocolMapper=oidc-group-membership-mapper -s 'config."claim.name"=groups' -s 'config."full.path"=false' \
    -s 'config."id.token.claim"=true' -s 'config."access.token.claim"=true' -s 'config."userinfo.token.claim"=true' >/dev/null
fi
kc get groups -r beta -q search=beta-ti --fields name --format csv --noquotes | grep -qx beta-ti || kc create groups -r beta -s name=beta-ti >/dev/null
GID=$(kc get groups -r beta -q search=beta-ti --fields id --format csv --noquotes | head -1)
if [ -z "$(kc get users -r beta -q username=joao --fields id --format csv --noquotes)" ]; then
  kc create users -r beta -s username=joao -s enabled=true -s email=joao@beta.local -s emailVerified=true -s firstName=Joao -s lastName=Teste >/dev/null
  kc set-password -r beta --username joao --new-password "$(cat "$E/joao.pw")"
fi
MID=$(kc get users -r beta -q username=maria --fields id --format csv --noquotes | head -1)
kc update "users/$MID/groups/$GID" -r beta -s realm=beta -s userId="$MID" -s groupId="$GID" -n >/dev/null
echo "Keycloak pronto: $ISSUER (cliente painel-apps, grupo beta-ti: maria; fora do grupo: joao)"
[ "${SO_KEYCLOAK:-0}" = 1 ] && exit 0

# Se o contêiner já existe, só o inicia (mudar a configuração exige outro nome ou remoção aprovada).
if dx ps -a --format '{{.Names}}' | grep -qx "$PROXY"; then dx start "$PROXY" >/dev/null; echo "oauth2-proxy já existia, iniciado"; exit 0; fi
dx run -d --name "$PROXY" --restart unless-stopped --network dokploy-network \
  -e OAUTH2_PROXY_CLIENT_SECRET="$(cat "$E/proxy-client.secret")" \
  -e OAUTH2_PROXY_COOKIE_SECRET="$(cat "$E/proxy-cookie.secret")" \
  "$IMG" \
  --provider=keycloak-oidc --oidc-issuer-url="$ISSUER" --client-id=painel-apps \
  --code-challenge-method=S256 --redirect-url="$URL_PROXY/oauth2/callback" \
  --scope='openid email profile' --oidc-groups-claim=groups --allowed-group=beta-ti \
  --email-domain='*' --upstream=http://dokploy:3000 --http-address=0.0.0.0:4180 \
  --reverse-proxy=true --skip-provider-button=true --cookie-secure=false --cookie-name=_beta_painel \
  --cookie-expire=8h --cookie-refresh=1h --pass-user-headers=true --set-xauthrequest=true \
  --silence-ping-logging=true --standard-logging=true --auth-logging=true --request-logging=true >/dev/null
echo "oauth2-proxy no ar: $URL_PROXY (só dentro da rede do dind)"
