#!/bin/sh
# Bloqueio que sobrevive ao reinicio do agente (mitigacao do risco "reiniciar o agente desfaz os bloqueios").
# Resposta ativa no protocolo JSON do Wazuh, uma linha em stdin. Aceita os dois formatos:
#   4.x: {"command":"add|delete","parameters":{"alert":{"data":{"srcip":"..."}}}}
#   5.x: {"command":"enable|disable","parameters":{"extra_args":["600"],"alert":{..."source":{"ip":"..."}...}}}
# A expiracao fica no kernel (conjunto nftables com timeout), nao no wazuh-execd: reiniciar o agente nao apaga o
# bloqueio e o bloqueio expira sozinho. Na 5.x a configuracao de resposta e "stateless": quem expira e o kernel.
# Tempo (segundos, 60 a 86400): extra_args[0] (4.x); senao a linha expira=N de /var/ossec/etc/beta-nft-drop.conf
# (a 5.0 nao guarda extra_arguments na configuracao de resposta: testado na rodada 6); senao BETA_AR_EXPIRA; senao 600.
# Registro: uma linha por execucao em active-responses.log (o agente envia esse arquivo ao manager).
set -eu
LOG=${BETA_AR_LOG:-/var/ossec/logs/active-responses.log}
registrar() { printf '%s beta-nft-drop: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$LOG" 2>/dev/null || true; }
# so a primeira linha (o execd deixa o stdin aberto: ler ate EOF trava o script), no maximo 64 KiB
ENTRADA=$(head -n 1 | head -c 65536)
# primeira ocorrencia de cada chave; texto vindo do log fica escapado (\") e nao casa estes padroes
CMD=$(printf '%s' "$ENTRADA" | grep -o '"command" *: *"[a-z]*"' | head -1 | sed 's/.*"\([a-z]*\)"$/\1/')
OCTETO='[0-9]\{1,3\}'
IPV4="$OCTETO\.$OCTETO\.$OCTETO\.$OCTETO"
# 5.x: "source":{... "ip":"x.x.x.x" ...}; 4.x: "srcip":"x.x.x.x". So IPv4 literal; qualquer outra coisa e descartada.
IP=$(printf '%s' "$ENTRADA" | grep -o '"source" *: *{[^}]*}' | head -1 | grep -o "\"ip\" *: *\"$IPV4\"" | head -1 | grep -o "$IPV4" || true)
[ -n "$IP" ] || IP=$(printf '%s' "$ENTRADA" | grep -o "\"srcip\" *: *\"$IPV4\"" | head -1 | grep -o "$IPV4" || true)
if [ -z "$IP" ] || ! printf '%s' "$IP" | awk -F. '{for(i=1;i<=4;i++) if ($i>255) exit 1}'; then
  registrar "recusado: sem IPv4 valido (comando '$CMD')"; echo "beta-nft-drop: sem IPv4 valido" >&2; exit 1
fi
EXPIRA=$(printf '%s' "$ENTRADA" | sed -n 's/.*"extra_args" *: *\[ *"\([0-9]\{1,5\}\)".*/\1/p' | head -1)
CONF=${BETA_AR_CONF_NFT:-/var/ossec/etc/beta-nft-drop.conf}
[ -n "$EXPIRA" ] || EXPIRA=$(sed -n 's/^expira=\([0-9]\{1,5\}\)$/\1/p' "$CONF" 2>/dev/null | head -1)
[ -n "$EXPIRA" ] || EXPIRA=${BETA_AR_EXPIRA:-600}
if [ "$EXPIRA" -lt 60 ] || [ "$EXPIRA" -gt 86400 ]; then registrar "recusado: expira fora de 60..86400 ($EXPIRA)"; exit 1; fi
nft list table inet beta_ar >/dev/null 2>&1 || nft -f - <<'N'
table inet beta_ar {
  set bloqueados { type ipv4_addr; flags timeout; }
  chain entrada { type filter hook input priority -10; policy accept; ip saddr @bloqueados drop; }
}
N
case "$CMD" in
  add|enable)
    # elemento ja presente: renova o prazo (delete + add)
    nft delete element inet beta_ar bloqueados "{ $IP }" 2>/dev/null || true
    nft add element inet beta_ar bloqueados "{ $IP timeout ${EXPIRA}s }"
    registrar "bloqueado $IP por ${EXPIRA}s (comando $CMD)" ;;
  delete|disable)
    nft delete element inet beta_ar bloqueados "{ $IP }" 2>/dev/null || true
    registrar "desbloqueado $IP (comando $CMD)" ;;
  *) registrar "ignorado: comando '$CMD' para $IP"; exit 0 ;;
esac
