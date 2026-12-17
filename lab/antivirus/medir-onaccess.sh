#!/bin/bash
# Roda DENTRO do contêiner privilegiado. clamonacc sobre um ext4 em loop (overlayfs do contêiner recusa fanotify mark).
set -u
OUT=${OUT:-/work/resultados}; mkdir -p "$OUT"
EICAR='X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
rss() { awk '/VmRSS/{print $2}' /proc/"$1"/status 2>/dev/null; }
now() { date +%s.%N; }
pkill -x clamonacc; pkill -x clamd; sleep 1
truncate -s 256M /tmp/oa.img; mkfs.ext4 -q -F /tmp/oa.img; mkdir -p /mnt/oa; mount -o loop /tmp/oa.img /mnt/oa
cp -a /tmp/amostra/sistema/doc /mnt/oa/limpos
sed -e 's#^OnAccessIncludePath.*#OnAccessIncludePath /mnt/oa#' /tmp/clamd.conf > /tmp/clamd-oa.conf
grep -q OnAccessIncludePath /tmp/clamd-oa.conf || printf 'OnAccessIncludePath /mnt/oa\nOnAccessPrevention ${PREVENCAO:-yes}\nOnAccessExcludeUname clamav\n' >> /tmp/clamd-oa.conf
sed -i '/OnAccessExtraScanning/d' /tmp/clamd-oa.conf
sed -i "s#^OnAccessPrevention.*#OnAccessPrevention ${PREVENCAO:-yes}#" /tmp/clamd-oa.conf
clamd -c /tmp/clamd-oa.conf; until clamdscan -c /tmp/clamd-oa.conf --ping 1:1 >/dev/null 2>&1; do sleep 0.3; done
PID=$(cat /tmp/clamd.pid)
: > /tmp/clamonacc.log; clamonacc -c /tmp/clamd-oa.conf --log=/tmp/clamonacc.log --fdpass; sleep 4
OA=$(pgrep -n -x clamonacc)
{ echo "fs=$(stat -f -c %T /mnt/oa) clamonacc pid=${OA:-nenhum} rss_kB=$(rss "${OA:-0}")"
  cat /tmp/clamonacc.log | tail -4
  [ -n "$OA" ] || exit 0
  printf '%s' "$EICAR" > /mnt/oa/novo.com; sync; sleep 1
  if cat /mnt/oa/novo.com >/dev/null 2>/tmp/err; then echo "leitura do EICAR: PERMITIDA"; else echo "leitura do EICAR: NEGADA ($(cat /tmp/err))"; fi
  N=$(find /mnt/oa/limpos -type f | wc -l); echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
  t0=$(now); find /mnt/oa/limpos -type f -exec cat {} + >/dev/null 2>&1; t1=$(now)
  echo "on-access: leitura de $N arquivos limpos em $(awk "BEGIN{print $t1-$t0}") s"
  CPU0=$(awk '{print $14+$15}' /proc/$OA/stat); C0=$(awk '{print $14+$15}' /proc/$PID/stat)
  t0=$(now); find /mnt/oa/limpos -type f -exec cat {} + >/dev/null 2>&1; t1=$(now)
  echo "segunda leitura (cache do clamd): $(awk "BEGIN{print $t1-$t0}") s; ticks clamonacc=$(( $(awk '{print $14+$15}' /proc/$OA/stat)-CPU0 )) clamd=$(( $(awk '{print $14+$15}' /proc/$PID/stat)-C0 ))"
  echo "rss clamonacc_kB=$(rss $OA) clamd_kB=$(rss $PID)"
  kill $OA; sleep 1; echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
  t0=$(now); find /mnt/oa/limpos -type f -exec cat {} + >/dev/null 2>&1; t1=$(now)
  echo "sem on-access: $(awk "BEGIN{print $t1-$t0}") s"
  grep -E 'FOUND|ERROR' /tmp/clamonacc.log | tail -3; grep FOUND /tmp/clamd.log | tail -2
} 2>&1 | tee "$OUT/clamonacc-prevencao-${PREVENCAO:-yes}.txt"
pkill -x clamonacc; sleep 1; umount /mnt/oa
