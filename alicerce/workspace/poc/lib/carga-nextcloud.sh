#!/bin/sh
# Uso: carga-nextcloud.sh [CLIENTES] [SEGUNDOS]. Amostra a RAM do Nextcloud durante e depois da carga.
set -eu
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
N=${1:-20}; T=${2:-30}
APP=$(docker exec -u www-data beta-workspace-nextcloud php occ user:add-app-password ana </dev/null 2>&1 | tail -1)
echo "RAM antes:  $(docker stats --no-stream --format '{{.MemUsage}}' beta-workspace-nextcloud)"
docker run --rm --network beta-workspace-rede -e NC_APP_PASS="$APP" -v "$PWD/lib:/lib-ws:ro" python:3.13-alpine sh -c "pip install -q --disable-pip-version-check requests 2>/dev/null; python /lib-ws/carga_nextcloud.py $N $T" &
sleep $((T - 5)); echo "RAM durante: $(docker stats --no-stream --format '{{.MemUsage}}' beta-workspace-nextcloud) ($(docker exec beta-workspace-nextcloud sh -c 'ps -e | grep -c apache2') processos apache2)"
wait
echo "RAM depois: $(docker stats --no-stream --format '{{.MemUsage}}' beta-workspace-nextcloud)"
