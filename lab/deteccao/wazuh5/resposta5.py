#!/usr/bin/env python3
"""Lista fechada de resposta ativa no Wazuh 5.x (roda DENTRO do servidor; so biblioteca padrao).
Le acoes-resposta.yaml (bloco wazuh5 de cada acao), APAGA toda configuracao de resposta ativa do indexador que nao
esteja na lista, cria as que faltam e um monitor de resposta ativa por acao. Uso: resposta5.py acoes-resposta.yaml"""
import base64, json, re, ssl, sys, urllib.request, urllib.error
txt = open(sys.argv[1]).read()
senha = re.search(r'^WAZUH_INDEXER_ADMIN_PASSWORD="?([^"\n]*)', open('/etc/wazuh-indexer/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context(); auth = 'Basic ' + base64.b64encode(('admin:' + senha).encode()).decode()
def api(m, c, b=None):
    r = urllib.request.Request('https://127.0.0.1:9200' + c, data=json.dumps(b).encode() if b is not None else None, method=m,
                               headers={'Authorization': auth, 'Content-Type': 'application/json'})
    try: return json.loads(urllib.request.urlopen(r, context=ctx, timeout=60).read().decode() or '{}')
    except urllib.error.HTTPError as e: return {'erro': e.code, 'corpo': e.read().decode()[:400]}
acoes = []
for bloco in re.split(r'\n  - nome: ', txt)[1:]:
    nome = bloco.split('\n', 1)[0].strip()
    exp = int(re.search(r'expira_segundos:\s*(\d+)', bloco).group(1))
    w5 = re.search(r'wazuh5:(.*)', bloco, re.S)
    if not w5: continue
    exe = re.search(r'executavel:\s*([\w.-]+)', w5.group(1)).group(1)
    tipo = re.search(r'tipo:\s*(\w+)', w5.group(1)).group(1)
    tit = re.findall(r'"([^"]+)"', re.search(r'monitor_titulos:\s*\[([^\]]*)\]', w5.group(1)).group(1))
    idx = re.findall(r'"([^"]+)"', re.search(r'indices_achados:\s*\[([^\]]*)\]', w5.group(1)).group(1))
    acoes.append({'nome': 'beta-' + nome, 'exe': exe, 'tipo': tipo, 'expira': exp, 'titulos': tit, 'indices': idx})
permitidas = {a['nome'] for a in acoes}
cfg = api('GET', '/_plugins/_notifications/configs?config_type=active_response&max_items=100')
existentes = {}
for c in cfg.get('config_list', []):
    if c['config']['name'] not in permitidas:
        print('removida (fora da lista):', c['config']['name'], c['config']['active_response']['executable'], api('DELETE', '/_plugins/_notifications/configs/' + c['config_id']).get('delete_response_list'))
    else: existentes[c['config']['name']] = c['config_id']
mons = api('POST', '/_plugins/_alerting/monitors/_search', {'size': 100, 'query': {'match_all': {}}})
for a in acoes:
    corpo = {'config': {'name': a['nome'], 'description': 'Beta: lista fechada (acoes-resposta.yaml)', 'config_type': 'active_response', 'is_enabled': True,
             'active_response': {'executable': a['exe'], 'extra_arguments': None, 'location': 'local', 'type': a['tipo'], 'stateful_timeout': a['expira']}}}
    if a['nome'] in existentes:
        cid = existentes[a['nome']]; api('PUT', '/_plugins/_notifications/configs/' + cid, corpo)
    else:
        cid = api('POST', '/_plugins/_notifications/configs', corpo)['config_id']
    print('acao', a['nome'], a['exe'], a['tipo'], a['expira'], 's:', cid)
    nome_mon = a['nome'] + '-monitor'
    for h in mons.get('hits', {}).get('hits', []):
        if h['_source'].get('name') in (nome_mon, 'beta-ar-ssh'): api('DELETE', '/_plugins/_alerting/monitors/' + h['_id'])
    q = ' OR '.join('wazuh.rule.title:' + re.sub(r'([ :()\\/"*?\[\]{}])', r'\\\1', t) + '*' for t in a['titulos'])
    mon = {'type': 'monitor', 'monitor_type': 'active_response_monitor', 'name': nome_mon, 'enabled': True,
           'schedule': {'period': {'interval': 1, 'unit': 'MINUTES'}},
           'inputs': [{'doc_level_input': {'description': a['nome'], 'indices': a['indices'],
                       'queries': [{'id': a['nome'], 'name': 'q', 'query': q, 'tags': ['beta']}]}}],
           'triggers': [{'document_level_trigger': {'name': a['nome'], 'severity': '1', 'condition': {'script': {'source': 'query[name=q]', 'lang': 'painless'}},
                         'actions': [{'name': a['nome'], 'destination_id': cid, 'message_template': {'source': '{{ctx.alerts.0.related_doc_ids}}'}, 'throttle_enabled': False}]}}]}
    r = api('POST', '/_plugins/_alerting/monitors', mon)
    print('monitor', nome_mon, r.get('_id', r))
final = api('GET', '/_plugins/_notifications/configs?config_type=active_response&max_items=100')
print('respostas ativas no indexador:', sorted((c['config']['name'], c['config']['active_response']['executable']) for c in final.get('config_list', [])))
