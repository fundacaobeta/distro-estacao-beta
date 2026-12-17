#!/bin/bash
# Roda DENTRO do contêiner. Samba 4.22 com vfs_virusfilter (módulo do próprio Samba, GPL-3) usando o clamd.
# Senha de laboratório gerada na hora, não fica no repositório.
set -u
OUT=${OUT:-/work/resultados}; mkdir -p "$OUT"
EICAR='X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
pkill -x smbd; pkill -x clamd; sleep 1
cat > /tmp/clamd-smb.conf <<CONF
LocalSocket /tmp/clamd.sock
LocalSocketMode 666
User root
PidFile /tmp/clamd.pid
LogFile /tmp/clamd-smb.log
LogTime yes
DatabaseDirectory /var/lib/clamav
CONF
clamd -c /tmp/clamd-smb.conf; until clamdscan -c /tmp/clamd-smb.conf --ping 1:1 >/dev/null 2>&1; do sleep 0.3; done
rm -rf /srv/compartilhado /srv/quarentena-smb; mkdir -p /srv/compartilhado /srv/quarentena-smb; chmod 1777 /srv/compartilhado
cat > /tmp/smb.conf <<CONF
[global]
  server role = standalone server
  map to guest = never
  log file = /tmp/smb.log
  log level = 1 vfs:2
  smb ports = 4455
  # o comando de evento roda com o usuário do cliente SMB
[setor]
  path = /srv/compartilhado
  read only = no
  vfs objects = virusfilter
  virusfilter:scanner = clamav
  virusfilter:socket path = /tmp/clamd.sock
  virusfilter:scan on open = yes
  virusfilter:scan on close = yes
  virusfilter:infected file action = quarantine
  virusfilter:quarantine directory = /srv/quarentena-smb
  virusfilter:infected file command = /usr/local/bin/beta-av-evento-smb
  virusfilter:scan archive = yes
CONF
cat > /usr/local/bin/beta-av-evento-smb <<'SH'
#!/bin/sh
# virusfilter já moveu o arquivo; aqui só registra o evento (sem mover de novo).
CLAM_VIRUSEVENT_FILENAME="$VIRUSFILTER_INFECTED_SERVICE_FILE_PATH" CLAM_VIRUSEVENT_VIRUSNAME="$VIRUSFILTER_INFECTED_FILE_REPORT" BETA_AV_MOVER=0 BETA_AV_LOG_FALLBACK=/tmp/beta-av-smb.jsonl /usr/local/bin/beta-av-evento
SH
chmod +x /usr/local/bin/beta-av-evento-smb
id servidor >/dev/null 2>&1 || useradd -M servidor
SENHA=$(head -c 18 /dev/urandom | base64); printf '%s\n%s\n' "$SENHA" "$SENHA" | smbpasswd -c /tmp/smb.conf -s -a servidor >/dev/null
smbd -s /tmp/smb.conf -D; sleep 2
: > /tmp/beta-av-smb.jsonl; chmod 666 /tmp/beta-av-smb.jsonl  # no host real o evento vai ao journald, que aceita qualquer usuário
cd /tmp || exit 1; printf '%s' "$EICAR" > eicar.com; rm -f eicar.zip; zip -q eicar.zip eicar.com; printf 'oficio limpo\n' > oficio.txt
A="-U servidor%$SENHA -p 4455"
{
echo "== envio de arquivo limpo"; smbclient //127.0.0.1/setor $A -c 'put oficio.txt' 2>&1 | tail -1; echo "rc=$?"
echo "== envio do EICAR"; smbclient //127.0.0.1/setor $A -c 'put eicar.com' 2>&1 | tail -2
echo "== envio do ZIP com EICAR"; smbclient //127.0.0.1/setor $A -c 'put eicar.zip' 2>&1 | tail -2
echo "== EICAR colocado direto no disco (fora do SMB) e lido pelo SMB"; printf '%s' "$EICAR" > /srv/compartilhado/direto.com
smbclient //127.0.0.1/setor $A -c 'get direto.com /tmp/baixado.com' 2>&1 | tail -2; ls -l /tmp/baixado.com 2>&1
echo "== conteúdo do compartilhamento"; ls -la /srv/compartilhado
echo "== quarentena"; ls -la /srv/quarentena-smb
echo "== eventos"; cat /tmp/beta-av-smb.jsonl
echo "== log do smbd"; grep -i -E 'virus|infected|quarant' /tmp/smb.log* 2>/dev/null | tail -6
} 2>&1 | tee "$OUT/smb.txt"
pkill -x smbd
