#!/bin/sh
# Prova o oauth2-proxy: sem sessão redireciona ao Keycloak, com login o painel abre, só o grupo beta-ti passa.
# Roda proxy-teste.py dentro da rede do dind. Variáveis: BETA_DOKPLOY_DIND, REDE (rede do teste, padrão dokploy-network),
# PROXY (nome do proxy), ADMIN_EMAIL e ADMIN_PW (login local do Dokploy, opcionais: pulam o teste se faltarem).
set -eu
E=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
DIND=${BETA_DOKPLOY_DIND:-beta-dokploy-dind}; REDE=${REDE:-dokploy-network}; PROXY=${PROXY:-beta-dokploy-proxy}
ADMIN_EMAIL=${ADMIN_EMAIL:-lab@beta.local}; ADMIN_PW=${ADMIN_PW:-$(cat "$E/admin.pw" 2>/dev/null || true)}
exec docker exec -i "$DIND" docker run --rm -i --network "$REDE" python:3-alpine python - "http://$PROXY:4180" \
  maria "$(cat "$E/oidc-user.pw")" joao "$(cat "$E/joao.pw")" "$ADMIN_EMAIL" "$ADMIN_PW" < "$(dirname "$0")/proxy-teste.py"
