#!/usr/bin/env python3
"""Logtest do conteudo 5.x da Beta no espaco 'test' do Wazuh 5.0 (roda DENTRO do servidor, so biblioteca padrao).
Uso: testar5.py PASTA_EVENTOS. Linha 0 = evento ja normalizado (JSON); usa /logtest/detection. Senao, /logtest com a linha crua."""
import base64, json, re, ssl, sys, urllib.request, urllib.error, os
ev = sys.argv[1]
senha = re.search(r'^WAZUH_INDEXER_ADMIN_PASSWORD="?([^"\n]*)', open('/etc/wazuh-indexer/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context(); auth = 'Basic ' + base64.b64encode(('admin:' + senha).encode()).decode()
def api(m, c, b=None):
    r = urllib.request.Request('https://127.0.0.1:9200' + c, data=json.dumps(b).encode() if b is not None else None, method=m,
                               headers={'Authorization': auth, 'Content-Type': 'application/json'})
    try: return json.loads(urllib.request.urlopen(r, context=ctx, timeout=60).read().decode())
    except urllib.error.HTTPError as e: return {'erro': e.code, 'corpo': e.read().decode()[:500]}
def integracao(titulo):
    d = api('POST', '/wazuh-threatintel-integrations-a/_search', {'query': {'bool': {'must': [
        {'term': {'document.metadata.title': titulo}}, {'term': {'space.name': 'test'}}]}}})
    return d['hits']['hits'][0]['_source']['document']['id']
falhas = 0
for l in open(os.path.join(ev, 'wazuh5', 'esperado5.tsv')):
    if l.startswith('#') or not l.strip(): continue
    arq, n, integ, titulo = l.rstrip('\n').split('\t')
    iid = integracao(integ)
    if n == '0':
        r = api('POST', '/_plugins/_content_manager/logtest/detection', {'space': 'test', 'integration': iid, 'input': json.load(open(os.path.join(ev, arq)))})
        det = r.get('message', {}); norm = None
    else:
        linha = open(os.path.join(ev, arq)).read().splitlines()[int(n) - 1]
        r = api('POST', '/_plugins/_content_manager/logtest', {'space': 'test', 'integration': iid, 'queue': 1, 'location': '/var/log/beta-eventos.log', 'event': linha})
        det = r.get('message', {}).get('detection', {}); norm = r.get('message', {}).get('normalization', {}).get('output', {})
    titulos = [mt['rule']['title'] for mt in det.get('matches', [])]
    ok = (titulo == '-' and not titulos) or any(t.startswith(titulo) for t in titulos)
    extra = ''
    if norm is not None:
        decs = norm.get('wazuh', {}).get('integration', {}).get('decoders', [])
        extra = ' decoders=%s file.path=%s' % (decs[-1:] , norm.get('file', {}).get('path'))
        if ok and re.match(r'^[A-Z][a-z]{2} ', linha) and norm.get('host', {}).get('hostname') != 'estacao-01':
            ok = False; extra += ' (sem host.hostname estacao-01)'
    if not ok: falhas += 1
    print('%s %s:%s -> %s%s' % ('OK   ' if ok else 'FALHA', arq, n, titulos or '(nenhuma)', extra))
    if not ok: print('      ', json.dumps(r)[:600])
print('logtest 5.x: %d falha(s)' % falhas); sys.exit(1 if falhas else 0)
