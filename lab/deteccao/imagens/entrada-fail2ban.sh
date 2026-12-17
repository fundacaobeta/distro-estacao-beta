#!/bin/sh
# Entrada do conteiner fail2ban (comparacao com o CrowdSec): mesmo sshd, mesmo nftables, mesma rede isolada.
set -e
mkdir -p /var/log /run/sshd /run/fail2ban; touch /var/log/auth.log
rsyslogd; /usr/sbin/sshd
cat > /etc/fail2ban/jail.local <<J
[DEFAULT]
backend = polling
banaction = nftables
bantime = 10m
findtime = 10m
maxretry = 5
[sshd]
enabled = true
backend = polling
port = ssh
logpath = /var/log/auth.log
J
fail2ban-client -x start >/var/log/fail2ban-stdout.log 2>&1
exec tail -f /dev/null
