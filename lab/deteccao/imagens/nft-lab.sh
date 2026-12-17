#!/bin/sh
# Roda DENTRO da estacao. Liga o log do nftables ao syslog: o kernel da VM do Docker nao entrega o "log" de
# netns de conteiner ao rsyslog, entao a regra usa "log group 1" (NFLOG), o ulogd2 grava no formato do kernel
# e um logger -t kernel reinjeta no syslog. So o transporte e adaptado; o pacote, a regra e o prefixo sao reais.
# LIMITE=modelo usa o "limit rate 6/minute" de estacao/politicas/rede/nftables/beta.nft.modelo; LIMITE=sem tira o limite.
set -eu
LIMITE=${LIMITE:-modelo}
command -v ulogd >/dev/null 2>&1 || { apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends ulogd2 >/dev/null; }
L=/usr/lib/$(uname -m)-linux-gnu/ulogd
cat > /etc/ulogd.conf <<C
[global]
logfile="/var/log/ulogd.log"
loglevel=5
plugin="$L/ulogd_inppkt_NFLOG.so"
plugin="$L/ulogd_raw2packet_BASE.so"
plugin="$L/ulogd_filter_IFINDEX.so"
plugin="$L/ulogd_filter_IP2STR.so"
plugin="$L/ulogd_filter_PRINTPKT.so"
plugin="$L/ulogd_output_LOGEMU.so"
stack=log1:NFLOG,base1:BASE,ifi1:IFINDEX,ip2str1:IP2STR,print1:PRINTPKT,emu1:LOGEMU
[log1]
group=1
[emu1]
file="/var/log/ulogd-nft.log"
sync=1
C
[ "$LIMITE" = modelo ] && LIM="limit rate 6/minute" || LIM=""
nft delete table inet beta_lab 2>/dev/null || true
# o ulogd ja poe um espaco depois do prefixo; com o espaco do modelo o decoder "kernel" do Wazuh nao extrai os campos
nft -f - <<N
table inet beta_lab {
  chain entrada { type filter hook input priority 0; policy accept;
    iifname "lo" accept
    ct state established,related accept
    tcp dport 22 accept
    $LIM log prefix "beta-nft:entrada-negada" group 1 counter drop
    counter drop
  }
}
N
pgrep -x ulogd >/dev/null || ulogd -d
pgrep -f 'ulogd-nft.log' >/dev/null || nohup sh -c 'touch /var/log/ulogd-nft.log; tail -n0 -F /var/log/ulogd-nft.log | sed -u "s/^[A-Z][a-z][a-z] [ 0-9][0-9] [0-9:]* [^ ]* //" | logger -t kernel' >/dev/null 2>&1 &
echo "nft-lab: limite=$LIMITE"
