#!/bin/sh
# Forca bruta por agregacao na 5.x (T33): N falhas do mesmo IP e espera o bloqueio na estacao.
# Uso: sh forca-bruta5.sh ssh|keycloak N [espera_s]
#   ssh:      N conexoes reais do conteiner beta-deteccao5-atacante, uma senha errada por conexao
#   keycloak: N linhas LOGIN_ERROR (formato do Keycloak 26.4) do IP BETA_IP (padrao 198.51.100.20) no log lido pelo agente (SIMULADO)
# Imprime o tempo ate o bloqueio (conjunto nftables do beta-nft-drop; iptables so se alguem rodar block-ip) ou "SEM BLOQUEIO".
# Relogio: o do contêiner da estacao (o mesmo da VM do Docker).
set -u
P=beta-deteccao5; E=$P-estacao; A=$P-atacante
caso=$1; N=$2; ESPERA=${3:-90}
case $caso in
  ssh) IP=$(docker exec $A hostname -i | awk '{print $1}') ;;
  keycloak) IP=${BETA_IP:-198.51.100.20} ;;
  *) echo "caso desconhecido: $caso"; exit 2 ;;
esac
bloqueado() {
  docker exec $E sh -c "iptables -S 2>/dev/null | grep -q -- '-s $IP/32 -j DROP' || nft list set inet beta_ar bloqueados 2>/dev/null | grep -q '$IP '"
}
if bloqueado; then echo "$IP ja estava bloqueado; espere expirar"; exit 3; fi
T0=$(docker exec $E date +%s.%N)
if [ "$caso" = ssh ]; then
  docker exec $A sh -c 'printf "#!/bin/sh\necho errada\n" > /tmp/pw; chmod +x /tmp/pw; i=0
    while [ $i -lt '"$N"' ]; do SSH_ASKPASS=/tmp/pw SSH_ASKPASS_REQUIRE=force timeout 8 ssh -o ConnectTimeout=4 -o StrictHostKeyChecking=no \
      -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o PreferredAuthentications=password -o NumberOfPasswordPrompts=1 servidor@'"$E"' true 2>/dev/null; i=$((i+1)); done'
else
  docker exec $E sh -c 'i=0; while [ $i -lt '"$N"' ]; do echo "$(date -u "+%Y-%m-%d %H:%M:%S,000") WARN  [org.keycloak.events] (executor-thread-1) type=\"LOGIN_ERROR\", realmId=\"abc\", realmName=\"master\", clientId=\"admin-cli\", userId=\"null\", ipAddress=\"'"$IP"'\", error=\"invalid_user_credentials\"" >> /var/log/beta-eventos.log; i=$((i+1)); done'
fi
T1=$(docker exec $E date +%s.%N)
echo "$caso: $N falhas de $IP em $(echo "$T1 - $T0" | bc) s"
# instante em que o primeiro achado deste IP ficou consultavel (achado-apos.py, relogio da VM)
[ "$caso" = ssh ] && TIT="Beta: falha de autenticacao no ssh" || TIT="Beta: login recusado no Keycloak"
docker exec -i $P-servidor python3 - "$T0" "$TIT" "$ESPERA" "source.ip:\"$IP\"" < "$(dirname "$0")/achado-apos.py" | sed 's/^/primeiro /'
while :; do
  AGORA=$(docker exec $E date +%s.%N)
  if bloqueado; then echo "BLOQUEADO $IP $(echo "$AGORA - $T0" | bc) s depois da primeira falha ($(echo "$AGORA - $T1" | bc) s depois da ultima)"; exit 0; fi
  [ "$(echo "$AGORA - $T1 > $ESPERA" | bc)" = 1 ] && { echo "SEM BLOQUEIO de $IP em $ESPERA s depois da ultima falha"; exit 1; }
  sleep 1
done
