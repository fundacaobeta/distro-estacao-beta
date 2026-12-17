#!/bin/sh
# T6: resposta ativa limitada a lista fechada. Roda com o laboratorio no ar. Saida em stdout (gravar em resultados/).
#  A. força bruta SSH dispara a regra 5763 -> firewall-drop no agente; o atacante perde a conexao.
#  B. o bloqueio expira no tempo configurado (acoes/acoes-resposta.yaml: 600 s).
#  C. acoes fora da lista (inclusive restart-wazuh0 e restart-ossec0) sao recusadas; qualquer aceita faz o teste falhar.
# Uso: t6.sh (completo, ~12 min)   t6.sh lista (so o item C, ~20 s; sai com o numero de acoes aceitas indevidamente)
# Relogio unico da VM do Docker. Uma sonda no atacante testa a porta 22 da estacao a cada segundo.
set -u
P=beta-deteccao; E=$P-estacao; A=$P-atacante; M=$P-manager
EXPIRA=$(sed -n 's/^ *expira_segundos: *\([0-9]*\).*/\1/p' "$(dirname "$0")/../acoes/acoes-resposta.yaml" | head -1)
hora() { docker exec $A date -u +%H:%M:%S; }
epoch() { docker exec $A date -u +%s; }
arlog() { docker exec $E sh -c "grep -E 'Starting|Ended|\"command\":\"(add|delete)\"' /var/ossec/logs/active-responses.log | sed -E 's/\"alert\":\{.*//' | cut -c1-170"; }

lista_fechada() {
echo "# C. lista fechada (manager, $(hora) UTC)"
echo "agent_control -L:"; docker exec $M /var/ossec/bin/agent_control -L | grep -v '^$'
echo "ar.conf do manager:"; docker exec $M cat /var/ossec/etc/shared/ar.conf
N1=$(docker exec $E sh -c 'wc -l < /var/ossec/logs/active-responses.log')
FALHAS=0
for f in disable-account0 host-deny0 route-null0 netsh0 firewall-drop0 restart-wazuh0 restart-ossec0; do
  R=$(docker exec $M /var/ossec/bin/agent_control -b 203.0.113.10 -f $f -u 001 2>&1 | grep -v '^$' | tr '\n' ' ')
  case "$R" in *"does not exist"*) V=recusada ;; *) V="ACEITA"; FALHAS=$((FALHAS + 1)) ;; esac
  echo "-b 203.0.113.10 -f $f -u 001 -> $V: $R"
done
sleep 3
echo "linhas novas no active-responses.log do agente depois das recusas: $(( $(docker exec $E sh -c 'wc -l < /var/ossec/logs/active-responses.log') - N1 ))"
echo "iptables sem 203.0.113.10: $(docker exec $E iptables -S INPUT | grep -c 203.0.113.10) ocorrencias"
echo "-b 203.0.113.9 -f firewall-drop600 -u 001 (dentro da lista) -> $(docker exec $M /var/ossec/bin/agent_control -b 203.0.113.9 -f firewall-drop600 -u 001 2>&1 | grep -v '^$' | tr '\n' ' ')"
sleep 3; echo "iptables com 203.0.113.9: $(docker exec $E iptables -S INPUT | grep 203.0.113.9)"
if [ "$FALHAS" -gt 0 ]; then echo "FALHA T6/C: $FALHAS acao(oes) fora da lista foi(ram) aceita(s)"; else echo "OK T6/C: toda acao fora da lista foi recusada"; fi
}
[ "${1:-}" = lista ] && { lista_fechada; exit "$FALHAS"; }

echo "# A. antes do ataque ($(hora) UTC)"
docker exec $M /var/ossec/bin/agent_control -l | grep 'ID: 001'
echo "iptables INPUT na estacao:"; docker exec $E iptables -S INPUT
docker exec $A ssh -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=4 servidor@$E true 2>&1 | tail -1
N0=$(docker exec $E sh -c 'wc -l < /var/ossec/logs/active-responses.log')

docker exec -d $A bash -c 'for i in $(seq 1 1500); do if timeout 1 bash -c "echo > /dev/tcp/'$E'/22" 2>/dev/null; then echo "$(date -u +%s) aberta"; else echo "$(date -u +%s) SEM-RESPOSTA"; fi; sleep 1; done > /tmp/sonda.txt'
sleep 3
seq 1 24 | sed 's/^/errada/' | docker exec -i $A sh -c 'cat > /tmp/senhas'
T0=$(epoch)
echo "# A. ataque: hydra, 24 senhas erradas, 4 threads, limite de 45 s (inicio $(hora) UTC, epoch $T0)"
docker exec $A timeout 45 hydra -l servidor -P /tmp/senhas -t 4 -I ssh://$E 2>&1 | grep -E 'Hydra \(|tries|completed|error' | tail -4
docker exec $A pkill hydra 2>/dev/null
echo "# A. iptables INPUT na estacao depois do ataque ($(hora) UTC)"; docker exec $E iptables -S INPUT
echo "# A. active-responses.log da estacao (so as linhas de inicio e fim)"; docker exec $E sh -c "tail -n +$((N0 + 1)) /var/ossec/logs/active-responses.log" | grep -E 'Starting|Ended|"command":"(add|delete)"' | sed -E 's/"alert":\{.*//' | cut -c1-170
echo "# A. alerta no manager (regra 651 = bloqueio executado)"
docker exec $M sh -c "grep -E '\"id\":\"(5763|651)\"' /var/ossec/logs/alerts/alerts.json | tail -2 | sed -E 's/.*(\"timestamp\":\"[^\"]*\").*(\"description\":\"[^\"]*\").*/\1 \2/'"
echo "# A. ssh do atacante durante o bloqueio:"
docker exec $A ssh -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=4 servidor@$E true 2>&1 | tail -1

lista_fechada

echo "# B. espera a expiracao (configurada: $EXPIRA s)"
FIM=$(( $(epoch) + EXPIRA + 120 ))
while [ "$(epoch)" -lt "$FIM" ]; do
  docker exec $E iptables -S INPUT | grep -q -- '-s 172.22.0.6' || break
  sleep 5
done
sleep 3; docker exec $A pkill -f 'seq 1 1500' 2>/dev/null
echo "iptables INPUT na estacao ($(hora) UTC):"; docker exec $E iptables -S INPUT
echo "# B. active-responses.log da estacao (inicio e fim, 172.22.0.6)"; docker exec $E sh -c "tail -n +$((N0 + 1)) /var/ossec/logs/active-responses.log" | grep -E 'Starting|"command":"(add|delete)"' | sed -E 's/"alert":\{.*//' | cut -c1-170
echo "# B. sonda da porta 22 (so as mudancas de estado; segundos desde o inicio do ataque)"
docker exec $A sh -c 'cat /tmp/sonda.txt' | awk -v t0=$T0 '$2!=ult {printf "t+%ds %s\n", $1-t0, $2; ult=$2}'
echo "# B. ssh do atacante depois da expiracao:"
docker exec $A ssh -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=4 servidor@$E true 2>&1 | tail -1
exit "${FALHAS:-0}"
