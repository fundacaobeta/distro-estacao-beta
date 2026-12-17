#!/bin/sh
# Sobe o laboratorio Wazuh 5.0.0 (servidor com indexador + manager, e uma estacao Debian 13 com agente).
# Prefixo beta-deteccao5-. Limite de memoria do servidor: BETA_MEM_SERVIDOR (padrao 4608m). Parar: sh wazuh5/parar.sh
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd); LAB=$(cd "$AQUI/.." && pwd); RAIZ=$(cd "$LAB/../.." && pwd)
P=beta-deteccao5; SEG=${BETA_SEGREDOS:-/tmp}
docker network inspect beta-deteccao-rede >/dev/null 2>&1 || docker network create beta-deteccao-rede >/dev/null
for i in servidor agente; do
  docker image inspect $P-$i >/dev/null 2>&1 || docker build -q -t $P-$i -f "$AQUI/Dockerfile.$i" "$AQUI"
done
if ! docker container inspect $P-servidor >/dev/null 2>&1; then
  docker run -d --name $P-servidor --hostname $P-servidor --network beta-deteccao-rede \
    --memory "${BETA_MEM_SERVIDOR:-4608m}" --memory-swap "${BETA_MEM_SERVIDOR:-4608m}" --ulimit memlock=-1:-1 --ulimit nofile=65535:65535 \
    -v "$AQUI/entrada-servidor.sh":/entrada.sh:ro $P-servidor sh /entrada.sh >/dev/null
else docker start $P-servidor >/dev/null; fi
echo "aguardando o manager (ate 4 min)"
for i in $(seq 1 80); do
  docker exec $P-servidor sh -c 'grep -q "Event processing is now active" /var/wazuh-manager/logs/wazuh-manager.log' 2>/dev/null && break; sleep 3
done
# o token sai sozinho na saida padrao; os metadados saem no erro padrao
( umask 077; docker exec $P-servidor /var/wazuh-manager/bin/wazuh-manager-authd --create-enrollment-token --address $P-servidor --ttl 12h --description $P 2>/dev/null > "$SEG/$P-token" )
docker rm -f $P-estacao >/dev/null 2>&1 || true
# apaga a inscricao antiga do mesmo nome (senao o manager recusa com "Duplicate name")
docker exec -i $P-servidor python3 - <<'PY'
import json, ssl, urllib.request, base64, re
senha = re.search(r'^WAZUH_MANAGER_API_PASSWORD="?([^"\n]*)', open('/etc/wazuh-manager/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context()
def chamar(metodo, caminho, auth):
    r = urllib.request.Request('https://127.0.0.1:55000' + caminho, method=metodo, headers={'Authorization': auth})
    return urllib.request.urlopen(r, context=ctx).read().decode()
tok = chamar('POST', '/security/user/authenticate?raw=true', 'Basic ' + base64.b64encode(('wazuh:' + senha).encode()).decode())
ags = json.loads(chamar('GET', '/agents?q=name=estacao5-01', 'Bearer ' + tok))['data']['affected_items']
for a in ags:
    chamar('DELETE', '/agents?agents_list=%s&status=all&older_than=0s' % a['id'], 'Bearer ' + tok); print('agente antigo removido:', a['id'])
PY
docker run -d --name $P-estacao --hostname estacao5-01 --network beta-deteccao-rede --memory 512m --cap-add NET_ADMIN \
  -e BETA_NOME=estacao5-01 -e BETA_CONF_AGENTE=/lab/agente-estacao.conf -e BETA_TOKEN_ARQ=/segredo/token \
  -v "$LAB/wazuh":/lab:ro -v "$LAB/acoes":/lab-acoes:ro -v "$SEG/$P-token":/segredo/token:ro \
  -v "$RAIZ/estacao/politicas/eventos/rsyslog/10-beta-eventos.conf":/etc/rsyslog.d/10-beta-eventos.conf:ro \
  -v "$AQUI/entrada-agente.sh":/entrada.sh:ro $P-agente sh /entrada.sh >/dev/null
# atacante (forca-bruta5.sh ssh): a mesma imagem do agente, so com o cliente ssh
docker container inspect $P-atacante >/dev/null 2>&1 || docker run -d --name $P-atacante --hostname atacante5 --network beta-deteccao-rede --memory 128m --entrypoint sleep $P-agente infinity >/dev/null
echo pronto
