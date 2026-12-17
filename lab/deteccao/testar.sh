#!/bin/sh
# Teste estatico (sem rede, sem Docker): sintaxe dos scripts, XML bem formado, faixa de IDs, lista fechada e manifesto de licencas.
# T6 (sh ataques/t6.sh, ~12 min) e o CrowdSec/fail2ban (sh ataques/bloqueio-local.sh crowdsec|fail2ban) rodam a parte, com o laboratorio no ar.
# BETA_COM_DOCKER=1 sobe o laboratorio (subir.sh) e roda os casos de ataque; precisa de ~4 GB de imagens e 4 GB de RAM livres.
set -eu
cd "$(dirname "$0")"
for f in subir.sh parar.sh testar.sh ataques/rodar.sh ataques/t6.sh ataques/bloqueio-local.sh imagens/entrada-crowdsec.sh imagens/entrada-fail2ban.sh acoes/aplicar-manager.sh acoes/fechar-ar.sh acoes/beta-nft-drop.sh imagens/entrada-estacao.sh imagens/nft-lab.sh wazuh5/subir.sh wazuh5/parar.sh wazuh5/entrada-servidor.sh wazuh5/entrada-agente.sh wazuh5/ataques5.sh; do sh -n "$f"; done; echo "OK    sintaxe dos scripts"
# lista fechada de verdade (CA6): fechar-ar.sh deixa no ar.conf so o que esta em acoes-resposta.yaml
T=$(mktemp -d)
printf '%s\n' "restart-ossec0 - restart-ossec.sh - 0" "restart-ossec0 - restart-ossec.cmd - 0" "restart-wazuh0 - restart-ossec.sh - 0" "restart-wazuh0 - restart-ossec.cmd - 0" "restart-wazuh0 - restart-wazuh - 0" "restart-wazuh0 - restart-wazuh.exe - 0" "firewall-drop600 - firewall-drop - 600" > "$T/ar.conf"
BETA_LISTA_ACOES=acoes/acoes-resposta.yaml BETA_AR_CONF="$T/ar.conf" sh acoes/fechar-ar.sh >/dev/null
[ "$(cat "$T/ar.conf")" = "firewall-drop600 - firewall-drop - 600" ] || { echo "FALHA fechar-ar.sh deixou: $(cat "$T/ar.conf")"; exit 1; }
BETA_LISTA_ACOES=acoes/acoes-resposta.yaml BETA_AR_CONF="$T/ar.conf" sh acoes/fechar-ar.sh | grep -q . && { echo "FALHA fechar-ar.sh nao e idempotente"; exit 1; }
rm -rf "$T"
for f in restart-wazuh0 restart-ossec0 disable-account0 host-deny0; do grep -q "$f" ataques/t6.sh || { echo "FALHA t6.sh nao testa a recusa de $f"; exit 1; }; done
grep -q 'ACEITA"; FALHAS=' ataques/t6.sh || { echo "FALHA t6.sh nao falha quando uma acao fora da lista e aceita"; exit 1; }
echo "OK    lista fechada: fechar-ar.sh tira restart-wazuh0 e restart-ossec0 do ar.conf (idempotente); t6.sh falha se uma delas for aceita"
python3 - <<'P'
import re, xml.etree.ElementTree as ET
for f in ('wazuh/beta-deteccao_decoders.xml', 'wazuh/beta-deteccao_rules.xml'):
    ET.fromstring('<r>' + re.sub(r'<\?xml[^>]*\?>', '', open(f).read()) + '</r>')
ids = [int(i) for i in re.findall(r'<rule id="(\d+)"', open('wazuh/beta-deteccao_rules.xml').read())]
assert ids and all(100600 <= i <= 100699 for i in ids), ids
ev = set(map(int, re.findall(r'<rule id="(\d+)"', open('../../estacao/politicas/eventos/wazuh/local_rules.xml').read())))
assert not ev & set(ids), 'colisao de ID com estacao/politicas/eventos'
print('OK    XML bem formado; IDs', ids, 'na faixa 100600-100699 e sem colisao')
acoes = re.findall(r'comando_wazuh:\s*([\w-]+)', open('acoes/acoes-resposta.yaml').read())
assert acoes == ['firewall-drop'], acoes
rows = [l.split('\t') for l in open('licencas.tsv').read().splitlines()[1:]]
assert all(len(r[2]) == 64 for r in rows)
print('OK    lista fechada de acoes:', acoes, '; manifesto de licencas:', len(rows), 'fontes com sha256')
P
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  sh subir.sh && sleep 60 && for c in ssh keycloak varredura binario-tmp binario-home sudoers usb sudo-negado fapolicyd; do echo "## $c"; sh ataques/rodar.sh $c; done
  sh parar.sh
fi

# Wazuh 5.x (estático por padrão; contêiner com BETA_COM_DOCKER=1)
sh wazuh5/testar.sh
