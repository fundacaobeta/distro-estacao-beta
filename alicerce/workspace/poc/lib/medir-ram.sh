#!/bin/sh
# Uso: medir-ram.sh ROTULO  -> imprime a RAM (cgroup, docker stats) de cada contêiner beta-workspace-* e a soma.
# MemUsage do docker stats = uso do cgroup sem cache de página inativo. Amostra única depois da prova, com o serviço quente.
set -eu
rot="${1:-medida}"
echo "== RAM $rot ($(date -u +%Y-%m-%dT%H:%MZ)). A tabela inclui todos os contêineres beta-workspace-* em execução naquele momento."
docker stats --no-stream --format '{{.Name}} {{.MemUsage}}' | grep '^beta-workspace-' | sed 's# / .*##' | sort | awk '
function mib(v){ if (v ~ /GiB/) {sub(/GiB/,"",v); return v*1024}; sub(/MiB/,"",v); return v+0 }
{ printf "%-34s %8.1f MiB\n", $1, mib($2); s+=mib($2) } END { printf "%-34s %8.1f MiB\n", "SOMA", s }'
