#!/bin/sh
# Consulta ao vivo síncrona pela API do Fleet 5 (o fleetctl 5.0.0 só fala wss, e a PoC usa http).
# Uso: consulta-viva.sh "SELECT ..." [id_host,id_host]   (relatório salvo temporário beta-poc-<hora>)
set -eu
cd "$(dirname "$0")/.."
T=$(awk '/token:/{print $2}' segredos/fleetctl.yml); U=http://localhost:8412/api/latest/fleet
H=${2:-1,2}; N=beta-poc-$(date +%s)-$$
Q=$(python3 -c 'import json,sys;print(json.dumps({"name":sys.argv[1],"query":sys.argv[2],"observer_can_run":True}))' "$N" "$1")
ID=$(curl -s -H "Authorization: Bearer $T" -H 'Content-Type: application/json' -d "$Q" $U/reports | python3 -c 'import sys,json;print(json.load(sys.stdin)["report"]["id"])')
curl -s -m 60 -X POST -H "Authorization: Bearer $T" -H 'Content-Type: application/json' -d "{\"host_ids\":[$H]}" $U/reports/$ID/run
curl -s -X DELETE -H "Authorization: Bearer $T" $U/reports/$ID >/dev/null
