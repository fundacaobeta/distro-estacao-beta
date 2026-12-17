#!/bin/sh
# Entrada da estacao de laboratorio: sobe rsyslog, sshd e o agente Wazuh, e fica vivo.
set -e
NOME=${BETA_NOME:-estacao-01}
mkdir -p /var/log/audit /etc/beta /etc/sudoers.d /etc/polkit-1/rules.d
touch /var/log/auth.log /var/log/beta-eventos.log /var/log/audit/audit.log
cat > /etc/rsyslog.d/05-auth.conf <<'R'
auth,authpriv.* /var/log/auth.log
R
rsyslogd
[ "${BETA_SSHD:-1}" = 1 ] && /usr/sbin/sshd
if ! grep -q beta-deteccao-extra /var/ossec/etc/ossec.conf; then
  { echo '<!-- beta-deteccao-extra -->'; cat "$BETA_CONF_AGENTE"; } >> /var/ossec/etc/ossec.conf
fi
sed -i "s#<address>.*</address>#<address>beta-deteccao-manager</address>#" /var/ossec/etc/ossec.conf
for i in 1 2 3 4 5 6 7 8 9 10; do
  /var/ossec/bin/agent-auth -m beta-deteccao-manager -A "$NOME" && break; sleep 3
done
/var/ossec/bin/wazuh-control start
exec tail -f /dev/null
