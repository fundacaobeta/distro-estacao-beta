#!/bin/sh
# Sobe estações Debian 13 e Fedora 42 com systemd e instala o fleetd. Executado em 2026-12-17: as duas inscreveram (ESTUDO.md §2).
set -eu
cd "$(dirname "$0")/.."
N=${1:-1}
for d in debian fedora; do
  docker ps -a --format "{{.Names}}" | grep -qx "beta-control-est-$d-1" && continue
  docker image inspect beta-control-estacao-$d >/dev/null 2>&1 || docker build -q -f agentes/Dockerfile.$d -t beta-control-estacao-$d agentes
  i=1; while [ $i -le "$N" ]; do
    c=beta-control-est-$d-$i
    docker run -d --name $c --hostname $c --privileged --cgroupns=host --network beta-control-fleet \
      -v /sys/fs/cgroup:/sys/fs/cgroup:rw --tmpfs /run --tmpfs /tmp beta-control-estacao-$d >/dev/null
    sleep 5
    case $d in
      debian) docker cp segredos/pacotes/fleet-linux-arm64.deb $c:/root/f.deb; docker exec $c dpkg -i /root/f.deb ;;
      fedora) docker cp segredos/pacotes/fleet-linux-arm64.rpm $c:/root/f.rpm; docker exec $c rpm -i /root/f.rpm ;;
    esac
    i=$((i+1))
  done
done
