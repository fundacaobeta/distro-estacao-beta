#!/bin/sh
# Sobe o laboratorio de deteccao: manager Wazuh, estacao (agente), identidade (Keycloak + agente) e atacante.
# Tudo com prefixo beta-deteccao-. Uso: sh subir.sh   (parar com: sh parar.sh)
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
EV=$RAIZ/estacao/politicas/eventos
P=beta-deteccao
docker network inspect $P-rede >/dev/null 2>&1 || docker network create $P-rede >/dev/null
docker volume inspect $P-kclog >/dev/null 2>&1 || docker volume create $P-kclog >/dev/null
for i in manager estacao atacante; do
  docker image inspect $P-$i >/dev/null 2>&1 || docker build -q -t $P-$i -f "$AQUI/imagens/Dockerfile.$i" "$AQUI/imagens"
done

# senha de laboratorio gerada agora; nao fica no repositorio
SENHA=$(od -An -N9 -tx1 /dev/urandom | tr -d ' \n')
echo "$SENHA" > "${BETA_SEGREDOS:-/tmp}/$P-senha-ssh"; chmod 600 "${BETA_SEGREDOS:-/tmp}/$P-senha-ssh"

echo "== manager"
docker run -d --name $P-manager --hostname $P-manager --network $P-rede --memory 2g \
  -v "$AQUI/wazuh":/lab/mine:ro -v "$EV/wazuh":/lab/eventos:ro -v "$AQUI/acoes":/lab/acoes:ro \
  $P-manager sh -c '
    D=/var/ossec/etc
    cp /lab/eventos/local_decoder.xml $D/decoders/beta-eventos_decoders.xml
    cp /lab/eventos/local_rules.xml   $D/rules/beta-eventos_rules.xml
    cp /lab/mine/beta-deteccao_decoders.xml $D/decoders/
    cp /lab/mine/beta-deteccao_rules.xml    $D/rules/
    sh /lab/acoes/aplicar-manager.sh
    chown wazuh:wazuh $D/decoders/beta-*.xml $D/rules/beta-*.xml; chmod 660 $D/decoders/beta-*.xml $D/rules/beta-*.xml
    /var/ossec/bin/wazuh-control start
    sh /lab/acoes/fechar-ar.sh vigiar &
    exec tail -f /var/ossec/logs/ossec.log' >/dev/null

agente() { # nome-container nome-agente arquivo-conf extra-args...
  C=$1; N=$2; CF=$3; shift 3
  docker run -d --name $P-$C --hostname $N --network $P-rede --memory 512m --cap-add NET_ADMIN \
    -e BETA_NOME=$N -e BETA_CONF_AGENTE=/lab/$CF \
    -v "$AQUI/wazuh":/lab:ro -v "$EV/rsyslog/10-beta-eventos.conf":/etc/rsyslog.d/10-beta-eventos.conf:ro \
    -v "$AQUI/imagens":/lab-imagens:ro -v "$AQUI/imagens/entrada-estacao.sh":/entrada.sh:ro "$@" $P-estacao sh /entrada.sh >/dev/null
}
echo "== estacao"
agente estacao estacao-01 agente-estacao.conf
docker exec $P-estacao sh -c "echo servidor:$SENHA | chpasswd"
docker exec -e LIMITE="${BETA_NFT_LIMITE:-sem}" $P-estacao sh /lab-imagens/nft-lab.sh
echo "== keycloak e agente da identidade"
# o volume nasce root:root e o Keycloak roda como uid 1000; sem isto o arquivo de log nao e criado
docker run --rm -v $P-kclog:/logs $P-estacao chmod 1777 /logs
docker run -d --name $P-keycloak --hostname keycloak --network $P-rede --memory 1g -v $P-kclog:/logs \
  -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD="$SENHA" \
  quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504 start-dev --log=console,file --log-file=/logs/keycloak.log >/dev/null
agente identidade identidade-01 agente-identidade.conf -e BETA_SSHD=0 -v $P-kclog:/logs:ro
echo "== atacante"
docker run -d --name $P-atacante --hostname atacante --network $P-rede $P-atacante sleep infinity >/dev/null
echo "pronto"
