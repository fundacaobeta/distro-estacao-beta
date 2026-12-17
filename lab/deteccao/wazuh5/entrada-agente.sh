#!/bin/sh
# Entrada da estacao de laboratorio com agente Wazuh 5.0.0: rsyslog, sshd, inscricao por token e agente.
# O token vem de BETA_TOKEN_ARQ (arquivo montado, nunca no repositorio).
set -e
NOME=${BETA_NOME:-estacao5-01}
mkdir -p /var/log/audit /etc/beta /etc/sudoers.d /etc/polkit-1/rules.d
touch /var/log/auth.log /var/log/beta-eventos.log /var/log/audit/audit.log
# o rsyslog.conf do Debian 13 ja grava auth em /var/log/auth.log; repetir a regra duplica cada linha (visto na rodada 6:
# 1 falha de ssh virava 2 eventos e 2 achados, o que falseia a contagem da forca bruta)
grep -qE '^auth,authpriv\.\*[[:space:]]+/var/log/auth.log' /etc/rsyslog.conf || printf 'auth,authpriv.* /var/log/auth.log\n' > /etc/rsyslog.d/05-auth.conf
rsyslogd
[ "${BETA_SSHD:-1}" = 1 ] && {
  # OpenSSH 10 (Debian 13) recusa a fonte por alguns segundos a cada falha (PerSourcePenalties): de 8 tentativas
  # seguidas so 6 viraram "Failed password" (rodada 6). No laboratorio desligamos para medir a deteccao com 8 falhas
  # reais; BETA_SSHD_PENALIDADES=1 mantem o padrao do Debian (que em producao e uma protecao a mais).
  [ "${BETA_SSHD_PENALIDADES:-0}" = 1 ] || { mkdir -p /etc/ssh/sshd_config.d; echo 'PerSourcePenalties no' > /etc/ssh/sshd_config.d/90-beta-lab.conf; }
  /usr/sbin/sshd; }
if ! grep -q beta-deteccao-extra /var/ossec/etc/ossec.conf; then
  { echo '<!-- beta-deteccao-extra -->'; cat "$BETA_CONF_AGENTE"; } >> /var/ossec/etc/ossec.conf
fi
# nome do agente: o campo <agent_name> de <enrollment> (ver "Troubleshooting Wazuh agent installation")
if grep -q '<agent_name>' /var/ossec/etc/ossec.conf; then
  sed -i "s#<agent_name>.*</agent_name>#<agent_name>$NOME</agent_name>#" /var/ossec/etc/ossec.conf
fi
# resposta persistente proposta (T34): beta-nft-drop no bin de resposta ativa, prazo em beta-nft-drop.conf
if [ -f /lab-acoes/beta-nft-drop.sh ]; then
  install -o root -g wazuh -m 750 /lab-acoes/beta-nft-drop.sh /var/ossec/active-response/bin/beta-nft-drop
  echo "expira=${BETA_NFT_EXPIRA:-600}" > /var/ossec/etc/beta-nft-drop.conf; chown root:wazuh /var/ossec/etc/beta-nft-drop.conf; chmod 640 /var/ossec/etc/beta-nft-drop.conf
fi
/var/ossec/bin/wazuh-agent-auth --token-file "$BETA_TOKEN_ARQ" || echo "enrolamento falhou (ver ossec.log)"
/var/ossec/bin/wazuh-control start
exec tail -F /var/ossec/logs/ossec.log
