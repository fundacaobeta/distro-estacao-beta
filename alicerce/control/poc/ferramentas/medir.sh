#!/bin/sh
# Mede RAM e CPU dos servidores (docker stats) e o PSS dos agentes dentro das estações (smaps_rollup).
# Uso: medir.sh ROTULO   (grava em resultados/bruto/ROTULO-*.txt)
set -eu
cd "$(dirname "$0")/.."
r=${1:?rotulo}; mkdir -p resultados/bruto
docker stats --no-stream --format '{{.Name}};{{.CPUPerc}};{{.MemUsage}}' $(docker ps --filter name=beta-control- -q) > "resultados/bruto/$r-servidores.txt"
for c in $(docker ps --filter name=beta-control-est- --format '{{.Names}}'); do
  docker exec "$c" sh -c 'for p in $(pgrep -f "orbit|osqueryd|openuem-agent"); do
    printf "%s;%s;" "$(cat /proc/$p/comm)" "$p"; awk "/^Pss:/{print \$2\" kB\"}" /proc/$p/smaps_rollup; done' | sed "s/^/$c;/"
done > "resultados/bruto/$r-agentes.txt"
cat "resultados/bruto/$r-servidores.txt" "resultados/bruto/$r-agentes.txt"
