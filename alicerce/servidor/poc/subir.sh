#!/bin/sh
# Sobe o laboratório do Dokploy (núcleo) dentro de um docker:dind privilegiado com Swarm.
# Não toca no Docker do host além de criar o contêiner e o volume beta-dokploy-*.
# Uso: sh subir.sh [imagem-dokploy]   (padrão: beta-dokploy-nucleo:v0.31.12, já construída no host)
# Reproduz alicerce do install.sh oficial (versão lida em 2026-12): swarm, rede overlay, secrets,
# postgres:16, serviço dokploy e traefik.
set -eu
IMG=${1:-beta-dokploy-nucleo:v0.31.12}
DIND=beta-dokploy-dind
TRAEFIK=${TRAEFIK_VERSION:-3.8.0}
dx() { docker exec "$DIND" docker "$@"; }
dxi() { docker exec -i "$DIND" docker "$@"; }

if ! docker ps -a --format '{{.Names}}' | grep -qx "$DIND"; then
  docker run -d --name "$DIND" --privileged --memory "${BETA_DOKPLOY_MEM:-5g}" --cpus "${BETA_DOKPLOY_CPUS:-4}" \
    -e DOCKER_TLS_CERTDIR= -v beta-dokploy-dind-data:/var/lib/docker \
    -p 127.0.0.1:13000:3000 -p 127.0.0.1:18080:80 -p 127.0.0.1:18443:443 \
    docker:28-dind >/dev/null
else
  docker start "$DIND" >/dev/null
fi
echo "aguardando o daemon interno..."
i=0; until dx info >/dev/null 2>&1; do i=$((i+1)); [ $i -lt 60 ] || { echo "daemon não subiu" >&2; exit 1; }; sleep 2; done

if ! dx image inspect "$IMG" >/dev/null 2>&1; then
  echo "carregando $IMG no dind (docker save | docker load)..."
  docker save "$IMG" | docker exec -i "$DIND" docker load >/dev/null
fi

if ! dx service ls --format '{{.Name}}' 2>/dev/null | grep -qx dokploy; then
  [ "$(dx info --format '{{.Swarm.LocalNodeState}}')" = active ] || dx swarm init --advertise-addr 127.0.0.1 >/dev/null
  dx network inspect dokploy-network >/dev/null 2>&1 || dx network create --driver overlay --attachable dokploy-network >/dev/null
  dx secret inspect dokploy_postgres_password >/dev/null 2>&1 || openssl rand -hex 16 | dxi secret create dokploy_postgres_password - >/dev/null
  dx secret inspect dokploy_auth_secret >/dev/null 2>&1 || openssl rand -hex 32 | dxi secret create dokploy_auth_secret - >/dev/null
  docker exec "$DIND" mkdir -p /etc/dokploy
  dx service create --name dokploy-postgres --constraint 'node.role==manager' --network dokploy-network \
    --env POSTGRES_USER=dokploy --env POSTGRES_DB=dokploy \
    --secret source=dokploy_postgres_password,target=/run/secrets/postgres_password \
    --env POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password \
    --mount type=volume,source=dokploy-postgres,target=/var/lib/postgresql/data postgres:16 >/dev/null
  dx service create --name dokploy --replicas 1 --network dokploy-network \
    --mount type=bind,source=/var/run/docker.sock,target=/var/run/docker.sock \
    --mount type=bind,source=/etc/dokploy,target=/etc/dokploy \
    --mount type=volume,source=dokploy,target=/root/.docker \
    --secret source=dokploy_postgres_password,target=/run/secrets/postgres_password \
    --secret source=dokploy_auth_secret,target=/run/secrets/dokploy_auth_secret \
    --publish published=3000,target=3000,mode=host --update-parallelism 1 --update-order stop-first \
    --constraint 'node.role == manager' -e RELEASE_TAG=latest \
    -e POSTGRES_PASSWORD_FILE=/run/secrets/postgres_password \
    -e BETTER_AUTH_SECRET_FILE=/run/secrets/dokploy_auth_secret "$IMG" >/dev/null
  # O traefik precisa do traefik.yml que o Dokploy grava ao iniciar
  i=0; until docker exec "$DIND" test -f /etc/dokploy/traefik/traefik.yml; do i=$((i+1)); [ $i -lt 90 ] || { echo "traefik.yml não apareceu" >&2; exit 1; }; sleep 2; done
fi
if ! dx ps -a --format '{{.Names}}' | grep -qx dokploy-traefik; then
  dx run -d --name dokploy-traefik --restart always --network dokploy-network \
    -v /etc/dokploy/traefik/traefik.yml:/etc/traefik/traefik.yml \
    -v /etc/dokploy/traefik/dynamic:/etc/dokploy/traefik/dynamic \
    -v /var/run/docker.sock:/var/run/docker.sock:ro -p 80:80/tcp -p 443:443/tcp "traefik:v$TRAEFIK" >/dev/null
fi
echo "painel: http://127.0.0.1:13000  (traefik http 18080, https 18443)"
