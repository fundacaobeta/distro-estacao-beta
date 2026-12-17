#!/bin/sh
# Uso: sh rodar.sh <caso>. Roda o ataque e imprime o tempo ate cada alerta esperado (relogio unico do VM do Docker).
# Casos: ssh keycloak varredura binario-tmp binario-home sudoers usb sudo-negado fapolicyd
set -u
P=beta-deteccao; AQUI=$(cd "$(dirname "$0")" && pwd)
SENHA=$(cat "${BETA_SEGREDOS:-/tmp}/$P-senha-ssh")
alerta() { docker exec -i $P-manager /var/ossec/framework/python/bin/python3 - "$@" < "$AQUI/alerta-apos.py"; }
agora() { docker exec $P-atacante date +%s.%N; }
caso=$1; T0=$(agora)
case $caso in
  ssh)
    seq 1 24 | sed 's/^/errada/' | docker exec -i $P-atacante sh -c 'cat > /tmp/senhas'
    docker exec $P-atacante hydra -l servidor -P /tmp/senhas -t 4 -I ssh://$P-estacao 2>&1 | tail -3
    alerta $T0 5760,5763,5551 30 ;;
  keycloak)
    for i in $(seq 1 14); do
      docker exec $P-atacante curl -s -o /dev/null -w '%{http_code} ' -d 'grant_type=password&client_id=admin-cli&username=admin&password=errada'$i http://$P-keycloak:8080/realms/master/protocol/openid-connect/token
    done; echo
    alerta $T0 100601,100602 30 ;;
  varredura)
    docker exec $P-atacante nmap -sS -n -T4 -p 1-1000 $P-estacao 2>&1 | grep -E "Nmap done|filtered|open" | head -3
    alerta $T0 100574,100575 30 ;;
  binario-tmp)
    docker exec $P-estacao sh -c 'cp /bin/true /tmp/novo-binario && chmod 755 /tmp/novo-binario && /tmp/novo-binario && echo executou'
    alerta $T0 100610 30 ;;
  binario-home)
    docker exec -u servidor $P-estacao sh -c 'cp /bin/true $HOME/novo-binario && chmod 755 $HOME/novo-binario && $HOME/novo-binario && echo executou'
    alerta $T0 100610 30 ;;
  sudoers)
    docker exec $P-estacao sh -c 'echo "servidor ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/99-lab && chmod 440 /etc/sudoers.d/99-lab'
    alerta $T0 100611 30
    docker exec $P-estacao rm -f /etc/sudoers.d/99-lab ;;  # desfaz: sem isso o caso sudo-negado vira root sem senha
  usb)
    # SIMULADO: o USBGuard nao roda em conteiner. Anexa ao audit.log uma linha no formato do USBGuard (amostra "fonte" de eventos/amostras).
    L=$(sed -n 1p "$AQUI/../../../estacao/politicas/eventos/amostras/usbguard-audit.log")
    docker exec $P-estacao sh -c "echo \"\$1\" >> /var/log/audit/audit.log" _ "$L"
    alerta $T0 100521 30 ;;
  sudo-negado)
    docker exec -u servidor $P-estacao sh -c 'echo senha-errada | sudo -S id' 2>&1 | tail -1
    alerta $T0 100531 30 ;;
  fapolicyd)
    # SIMULADO: fapolicyd nao roda em conteiner; a linha vai pelo syslog como o daemon a emitiria.
    docker exec $P-estacao logger -t fapolicyd 'rule=9 dec=deny_log perm=execute auid=2001 pid=4311 exe=/usr/bin/bash : path=/home/comum/solto ftype=application/x-executable trust=0'
    alerta $T0 100510 30 ;;
  *) echo "caso desconhecido: $caso"; exit 2 ;;
esac
