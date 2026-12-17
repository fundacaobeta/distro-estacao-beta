#!/bin/sh
# Entrada do conteiner CrowdSec (modo so local). Sobe rsyslog, sshd, o motor e o bouncer nftables. Sem CAPI, sem console.
# A imagem foi construida com rede; este conteiner roda numa rede --internal (sem rota para fora).
set -e
mkdir -p /var/log /run/sshd; touch /var/log/auth.log
rsyslogd; /usr/sbin/sshd
cat > /etc/crowdsec/acquis.d/setup.linux.yaml <<A
filenames:
  - /var/log/auth.log
labels:
  type: syslog
A
# garantia de modo local: sem credenciais da CAPI e sem inscricao no console
rm -f /etc/crowdsec/online_api_credentials.yaml
sed -i '/online_client:/,+1d' /etc/crowdsec/config.yaml   # sem o bloco, o motor nao tenta falar com a CAPI
nohup crowdsec -c /etc/crowdsec/config.yaml >/var/log/crowdsec-stdout.log 2>&1 &
for i in $(seq 1 30); do cscli lapi status >/dev/null 2>&1 && break; sleep 1; done
nohup crowdsec-firewall-bouncer -c /etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml >/var/log/bouncer-stdout.log 2>&1 &
exec tail -f /dev/null
