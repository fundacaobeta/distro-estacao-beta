#!/bin/sh
# O JVB registrou no Jicofo e está saudável? Lê o REST de depuração do Jicofo dentro do contêiner.
set -eu
out=$(docker exec beta-workspace-jitsi-jicofo curl -s http://localhost:8888/debug)
echo "$out" | python3 -c "
import sys,json
d=json.load(sys.stdin)
b=d['bridge_selector']['bridge']
print('pontes registradas:', len(b))
for k,v in b.items(): print(' ', k, 'saudavel=',v['healthy'], 'operacional=',v['operational'], 'versao=',v['version'])
print('autoridade de autenticação do Jicofo:', d['conference_iq_handler']['auth_authority'])
sys.exit(0 if b and all(v['healthy'] and v['operational'] for v in b.values()) else 1)"
echo "OK    JVB saudável e registrado no Jicofo"
