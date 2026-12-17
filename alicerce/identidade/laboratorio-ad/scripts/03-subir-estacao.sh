#!/bin/sh
# Estação Debian 13 com systemd em contêiner (arm64), DNS apontando ao DC.
set -eu; . "$(dirname "$0")/lib.sh"
docker build -q -t beta-ident-estacao:lab "$AQUI/estacao" >/dev/null
docker rm -f $EST >/dev/null 2>&1 || true
docker run -d --name $EST --hostname est01.$DOMINIO --network $REDE --ip $IP_EST --dns $IP_DC --dns-search $DOMINIO \
  --privileged --cgroupns=private --tmpfs /run --tmpfs /run/lock --tmpfs /tmp beta-ident-estacao:lab >/dev/null
i=0; until [ "$(sest systemctl is-system-running 2>/dev/null || true)" = running ] || [ "$(sest systemctl is-system-running 2>/dev/null || true)" = degraded ]; do i=$((i+1)); [ $i -gt 30 ] && { echo "systemd não subiu"; exit 1; }; sleep 2; done
# o DNS embutido do Docker responderia o PTR do DC com o nome do contêiner; o resolvedor aponta direto ao DC
sest sh -c "printf 'search $DOMINIO\nnameserver $IP_DC\n' > /etc/resolv.conf"
echo "estação no ar ($(sest systemctl is-system-running || true))"
