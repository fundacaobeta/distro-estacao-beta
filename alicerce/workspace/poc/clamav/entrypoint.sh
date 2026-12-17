#!/bin/sh
# Baixa o banco se o volume estiver vazio, sobe o clamd (TCP 3310) e o clamav-milter (TCP 7357).
set -eu
mkdir -p /run/clamav /var/lib/clamav
chown clamav:clamav /run/clamav /var/lib/clamav
if [ ! -s /var/lib/clamav/main.cvd ] && [ ! -s /var/lib/clamav/main.cld ]; then
  echo "freshclam: banco vazio, baixando"
  freshclam --stdout --foreground
fi
cat > /etc/clamav/clamd.conf <<C
User clamav
LocalSocket /run/clamav/clamd.ctl
TCPSocket 3310
TCPAddr 0.0.0.0
Foreground yes
MaxFileSize 100M
StreamMaxLength 100M
ConcurrentDatabaseReload no
LogTime yes
C
cat > /etc/clamav/clamav-milter.conf <<C
MilterSocket inet:7357@0.0.0.0
ClamdSocket tcp:127.0.0.1:3310
User clamav
Foreground yes
OnInfected Reject
OnFail Defer
RejectMsg "Mensagem rejeitada: malware detectado (%v)"
LogInfected Full
MaxFileSize 100M
C
clamd --foreground &
i=0; until [ -S /run/clamav/clamd.ctl ] || [ $i -ge 120 ]; do sleep 1; i=$((i+1)); done
exec clamav-milter --config-file=/etc/clamav/clamav-milter.conf
