#!/bin/sh
# Mede a RAM do oauth2-proxy parado e depois de N requisições autenticadas (docker stats, média de 3 amostras).
# Uso: sh proxy-medir.sh [N]   (padrão 300). Requer proxy-subir.sh.
set -eu
E=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}; N=${1:-300}
dx() { docker exec beta-dokploy-dind docker "$@"; }
amostra() { for _ in 1 2 3; do dx stats --no-stream --format '{{.CPUPerc}} {{.MemUsage}}' beta-dokploy-proxy; sleep 3; done |
  awk -v r="$1" '{gsub("%","",$1); c+=$1; m=$2; v=m+0; if (m ~ /GiB/) v*=1024; else if (m ~ /KiB/) v/=1024; s+=v; n++} END {printf "%s cpu=%.1f%% mem=%.1fMiB\n", r, c/n, s/n}'; }
amostra parado
docker exec -i beta-dokploy-dind docker run --rm -i --network dokploy-network python:3-alpine python - \
  http://beta-dokploy-proxy:4180 maria "$(cat "$E/oidc-user.pw")" "$N" < "$(dirname "$0")/proxy-carga.py"
amostra apos-carga
