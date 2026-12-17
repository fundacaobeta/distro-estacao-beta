#!/bin/bash
# Sessao descartavel do aluno, em conteiner com systemd como PID 1 (logind e pam_systemd reais).
# Prova: arquivo criado na sessao do aluno some no logout e no reinicio do conteiner; o professor persiste.
# Conteiner: beta-escolar-sessao (nome fixo, reaproveitado entre execucoes; este teste nao remove nada).
# Ao final o conteiner fica PARADO. Para listar/apagar depois, so com lista aprovada.
set -u
AQUI=$(cd "$(dirname "$0")/.." && pwd)
IMG=${BETA_IMAGEM_SESSAO:-beta-escolar-sessao:debian13}
NOME=${BETA_CONTEINER_SESSAO:-beta-escolar-sessao}
docker image inspect "$IMG" >/dev/null 2>&1 || docker build -q -t "$IMG" -f "$AQUI/testes/Dockerfile.sessao" "$AQUI/testes" >/dev/null || exit 2
if docker inspect "$NOME" >/dev/null 2>&1; then docker start "$NOME" >/dev/null
else docker run -d --name "$NOME" --privileged --tmpfs /run --tmpfs /run/lock -v "$AQUI":/politicas:ro "$IMG" >/dev/null || exit 2; fi
espera_systemd() { for _ in $(seq 1 60); do s=$(docker exec "$NOME" systemctl is-system-running 2>/dev/null); case "$s" in running|degraded) return 0;; esac; sleep 1; done; echo "systemd nao subiu no conteiner" >&2; return 1; }
espera_systemd || exit 2
rc=0
docker exec "$NOME" bash /politicas/testes/sessao_no_conteiner.sh fase1 || rc=1
# Reinicio com a sessao do aluno ainda aberta (queda de energia): o /run e a RAM somem, o disco do conteiner fica.
docker restart -t 5 "$NOME" >/dev/null && espera_systemd || exit 2
docker exec "$NOME" bash /politicas/testes/sessao_no_conteiner.sh fase2 || rc=1
docker stop -t 5 "$NOME" >/dev/null
exit $rc
