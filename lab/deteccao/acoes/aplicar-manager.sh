#!/bin/sh
# Roda DENTRO do manager antes de subir: deixa em ossec.conf so os comandos de resposta ativa da lista fechada.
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
open(conf, 'w').write(s)
print('comandos de resposta ativa mantidos:', nomes)
P
