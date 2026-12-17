#!/bin/sh
# Chama a API tRPC do Dokploy por dentro do contêiner do painel (o módulo não publica porta), no dind do módulo.
# Uso: api-dentro.sh q|m <procedimento> [json]   Imprime o corpo e, na última linha, "HTTP <código>".
# Variáveis: BETA_DOKPLOY_DIND_TOFU (padrão beta-dokploy-dind-tofu), BETA_DOKPLOY_ESTADO (padrão /tmp/beta-dokploy/estado),
#   BETA_DOKPLOY_CHAVE (arquivo da chave de API, padrão $BETA_DOKPLOY_ESTADO/api.key.t31)
set -eu
T=${1:?q|m}; P=${2:?procedimento}; J=${3:-}
DIND=${BETA_DOKPLOY_DIND_TOFU:-beta-dokploy-dind-tofu}
E=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
K=$(cat "${BETA_DOKPLOY_CHAVE:-$E/api.key.t31}")
C=$(docker exec "$DIND" docker ps --filter name=dokploy.1 --format '{{.Names}}' | head -1)
[ -n "$C" ] || { echo "painel não está rodando em $DIND" >&2; exit 1; }
FMT='\nHTTP %{http_code}\n'
if [ "$T" = q ]; then
  Q=
  [ -z "$J" ] || Q="?input=$(python3 -c 'import sys,json,urllib.parse;print(urllib.parse.quote(json.dumps({"json":json.loads(sys.argv[1])})))' "$J")"
  docker exec "$DIND" docker exec "$C" curl -s -w "$FMT" -H "x-api-key: $K" "http://localhost:3000/api/trpc/$P$Q"
else
  B=$(python3 -c 'import sys,json;print(json.dumps({"json":json.loads(sys.argv[1]) if sys.argv[1] else None}))' "$J")
  docker exec -i "$DIND" docker exec -i "$C" curl -s -w "$FMT" -X POST -H "x-api-key: $K" -H 'content-type: application/json' -d "$B" "http://localhost:3000/api/trpc/$P"
fi
