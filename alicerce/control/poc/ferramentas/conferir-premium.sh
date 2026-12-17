#!/bin/sh
# Compara respostas de rotas Free e Premium no Fleet em localhost:8412. Uso: conferir-premium.sh ROTULO
set -u
cd "$(dirname "$0")/.."
T=$(awk '/token:/{print $2}' segredos/fleetctl.yml); U=http://localhost:8412
until curl -fs "$U/healthz" >/dev/null; do sleep 2; done
r() { printf '%s %s %s -> ' "$1" "$2" "$3"; curl -s -m 20 -o /tmp/beta-control-r -w '%{http_code} ' -X "$2" -H "Authorization: Bearer $T" -H 'Content-Type: application/json' ${4:+-d "$4"} "$U$3"; tr -d '\n' </tmp/beta-control-r | cut -c1-160; echo; }
r "$1" POST /api/latest/fleet/hosts/1/lock '{}'
r "$1" POST /api/latest/fleet/hosts/1/wipe '{}'
r "$1" POST /api/latest/fleet/fleets '{"name":"beta-poc"}'
r "$1" POST /api/latest/fleet/scripts/run '{"host_id":1,"script_contents":"echo beta"}'
r "$1" GET /api/latest/fleet/software/titles
r "$1" GET /api/latest/fleet/activities
printf '%s GET /login -> %s\n' "$1" "$(curl -s -m 20 -o /tmp/beta-control-r -w '%{http_code} %{size_download}B' $U/login)"
