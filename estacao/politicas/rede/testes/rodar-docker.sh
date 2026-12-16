#!/bin/sh
# Teste real do firewall em conteineres (precisa de Docker). Dois conteineres numa rede propria:
#   beta-rede-par (a "internet": 8.8.8.8, 1.1.1.1, DoH, DoT, o resolvedor do orgao em 172.28.0.53)
#   beta-rede-cli (a estacao, com NET_ADMIN, que aplica o firewall e tenta os contornos)
# Tudo o que e criado leva o prefixo beta-rede- e e removido no fim (imagem fica, ver REMOVER_IMAGEM=1).
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
IMG=${BETA_IMAGEM_REDE:-beta-rede-teste}
RES=$(mktemp -d)
EDICOES=${*:-lite comum escolar}
limpa() { docker rm -f beta-rede-par beta-rede-cli >/dev/null 2>&1 || true; docker network rm beta-rede-net >/dev/null 2>&1 || true
  [ "${REMOVER_IMAGEM:-0}" = 1 ] && docker rmi "$IMG" >/dev/null 2>&1 || true; }
trap limpa EXIT
docker image inspect "$IMG" >/dev/null 2>&1 || docker build -q -t "$IMG" -f "$AQUI/testes/Dockerfile" "$AQUI/testes" >/dev/null
limpa
docker network create --subnet 172.28.0.0/24 beta-rede-net >/dev/null
docker run -d --name beta-rede-par --network beta-rede-net --ip 172.28.0.2 --cap-add NET_ADMIN \
  -v "$AQUI/testes":/testes:ro -v "$RES":/resultados "$IMG" /testes/par.sh >/dev/null
i=0; until docker logs beta-rede-par 2>&1 | grep -q "par pronto"; do sleep 1; i=$((i+1)); [ $i -lt 30 ] || { docker logs beta-rede-par; exit 1; }; done
sleep 2
docker run --rm --name beta-rede-cli --network beta-rede-net --ip 172.28.0.3 --cap-add NET_ADMIN \
  -v "$AQUI":/rede:ro -v "$RES":/resultados "$IMG" bash /rede/testes/cliente.sh $EDICOES
rc=$?
mkdir -p "$AQUI/testes/resultados" && cp "$RES/rede.tsv" "$AQUI/testes/resultados/rede.tsv" 2>/dev/null || true
exit $rc
