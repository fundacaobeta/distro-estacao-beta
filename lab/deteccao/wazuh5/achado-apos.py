# Roda no servidor 5.x (stdin de `docker exec -i`). Uso: python3 - T0 PREFIXO_TITULO LIMITE_S [EXTRA_FILTRO_TEXTO]
# Consulta o indice de achados a cada 0,5 s e imprime o instante (segundos desde T0) em que o primeiro achado novo com
# o titulo pedido ficou consultavel. T0 e o epoch do ataque no relogio da VM (o mesmo do contêiner).
import base64, json, re, ssl, sys, time, urllib.request
t0, prefixo, limite = float(sys.argv[1]), sys.argv[2], float(sys.argv[3])
extra = sys.argv[4] if len(sys.argv) > 4 else ''
senha = re.search(r'^WAZUH_INDEXER_ADMIN_PASSWORD="?([^"\n]*)', open('/etc/wazuh-indexer/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context(); auth = 'Basic ' + base64.b64encode(('admin:' + senha).encode()).decode()
def busca(q):
    r = urllib.request.Request('https://127.0.0.1:9200/wazuh-findings-v5-*/_search', data=json.dumps(q).encode(), method='POST',
                               headers={'Authorization': auth, 'Content-Type': 'application/json'})
    return json.loads(urllib.request.urlopen(r, context=ctx, timeout=30).read().decode())
q = {'size': 5, 'sort': [{'@timestamp': 'desc'}], 'query': {'bool': {'filter': [
     {'prefix': {'wazuh.rule.title': prefixo}}, {'range': {'@timestamp': {'gte': int((t0 - 5) * 1000), 'format': 'epoch_millis'}}}]}}}
if extra: q['query']['bool']['filter'].append({'query_string': {'query': extra}})
while time.time() - t0 < limite:
    d = busca(q)
    hs = d['hits']['hits']
    if hs:
        agora = time.time(); s = hs[0]['_source']
        ev = time.mktime(time.strptime(s['@timestamp'][:19], '%Y-%m-%dT%H:%M:%S')) - time.timezone + float('0.' + s['@timestamp'][20:26].rstrip('Z') or 0)
        print('achado em %.1f s (evento indexado em %.1f s): %s | nivel %s' % (agora - t0, ev - t0, s['wazuh']['rule']['title'], s['wazuh']['rule']['level']))
        sys.exit(0)
    time.sleep(0.5)
print('SEM ACHADO em %.0f s' % limite); sys.exit(1)
