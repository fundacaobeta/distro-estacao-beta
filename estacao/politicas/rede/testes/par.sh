#!/bin/sh
# Papel "internet": levanta resolvedores publicos falsos, DoT, DoH, o resolvedor do orgao e ouvintes.
# Roda em conteiner com NET_ADMIN, na rede Docker de teste. IP do orgao: 172.28.0.53.
set -eu
ORGAO=172.28.0.53
for ip in 8.8.8.8 1.1.1.1 203.0.113.7 $ORGAO; do ip addr add $ip/32 dev eth0; done
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 1 -subj /CN=teste.invalido \
  -keyout /tmp/par-chave.pem -out /tmp/par-cert.pem 2>/dev/null
# Resolvedor "publico": responde 198.51.100.66. Resolvedor do orgao: responde 192.0.2.10.
dnsmasq -k --no-resolv --no-hosts --bind-interfaces --listen-address=8.8.8.8,1.1.1.1,203.0.113.7 \
  --address=/teste.beta.test/198.51.100.66 --pid-file=/tmp/dns-pub.pid &
dnsmasq -k --no-resolv --no-hosts --bind-interfaces --listen-address=$ORGAO \
  --address=/teste.beta.test/192.0.2.10 --pid-file=/tmp/dns-org.pid &
dnsmasq -k --no-resolv --no-hosts --bind-interfaces --listen-address=203.0.113.7 --port=5353 \
  --address=/teste.beta.test/198.51.100.66 --pid-file=/tmp/dns-alt.pid &
cat > /tmp/stunnel.conf <<EOC
foreground = yes
pid =
cert = /tmp/par-cert.pem
key = /tmp/par-chave.pem
[dot-1]
accept = 1.1.1.1:853
connect = 1.1.1.1:53
[dot-8]
accept = 8.8.8.8:853
connect = 8.8.8.8:53
[dot-orgao]
accept = $ORGAO:853
connect = $ORGAO:53
EOC
stunnel4 /tmp/stunnel.conf &
# DoH (HTTP/2, RFC 8484) real com dnsdist, nos tres IPs "publicos", com backend no dnsmasq publico.
cat > /tmp/dnsdist.conf <<EOC
newServer("203.0.113.7:53")
addDOHLocal("1.1.1.1:443", "/tmp/par-cert.pem", "/tmp/par-chave.pem", {"/dns-query"})
addDOHLocal("8.8.8.8:443", "/tmp/par-cert.pem", "/tmp/par-chave.pem", {"/dns-query"})
addDOHLocal("203.0.113.7:443", "/tmp/par-cert.pem", "/tmp/par-chave.pem", {"/dns-query"})
setACL({"0.0.0.0/0"})
EOC
dnsdist -C /tmp/dnsdist.conf --supervised --disable-syslog --uid root --gid root >/tmp/dnsdist.log 2>&1 &
sleep 2
python3 /testes/par_servidores.py \
  203.0.113.7:1194/tcp,203.0.113.7:51820/udp,203.0.113.7:22/tcp,203.0.113.7:8080/tcp,$ORGAO:88/tcp,$ORGAO:389/tcp &
/testes/par_sonda.sh &
wait
