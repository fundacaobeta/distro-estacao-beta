#!/bin/sh
# Mede RAM e CPU por contêiner dentro do dind (média de N amostras, padrão 3, intervalo 10 s) e o total do dind no host.
# Uso: sh medir.sh [rotulo] [amostras]. Saída: linhas "rotulo nome cpu% mem_MiB".
set -eu
ROT=${1:-medida}; N=${2:-3}
i=0
while [ $i -lt "$N" ]; do
  docker exec beta-dokploy-dind docker stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}}' | sed 's/\.[0-9]\.[a-z0-9]*//' 
  docker stats --no-stream --format 'TOTAL_DIND {{.CPUPerc}} {{.MemUsage}}' beta-dokploy-dind
  i=$((i+1)); [ $i -lt "$N" ] && sleep 10
done | awk -v r="$ROT" '
{ gsub("%","",$2); m=$3; v=m+0; if (m ~ /GiB/) v=v*1024; else if (m ~ /KiB/) v=v/1024;
  c[$1]+=$2; s[$1]+=v; n[$1]++ }
END { for (k in c) printf "%s %s cpu=%.1f%% mem=%.0fMiB\n", r, k, c[k]/n[k], s[k]/n[k] }' | sort
