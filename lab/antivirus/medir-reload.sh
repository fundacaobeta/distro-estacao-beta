#!/bin/bash
# Roda DENTRO do contêiner. Pico de RAM do clamd ao recarregar o banco (o que acontece após cada freshclam).
set -u
OUT=${OUT:-/work/resultados}
for conc in yes no; do
  pkill -x clamd; while pgrep -r R,S,D -x clamd >/dev/null; do sleep 0.3; done; rm -f /tmp/clamd.sock /tmp/clamd-r.log
  printf 'LocalSocket /tmp/clamd.sock\nUser root\nPidFile /tmp/clamd.pid\nLogFile /tmp/clamd-r.log\nDatabaseDirectory /var/lib/clamav\nConcurrentDatabaseReload %s\n' $conc > /tmp/clamd-r.conf
  clamd -c /tmp/clamd-r.conf; until clamdscan -c /tmp/clamd-r.conf --ping 1:1 >/dev/null 2>&1; do sleep 0.3; done
  P=$(pgrep -r R,S,D -n -x clamd); antes=$(awk '/VmRSS/{print $2}' /proc/$P/status)
  # cgroup do contêiner também: memory.peak dá o pico do processo todo
  t0=$(date +%s); clamdscan -c /tmp/clamd-r.conf --reload
  pico=0; for i in $(seq 1 150); do r=$(awk '/VmRSS/{print $2}' /proc/$P/status); [ "$r" -gt "$pico" ] && pico=$r; clamdscan -c /tmp/clamd-r.conf --ping 1:1 >/dev/null 2>&1 && [ $i -gt 5 ] && grep -q 'Database correctly reloaded' /tmp/clamd-r.log && break; sleep 0.2; done
  echo "ConcurrentDatabaseReload=$conc rss_antes_kB=$antes pico_rss_kB=$pico hwm_kB=$(awk '/VmHWM/{print $2}' /proc/$P/status) depois_kB=$(awk '/VmRSS/{print $2}' /proc/$P/status) recarga_s=$(( $(date +%s)-t0 ))"
done | tee "$OUT/reload.txt"
pkill -x clamd
