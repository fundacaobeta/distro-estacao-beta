#!/bin/bash
# Roda DENTRO do contêiner privilegiado. Pendrive simulado: imagem loop ext4 montada
# (dosfstools não está na imagem; FAT não foi testado), com arquivos limpos, EICAR e ZIP com EICAR.
set -u
OUT=${OUT:-/work/resultados}; mkdir -p "$OUT"
EICAR='X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
install -m 0755 /tmp/estacao/beta-av-evento /tmp/estacao/beta-av-pendrive /usr/local/bin/
pkill -x clamonacc; pkill -x clamd; sleep 1; umount /mnt/usb 2>/dev/null
cat > /tmp/clamd-usb.conf <<CONF
LocalSocket /tmp/clamd.sock
User root
PidFile /tmp/clamd.pid
LogFile /tmp/clamd-usb.log
LogTime yes
DatabaseDirectory /var/lib/clamav
VirusEvent /usr/local/bin/beta-av-evento
CONF
rm -rf /var/lib/beta-av; : > /var/log/beta-av.jsonl
truncate -s 64M /tmp/usb.img; mkfs.ext4 -q -F /tmp/usb.img; mkdir -p /mnt/usb; mount -o loop,noexec,nosuid,nodev /tmp/usb.img /mnt/usb
mkdir -p /mnt/usb/docs/sub; cp -a /usr/share/doc/clamav* /mnt/usb/docs/
printf '%s' "$EICAR" > /mnt/usb/docs/sub/fatura.pdf.exe
(cd /tmp && rm -f anexo.zip && printf '%s' "$EICAR" > e.com && zip -q anexo.zip e.com && cp anexo.zip /mnt/usb/docs/anexo.zip)
{
echo "pendrive: $(find /mnt/usb -type f | wc -l) arquivos; opções de montagem: $(findmnt -n -o OPTIONS /mnt/usb)"
t0=$(date +%s.%N); clamd -c /tmp/clamd-usb.conf; until clamdscan -c /tmp/clamd-usb.conf --ping 1:1 >/dev/null 2>&1; do sleep 0.3; done
t1=$(date +%s.%N); echo "clamd pronto em $(awk "BEGIN{print $t1-$t0}") s"
t0=$(date +%s.%N); BETA_AV_CLAMD_CONF=/tmp/clamd-usb.conf beta-av-pendrive /mnt/usb; rc=$?; t1=$(date +%s.%N)
echo "beta-av-pendrive rc=$rc em $(awk "BEGIN{print $t1-$t0}") s"; sleep 1
echo "-- restou no pendrive:"; find /mnt/usb/docs -name 'fatura*' -o -name 'anexo*'
echo "-- quarentena:"; ls -l /var/lib/beta-av/quarentena; cat /var/lib/beta-av/quarentena/*.meta
echo "-- eventos (fallback JSONL; no host com systemd vão para o journald):"; cat /var/log/beta-av.jsonl
echo "-- segunda passada (deve sair limpo):"; BETA_AV_CLAMD_CONF=/tmp/clamd-usb.conf beta-av-pendrive /mnt/usb; echo "rc=$?"
echo "-- sem clamd (clamscan, carrega o banco):"; pkill -x clamd; sleep 1
printf '%s' "$EICAR" > /mnt/usb/novo.com
/usr/bin/time -f "clamscan tempo=%e s rss=%M kB" env BETA_AV_CLAMD_CONF=/tmp/clamd-usb.conf BETA_AV_EVENTO=/usr/local/bin/beta-av-evento beta-av-pendrive /mnt/usb; echo "rc=$?"
echo "-- quarentena após clamscan:"; find /var/lib/beta-av/quarentena -mindepth 1 -maxdepth 1 ! -name '.*' ! -name '*meta*' | wc -l; tail -1 /var/log/beta-av.jsonl; ls /mnt/usb
} 2>&1 | tee "$OUT/pendrive.txt"
umount /mnt/usb
