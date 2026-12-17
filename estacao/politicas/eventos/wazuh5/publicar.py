#!/usr/bin/env python3
"""Publica o conteudo da Beta (integracoes, decoders YAML, regras Sigma em JSON) no Wazuh 5.x e promove draft -> test -> custom.
Roda DENTRO do contêiner do servidor (so biblioteca padrao): publicar.sh copia esta pasta para la.
Uso: publicar.py PASTA [--ate test|custom]. A senha do admin vem de /etc/wazuh-indexer/export/credentials.env.
Reinicia o draft a cada execucao (DELETE /space/draft): o que esta nos arquivos e o que fica."""
import base64, json, re, ssl, sys, urllib.request, urllib.error, os

pasta = sys.argv[1]
ate = sys.argv[sys.argv.index('--ate') + 1] if '--ate' in sys.argv else 'custom'
senha = re.search(r'^WAZUH_INDEXER_ADMIN_PASSWORD="?([^"\n]*)', open('/etc/wazuh-indexer/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context()
auth = 'Basic ' + base64.b64encode(('admin:' + senha).encode()).decode()

def api(metodo, caminho, corpo=None, tipo='application/json'):
    dados = None
    if corpo is not None:
        dados = corpo.encode() if isinstance(corpo, str) else json.dumps(corpo).encode()
    r = urllib.request.Request('https://127.0.0.1:9200' + caminho, data=dados, method=metodo,
                               headers={'Authorization': auth, 'Content-Type': tipo})
    try:
        with urllib.request.urlopen(r, context=ctx, timeout=120) as f:
            return f.status, json.loads(f.read().decode() or '{}')
    except urllib.error.HTTPError as e:
        txt = e.read().decode()
        try: return e.code, json.loads(txt)
        except Exception: return e.code, {'message': txt}

def exige(res, o_que):
    st, j = res
    if st >= 300 or j.get('status', st) >= 300:
        print('FALHA', o_que, st, json.dumps(j)[:1500]); sys.exit(1)
    return j

m = json.load(open(os.path.join(pasta, 'manifesto.json')))
CM = '/_plugins/_content_manager'
# um detector que usa regras do custom bloqueia a promocao que as remove: apaga antes e recria no fim
SA = '/_plugins/_security_analytics'
for d in m.get('detectores', []):
    st, achados = api('POST', SA + '/detectors/_search', {'size': 200, 'query': {'match_all': {}}})
    for h in achados.get('hits', {}).get('hits', []):
        if h['_source'].get('name') != d['nome']: continue
        print('detector antigo removido', h['_id'], api('DELETE', SA + '/detectors/' + h['_id'])[0])
exige(api('DELETE', CM + '/space/draft'), 'reset do draft')
ids = {}
for i in m['integracoes']:
    j = exige(api('POST', CM + '/integrations', {'resource': {
        'metadata': {'title': i['titulo'], 'author': 'Fundacao Beta', 'description': i['descricao'], 'documentation': '', 'references': []},
        'category': i['categoria'], 'enabled': True}}), 'integracao ' + i['titulo'])
    ids[i['titulo']] = j['message']
    print('integracao', i['titulo'], j['message'])
raiz_id = None
for d in m['decoders']:
    y = open(os.path.join(pasta, d['arquivo'])).read().strip()
    corpo = '---\nintegration: %s\nresource:\n' % ids[d['integracao']] + ''.join('  ' + l + '\n' if l.strip() else '\n' for l in y.splitlines())
    j = exige(api('POST', CM + '/decoders', corpo, 'application/yaml'), 'decoder ' + d['arquivo'])
    print('decoder', d['arquivo'], j['message'])
    if re.search(r'^name:\s*"?%s"?\s*$' % re.escape(m['raiz']), y, re.M): raiz_id = j['message']
for r in m['regras']:
    rec = json.load(open(os.path.join(pasta, r['arquivo'])))
    rec['logsource'] = dict(rec.get('logsource', {}), product=r['integracao'])
    j = exige(api('POST', CM + '/rules', {'integration': ids[r['integracao']], 'resource': rec}), 'regra ' + r['arquivo'])
    print('regra', r['arquivo'], j['message'])
# policy do draft: decoder raiz
exige(api('PUT', CM + '/policy/draft', {'resource': {
    'metadata': {'title': 'Politica da Beta', 'author': 'Fundacao Beta', 'description': 'Conteudo de deteccao da Estacao Beta', 'documentation': '', 'references': []},
    'root_decoder': raiz_id, 'enrichments': [], 'enabled': True, 'index_unclassified_events': False, 'index_discarded_events': False}}), 'policy do draft')
print('raiz do draft:', raiz_id)
for origem in ('draft', 'test'):
    if origem == 'test' and ate == 'test': break
    if origem == 'draft' and ate == 'draft': break
    st, prev = api('GET', CM + '/promote?space=' + origem)
    ch = prev.get('changes', prev)
    j = exige(api('POST', CM + '/promote', {'space': origem, 'changes': ch}), 'promocao de ' + origem)
    print('promovido', origem, '->', j.get('message'))

# detectores (so quando o conteudo chegou ao custom): um por integracao, com todas as regras dela no espaco custom
if ate == 'custom':
    for d in m.get('detectores', []):
        st, rs = api('POST', '/.opensearch-sap-custom-rules-config/_search', {'size': 200, 'query': {'bool': {'must': [
            {'term': {'rule.category': d['integracao']}}, {'term': {'rule.space': 'custom'}}]}}})
        regras_ids = [h['_source']['rule']['document']['id'] for h in rs.get('hits', {}).get('hits', [])]
        j = exige(api('POST', SA + '/detectors', {'type': 'detector', 'name': d['nome'], 'detector_type': d['integracao'], 'enabled': True,
            # intervalo_s (segundos) quando houver: a 5.0 aceita SECONDS (rodada 6: 10 s estavel, achado em 19 a 35 s)
            'schedule': {'period': {'interval': d['intervalo_s'], 'unit': 'SECONDS'} if 'intervalo_s' in d else {'interval': d.get('intervalo_min', 1), 'unit': 'MINUTES'}},
            'inputs': [{'detector_input': {'description': d['nome'], 'indices': d['indices'],
                        'custom_rules': [{'id': i} for i in regras_ids], 'pre_packaged_rules': []}}],
            'triggers': []}), 'detector ' + d['nome'])
        print('detector', d['nome'], 'com', len(regras_ids), 'regras:', j.get('_id', ''))
