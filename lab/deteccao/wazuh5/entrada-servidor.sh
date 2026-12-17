#!/bin/sh
# Entrada do servidor Wazuh 5.0.0 de laboratorio (sem systemd): indexador, depois manager.
# Reproduz o que as unidades systemd dos pacotes fazem (wazuh-indexer.service e wazuh-manager.service).
set -eu
# heap: BETA_HEAP ou o arquivo /etc/beta-heap dentro do contêiner (permite trocar com `docker restart`, sem recriar)
HEAP=${BETA_HEAP:-$(cat /etc/beta-heap 2>/dev/null || echo 1536m)}
NOME=${BETA_NOME_SERVIDOR:-beta-deteccao5-servidor}
sed -i -E "s/^-Xm([sx]).*/-Xm\1${HEAP}/" /etc/wazuh-indexer/jvm.options
# opcoes extras da JVM (uma por linha) em /etc/beta-jvm, para caber numa VM com pouca memoria livre (rodada 6)
if [ -f /etc/beta-jvm ]; then mkdir -p /etc/wazuh-indexer/jvm.options.d; cp /etc/beta-jvm /etc/wazuh-indexer/jvm.options.d/beta.options; chmod 644 /etc/wazuh-indexer/jvm.options.d/beta.options; fi
# Sem nuvem (BETA_SEM_NUVEM=1, padrao): desliga o ping de telemetria e a busca de conteudo na Wazuh CTI.
# Nomes das opcoes: documentacao do Content Manager (5.0). O conteudo padrao que ja veio no pacote continua.
if [ "${BETA_SEM_NUVEM:-1}" = 1 ] && ! grep -q '^# beta-sem-nuvem' /etc/wazuh-indexer/opensearch.yml; then
  cat >> /etc/wazuh-indexer/opensearch.yml <<'Y'
# beta-sem-nuvem
plugins.content_manager.telemetry.enabled: false
plugins.content_manager.catalog.update_on_start: false
plugins.content_manager.catalog.update_on_schedule: false
plugins.content_manager.catalog.update_on_demand: true
Y
fi
# update_on_demand fica true (rodada 6): sem ele o conteudo empacotado com o indexador (regras, decoders, IOCs) nunca carrega
# num contêiner novo, e publicar.py falha sem o indice .opensearch-sap-pre-packaged-rules-config. A carga e local
# (POST /_plugins/_content_manager/update?offline=true, abaixo). Limite: com true, quem tem admin pode pedir carga online.
mkdir -p /run/wazuh-indexer; chown wazuh-indexer:wazuh-indexer /run/wazuh-indexer
/usr/share/wazuh-indexer/bin/resolve-credentials.sh --prestart
ulimit -n 65535 2>/dev/null || true
su -s /bin/sh wazuh-indexer -c 'OPENSEARCH_HOME=/usr/share/wazuh-indexer OPENSEARCH_PATH_CONF=/etc/wazuh-indexer PID_DIR=/run/wazuh-indexer exec /usr/share/wazuh-indexer/bin/systemd-entrypoint -p /run/wazuh-indexer/wazuh-indexer.pid --quiet' >/var/log/wazuh-indexer/stdout.log 2>&1 &
echo "aguardando o indexador"
ADMIN=$(grep '^WAZUH_INDEXER_ADMIN_PASSWORD=' /etc/wazuh-indexer/export/credentials.env | cut -d= -f2- | tr -d '"')
for _ in $(seq 1 90); do
  curl -sk -m 3 -u "admin:$ADMIN" https://127.0.0.1:9200 >/dev/null 2>&1 && break; sleep 3
done
/usr/share/wazuh-indexer/bin/indexer-security-init.sh >/var/log/wazuh-indexer/security-init.log 2>&1 || true
# conteudo empacotado (snapshots do plugin content-manager), sem rede; so na primeira vez
if ! curl -sk -m 10 -u "admin:$ADMIN" "https://127.0.0.1:9200/_cat/indices/.opensearch-sap-pre-packaged-rules-config?h=index" | grep -q pre-packaged; then
  curl -sk -m 30 -u "admin:$ADMIN" -X POST "https://127.0.0.1:9200/_plugins/_content_manager/update?offline=true" >/var/log/wazuh-indexer/beta-offline.log 2>&1 || true
fi
# o certificado do listener dos agentes deve listar o nome pelo qual os agentes chegam
touch /etc/wazuh-manager/local.env; chmod 600 /etc/wazuh-manager/local.env
sed -i '/^WAZUH_MANAGER_REMOTED_CERT_SANS=/d' /etc/wazuh-manager/local.env
echo "WAZUH_MANAGER_REMOTED_CERT_SANS=DNS:$NOME" >> /etc/wazuh-manager/local.env
rm -f /etc/wazuh-manager/certs/remoted.pem /etc/wazuh-manager/certs/remoted-key.pem
/var/wazuh-manager/bin/wazuh-manager-resolve-credentials --install
# Detector de vulnerabilidades: o feed de CVE ocupou 8,7 GB em queue/vd no laboratorio. Desligado por padrao aqui.
if [ "${BETA_VULN:-0}" = 0 ]; then
  sed -i '/<vulnerability-detection>/,/<\/vulnerability-detection>/s#<enabled>yes</enabled>#<enabled>no</enabled>#' /etc/wazuh-manager/wazuh-manager.conf
fi
# polling da resposta ativa no indexador (padrao 30 s, no cluster.json do pacote, sem opcao de configuracao).
# Decisao T36: fica no padrao. BETA_AR_POLLING=N so serve para medir (rodada 6 usou 5); e um remendo de arquivo do pacote, que a atualizacao desfaz.
if [ -n "${BETA_AR_POLLING:-}" ]; then
  sed -i -E "s/(\"active_response_polling\": )[0-9]+/\1${BETA_AR_POLLING}/" /var/wazuh-manager/framework/python/lib/python3*/site-packages/wazuh/core/cluster/cluster.json
fi
/var/wazuh-manager/bin/wazuh-manager-control start
exec tail -F /var/wazuh-manager/logs/wazuh-manager.log
