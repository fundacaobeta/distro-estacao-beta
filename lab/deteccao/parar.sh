#!/bin/sh
# Remove so o que o laboratorio criou (prefixo beta-deteccao-). Containers, rede e volume; imagens com IMAGENS=1.
P=beta-deteccao
for c in manager estacao identidade keycloak atacante crowdsec; do docker rm -f $P-$c >/dev/null 2>&1 && echo "removido container $P-$c"; done
docker network rm $P-rede >/dev/null 2>&1 && echo "removida rede $P-rede"
docker volume rm $P-kclog >/dev/null 2>&1 && echo "removido volume $P-kclog"
[ "${IMAGENS:-0}" = 1 ] && for i in manager estacao atacante; do docker rmi $P-$i >/dev/null 2>&1 && echo "removida imagem $P-$i"; done
exit 0
