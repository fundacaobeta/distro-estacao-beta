#!/usr/bin/env python3
"""Roda DENTRO do servidor 5.x: desliga os detectores pre-empacotados do Security Analytics (deixa os beta-*).
Rodada 6: com eles ligados o indexador passava de 2,9 GiB e o OOM da VM o matava. Uso: python3 desligar-detectores-padrao.py"""
import base64, json, re, ssl, urllib.request
senha = re.search(r'^WAZUH_INDEXER_ADMIN_PASSWORD="?([^"\n]*)', open('/etc/wazuh-indexer/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context(); auth = 'Basic ' + base64.b64encode(('admin:' + senha).encode()).decode()
def api(m, c, b=None):
    r = urllib.request.Request('https://127.0.0.1:9200' + c, data=json.dumps(b).encode() if b is not None else None, method=m, headers={'Authorization': auth, 'Content-Type': 'application/json'})
    try: return json.loads(urllib.request.urlopen(r, context=ctx, timeout=120).read().decode() or '{}')
    except urllib.error.HTTPError as e: return {'erro': e.code, 'corpo': e.read().decode()[:300]}
d = api('POST', '/_plugins/_security_analytics/detectors/_search', {'size': 200, 'query': {'match_all': {}}})
for h in d['hits']['hits']:
    det = h['_source']; nome = det['name']
    if nome.startswith('beta-') or not det.get('enabled'): continue
    det['enabled'] = False
    r = api('PUT', '/_plugins/_security_analytics/detectors/' + h['_id'], det)
    print(nome, 'desligado' if '_id' in r else r)
