#!/bin/sh
# Uso: sh bloqueio-local.sh crowdsec|fail2ban
# Forca bruta SSH do atacante contra um alvo numa rede --internal (sem rota para fora). Mede o tempo ate o IP do atacante
# entrar no nftables do alvo, a RAM do conteiner e dos processos, e prova que o modo e so local.
# Requisitos: imagem beta-deteccao-<alvo>, rede beta-deteccao-isolada (--internal), atacante conectado a ela.
set -u
P=beta-deteccao; ALVO=$1; C=$P-$ALVO; A=$P-atacante; AQUI=$(cd "$(dirname "$0")" && pwd)
case $ALVO in crowdsec|fail2ban) ;; *) echo "alvo desconhecido: $ALVO"; exit 2 ;; esac
# Rede sem rota para fora, em faixa publica de documentacao (TEST-NET-2). O CrowdSec ignora IPs privados por padrao
# (parser crowdsecurity/whitelists), entao uma rede 172.x ou 10.x nao serviria para o teste.
docker network inspect $P-isolada >/dev/null 2>&1 || docker network create --internal --subnet 198.51.100.0/24 $P-isolada >/dev/null
docker inspect -f '{{json .NetworkSettings.Networks}}' $A | grep -q "$P-isolada" || docker network connect $P-isolada $A
docker container inspect $C >/dev/null 2>&1 || { docker run -d --name $C --hostname $ALVO --network $P-isolada --memory 512m --cap-add NET_ADMIN \
  -v "$AQUI/../imagens/entrada-$ALVO.sh":/entrada.sh:ro $C sh /entrada.sh >/dev/null; sleep 25; }
IP=$(docker inspect -f "{{(index .NetworkSettings.Networks \"$P-isolada\").IPAddress}}" $A)
rss() { docker exec $C sh -c "ps -eo rss,comm | awk '\$2 ~ /^(crowdsec|crowdsec-firewa|fail2ban-server|f2b.server|python3|sshd|rsyslogd)\$/ {printf \"%s=%.1f MiB  \", \$2, \$1/1024; t+=\$1} END {printf \"\\nsoma desses processos: %.1f MiB\\n\", t/1024}'"; }
mem() { docker stats --no-stream --format 'docker stats: {{.MemUsage}}' $C; }

echo "## $ALVO: $(docker exec $C date -u +%FT%TZ); IP do atacante na rede isolada: $IP"
echo "# versao"
if [ $ALVO = crowdsec ]; then docker exec $C sh -c 'cscli version 2>&1 | head -1; crowdsec-firewall-bouncer -V 2>&1 | head -1'; else docker exec $C fail2ban-client version | head -1; fi
echo "# RAM em repouso"; rss; mem

echo "# sem saida: rota, DNS e conexao externa a partir do alvo"
docker exec $C sh -c 'ip route; echo "--"; getent hosts api.crowdsec.net || echo "DNS externo: sem resolucao"; timeout 4 bash -c "echo > /dev/tcp/1.1.1.1/443" 2>&1 && echo "SAIU para 1.1.1.1:443" || echo "1.1.1.1:443: sem conexao"'

docker exec -d $C sh -c "while ! nft list ruleset 2>/dev/null | grep -q '$IP'; do sleep 0.05; done; date +%s.%N > /tmp/banido"
docker exec $C rm -f /tmp/banido
seq 1 24 | sed 's/^/errada/' | docker exec -i $A sh -c 'cat > /tmp/senhas'
T0=$(docker exec $A date +%s.%N)
echo "# ataque: hydra, 24 senhas erradas, 4 threads, limite de 40 s (T0=$T0)"
docker exec $A timeout 40 hydra -l servidor -P /tmp/senhas -t 4 -I ssh://$C 2>&1 | grep -E 'tries|completed|valid' | tail -3
sleep 1
T1=$(docker exec $C cat /tmp/banido 2>/dev/null || true)
if [ -n "$T1" ]; then echo "tempo ate o IP entrar no nftables: $(awk -v a=$T0 -v b=$T1 'BEGIN{printf "%.2f", b-a}') s"; else echo "tempo ate o bloqueio: SEM BLOQUEIO em 40 s"; fi
echo "# nftables do alvo (regras do $ALVO)"
docker exec $C sh -c "nft list ruleset | grep -B3 -A3 '$IP' | head -24"
echo "# decisao registrada"
if [ $ALVO = crowdsec ]; then docker exec $C cscli decisions list 2>&1 | cut -c1-200; docker exec $C cscli alerts list 2>&1 | cut -c1-200
else docker exec $C fail2ban-client status sshd; fi
echo "# ssh do atacante depois do bloqueio"
docker exec $A ssh -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=4 servidor@$C true 2>&1 | tail -1
echo "# RAM depois do ataque"; rss; mem
if [ $ALVO = crowdsec ]; then
  echo "# modo so local"
  docker exec $C sh -c 'cscli capi status 2>&1 | head -2; ls /etc/crowdsec/online_api_credentials.yaml 2>&1; grep -c online_client /etc/crowdsec/config.yaml; cscli console status 2>&1 | head -3'
  echo "# conexoes TCP do alvo que nao sao locais nem do atacante"
  docker exec $C sh -c "cat /proc/net/tcp | awk 'NR>1 {print \$3, \$4}' | sort | uniq -c | head; echo '--- ss:'; (ss -tn 2>/dev/null || true) | grep -v -E '127.0.0.1|$IP' | head"
  echo "# o motor mencionou a CAPI no log?"; docker exec $C sh -c 'grep -i -c -E "capi|central api|api.crowdsec.net" /var/log/crowdsec-stdout.log /var/log/crowdsec.log 2>/dev/null; grep -i -E "capi|central" /var/log/crowdsec.log 2>/dev/null | head -3 | cut -c1-200'
fi
