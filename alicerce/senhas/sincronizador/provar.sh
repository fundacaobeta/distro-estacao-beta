#!/bin/sh
# Prova o prototipo sincronizar.mjs: Keycloak 26.4 (grupos sec-*) -> colecoes do Vaultwarden 1.37.5.
# Recursos (prefixo beta-senhas-): contêineres vw e kc, rede, volume beta-senhas-dados (reaproveitado).
# Senhas geradas na hora. Uso: BETA_COM_DOCKER=1 sh alicerce/senhas/sincronizador/provar.sh
set -eu
[ "${BETA_COM_DOCKER:-}" = 1 ] || { echo "defina BETA_COM_DOCKER=1"; exit 0; }
DIR=$(cd "$(dirname "$0")/.." && pwd)
REDE=beta-senhas-rede; KC=beta-senhas-kc; VW=beta-senhas-vw
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
S=$(openssl rand -hex 3)   # sufixo: o volume de dados e reaproveitado entre rodadas
ADM=diana-$S@teste.beta.local; CARLA=carla-$S@teste.beta.local; DAVI=davi-$S@teste.beta.local; EVA=eva-$S@teste.beta.local
SADM=$(openssl rand -hex 10); SC=$(openssl rand -hex 10); SD=$(openssl rand -hex 10)
KCADM=$(openssl rand -hex 10); SEG=$(openssl rand -hex 16)

docker network inspect $REDE >/dev/null 2>&1 || docker network create $REDE >/dev/null
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/ca.key" -out "$TMP/ca.pem" -days 2 -subj "/CN=Beta Senhas AC de teste" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/csr.pem" -subj "/CN=$VW" 2>/dev/null
printf 'subjectAltName=DNS:%s\n' "$VW" > "$TMP/ext"
openssl x509 -req -in "$TMP/csr.pem" -CA "$TMP/ca.pem" -CAkey "$TMP/ca.key" -CAcreateserial -out "$TMP/cert.pem" -days 2 -extfile "$TMP/ext" 2>/dev/null
chmod 644 "$TMP"/*.pem; chmod 755 "$TMP"
docker rm -f $VW $KC >/dev/null 2>&1 || true
docker volume create beta-senhas-dados >/dev/null
docker run -d --name $VW --network $REDE -v beta-senhas-dados:/data -v "$TMP:/ssl:ro" -e DOMAIN="https://$VW" \
  -e SIGNUPS_ALLOWED=true -e SIGNUPS_VERIFY=false -e ROCKET_PORT=443 -e ROCKET_TLS='{certs="/ssl/cert.pem",key="/ssl/key.pem"}' \
  vaultwarden/server:1.37.5 >/dev/null
docker run -d --name $KC --network $REDE --memory 1g -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD="$KCADM" \
  -e KC_HTTP_ENABLED=true quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504 start-dev >/dev/null
N="docker run --rm --network $REDE -v $TMP:/ssl:ro -e NODE_EXTRA_CA_CERTS=/ssl/ca.pem -v $DIR:/senhas:ro beta-senhas-bw:1"
i=0; until docker exec $KC /opt/keycloak/bin/kcadm.sh config credentials --server http://localhost:8080 --realm master --user admin --password "$KCADM" >/dev/null 2>&1; do
  i=$((i+1)); [ $i -lt 90 ] || { docker logs $KC | tail; exit 1; }; sleep 3; done
K="docker exec $KC /opt/keycloak/bin/kcadm.sh"

echo "== Keycloak: realm beta, grupos sec-saude e sec-educacao, cliente de servico"
$K create realms -s realm=beta -s enabled=true >/dev/null
GS=$($K create groups -r beta -s name=sec-saude -i); GE=$($K create groups -r beta -s name=sec-educacao -i)
$K create groups -r beta -s name=beta-ti >/dev/null   # fora do prefixo: deve ser ignorado
$K create clients -r beta -s clientId=beta-sincronizador -s enabled=true -s publicClient=false -s secret="$SEG" \
  -s serviceAccountsEnabled=true -s standardFlowEnabled=false >/dev/null
$K add-roles -r beta --uusername service-account-beta-sincronizador --cclientid realm-management --rolename view-users --rolename query-groups
usr() { # usr <nome> <email> <grupo-id>
  id=$($K create users -r beta -s username="$1" -s email="$2" -s emailVerified=true -s enabled=true -i)
  $K update users/$id/groups/$3 -r beta -s realm=beta -s userId=$id -s groupId=$3 -n; echo "$id"; }
IC=$(usr carla "$CARLA" "$GS"); usr davi "$DAVI" "$GE" >/dev/null; usr eva "$EVA" "$GE" >/dev/null
echo "carla em sec-saude; davi e eva em sec-educacao"

echo "== Vaultwarden: diana (dona), carla e davi com conta; eva sem conta"
i=0; until $N node -e "fetch('https://$VW/alive').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"; do
  i=$((i+1)); [ $i -lt 30 ] || exit 1; sleep 1; done
for p in "$ADM $SADM" "$CARLA $SC" "$DAVI $SD"; do set -- $p; $N node /senhas/lab/api.mjs "https://$VW" registrar "$1" "$2"; done
ORG=$($N node /senhas/lab/api.mjs "https://$VW" criar-org "$ADM" "$SADM" "Prefeitura Teste" "Geral" | sed 's/.*"orgId":"\([^"]*\)".*/\1/')

SYNC="docker run --rm --network $REDE -v $TMP:/ssl:ro -e NODE_EXTRA_CA_CERTS=/ssl/ca.pem -v $DIR:/senhas:ro
  -e VW_URL=https://$VW -e VW_EMAIL=$ADM -e VW_SENHA=$SADM -e VW_ORG=$ORG
  -e KC_URL=http://$KC:8080 -e KC_REALM=beta -e KC_CLIENTE=beta-sincronizador -e KC_SEGREDO=$SEG
  beta-senhas-bw:1 node /senhas/sincronizador/sincronizar.mjs"
echo "== 1. simulacao (nada muda)"; $SYNC
echo "== 2. aplicar"; $SYNC --aplicar --estado
echo "== 3. diana confirma os membros (passo humano no desenho; aqui com o bw oficial)"
docker run --rm --network $REDE -v "$TMP:/ssl:ro" -e NODE_EXTRA_CA_CERTS=/ssl/ca.pem -e BW_PASS="$SADM" -e BW_NOINTERACTION=true \
  -e BITWARDENCLI_APPDATA_DIR=/tmp/bw beta-senhas-bw:1 sh -c "
  bw config server https://$VW >/dev/null && export BW_SESSION=\$(bw login $ADM --passwordenv BW_PASS --raw) &&
  for m in \$(bw list org-members --organizationid $ORG | tr '{' '\n' | grep '\"status\":1' | sed 's/.*\"id\":\"\([^\"]*\)\".*/\1/'); do
    bw confirm org-member \$m --organizationid $ORG >/dev/null && echo confirmado \$m; done"
echo "== 4. rodar de novo (idempotente: nenhuma acao)"; $SYNC --aplicar
echo "== 5. carla muda de sec-saude para sec-educacao no Keycloak"
$K delete users/$IC/groups/$GS -r beta; $K update users/$IC/groups/$GE -r beta -s realm=beta -s userId=$IC -s groupId=$GE -n
$SYNC --aplicar --estado
echo "== 6. o grupo sec-saude e apagado no Keycloak (a colecao fica)"
$K delete groups/$GS -r beta; $SYNC
echo "== fim"
