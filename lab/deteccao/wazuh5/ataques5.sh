#!/bin/sh
# Casos de ataque no laboratorio 5.x (ssh exige o conteiner beta-deteccao5-atacante). Uso: sh ataques5.sh <caso> [limite_s]. Casos: fapolicyd binario-tmp sudoers ssh sudo-negado antivirus keycloak
# Imprime o tempo ate o achado ficar consultavel (relogio unico da VM do Docker).
set -u
P=beta-deteccao5; AQUI=$(cd "$(dirname "$0")" && pwd); E=$P-estacao; S=$P-servidor
caso=$1; LIM=${2:-240}
achado() { docker exec -i $S python3 - "$@" < "$AQUI/achado-apos.py"; }
T0=$(docker exec $E date +%s.%N)
case $caso in
  fapolicyd)
    docker exec $E logger -t fapolicyd 'rule=9 dec=deny_log perm=execute auid=2001 pid=4311 exe=/usr/bin/bash : path=/home/comum/solto ftype=application/x-executable trust=0'
    achado $T0 "Beta: fapolicyd" $LIM ;;
  binario-tmp)
    docker exec $E sh -c 'rm -f /tmp/novo-binario; cp /bin/true /tmp/novo-binario && chmod 755 /tmp/novo-binario && /tmp/novo-binario && echo executou'
    achado $T0 "Beta: arquivo executavel novo" $LIM ;;
  sudoers)
    docker exec $E sh -c 'echo "servidor ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/99-lab && chmod 440 /etc/sudoers.d/99-lab'
    achado $T0 "Beta: sudoers alterado" $LIM
    docker exec $E rm -f /etc/sudoers.d/99-lab ;;
  sudo-negado)
    docker exec -u servidor $E sh -c 'echo senha-errada | sudo -S id' 2>&1 | tail -1
    achado $T0 "Beta: sudo negado" $LIM ;;
  ssh)
    # ataque real: hydra no conteiner atacante (imagem do laboratorio 4.x), 24 senhas erradas
    seq 1 24 | sed 's/^/errada/' | docker exec -i $P-atacante sh -c 'cat > /tmp/senhas'
    docker exec $P-atacante timeout 60 hydra -l servidor -P /tmp/senhas -t 4 -I ssh://$E 2>&1 | grep -E 'tries|completed' | tail -2
    achado $T0 "Beta: falha de autenticacao no ssh" $LIM ;;
  antivirus)
    # SIMULADO: sem journald no conteiner; a linha vai pelo syslog com o identificador e a mensagem que o beta-av-evento grava
    docker exec $E logger -t beta-av 'beta-av: Win.Test.EICAR_HDB-1 em /media/comum/PENDRIVE/instalador.exe (quarentena)'
    achado $T0 "Beta: antivirus" $LIM ;;
  keycloak)
    # SIMULADO: linha do Keycloak 26.4 (formato conferido na rodada 3) escrita no log lido pelo agente
    docker exec $E sh -c 'echo "2026-12-17 05:30:00,000 WARN  [org.keycloak.events] (executor-thread-1) type=\"LOGIN_ERROR\", realmId=\"abc\", realmName=\"master\", clientId=\"admin-cli\", userId=\"null\", ipAddress=\"198.51.100.20\", error=\"invalid_user_credentials\"" >> /var/log/beta-eventos.log'
    achado $T0 "Beta: login recusado no Keycloak" $LIM ;;
  *) echo "caso desconhecido: $caso"; exit 2 ;;
esac
