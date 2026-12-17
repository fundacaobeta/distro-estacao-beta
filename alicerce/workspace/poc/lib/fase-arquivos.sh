#!/bin/sh
# Nextcloud + Postgres + Valkey (+ ClamAV): configura e roda a prova.
set -eu
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
. lib/rede.sh; . lib/rodar-py.sh
docker compose --profile arquivos up -d
i=0; until docker exec -u www-data beta-workspace-nextcloud php occ status 2>/dev/null | grep -q "installed: true"; do i=$((i+1)); [ $i -gt 60 ] && { echo "Nextcloud não instalou"; exit 1; }; sleep 5; done
sh nextcloud/configurar.sh
i=0; until docker exec beta-workspace-clamav sh -c 'test -S /run/clamav/clamd.ctl' 2>/dev/null; do i=$((i+1)); [ $i -gt 180 ] && exit 1; sleep 5; done
py prova_nextcloud.py | tee resultados/nextcloud.txt
py prova_nat.py | tee resultados/nat.txt
sh nextcloud/verificar-sem-editor.sh | tee resultados/nextcloud-apps.txt
sh lib/medir-ram.sh "arquivos (Nextcloud + Postgres + Valkey + ClamAV + Keycloak)" | tee resultados/ram-arquivos.txt
