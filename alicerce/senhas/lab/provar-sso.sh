#!/bin/sh
# Prova o login por SSO (OIDC) do Vaultwarden contra o Keycloak 26.4. Precisa do servidor de provar-servidor.sh
# em pe (beta-senhas-vw). Recursos: beta-senhas-kc. Uso: BETA_COM_DOCKER=1 sh provar-sso.sh
set -eu
[ "${BETA_COM_DOCKER:-}" = 1 ] || { echo "defina BETA_COM_DOCKER=1"; exit 0; }
DIR=$(cd "$(dirname "$0")" && pwd)
REDE=beta-senhas-rede; KC=beta-senhas-kc; VW=beta-senhas-vw
KCV=${KC_IMG:-quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504}
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
KCADM_SENHA=$(openssl rand -hex 10); USR_SENHA=$(openssl rand -hex 10); MP=$(openssl rand -hex 10); SEGREDO=$(openssl rand -hex 16)
CARLA="carla-$(openssl rand -hex 3)@teste.beta.local"  # unico por rodada: o volume de dados e reaproveitado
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
$K create users -r beta -s username=carla -s email="$CARLA" -s emailVerified=true -s enabled=true -s firstName=Carla -s lastName=Teste >/dev/null
$K set-password -r beta --username carla --new-password "$USR_SENHA"
CID=$($K get clients -r beta -q clientId=vaultwarden --fields id --format csv --noquotes)
# garante offline_access como escopo opcional do cliente (a doc do Vaultwarden pede)
OID=$($K get client-scopes -r beta --fields id,name --format csv --noquotes | grep offline_access | cut -d, -f1)
$K update clients/$CID/optional-client-scopes/$OID -r beta >/dev/null 2>&1 || true
echo "realm beta, cliente vaultwarden, usuario carla (grupo sec-saude) criados"

# TLS de teste novo: o diretorio do provar-servidor.sh ja foi apagado pelo trap dele.
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/ca.key" -out "$TMP/ca.pem" -days 2 -subj "/CN=Beta Senhas AC de teste" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/csr.pem" -subj "/CN=$VW" 2>/dev/null
printf 'subjectAltName=DNS:%s,DNS:localhost\n' "$VW" > "$TMP/ext"
openssl x509 -req -in "$TMP/csr.pem" -CA "$TMP/ca.pem" -CAkey "$TMP/ca.key" -CAcreateserial -out "$TMP/cert.pem" -days 2 -extfile "$TMP/ext" 2>/dev/null
chmod 644 "$TMP"/*.pem; chmod 755 "$TMP"

# reinicia o Vaultwarden com SSO ligado, mantendo os dados (volume beta-senhas-dados)
docker rm -f $VW >/dev/null
docker run -d --name $VW --network $REDE -v beta-senhas-dados:/data -v "$TMP:/ssl:ro" \
  -e DOMAIN="https://$VW" -e SIGNUPS_ALLOWED=true -e SIGNUPS_VERIFY=false \
  -e ROCKET_PORT=443 -e ROCKET_TLS='{certs="/ssl/cert.pem",key="/ssl/key.pem"}' \
  -e SSO_ENABLED=true -e SSO_AUTHORITY="http://$KC:8080/realms/beta" -e SSO_CLIENT_ID=vaultwarden -e SSO_CLIENT_SECRET="$SEGREDO" \
  -e SSO_SCOPES="openid profile email offline_access" -e SSO_PKCE=true vaultwarden/server:1.37.5 >/dev/null
BW="docker run --rm --network $REDE -v $TMP:/ssl:ro -e NODE_EXTRA_CA_CERTS=/ssl/ca.pem -v $DIR:/lab:ro beta-senhas-bw:1"
i=0; until $BW node -e "fetch('https://$VW/alive').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"; do
  i=$((i+1)); [ $i -lt 30 ] || { docker logs $VW | tail; exit 1; }; sleep 1; done
echo "== Vaultwarden reiniciado com SSO_ENABLED=true"

# conta de Carla no Vaultwarden antes do SSO (senha mestra propria: o SSO nao a substitui)
$BW node /lab/api.mjs "https://$VW" registrar "$CARLA" "$MP"
$BW node /lab/sso.mjs "https://$VW" carla "$USR_SENHA"
docker logs $VW 2>&1 | grep -iE 'sso|oidc' | grep -iE 'error|warn' | tail -5 || true
