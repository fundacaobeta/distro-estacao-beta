#!/bin/sh
# SUBSTITUÍDO por ferramentas/medir-carga.py (T3 rodado em 17/12 até 2.000 agentes). Mantido só como referência: simula N agentes com osquery-perf contra o Fleet da PoC.
# Escrito, NÃO executado: o orçamento de disco da frente (5 GB) acabou antes (ESTUDO.md §4). Roda nativo no Mac (Go).
# Uso: carga-fleet.sh 200|500|1000
set -eu
cd "$(dirname "$0")/.."
N=${1:-200}; TAG=fleet-v5.0.0; D=segredos/fleet-src
[ -d $D ] || { mkdir -p $D; curl -fsSL "https://github.com/fleetdm/fleet/archive/refs/tags/$TAG.tar.gz" | tar xz -C $D --strip-components=1; }
mkdir -p resultados/bruto
( cd $D/cmd/osquery-perf && go run . --server_url http://localhost:8412 --enroll_secret "$(cat ../../../../segredos/fleet-enroll-secret)" \
    --host_count "$N" --start_period 2m --os_templates ubuntu_22.04,rhel_9 --query_interval 10s --config_interval 1m ) \
  > "resultados/bruto/carga-$N.log" 2>&1 &
echo $! > "resultados/bruto/carga-$N.pid"
sleep 180
./ferramentas/medir.sh "carga-$N"
# Latência da consulta de inventário via API (critério proposto: <= 5 s com 7.000 hosts)
export FLEETCTL_CONFIG="$PWD/segredos/fleetctl.yml"
for i in 1 2 3 4 5; do /usr/bin/time -p bin/fleetctl get hosts --json >/dev/null 2>>"resultados/bruto/carga-$N-latencia.txt"; done
grep real "resultados/bruto/carga-$N-latencia.txt"
kill "$(cat resultados/bruto/carga-$N.pid)"
