#!/bin/sh
# Entrada da estacao de laboratorio com agente Wazuh 5.0.0: rsyslog, sshd, inscricao por token e agente.
# O token vem de BETA_TOKEN_ARQ (arquivo montado, nunca no repositorio).
set -e
NOME=${BETA_NOME:-estacao5-01}
mkdir -p /var/log/audit /etc/beta /etc/sudoers.d /etc/polkit-1/rules.d
touch /var/log/auth.log /var/log/beta-eventos.log /var/log/audit/audit.log
printf 'auth,authpriv.* /var/log/auth.log\n' > /etc/rsyslog.d/05-auth.conf
rsyslogd
[ "${BETA_SSHD:-1}" = 1 ] && /usr/sbin/sshd
if ! grep -q beta-deteccao-extra /var/ossec/etc/ossec.conf; then
  { echo '<!-- beta-deteccao-extra -->'; cat "$BETA_CONF_AGENTE"; } >> /var/ossec/etc/ossec.conf
fi
# nome do agente: o campo <agent_name> de <enrollment> (ver "Troubleshooting Wazuh agent installation")
if grep -q '<agent_name>' /var/ossec/etc/ossec.conf; then
  sed -i "s#<agent_name>.*</agent_name>#<agent_name>$NOME</agent_name>#" /var/ossec/etc/ossec.conf
fi
/var/ossec/bin/wazuh-agent-auth --token-file "$BETA_TOKEN_ARQ" || echo "enrolamento falhou (ver ossec.log)"
/var/ossec/bin/wazuh-control start
exec tail -F /var/ossec/logs/ossec.log
