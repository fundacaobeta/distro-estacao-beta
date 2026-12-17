#!/bin/sh
# Reinício coletivo com 5.000 agentes (ESTUDO.md §16.4), no servidor padrão (beta-control-fleet-semee), retomável como reinicio-mitigacoes.sh.
# Pior caso sem chaves com partida de 5 s e de 300 s, e "segunda" com chaves guardadas (gera as 5.000 chaves antes). Leva cerca de 30 min.
set -eu
cd "$(dirname "$0")/.."
. fleet/.env
vivo() { docker ps --format '{{.Names}}' | grep -q '^beta-control-fleet-mysql$' || { docker start beta-control-fleet-mysql >/dev/null; sleep 25; echo "$(date +%H:%M:%S) MYSQL ESTAVA PARADO, religado"; }; }
m() { [ -f "resultados/reinicio-$3.txt" ] && { echo "$(date +%H:%M:%S) já existe $3"; return 0; }
  vivo; python3 ferramentas/medir-reinicio.py "$@" >/dev/null 2>&1 || echo "$(date +%H:%M:%S) FALHOU $3"; echo "$(date +%H:%M:%S) fim $3"; }
docker ps --format '{{.Names}}' | grep -qx beta-control-fleet-semee || { for c in $(docker ps --format '{{.Names}}' | grep '^beta-control-fleet-semee'); do docker stop "$c" >/dev/null; done; docker start beta-control-fleet-semee >/dev/null; until curl -fs localhost:8412/healthz >/dev/null; do sleep 2; done; }
m segunda 5000 base-5000-semchaves --sem-chaves --limite 600
m segunda 5000 jitter300-5000-semchaves --partida 300 --sem-chaves --limite 600
m segunda 5000 base-5000-segunda --limite 600
echo "$(date +%H:%M:%S) 5.000 prontos"
