#!/bin/sh
# Mitigações do reinício coletivo, com 2.000 agentes (ESTUDO.md §16.3). Cada passo grava resultados/reinicio-<rotulo>.txt.
# Retomável: pula o passo cujo resultado já existe (para repetir, renomeie o .txt; nada é apagado).
# Cria contêineres de variante do servidor (beta-control-fleet-semee-<nome>) e NÃO apaga nenhum; deixa todos parados no fim.
# Pré-requisito: reinicio-base.sh já rodou (chaves em segredos/perf-keys-2000.txt). Leva cerca de 1 h. Uso: reinicio-mitigacoes.sh [N]
# Antes de cada passo confere se o MySQL está de pé (o Docker Desktop já matou o mysqld por falta de memória, ESTUDO.md §16.1).
set -eu
cd "$(dirname "$0")/.."
. fleet/.env
N=${1:-2000}
vivo() { docker ps --format '{{.Names}}' | grep -q '^beta-control-fleet-mysql$' || { docker start beta-control-fleet-mysql >/dev/null; sleep 25; echo "$(date +%H:%M:%S) MYSQL ESTAVA PARADO, religado"; }; }
# m <cenário> <N> <rótulo> [opções do medir-reinicio.py]
m() {
  [ -f "resultados/reinicio-$3.txt" ] && { echo "$(date +%H:%M:%S) já existe $3"; return 0; }
  vivo; python3 ferramentas/medir-reinicio.py "$@" >/dev/null 2>&1 || echo "$(date +%H:%M:%S) FALHOU $3"
  echo "$(date +%H:%M:%S) fim $3"
}
sql() { docker exec -e MYSQL_PWD="$BETA_FLEET_DB_SENHA" beta-control-fleet-mysql mysql -uroot -e "$1" 2>/dev/null; }
# Com max_connections baixo o próprio servidor Fleet ocupa as vagas e o root não entra: para o servidor, ajusta e religa o mesmo contêiner.
conn() {
  sql "SET GLOBAL max_connections=$1" && return 0
  s=$(docker ps --format '{{.Names}}' | grep '^beta-control-fleet-semee' | head -1); docker stop "$s" >/dev/null; sleep 3
  sql "SET GLOBAL max_connections=$1"; docker start "$s" >/dev/null; until curl -fs localhost:8412/healthz >/dev/null; do sleep 2; done
}
padrao() { # servidor padrão (contêiner original) no ar
  docker ps --format '{{.Names}}' | grep -q '^beta-control-fleet-semee$' && return 0
  for c in $(docker ps --format '{{.Names}}' | grep '^beta-control-fleet-semee'); do docker stop "$c" >/dev/null; done
  docker start beta-control-fleet-semee >/dev/null; until curl -fs localhost:8412/healthz >/dev/null; do sleep 2; done
}
padrao; vivo
# (a) jitter de partida: o agente sobe espalhado em 60 s e 300 s (60 s e 300 s com chaves já rodaram; falta 60 s sem chaves)
m segunda $N jitter60-$N-segunda --partida 60
m segunda $N jitter300-$N-segunda --partida 300
m segunda $N jitter300-$N-semchaves --partida 300 --sem-chaves
m segunda $N jitter60-$N-semchaves --partida 60 --sem-chaves
# (b) max_connections do MySQL: acima do pool do Fleet (60) e abaixo dele (30). O pior caso é a inscrição total (sem chaves).
conn 60; m segunda $N mysql60-$N-semchaves --sem-chaves
conn 30; m segunda $N mysql30-$N-semchaves --sem-chaves; m segunda $N mysql30-$N-segunda; conn 200
# (c) limites do servidor, um contêiner por variante, no pior caso (sem chaves)
padrao
sh fleet/subir-variante.sh cpu1 --cpus 1 >/dev/null
m segunda $N cpu1-$N-semchaves --sem-chaves
sh fleet/subir-variante.sh pool20 -e FLEET_MYSQL_MAX_OPEN_CONNS=20 -e FLEET_MYSQL_MAX_IDLE_CONNS=20 >/dev/null
m segunda $N pool20-$N-semchaves --sem-chaves
sh fleet/subir-variante.sh mem512 --memory 512m --restart on-failure >/dev/null
m segunda $N mem512-$N-semchaves --sem-chaves
# no fim: para tudo que é variante e volta ao servidor padrão parado (nada é removido)
for c in $(docker ps --format '{{.Names}}' | grep '^beta-control-fleet-semee'); do docker stop "$c" >/dev/null; done
echo "$(date +%H:%M:%S) mitigações prontas"
