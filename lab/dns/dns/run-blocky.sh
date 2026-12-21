#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"
LIST=${1:-1}; N=blocky; [ $LIST = 0 ] && N=blocky-semlista
CFG=blocky.yml; [ $LIST = 0 ] && CFG=blocky-nolist.yml
docker rm -f dl-$N >/dev/null 2>&1
docker run -d --name dl-$N --network $NET --ip 172.29.0.10 --cpus $CPUS -v $LAB/conf/$CFG:/app/config.yml:ro ghcr.io/0xerr0r/blocky:v0.38.0@sha256:04a5467be7b950b04e0070a50bf6d5e8b701f60ca58dc5753f514390dc884092 >/dev/null
sleep 5; for _ in $(seq 60); do docker logs dl-$N 2>&1 | grep -qi "blocky is up and running" && break; sleep 2; done
docker logs dl-$N 2>&1 | tail -3; docker run --rm --network $NET dnslab-tools curl -s http://172.29.0.10:4000/metrics | grep -E "^blocky_denylist_cache" | head
echo "## $N: RAM ociosa: $(mem dl-$N)" | tee -a $LAB/results/summary.txt
[ $LIST = 1 ] && bench dl-$N 172.29.0.10 $N
docker rm -f dl-$N >/dev/null
