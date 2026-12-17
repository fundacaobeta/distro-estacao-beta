#!/bin/bash
# Roda DENTRO do contêiner beta-antivirus-lab (Debian 13 arm64, ClamAV 1.4.6).
# Mede carga e RAM do clamd, varredura sob demanda e on-access. EICAR gerado na hora.
set -u
OUT=${OUT:-/work/resultados}; mkdir -p "$OUT" /tmp/amostra
rss() { awk '/VmRSS/{print $2}' /proc/"$1"/status 2>/dev/null; }
hwm() { awk '/VmHWM/{print $2}' /proc/"$1"/status 2>/dev/null; }
now() { date +%s.%N; }
dt() { echo "$2 - $1" | bc 2>/dev/null || awk "BEGIN{print $2-$1}"; }

espera_clamd() { i=0; until clamdscan -c /tmp/clamd.conf --ping 1:1 >/dev/null 2>&1; do sleep 0.2; i=$((i+1)); [ $i -gt 900 ] && { echo 'clamd nao subiu'; exit 1; }; done; }
command -v clamdscan >/dev/null || { echo 'falta clamdscan'; exit 1; }
# --- amostra: arquivos reais do sistema + EICAR gerado na hora (nunca malware real)
EICAR='X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
rm -rf /tmp/amostra/*; mkdir -p /tmp/amostra/sistema /tmp/amostra/eicar
cp -a /usr/lib/aarch64-linux-gnu /tmp/amostra/sistema/lib 2>/dev/null
cp -a /usr/share/doc /tmp/amostra/sistema/doc 2>/dev/null
printf '%s' "$EICAR" > /tmp/amostra/eicar/eicar.com
printf '%s' "$EICAR" > /tmp/amostra/eicar/eicar.txt
(cd /tmp/amostra/eicar && zip -q eicar.zip eicar.com && zip -q -r aninhado.zip eicar.zip)
echo "amostra: $(find /tmp/amostra -type f | wc -l) arquivos, $(du -sm /tmp/amostra | cut -f1) MB" | tee "$OUT/amostra.txt"
echo "banco: $(du -sm /var/lib/clamav | cut -f1) MB; $(ls /var/lib/clamav)" | tee -a "$OUT/amostra.txt"

# --- clamd: carga e RAM
cat > /tmp/clamd.conf <<CONF
LocalSocket /tmp/clamd.sock
LocalSocketMode 666
User root
Foreground no
PidFile /tmp/clamd.pid
LogFile /tmp/clamd.log
LogTime yes
LogVerbose yes
DatabaseDirectory /var/lib/clamav
MaxThreads 4
CONF
t0=$(now); clamd -c /tmp/clamd.conf
espera_clamd
t1=$(now); PID=$(cat /tmp/clamd.pid)
echo "clamd carga_s=$(dt $t0 $t1) rss_ocioso_kB=$(rss $PID) hwm_kB=$(hwm $PID)" | tee "$OUT/clamd.txt"

# --- sob demanda: clamdscan (reusa o clamd já carregado) e clamscan (carrega o banco a cada execução)
for m in 1 2; do
  t0=$(now); clamdscan -c /tmp/clamd.conf --fdpass --multiscan /tmp/amostra > /tmp/cds.out 2>&1; t1=$(now)
  echo "clamdscan#$m s=$(dt $t0 $t1) $(grep -E 'Infected files|Scanned files' /tmp/cds.out | tr '\n' ' ')" | tee -a "$OUT/clamd.txt"
done
echo "clamd rss_pos_scan_kB=$(rss $PID) hwm_kB=$(hwm $PID)" | tee -a "$OUT/clamd.txt"
/usr/bin/time -v clamscan -r --infected /tmp/amostra > /tmp/cs.out 2> /tmp/cs.time
echo "clamscan $(grep -E 'Elapsed|Maximum resident' /tmp/cs.time | tr -s '\t' ' ' | tr '\n' ' ') $(grep -E 'Infected files|Scanned files|Time:' /tmp/cs.out | tr '\n' ' ')" | tee -a "$OUT/clamd.txt"
# arquivo único (custo fixo de carga do clamscan x clamdscan)
t0=$(now); clamscan /tmp/amostra/eicar/eicar.com >/dev/null; t1=$(now); echo "clamscan 1 arquivo s=$(dt $t0 $t1)" | tee -a "$OUT/clamd.txt"
t0=$(now); clamdscan -c /tmp/clamd.conf --fdpass /tmp/amostra/eicar/eicar.com >/dev/null; t1=$(now); echo "clamdscan 1 arquivo s=$(dt $t0 $t1)" | tee -a "$OUT/clamd.txt"
echo "--- deteccoes"; grep -E 'FOUND' /tmp/cds.out | tee "$OUT/deteccoes.txt"
echo "--- log clamd"; tail -n 5 /tmp/clamd.log

# --- on-access
cat >> /tmp/clamd.conf <<CONF
OnAccessIncludePath /tmp/oa
OnAccessPrevention yes
OnAccessExtraScanning yes
OnAccessExcludeUname clamav
OnAccessMaxThreads 2
CONF
mkdir -p /tmp/oa; kill "$PID"; sleep 1; clamd -c /tmp/clamd.conf
espera_clamd; PID=$(cat /tmp/clamd.pid)
clamonacc -c /tmp/clamd.conf --log=/tmp/clamonacc.log --fdpass 2>&1 | tee "$OUT/clamonacc-inicio.txt" &
sleep 4; OA=$(pgrep -x clamonacc | head -1)
if [ -z "$OA" ]; then echo "clamonacc NAO ficou ativo:"; cat /tmp/clamonacc.log "$OUT/clamonacc-inicio.txt" | tail -5 | tee "$OUT/clamonacc.txt"; exit 0; fi
echo "clamonacc ativo pid=$OA rss_kB=$(rss $OA)" | tee "$OUT/clamonacc.txt"
printf '%s' "$EICAR" > /tmp/oa/novo.com 2>>"$OUT/clamonacc.txt"; sleep 1
cat /tmp/oa/novo.com > /dev/null 2>&1 && echo "leitura do EICAR PERMITIDA (falha)" | tee -a "$OUT/clamonacc.txt" || echo "leitura do EICAR NEGADA (Operation not permitted)" | tee -a "$OUT/clamonacc.txt"
# custo: abrir/ler 2000 arquivos limpos com e sem on-access
cp -a /tmp/amostra/sistema/doc /tmp/oa/limpos; N=$(find /tmp/oa/limpos -type f | wc -l)
t0=$(now); find /tmp/oa/limpos -type f -exec cat {} + >/dev/null 2>&1; t1=$(now)
echo "on-access: leitura de $N arquivos em $(dt $t0 $t1) s; clamonacc rss_kB=$(rss $OA) clamd rss_kB=$(rss $PID)" | tee -a "$OUT/clamonacc.txt"
t0=$(now); find /tmp/amostra/sistema/doc -type f -exec cat {} + >/dev/null 2>&1; t1=$(now)
echo "mesmo conjunto FORA do on-access: $(dt $t0 $t1) s" | tee -a "$OUT/clamonacc.txt"
ps -o pid,pcpu,rss,etime,cmd -p "$OA,$PID" | tee -a "$OUT/clamonacc.txt"
tail -n 5 /tmp/clamonacc.log | tee -a "$OUT/clamonacc.txt"
