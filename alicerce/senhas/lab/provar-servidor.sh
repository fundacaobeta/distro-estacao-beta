#!/bin/sh
# Prova com o `bw` oficial: Vaultwarden com TLS de teste, organizacao, colecao,
# convite, confirmacao e item compartilhado. Precisa de Docker. Uso: BETA_COM_DOCKER=1 sh provar-servidor.sh
# Recursos criados (prefixo beta-senhas-): rede, volume, contêineres vw e mail, imagem beta-senhas-bw:1.
# Senhas e chaves de teste sao geradas na hora num diretorio temporario, apagado ao fim.
set -eu
[ "${BETA_COM_DOCKER:-}" = 1 ] || { echo "defina BETA_COM_DOCKER=1"; exit 0; }
DIR=$(cd "$(dirname "$0")" && pwd)
VW_IMG=${VW_IMG:-vaultwarden/server:1.37.5}
REDE=beta-senhas-rede
VW=beta-senhas-vw
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
URL="https://$VW"
SA=$(openssl rand -hex 12); SB=$(openssl rand -hex 12)
A=alice@teste.beta.local; B=bob@teste.beta.local

docker network inspect $REDE >/dev/null 2>&1 || docker network create $REDE >/dev/null
docker image inspect beta-senhas-bw:1 >/dev/null 2>&1 || docker build -q -f "$DIR/Dockerfile.bw" -t beta-senhas-bw:1 "$DIR" >/dev/null

# TLS de teste: AC propria + certificado do servidor
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/ca.key" -out "$TMP/ca.pem" -days 2 -subj "/CN=Beta Senhas AC de teste" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/csr.pem" -subj "/CN=$VW" 2>/dev/null
printf 'subjectAltName=DNS:%s,DNS:localhost\n' "$VW" > "$TMP/ext"
openssl x509 -req -in "$TMP/csr.pem" -CA "$TMP/ca.pem" -CAkey "$TMP/ca.key" -CAcreateserial -out "$TMP/cert.pem" -days 2 -extfile "$TMP/ext" 2>/dev/null
chmod 644 "$TMP"/*.pem

docker rm -f $VW >/dev/null 2>&1 || true
docker volume rm beta-senhas-dados beta-senhas-estado-alice beta-senhas-estado-bob >/dev/null 2>&1 || true
docker volume create beta-senhas-dados >/dev/null
docker run -d --name $VW --network $REDE -v beta-senhas-dados:/data -v "$TMP:/ssl:ro" \
  -e DOMAIN="$URL" -e SIGNUPS_ALLOWED=true -e SIGNUPS_VERIFY=false \
  -e ROCKET_PORT=443 -e ROCKET_TLS='{certs="/ssl/cert.pem",key="/ssl/key.pem"}' \
  "$VW_IMG" >/dev/null
BW="docker run --rm -i --network $REDE -v $TMP:/ssl:ro -e NODE_EXTRA_CA_CERTS=/ssl/ca.pem -v $DIR:/lab:ro"
i=0; until $BW beta-senhas-bw:1 node -e "fetch('$URL/alive').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"; do
  i=$((i+1)); [ $i -lt 30 ] || { echo "servidor nao subiu"; docker logs $VW | tail; exit 1; }; sleep 1; done
echo "== servidor $VW_IMG no ar com TLS ($(docker exec $VW /vaultwarden --version 2>/dev/null || echo ver))"

api() { $BW beta-senhas-bw:1 node /lab/api.mjs "$URL" "$@"; }
bw_() { # bw_ <usuario> <comando...>  (estado separado por usuario no volume temporario)
  u=$1; shift
  $BW -e BITWARDENCLI_APPDATA_DIR=/tmp/$u -e BW_SESSION="$(cat "$TMP/sess.$u" 2>/dev/null || true)" \
    -e BW_NOINTERACTION=true beta-senhas-bw:1 bw "$@"
}
entrar() { # entrar <usuario> <email> <senha>
  bw_ "$1" config server "$URL" >/dev/null
  $BW -e BITWARDENCLI_APPDATA_DIR=/tmp/$1 -e BW_PASS="$3" beta-senhas-bw:1 bw login "$2" --passwordenv BW_PASS --raw > "$TMP/sess.$1"
}
# Cada chamada `docker run --rm` perde /tmp: o estado do bw vai para um volume por usuario.
BW="$BW -v beta-senhas-estado-alice:/tmp/alice -v beta-senhas-estado-bob:/tmp/bob"

echo "== 1. registrar duas contas (API, como o cliente web)"
api registrar "$A" "$SA"; api registrar "$B" "$SB"

echo "== 2. login com o bw oficial"
entrar alice "$A" "$SA"; entrar bob "$B" "$SB"
bw_ alice status | sed 's/"userEmail":"[^"]*"/"userEmail":"..."/'

echo "== 3. criar organizacao (API) e colecao (bw)"
ORG=$(api criar-org "$A" "$SA" "Prefeitura Teste" "Geral" | sed 's/.*"orgId":"\([^"]*\)".*/\1/')
echo "org=$ORG"
bw_ alice sync >/dev/null
AID=$(bw_ alice list org-members --organizationid "$ORG" | tr '{' '\n' | grep "$A" | sed 's/.*"id":"\([^"]*\)".*/\1/')
# O dono precisa entrar na colecao com permissao de gestao, senao nao grava itens nela.
COL=$(printf '{"organizationId":"%s","name":"Secretaria de Saude","externalId":null,"groups":[],"users":[{"id":"%s","readOnly":false,"hidePasswords":false,"manage":true}]}' "$ORG" "$AID" \
  | bw_ alice encode | bw_ alice create org-collection --organizationid "$ORG" | sed 's/.*"id":"\([^"]*\)".*/\1/')
echo "colecao=$COL"
bw_ alice list org-collections --organizationid "$ORG" | sed 's/"externalId"[^,]*,//' | tr ',' '\n' | grep -E '"name"'

echo "== 4. convidar bob (API) e confirmar (bw)"
api convidar "$A" "$SA" "$ORG" "$B" "$COL"
bw_ alice list org-members --organizationid "$ORG" | tr '{' '\n' | grep -o '"email":"[^"]*".*"status":[0-9]*' | sed 's/"name".*"status"/ "status"/'
MID=$(bw_ alice list org-members --organizationid "$ORG" | tr '{' '\n' | grep "$B" | sed 's/.*"id":"\([^"]*\)".*/\1/')
bw_ alice confirm org-member "$MID" --organizationid "$ORG" | head -c 200; echo
bw_ alice list org-members --organizationid "$ORG" | tr '{' '\n' | grep -o '"email":"[^"]*".*"status":[0-9]*' | sed 's/"name".*"status"/ "status"/'

echo "== 5. compartilhar item"
# O bw so conhece a colecao nova (e o papel de gestao) depois de sincronizar.
bw_ alice sync >/dev/null
ITEM=$(printf '{"type":1,"name":"Sistema de protocolo","notes":null,"login":{"username":"fiscal","password":"%s"}}' "$(openssl rand -hex 8)" \
  | bw_ alice encode | bw_ alice create item | sed 's/.*"id":"\([^"]*\)".*/\1/')
printf '["%s"]' "$COL" | bw_ alice encode | bw_ alice share "$ITEM" "$ORG" | grep -o '"organizationId":"[^"]*"'
bw_ bob sync >/dev/null
echo "-- itens que o bob enxerga na organizacao:"
bw_ bob list items --organizationid "$ORG" | grep -o '"name":"[^"]*"' | sort -u
bw_ bob get username "$ITEM"
echo "== fim: prova concluida"
