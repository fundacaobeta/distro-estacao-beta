#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"
N=pihole; IP=172.29.0.15
docker rm -f dl-$N >/dev/null 2>&1
docker run -d --name dl-$N --network $NET --ip $IP --cpus $CPUS --shm-size 512m \
 -e FTLCONF_webserver_api_password=lab-only-123 -e FTLCONF_dns_upstreams=172.29.0.2 -e FTLCONF_dns_listeningMode=ALL \
 -e FTLCONF_dns_rateLimit_count=0 -e FTLCONF_dns_cache_size=1000000 -e TZ=UTC pihole/pihole >/dev/null
A="docker run --rm --network $NET dnslab-tools curl -s -m 60"
for _ in $(seq 60); do $A -o /dev/null -w '%{http_code}' http://$IP/api/info/version 2>/dev/null | grep -q 200 && break; sleep 3; done
sleep 10
docker exec dl-$N pihole-FTL --version
echo "## $N: RAM ociosa sem lista: $(mem dl-$N)" | tee -a $LAB/results/summary.txt
SID=$($A -X POST http://$IP/api/auth -H 'Content-Type: application/json' -d '{"password":"lab-only-123"}' | python3 -c 'import sys,json;print(json.load(sys.stdin)["session"]["sid"])')
$A -X POST "http://$IP/api/lists?type=block" -H "sid: $SID" -H 'Content-Type: application/json' -d '{"address":"http://172.29.0.3/blocklist.txt","comment":"hagezi","enabled":true}' | head -c 300; echo
s=$(date +%s); docker exec dl-$N pihole -g 2>&1 | tail -8
echo "## $N: gravity em $(( $(date +%s)-s )) s" | tee -a $LAB/results/summary.txt
sleep 5
docker exec dl-$N ls -l /etc/pihole/gravity.db | tee -a $LAB/results/summary.txt
bench dl-$N $IP $N
docker exec dl-$N ls -l /etc/pihole/pihole-FTL.db | tee -a $LAB/results/summary.txt
docker exec dl-$N sqlite3 /etc/pihole/pihole-FTL.db 'select count(*) from queries' 2>&1 | tee -a $LAB/results/summary.txt
docker inspect dl-$N --format "estado={{.State.Status}} oom={{.State.OOMKilled}} exit={{.State.ExitCode}} fim={{.State.FinishedAt}}" | tee -a $LAB/results/summary.txt; docker logs dl-$N 2>&1 | tail -15; docker rm -f dl-$N >/dev/null
