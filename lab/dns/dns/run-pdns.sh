#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"
LIST=${1:-1}; N=pdns-rpz; CFG=recursor.yml; [ $LIST = 0 ] && { N=pdns-semlista; CFG=recursor-nolist.yml; }
docker rm -f dl-$N >/dev/null 2>&1
docker run -d --name dl-$N --network $NET --ip 172.29.0.12 --cpus $CPUS -v $LAB/conf/$CFG:/etc/powerdns/recursor.yml:ro -v $LAB/conf/recursor.lua:/etc/powerdns/recursor.lua:ro -v $LAB/listas/rpz.lab.zone:/etc/powerdns/rpz.lab.zone:ro powerdns/pdns-recursor-52 >/dev/null
s=$(date +%s); for _ in $(seq 180); do docker run --rm --network $NET dnslab-tools dig +short +time=1 +tries=1 @172.29.0.12 www1.site1.exemplo1.com.br 2>/dev/null | grep -q 10.9.9.9 && break; sleep 2; done
echo "## $N: tempo até responder: $(( $(date +%s)-s )) s" | tee -a $LAB/results/summary.txt
sleep 5; docker logs dl-$N 2>&1 | tail -3
echo "## $N: RAM ociosa: $(mem dl-$N)" | tee -a $LAB/results/summary.txt
[ $LIST = 1 ] && bench dl-$N 172.29.0.12 $N
docker rm -f dl-$N >/dev/null
