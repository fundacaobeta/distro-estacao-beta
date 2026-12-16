#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"
N=agh; IP=172.29.0.13; QL=${1:-on}; [ $QL = off ] && N=agh-semlog
docker rm -f dl-$N >/dev/null 2>&1
docker run -d --name dl-$N --network $NET --ip $IP --cpus $CPUS adguard/adguardhome >/dev/null
sleep 6
A="docker run --rm --network $NET dnslab-tools curl -s"
$A -X POST http://$IP:3000/control/install/configure -H 'Content-Type: application/json' -d '{"web":{"ip":"0.0.0.0","port":80},"dns":{"ip":"0.0.0.0","port":53},"username":"admin","password":"lab-only-123"}' >/dev/null
sleep 5
C="-u admin:lab-only-123 -H Content-Type:application/json"
$A $C -X POST http://$IP/control/dns_config -d '{"upstream_dns":["172.29.0.2"],"bootstrap_dns":["172.29.0.2"],"ratelimit":0,"cache_size":4194304,"cache_optimistic":true,"blocking_mode":"null_ip","upstream_mode":"load_balance"}'
$A $C -X PUT http://$IP/control/querylog/config/update -d "{\"enabled\":$([ $QL = on ] && echo true || echo false),\"interval\":720,\"anonymize_client_ip\":false}" 
echo "## $N: RAM ociosa sem lista: $(mem dl-$N)" | tee -a $LAB/results/summary.txt
s=$(date +%s)
$A $C -X POST http://$IP/control/filtering/add_url -d '{"name":"hagezi","url":"http://172.29.0.3/blocklist-adblock.txt","whitelist":false}'
for i in $(seq 120); do n=$($A $C http://$IP/control/filtering/status | python3 -c 'import sys,json;d=json.load(sys.stdin);print(sum(f["rules_count"] for f in d["filters"]))' 2>/dev/null); [ "${n:-0}" -gt 1000000 ] && break; sleep 2; done
echo "## $N: regras carregadas=$n em $(( $(date +%s)-s )) s" | tee -a $LAB/results/summary.txt
sleep 5
bench dl-$N $IP $N
if [ $QL = on ]; then echo "tamanho querylog:" | tee -a $LAB/results/summary.txt; docker exec dl-$N sh -c 'ls -l /opt/adguardhome/work/data/ ; wc -l /opt/adguardhome/work/data/querylog.json' | tee -a $LAB/results/summary.txt; fi
docker rm -f dl-$N >/dev/null
