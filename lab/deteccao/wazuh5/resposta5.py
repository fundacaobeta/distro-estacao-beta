#!/usr/bin/env python3
"""Lista fechada de resposta ativa no Wazuh 5.x (roda DENTRO do servidor; so biblioteca padrao).

Le acoes-resposta.yaml (bloco wazuh5 de cada acao) e deixa no indexador:
  - so as configuracoes de resposta ativa da lista (as outras sao APAGADAS);
  - so os monitores de agregacao da lista (bucket-level, N achados do mesmo IP na janela). Qualquer outro monitor que
    aponte para uma resposta ativa e APAGADO, inclusive um monitor por documento sobre a falha unica.
Cada remocao vira um registro de tentativa recusada (T35): uma linha no stdout e um documento no indice
beta-resposta-auditoria (@timestamp, evento, objeto, nome, executavel, criado_por, detalhe).

Uso: resposta5.py acoes-resposta.yaml [--persistente] [--vigiar SEGUNDOS]
  --persistente   usa executavel_persistente (beta-nft-drop, T34) no lugar de executavel
  --vigiar S      repete a cada S segundos (so remove intrusos e recria o que faltar)
  --intervalo S   intervalo dos monitores no lugar de intervalo_segundos (so para medir latencia)
A senha do admin vem de /etc/wazuh-indexer/export/credentials.env."""
import base64, json, re, ssl, sys, time, urllib.request, urllib.error

sys.stdout.reconfigure(line_buffering=True)   # a vigia escreve no log na hora
args = sys.argv[1:]
lista = args[0]
persistente = '--persistente' in args
vigiar = int(args[args.index('--vigiar') + 1]) if '--vigiar' in args else 0
intervalo = int(args[args.index('--intervalo') + 1]) if '--intervalo' in args else 0   # medicao de latencia (rodada 6)
AUDITORIA = 'beta-resposta-auditoria'

senha = re.search(r'^WAZUH_INDEXER_ADMIN_PASSWORD="?([^"\n]*)', open('/etc/wazuh-indexer/export/credentials.env').read(), re.M).group(1)
ctx = ssl._create_unverified_context(); auth = 'Basic ' + base64.b64encode(('admin:' + senha).encode()).decode()


def api(m, c, b=None):
    r = urllib.request.Request('https://127.0.0.1:9200' + c, data=json.dumps(b).encode() if b is not None else None, method=m,
                               headers={'Authorization': auth, 'Content-Type': 'application/json'})
    try:
        return json.loads(urllib.request.urlopen(r, context=ctx, timeout=60).read().decode() or '{}')
    except urllib.error.HTTPError as e:
        return {'erro': e.code, 'corpo': e.read().decode()[:400]}


def valor(bloco, chave, padrao=None):
    m = re.search(r'^\s*%s:\s*"?([^"#\n]*?)"?\s*(#.*)?$' % chave, bloco, re.M)
    return m.group(1).strip() if m else padrao


def segundos(t):
    n, u = re.fullmatch(r'(\d+)([smh])', t.strip()).groups()
    return int(n) * {'s': 1, 'm': 60, 'h': 3600}[u]


def ler_lista(txt):
    acoes = []
    for bloco in re.split(r'\n  - nome: ', txt)[1:]:
        nome = bloco.split('\n', 1)[0].strip()
        w5 = re.search(r'\n    wazuh5:(.*)', bloco, re.S)
        if not w5:
            continue
        w5 = w5.group(1)
        cab, _, gat = w5.partition('gatilhos:')
        exe = valor(cab, 'executavel_persistente') if persistente else valor(cab, 'executavel')
        gatilhos = []
        for g in re.split(r'\n\s*- nome: ', gat)[1:]:
            gatilhos.append({'nome': g.split('\n', 1)[0].split('#')[0].strip(), 'titulo': valor(g, 'titulo'),
                             'excluir': valor(g, 'excluir_mensagem'), 'indice': valor(g, 'indice'),
                             'janela': valor(g, 'janela', '1m'), 'atraso': valor(g, 'atraso', '1m'), 'minimo': int(valor(g, 'minimo', '8'))})
        if not exe or not gatilhos:
            raise SystemExit('lista invalida: acao %s sem executavel ou sem gatilhos' % nome)
        acoes.append({'nome': 'beta-' + nome, 'exe': exe, 'tipo': 'stateless' if persistente else valor(cab, 'tipo', 'stateful'),
                      'expira': int(valor(bloco, 'expira_segundos', '600')), 'intervalo': intervalo or int(valor(cab, 'intervalo_segundos', '60')),
                      'gatilhos': gatilhos})
    return acoes


def registrar(evento, objeto, nome, executavel, criado_por, detalhe):
    doc = {'@timestamp': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()), 'evento': evento, 'objeto': objeto, 'nome': nome,
           'executavel': executavel, 'criado_por': criado_por, 'detalhe': detalhe, 'origem': 'lab/deteccao/wazuh5/resposta5.py'}
    r = api('POST', '/%s/_doc?refresh=true' % AUDITORIA, doc)
    print('RECUSADA', objeto, nome, executavel or '-', 'criado_por=%s' % (criado_por or '?'), detalhe, '(registro %s)' % r.get('_id', r))


def monitor_de(a, g, cid):
    """Monitor bucket-level: conta os achados do titulo por source.ip na janela; >= minimo dispara a resposta.
    A mensagem para o canal de resposta ativa e 'docId|indice' de um achado da agregacao (amostra), que traz o agente e o IP."""
    # O @timestamp do achado e o do evento, mas o achado so fica consultavel depois da volta do detector (32 a 36 s com
    # detector de 20 s; mais de 60 s com 1 min). A consulta cobre janela + atraso para nao perder achado atrasado.
    alcance = segundos(g['janela']) + segundos(g['atraso'])
    filtro = [{'prefix': {'wazuh.rule.title': g['titulo']}}, {'range': {'@timestamp': {'gte': 'now-%ds' % alcance}}}]
    consulta = {'bool': {'filter': filtro}}
    if g['excluir']:
        consulta['bool']['must_not'] = [{'match_phrase_prefix': {'message': g['excluir']}}]
    return {'type': 'monitor', 'monitor_type': 'bucket_level_monitor', 'name': a['nome'] + '-' + g['nome'], 'enabled': True,
            'schedule': {'period': {'interval': a['intervalo'], 'unit': 'SECONDS'}},
            'inputs': [{'search': {'indices': [g['indice']], 'query': {'size': 0, 'query': consulta, 'aggs': {
                # o nome composite_agg e o sub-agregado max sao exigidos pelo Alerting para devolver amostras (sample_documents)
                'composite_agg': {'composite': {'size': 100, 'sources': [{'ip': {'terms': {'field': 'source.ip'}}}]},
                                  'aggs': {'ultimo': {'max': {'field': '@timestamp'}}}}}}}}],
            'triggers': [{'bucket_level_trigger': {'name': g['nome'], 'severity': '1',
                'condition': {'buckets_path': {'n': '_count'}, 'parent_bucket_path': 'composite_agg',
                              'script': {'source': 'params.n >= %d' % g['minimo'], 'lang': 'painless'}},
                'actions': [{'name': a['nome'], 'destination_id': cid, 'throttle_enabled': False,
                             'message_template': {'source': '{{ctx.newAlerts.0.sample_documents.0._id}}|{{ctx.newAlerts.0.sample_documents.0._index}}'},
                             'action_execution_policy': {'action_execution_scope': {'per_alert': {'actionable_alerts': ['NEW']}}}}]}}]}


def passada(acoes, primeira):
    permitidas = {a['nome']: a for a in acoes}
    cfg = api('GET', '/_plugins/_notifications/configs?config_type=active_response&max_items=100')
    # ids de todas as respostas ativas, inclusive as que vao ser apagadas: um monitor que aponta para elas tambem e intruso
    todos_ar = {c['config_id'] for c in cfg.get('config_list', [])}
    ids = {}
    for c in cfg.get('config_list', []):
        nome, ar = c['config']['name'], c['config']['active_response']
        a = permitidas.get(nome)
        if a is None:
            api('DELETE', '/_plugins/_notifications/configs/' + c['config_id'])
            registrar('acao-fora-da-lista', 'config', nome, ar.get('executable'), c.get('tenant') or None,
                      'resposta ativa criada fora de acoes-resposta.yaml (local=%s, tipo=%s); apagada' % (ar.get('location'), ar.get('type')))
        elif ar.get('executable') != a['exe'] or ar.get('type') != a['tipo']:
            if not primeira:
                registrar('acao-alterada', 'config', nome, ar.get('executable'), None,
                          'executavel/tipo diferente da lista (%s/%s); restaurado para %s/%s' % (ar.get('executable'), ar.get('type'), a['exe'], a['tipo']))
            ids[nome] = (c['config_id'], True)
        else:
            ids[nome] = (c['config_id'], primeira)
    for a in acoes:
        corpo = {'config': {'name': a['nome'], 'description': 'Beta: lista fechada (acoes-resposta.yaml)', 'config_type': 'active_response', 'is_enabled': True,
                 'active_response': {'executable': a['exe'], 'extra_arguments': None,   # a 5.0 descarta; o beta-nft-drop le o prazo do agente
                                     'location': 'local', 'type': a['tipo'], 'stateful_timeout': a['expira']}}}
        if a['nome'] in ids:
            cid, atualizar = ids[a['nome']]
            if atualizar:
                api('PUT', '/_plugins/_notifications/configs/' + cid, corpo)
        else:
            cid = api('POST', '/_plugins/_notifications/configs', corpo)['config_id']
        a['cid'] = cid
        if primeira:
            print('acao', a['nome'], a['exe'], a['tipo'], a['expira'], 's:', cid)
    todos_ar |= {a['cid'] for a in acoes}
    esperados = {a['nome'] + '-' + g['nome']: (a, g) for a in acoes for g in a['gatilhos']}
    mons = api('POST', '/_plugins/_alerting/monitors/_search', {'size': 500, 'query': {'match_all': {}}})
    existentes = {}
    for h in mons.get('hits', {}).get('hits', []):
        s = h['_source']; nome = s.get('name')
        trig = [t for tt in s.get('triggers', []) for t in tt.values()]
        destinos = {ac.get('destination_id') for t in trig for ac in t.get('actions', [])}
        aponta_ar = bool(destinos & todos_ar) or s.get('monitor_type') == 'active_response_monitor'
        if nome in esperados and s.get('monitor_type') == 'bucket_level_monitor' and not primeira:
            existentes[nome] = h['_id']; continue
        if nome in esperados:
            api('DELETE', '/_plugins/_alerting/monitors/' + h['_id'])   # recriado abaixo a partir da lista
        elif aponta_ar:
            api('DELETE', '/_plugins/_alerting/monitors/' + h['_id'])
            registrar('monitor-fora-da-lista', 'monitor', nome, None, (s.get('user') or {}).get('name'),
                      'monitor %s que dispara resposta ativa e nao esta em acoes-resposta.yaml; apagado' % s.get('monitor_type'))
    for nome, (a, g) in esperados.items():
        if nome in existentes:
            continue
        r = api('POST', '/_plugins/_alerting/monitors', monitor_de(a, g, a['cid']))
        print('monitor', nome, '%s >= %d em %s (+%s de atraso do detector), a cada %d s:' % (g['titulo'], g['minimo'], g['janela'], g['atraso'], a['intervalo']), r.get('_id', r))


acoes = ler_lista(open(lista).read())
passada(acoes, True)
final = api('GET', '/_plugins/_notifications/configs?config_type=active_response&max_items=100')
print('respostas ativas no indexador:', sorted((c['config']['name'], c['config']['active_response']['executable']) for c in final.get('config_list', [])))
while vigiar:
    time.sleep(vigiar)
    try:
        passada(acoes, False)
    except Exception as e:  # o indexador pode estar reiniciando; tenta de novo na proxima volta
        print('vigia: erro', e, file=sys.stderr)
