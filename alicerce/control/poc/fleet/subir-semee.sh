#!/bin/sh
# Sobe o servidor Fleet compilado sem ee/ (segredos/fleet-noee-linux-arm64, ver ESTUDO.md §11) no lugar do oficial,
# no mesmo MySQL/Redis do compose. arm64 nativo, imagem debian:13, binário por bind mount (sem imagem nova).
set -eu
cd "$(dirname "$0")/.."
. fleet/.env
docker rm -f beta-control-fleet-semee >/dev/null 2>&1 || true
docker run -d --name beta-control-fleet-semee --network beta-control-fleet --network-alias beta-control-fleet-server \
  -p 127.0.0.1:8412:8080 -v "$PWD/segredos/fleet-noee-linux-arm64:/usr/bin/fleet:ro" \
  -e FLEET_MYSQL_ADDRESS=mysql:3306 -e FLEET_MYSQL_DATABASE=fleet -e FLEET_MYSQL_USERNAME=fleet \
  -e FLEET_MYSQL_PASSWORD="$BETA_FLEET_DB_SENHA" -e FLEET_REDIS_ADDRESS=redis:6379 -e FLEET_SERVER_ADDRESS=0.0.0.0:8080 \
  -e FLEET_SERVER_TLS=false -e FLEET_LOGGING_JSON=true debian:13 /usr/bin/fleet serve >/dev/null
until curl -fs localhost:8412/healthz >/dev/null; do sleep 2; done
echo "fleet sem ee/ no ar"
