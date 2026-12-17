#!/usr/bin/env bash
source "$(dirname "$0")/lib.sh"
N=technitium; IP=172.29.0.14
docker rm -f dl-$N >/dev/null 2>&1
docker run -d --name dl-$N --network $NET --ip $IP --cpus $CPUS -e DNS_SERVER_DOMAIN=dns.lab -e DNS_SERVER_ADMIN_PASSWORD=lab-only-123 technitium/dns-server >/dev/null
A="docker run --rm --network $NET dnslab-tools curl -s"
for _ in $(seq 60); do $A -o /dev/null -w '%{http_code}' http://$IP:5380/ 2>/dev/null | grep -q 200 && break; sleep 2; done
TOK=$($A "http://$IP:5380/api/user/login?user=admin&pass=lab-only-123" | python3 -c 'import sys,json;print(json.load(sys.stdin)["token"])')
echo "## $N: RAM ociosa sem lista: $(mem dl-$N)" | tee -a $LAB/results/summary.txt
$A "http://$IP:5380/api/settings/set?token=$TOK&forwarders=172.29.0.2&forwarderProtocol=Udp&dnssecValidation=false&recursion=AllowOnlyForPrivateNetworks&cacheMaximumEntries=1000000&qpmLimitBypassList=172.29.0.0/24&enableBlocking=true&blockingType=AnyAddress&blockListUrls=http://172.29.0.3/blocklist.txt" | head -c 300; echo
s=$(date +%s)
for _ in $(seq 40); do
  r=$(docker run --rm --network $NET dnslab-tools dig +short +time=1 +tries=1 @$IP "$(cat "$LAB/queries/probe-blocked.txt")" A 2>/dev/null)
  [ "$r" = "0.0.0.0" ] && break; sleep 2; done
echo "## $N: bloqueio ativo após $(( $(date +%s)-s )) s (r=$r)" | tee -a $LAB/results/summary.txt
sleep 5
bench dl-$N $IP $N
docker exec dl-$N sh -c 'du -sh /etc/dns/* 2>/dev/null' | tee -a $LAB/results/summary.txt
docker rm -f dl-$N >/dev/null
