#!/usr/bin/env python3
"""Validacao estatica do conteudo Wazuh 5.x da Beta (wazuh5/), sem Docker nem rede.
Confere: manifesto aponta para arquivos que existem; decoders com nome decoder/<nome>/0 e pai; regras Sigma com os campos
que o Content Manager exige; logsource.product igual ao titulo da integracao; titulos unicos; amostras de esperado5.tsv."""
import json, os, re, sys
aqui = sys.argv[1]; w5 = os.path.join(aqui, 'wazuh5'); falhas = 0
def ok(m): print('OK   ', m)
def falha(m):
    global falhas; falhas += 1; print('FALHA', m)
m = json.load(open(os.path.join(w5, 'manifesto.json')))
integ = {i['titulo'] for i in m['integracoes']}
CATS = {'access-management', 'applications', 'cloud-services', 'network-activity', 'other', 'security', 'system-activity', 'unclassified'}
for i in m['integracoes']:
    if i['categoria'] not in CATS: falha(f"integracao {i['titulo']}: categoria {i['categoria']} invalida")
    if re.search(r'[\s\\/:*?"<>|]', i['titulo']): falha(f"integracao {i['titulo']}: titulo com caractere proibido")
nomes = []
for d in m['decoders']:
    p = os.path.join(w5, d['arquivo'])
    if not os.path.exists(p): falha(f"decoder {d['arquivo']} nao existe"); continue
    t = open(p).read()
    n = re.search(r'^name:\s*"?(decoder/[a-z0-9-]+/0)"?\s*$', t, re.M)
    if not n: falha(f"{d['arquivo']}: name fora do formato decoder/<nome>/0"); continue
    nomes.append(n.group(1))
    if d['integracao'] not in integ: falha(f"{d['arquivo']}: integracao {d['integracao']} fora do manifesto")
    if n.group(1) != m['raiz'] and m['raiz'] not in t: falha(f"{d['arquivo']}: nao tem a raiz {m['raiz']} como pai")
    if re.search(r'url|referer|screenshot|conteudo', re.sub(r'(?m)^\s*(description|title|documentation):.*$', '', t), re.I): falha(f"{d['arquivo']}: extrai campo de conteudo (R14)")
if len(set(nomes)) != len(nomes): falha('decoders com nome repetido')
if m['raiz'] not in nomes: falha('decoder raiz ausente')
ok(f"{len(nomes)} decoders YAML com nome valido, pai na raiz e sem campo de conteudo")
titulos = []
for r in m['regras']:
    p = os.path.join(w5, r['arquivo'])
    if not os.path.exists(p): falha(f"regra {r['arquivo']} nao existe"); continue
    j = json.load(open(p)); titulos.append(j['metadata']['title'])
    if j.get('status') not in {'stable', 'experimental', 'test', 'deprecated', 'unsupported'}: falha(f"{r['arquivo']}: status invalido")
    if j.get('level') not in {'informational', 'low', 'medium', 'high', 'critical'}: falha(f"{r['arquivo']}: level invalido")
    if j.get('logsource', {}).get('product') != r['integracao']: falha(f"{r['arquivo']}: logsource.product difere da integracao {r['integracao']}")
    det = j.get('detection', {})
    if 'condition' not in det or len(det) < 2: falha(f"{r['arquivo']}: detection sem condition ou sem selecao")
    if '|' in det.get('condition', ''): falha(f"{r['arquivo']}: agregacao na condition (falha no Security Analytics da 5.0; ver experimentos/)")
    if not j['metadata']['title'].startswith('Beta: '): falha(f"{r['arquivo']}: titulo sem o prefixo 'Beta: ' (o monitor de resposta ativa casa por titulo)")
if len(set(titulos)) != len(titulos): falha('regras com titulo repetido')
ok(f"{len(titulos)} regras Sigma com status, level, logsource e detection validos")
for d in m.get('detectores', []):
    if d['integracao'] not in integ: falha(f"detector {d['nome']}: integracao fora do manifesto")
    if not all(i.startswith('wazuh-events-v5-') for i in d['indices']): falha(f"detector {d['nome']}: indice fora de wazuh-events-v5-*")
ok('detectores apontam para integracoes do manifesto e indices wazuh-events-v5-*')
n = 0
for l in open(os.path.join(w5, 'esperado5.tsv')):
    if l.startswith('#') or not l.strip(): continue
    arq, lin, it, tit = l.rstrip('\n').split('\t'); n += 1
    p = os.path.join(aqui, arq)
    if not os.path.exists(p): falha(f"esperado5: {arq} nao existe"); continue
    if lin != '0' and len(open(p).read().splitlines()) < int(lin): falha(f"esperado5: {arq}:{lin} inexistente")
    if it not in integ: falha(f"esperado5: integracao {it} fora do manifesto")
    if tit != '-' and not any(t.startswith(tit) for t in titulos): falha(f"esperado5: titulo '{tit}' nao existe nas regras")
ok(f"esperado5.tsv: {n} casos com amostra e regra existentes")
print(f"wazuh5 estatico: {falhas} falha(s)"); sys.exit(1 if falhas else 0)
