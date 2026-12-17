#!/bin/sh
# Teste do laboratorio 5.x (sem rede e sem Docker por padrao): sintaxe, beta-nft-drop (T34) e regras da resposta
# por agregacao (T33, T35) em acoes-resposta.yaml e resposta5.py.
# BETA_COM_DOCKER=1 roda a prova ao vivo (precisa de subir.sh no ar, ~3 GiB de RAM livre e ~10 min):
#   1 e 2 falhas nao bloqueiam, 8 bloqueiam (ssh real e Keycloak simulado).
set -eu
cd "$(dirname "$0")/.."
for f in wazuh5/subir.sh wazuh5/parar.sh wazuh5/entrada-servidor.sh wazuh5/entrada-agente.sh wazuh5/ataques5.sh wazuh5/forca-bruta5.sh wazuh5/testar.sh acoes/beta-nft-drop.sh; do sh -n "$f"; done
python3 -c "import ast,sys; [ast.parse(open(f).read(), f) for f in sys.argv[1:]]" wazuh5/resposta5.py wazuh5/achado-apos.py wazuh5/desligar-detectores-padrao.py
echo "OK    sintaxe (sh e python)"
# beta-nft-drop (T34): formatos 4.x e 5.x, prazo do arquivo de configuracao, recusa de IP invalido e de texto escapado
T=$(mktemp -d); mkdir "$T/bin"; printf '#!/bin/sh\necho "nft $*" >> "%s/nft.log"\n' "$T" > "$T/bin/nft"; chmod +x "$T/bin/nft"; echo expira=120 > "$T/conf"
nft_drop() { printf '%s\n' "$1" | PATH="$T/bin:$PATH" BETA_AR_LOG="$T/ar.log" BETA_AR_CONF_NFT="$T/conf" sh acoes/beta-nft-drop.sh 2>/dev/null; }
nft_drop '{"command":"enable","parameters":{"alert":{"source":{"address":"203.0.113.5","ip":"203.0.113.5","port":22}}}}'
nft_drop '{"version":1,"command":"add","parameters":{"extra_args":["300"],"alert":{"data":{"srcip":"198.51.100.9"}}}}'
nft_drop '{"command":"disable","parameters":{"alert":{"source":{"ip":"203.0.113.5"}}}}'
nft_drop '{"command":"enable","parameters":{"alert":{"source":{"ip":"1.2.3.4; reboot"}}}}' && { echo "FALHA beta-nft-drop aceitou IP com injecao"; exit 1; }
nft_drop '{"command":"enable","parameters":{"alert":{"event":{"original":"\"source\":{\"ip\":\"9.9.9.9\"}"},"source":{"ip":"300.1.1.1"}}}}' && { echo "FALHA beta-nft-drop aceitou IP invalido"; exit 1; }
grep -q 'add element inet beta_ar bloqueados { 203.0.113.5 timeout 120s }' "$T/nft.log" || { echo "FALHA beta-nft-drop 5.x: $(cat "$T/nft.log")"; exit 1; }
grep -q '198.51.100.9 timeout 300s' "$T/nft.log" || { echo "FALHA beta-nft-drop 4.x (extra_args)"; exit 1; }
grep -q 'delete element inet beta_ar bloqueados { 203.0.113.5 }' "$T/nft.log" || { echo "FALHA beta-nft-drop disable"; exit 1; }
grep -q '9.9.9.9' "$T/nft.log" && { echo "FALHA beta-nft-drop leu IP de texto escapado"; exit 1; }
[ "$(grep -c recusado "$T/ar.log")" = 2 ] || { echo "FALHA beta-nft-drop nao registrou as recusas"; exit 1; }
# o execd deixa o stdin aberto: o script tem de terminar depois da primeira linha
( printf '%s\n' '{"command":"enable","parameters":{"alert":{"source":{"ip":"203.0.113.6"}}}}'; sleep 5 ) | PATH="$T/bin:$PATH" BETA_AR_LOG="$T/ar.log" BETA_AR_CONF_NFT="$T/conf" sh acoes/beta-nft-drop.sh &
sleep 2; grep -q 203.0.113.6 "$T/nft.log" || { echo "FALHA beta-nft-drop espera o fim do stdin"; exit 1; }
wait; rm -rf "$T"
echo "OK    beta-nft-drop: 4.x e 5.x, prazo do .conf, recusa IP invalido ou escapado, nao espera o fim do stdin"
python3 - <<'P'
import re
# 5.x (T33): a resposta so dispara por agregacao; nada de monitor por documento nem minimo abaixo de 2
y = open('acoes/acoes-resposta.yaml').read()
w5 = y.split('wazuh5:', 1)[1]
gat = re.findall(r'- nome: ([\w-]+)[^\n]*\n(.*?)(?=\n\s*- nome:|\Z)', w5.split('gatilhos:', 1)[1], re.S)
assert re.search(r'executavel:\s*beta-nft-drop\s', w5) and 'executavel_persistente' not in y and not re.search(r'executavel:\s*block-ip', y), 'T34: beta-nft-drop e o executavel da lista'
assert re.search(r'intervalo_segundos:\s*20\s', w5), 'T36: intervalo de 20 s'
assert {g for g, _ in gat} == {'forca-bruta-ssh', 'forca-bruta-keycloak'}, gat
for g, b in gat:
    m = int(re.search(r'minimo:\s*(\d+)', b).group(1)); assert m >= 2, (g, m)
    assert re.search(r'indice:\s*wazuh-findings-v5-[a-z-]+\s', b), g
r5 = open('wazuh5/resposta5.py').read()
assert "'bucket_level_monitor'" in r5 and 'doc_level_input' not in r5, 'resposta5.py deve criar so monitor de agregacao'
assert '--persistente' not in r5 and 'persistente' not in r5, 'resposta5.py nao tem mais modo persistente'
assert 'beta-resposta-auditoria' in r5 and 'registrar(' in r5, 'resposta5.py deve registrar a recusa (T35)'
print('OK    5.x: resposta so por agregacao', [(g, int(re.search(r"minimo:\s*(\d+)", b).group(1))) for g, b in gat], '; recusa registrada em beta-resposta-auditoria')
P
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  F=wazuh5/forca-bruta5.sh
  BETA_IP=198.51.100.91 sh $F keycloak 1 90 | grep -q 'SEM BLOQUEIO' || { echo "FALHA 1 falha bloqueou"; exit 1; }
  BETA_IP=198.51.100.92 sh $F keycloak 2 90 | grep -q 'SEM BLOQUEIO' || { echo "FALHA 2 falhas bloquearam"; exit 1; }
  BETA_IP=198.51.100.93 sh $F keycloak 8 150 | grep -q 'BLOQUEADO' || { echo "FALHA 8 falhas nao bloquearam"; exit 1; }
  echo "OK    ao vivo: 1 e 2 falhas sem bloqueio, 8 com bloqueio (Keycloak simulado)"
fi
