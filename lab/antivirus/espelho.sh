#!/bin/bash
# Roda DENTRO do contêiner. Espelho de assinaturas do tenant: cvdupdate baixa da CDN oficial,
# nginx serve em HTTP local e um freshclam limpo atualiza só pelo espelho. Verifica a assinatura dos .cvd.
set -u
OUT=${OUT:-/work/resultados}; mkdir -p "$OUT" /srv/espelho
{
echo "== cvdupdate"
cvd config set --dbdir /srv/espelho >/dev/null
cvd config show | grep -E 'dbdir|nameserver' 
# já temos os .cvd baixados pelo freshclam; cvdupdate só baixa o que estiver desatualizado
cp -n /var/lib/clamav/*.cvd /srv/espelho/ 2>/dev/null
cvd update 2>&1 | tail -6
ls -l /srv/espelho
echo "== verificação da assinatura digital (sigtool --verify-cdiffs/--info)"
for f in /srv/espelho/*.cvd; do sigtool --info "$f" | grep -E 'File:|Version|Signatures|Verification'; done
echo "== adulteração: 1 byte trocado no corpo do bytecode.cvd"
cp /srv/espelho/bytecode.cvd /tmp/adulterado.cvd
printf 'X' | dd of=/tmp/adulterado.cvd bs=1 seek=600 conv=notrunc status=none
sigtool --info /tmp/adulterado.cvd 2>&1 | grep -E 'Verification|ERROR|MD5' | head -3
echo "== nginx servindo o espelho"
cat > /etc/nginx/sites-enabled/default <<NG
server { listen 8080; root /srv/espelho; autoindex off; }
NG
nginx -t 2>&1 | tail -1; (nginx || nginx -s reload)
echo "== freshclam limpo apontando só para o espelho (PrivateMirror, sem DNS)"
rm -rf /tmp/fc-db; mkdir -p /tmp/fc-db; chown clamav /tmp/fc-db
cat > /tmp/freshclam-espelho.conf <<FC
DatabaseDirectory /tmp/fc-db
DatabaseOwner clamav
UpdateLogFile /tmp/freshclam-espelho.log
PrivateMirror http://127.0.0.1:8080
ScriptedUpdates no
TestDatabases yes
Foreground yes
FC
t0=$(date +%s); freshclam --config-file=/tmp/freshclam-espelho.conf --stdout 2>&1 | grep -E 'updated|ERROR|WARNING|up-to-date' ; t1=$(date +%s)
echo "freshclam via espelho: $((t1-t0)) s"; ls -l /tmp/fc-db
echo "== acessos registrados no nginx"; awk '{print $7, $9}' /var/log/nginx/access.log | sort | uniq -c
} 2>&1 | tee "$OUT/espelho.txt"
