#!/bin/sh
# Bloqueio que sobrevive ao reinicio do agente (proposta de mitigacao do risco "reiniciar o agente desfaz os bloqueios").
# Script de resposta ativa no protocolo JSON do Wazuh 4.x/5.x (stdin: {"command":"add|delete","parameters":{"alert":{"data":{"srcip":..}}}}).
# A expiracao fica no kernel (conjunto nftables com timeout), nao no wazuh-execd: reiniciar o agente nao apaga o bloqueio
# e o bloqueio expira sozinho. Nao e o firewall-drop do Wazuh; entra na lista fechada no lugar dele se for adotado.
set -eu
EXPIRA=${BETA_AR_EXPIRA:-600}
ENTRADA=$(cat)
CMD=$(printf '%s' "$ENTRADA" | sed -n 's/.*"command" *: *"\([a-z]*\)".*/\1/p' | head -1)
# so IPv4 literal; qualquer outra coisa (inclusive injecao) e descartada
IP=$(printf '%s' "$ENTRADA" | sed -n 's/.*"srcip" *: *"\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)".*/\1/p' | head -1)
[ -n "$IP" ] || { echo "beta-nft-drop: sem srcip IPv4 valido" >&2; exit 1; }
nft list table inet beta_ar >/dev/null 2>&1 || nft -f - <<'N'
table inet beta_ar {
  set bloqueados { type ipv4_addr; flags timeout; }
  chain entrada { type filter hook input priority -10; policy accept; ip saddr @bloqueados drop; }
}
N
case "$CMD" in
  add) nft add element inet beta_ar bloqueados "{ $IP timeout ${EXPIRA}s }" ;;
  delete) nft delete element inet beta_ar bloqueados "{ $IP }" 2>/dev/null || true ;;
  *) exit 0 ;;
esac
