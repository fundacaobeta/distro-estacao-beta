#!/bin/sh
# Mede RAM e CPU dos servidores (docker stats) e PSS e CPU (janela de 10 s, ticks de /proc) dos agentes nas estações.
# Uso: medir.sh ROTULO   (grava em resultados/bruto/ROTULO-*.txt)
set -eu
cd "$(dirname "$0")/.."
r=${1:?rotulo}; mkdir -p resultados/bruto
docker stats --no-stream --format '{{.Name}};{{.CPUPerc}};{{.MemUsage}}' $(docker ps --filter name=beta-control- --filter name=openuem- -q) > "resultados/bruto/$r-servidores.txt"
for c in $(docker ps --filter name=beta-control-est- --format '{{.Names}}'); do
  docker exec "$c" sh -c '
    pids=$(ps -eo pid=,comm= | awk "\$2==\"fleet\"||\$2==\"orbit\"||\$2==\"osqueryd\"||\$2==\"openuem-agent\"{print \$1\";\"\$2}")
    for e in $pids; do p=${e%%;*}; n=${e##*;}
      a=$(awk "{print \$14+\$15}" /proc/$p/stat); sleep 0 ; echo "$p;$n;$a" ; done > /tmp/a0 2>/dev/null; sleep 10
    for e in $pids; do p=${e%%;*}; n=${e##*;}
      b=$(awk "{print \$14+\$15}" /proc/$p/stat); a=$(grep "^$p;" /tmp/a0 | cut -d";" -f3)
      pss=$(awk "/^Pss:/{print \$2}" /proc/$p/smaps_rollup)
      echo "$n;$p;${pss} kB;$(( (b-a) )) ticks/10s"; done' | sed "s/^/$c;/"
done > "resultados/bruto/$r-agentes.txt"
cat "resultados/bruto/$r-servidores.txt" "resultados/bruto/$r-agentes.txt"
