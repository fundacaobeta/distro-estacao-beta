#!/bin/sh
# Servidor Fleet sem ee/ com ajustes para os testes de reinício coletivo (ESTUDO.md §16).
# Uso: subir-variante.sh <nome> [opções do docker run e variáveis -e ...]   Ex.: subir-variante.sh cpu1 --cpus 1 -e FLEET_MYSQL_MAX_OPEN_CONNS=20
# Não apaga nada: PARA o servidor que estiver no ar (beta-control-fleet-semee*) e cria o contêiner beta-control-fleet-semee-<nome>,
# (as variantes são contêineres próprios e continuam parados depois do teste).
set -eu
cd "$(dirname "$0")/.."
. fleet/.env
nome=$1; shift
for c in $(docker ps --format '{{.Names}}' | grep '^beta-control-fleet-semee'); do docker stop "$c" >/dev/null; done
c=beta-control-fleet-semee-$nome
if docker inspect "$c" >/dev/null 2>&1; then   # variante de uma rodada anterior: religa o mesmo contêiner (as opções ficam as da criação)
  docker start "$c" >/dev/null
else
docker run -d --name "$c" --network beta-control-fleet --network-alias beta-control-fleet-server \
  -p 127.0.0.1:8412:8080 -v "$PWD/${BETA_FLEET_BIN:-segredos/fleet-noee-full-linux-arm64}:/usr/bin/fleet:ro" \
  -e FLEET_MYSQL_ADDRESS=mysql:3306 -e FLEET_MYSQL_DATABASE=fleet -e FLEET_MYSQL_USERNAME=fleet \
  -e FLEET_MYSQL_PASSWORD="$BETA_FLEET_DB_SENHA" -e FLEET_REDIS_ADDRESS=valkey:6379 -e FLEET_SERVER_ADDRESS=0.0.0.0:8080 \
  -e FLEET_SERVER_TLS=false -e FLEET_LOGGING_JSON=true "$@" debian:13 /usr/bin/fleet serve >/dev/null
fi
until curl -fs localhost:8412/healthz >/dev/null; do sleep 2; done
echo "$c no ar"
