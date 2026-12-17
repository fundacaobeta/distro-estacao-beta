#!/bin/sh
# Sobe estações Debian 13 e Fedora 42 com systemd e instala o fleetd. Escrito; a instalação NÃO chegou a rodar (ESTUDO.md).
set -eu
cd "$(dirname "$0")/.."
N=${1:-1}
for d in debian fedora; do
  docker image inspect beta-control-estacao-$d >/dev/null 2>&1 || docker build -q -f agentes/Dockerfile.$d -t beta-control-estacao-$d agentes
  i=1; while [ $i -le "$N" ]; do
    c=beta-control-est-$d-$i
    docker run -d --name $c --hostname $c --privileged --cgroupns=host --network beta-control-fleet \
      -v /sys/fs/cgroup:/sys/fs/cgroup:rw --tmpfs /run --tmpfs /tmp beta-control-estacao-$d >/dev/null
    sleep 5
    case $d in
      debian) docker cp segredos/pacotes/fleet-linux-arm64.deb $c:/tmp/f.deb; docker exec $c dpkg -i /tmp/f.deb ;;
      fedora) docker cp segredos/pacotes/fleet-linux-arm64.rpm $c:/tmp/f.rpm; docker exec $c rpm -i /tmp/f.rpm ;;
    esac
    i=$((i+1))
  done
done
