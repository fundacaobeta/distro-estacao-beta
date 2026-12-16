#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"
LIST=${1:-1}; N=unbound-rpz; CFG=unbound-rpz.conf; [ $LIST = 0 ] && { N=unbound-semlista; CFG=unbound-nolist.conf; }
docker rm -f dl-$N >/dev/null 2>&1
docker run -d --name dl-$N --network $NET --ip 172.29.0.11 --cpus $CPUS -v $LAB/conf/$CFG:/etc/unbound/unbound.conf:ro -v $LAB/listas/rpz.lab.zone:/etc/unbound/rpz.lab.zone:ro dnslab-tools unbound -d -c /etc/unbound/unbound.conf >/dev/null
s=$(date +%s); for i in $(seq 120); do docker run --rm --network $NET dnslab-tools dig +short +time=1 +tries=1 @172.29.0.11 www1.site1.exemplo1.com.br 2>/dev/null | grep -q 10.9.9.9 && break; sleep 2; done
echo "## $N: tempo até responder: $(( $(date +%s)-s )) s" | tee -a $LAB/results/summary.txt
echo "## $N: RAM ociosa: $(mem dl-$N)" | tee -a $LAB/results/summary.txt
[ $LIST = 1 ] && bench dl-$N 172.29.0.11 $N
docker rm -f dl-$N >/dev/null
