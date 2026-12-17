#!/bin/sh
# Remove so o que wazuh5/subir.sh criou: contêineres beta-deteccao5-*. Imagens com IMAGENS=1. A rede beta-deteccao-rede e do laboratorio 4.x.
P=beta-deteccao5
for c in estacao servidor atacante; do docker rm -f $P-$c >/dev/null 2>&1 && echo "removido container $P-$c"; done
docker network rm $P-isolada >/dev/null 2>&1 && echo "removida rede $P-isolada"
[ "${IMAGENS:-0}" = 1 ] && for i in servidor agente; do docker rmi $P-$i >/dev/null 2>&1 && echo "removida imagem $P-$i"; done
rm -f "${BETA_SEGREDOS:-/tmp}/$P-token"
exit 0
