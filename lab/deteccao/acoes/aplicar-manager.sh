#!/bin/sh
# Roda DENTRO do manager antes de subir: deixa em ossec.conf so os comandos de resposta ativa da lista fechada (o ar.conf fica com fechar-ar.sh).
set -eu
LISTA=/lab/acoes/acoes-resposta.yaml
CONF=/var/ossec/etc/ossec.conf
/var/ossec/framework/python/bin/python3 - "$LISTA" "$CONF" <<'P'
import re, sys
lista, conf = sys.argv[1:3]
nomes = re.findall(r'^\s*comando_wazuh:\s*([\w.-]+)', open(lista).read(), re.M)
s = open(conf).read()
blocos = re.findall(r'  <command>\s*<name>[^<]*</name>\s*<executable>.*?</command>\n', s, re.S)
for b in blocos:
    nome = re.search(r'<name>([^<]*)</name>', b).group(1)
    if nome not in nomes:
        s = s.replace(b, '')
s = re.sub(r'  <active-response>\s*<disabled>[^<]*</disabled>\s*</active-response>\n', '', s)
# liga cada acao as regras que a disparam sozinha (location local: roda no agente que gerou o alerta)
txt = open(lista).read()
for nome, exp, regras in re.findall(r'comando_wazuh:\s*([\w.-]+).*?expira_segundos:\s*(\d+).*?regras_automaticas:\s*\[([^\]]*)\]', txt, re.S):
    ids = ','.join(i.strip() for i in regras.split(','))
    bloco = (f'  <active-response>\n    <command>{nome}</command>\n    <location>local</location>\n'
             f'    <rules_id>{ids}</rules_id>\n    <timeout>{exp}</timeout>\n  </active-response>\n')
    s = s.replace('</ossec_config>', bloco + '</ossec_config>', 1)
    print('resposta automatica:', nome, 'regras', ids, 'expira', exp, 's')
open(conf, 'w').write(s)
print('comandos de resposta ativa mantidos:', nomes)
P
# O ossec.conf nao basta: o manager tambem publica respostas internas (restart-wazuh0, restart-ossec0) em etc/shared/ar.conf
# e recria esse arquivo a cada inicio. fechar-ar.sh tira delas o que nao esta na lista; subir.sh o deixa vigiando depois do start.
sh "$(dirname "$0")/fechar-ar.sh"
