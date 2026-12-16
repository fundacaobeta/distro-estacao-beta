#!/bin/sh
# Mede RSS e PSS do beta-agente ocioso (Linux). Sobe o receptor-teste local, roda o agente com
# intervalos de 60 s e amostra /proc/<pid>/smaps_rollup. Nao usa rede externa.
# Uso: medicao/medir-ram.sh [DIR_BINARIOS] [DURACAO_S] [AMOSTRA_A_CADA_S]
set -eu
BIN="${1:-${BETA_BIN:-target/release}}"
DUR="${2:-120}"
PASSO="${3:-15}"
TMP="$(mktemp -d)"
trap 'kill "$AG" "$RX" 2>/dev/null || true; rm -rf "$TMP"' EXIT INT TERM

"$BIN/receptor-teste" --saida "$TMP/recebido.ndjson" > "$TMP/rx.out" &
RX=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do grep -q escutando "$TMP/rx.out" && break; sleep 0.2; done
ADDR="$(sed -n 's/^escutando //p' "$TMP/rx.out")"

cat > "$TMP/agente.toml" <<CFG
tenant = "medicao"
dispositivo = "d-medicao"
dir_dados = "$TMP/dados"
[envio]
endpoint = "http://$ADDR"
[intervalos]
amostra_s = 60
janela_saude_s = 300
envio_s = 60
inventario_s = 3600
estado_s = 3600
CFG

"$BIN/beta-agente" --config "$TMP/agente.toml" &
AG=$!
CLK="$(getconf CLK_TCK)"
echo "pid=$AG intervalo=60s duracao=${DUR}s"
echo "t_s rss_kb pss_kb cpu_ticks"
T=0
while [ "$T" -le "$DUR" ]; do
  RSS="$(awk '/^Rss:/{print $2}' /proc/$AG/smaps_rollup)"
  PSS="$(awk '/^Pss:/{print $2}' /proc/$AG/smaps_rollup)"
  TICKS="$(awk '{print $14+$15}' /proc/$AG/stat)"
  echo "$T $RSS $PSS $TICKS"
  [ "$T" -ge "$DUR" ] && break
  sleep "$PASSO"; T=$((T + PASSO))
done
echo "clk_tck=$CLK"
echo "eventos_recebidos=$(wc -l < "$TMP/recebido.ndjson")"
echo "threads=$(ls /proc/$AG/task | wc -l)"
