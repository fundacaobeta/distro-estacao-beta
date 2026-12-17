#!/usr/bin/env bash
# bancada-titulo: BETA Agente (Rust) em x86: build, testes, RAM e CPU ociosas, fila sem rede e mTLS com certificados gerados na hora
# bancada-tempo: 10-25 min (build em release com LTO e o mais lento)
# bancada-risco: leitura
# bancada-requer:
# bancada-comandos: cargo rustc openssl python3 awk
# bancada-pacotes-debian: cargo rustc openssl python3 gawk build-essential
# bancada-pacotes-fedora: cargo rust openssl python3 gawk gcc
# bancada-nota: nao altera o sistema. Escreve alvo de build em lab/bancada-x86/saida/alvo-agente (ignorado pelo git). Usa so loopback (127.0.0.1). Se o cargo do pacote for antigo para o Cargo.lock, instale o Rust por rustup.rs (como usuario, sem sudo).
#
# Uso: lab/bancada-x86/modulos/07-agente.sh        BETA_BANCADA_AGENTE_DUR=300 (segundos da medicao de RAM; padrao 180)
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "07-agente" "$0"

AG=$(b_repo alicerce/agente)
[ -f "$AG/Cargo.toml" ] || { b_teste repo-agente falha "alicerce/agente existe" "" "ausente"; b_fim; exit $?; }
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$BANCADA_DIR/saida/alvo-agente}
DUR=${BETA_BANCADA_AGENTE_DUR:-180}
W=$(mktemp -d /tmp/beta-bancada-07.XXXXXX)
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$W"' EXIT
CTX="arch=$AMB_ARQ;nivel_x86=v$AMB_X86_NIVEL;cpu_nucleos=$AMB_CPU_NUCLEOS;rustc=$(rustc --version 2>/dev/null | cut -d' ' -f2)"
b_teste ferramentas info "Versoes" "" "$(cargo --version 2>&1); $(rustc --version 2>&1)"

# ---- 1. build release
t0=$SECONDS
if (cd "$AG" && cargo build --release --locked >"$B_DIR/build.log" 2>&1); then
  b_teste build ok "cargo build --release --locked"
  b_medida build-release $((SECONDS - t0)) s "$CTX"
  BIN=$CARGO_TARGET_DIR/release
  for b in beta-agente beta-agente-host receptor-teste; do
    [ -x "$BIN/$b" ] && b_medida "tamanho-$b" "$(wc -c < "$BIN/$b" | tr -d ' ')" bytes "$CTX"
  done
else
  b_teste build falha "cargo build --release --locked" "build ok" "$(tail -n 3 "$B_DIR/build.log" | tr '\n' ' ')"; b_fim; exit $?
fi

# ---- 2. testes do proprio agente
if (cd "$AG" && cargo test --workspace --locked >"$B_DIR/test.log" 2>&1); then rc=0; else rc=1; fi
PASS=$(awk '/^test result:/ {for(i=1;i<=NF;i++) if($i=="passed;") s+=$(i-1)} END{print s+0}' "$B_DIR/test.log")
FAIL=$(awk '/^test result:/ {for(i=1;i<=NF;i++) if($i=="failed;") s+=$(i-1)} END{print s+0}' "$B_DIR/test.log")
[ "$rc" = 0 ] && b_teste cargo-test ok "cargo test --workspace: $PASS passaram" "0 falhas" "$FAIL falhas" || b_teste cargo-test falha "cargo test --workspace" "0 falhas" "$FAIL falhas; $(grep -m1 -E '^---- |FAILED' "$B_DIR/test.log" | head -c 150)"
b_medida testes-passaram "$PASS" testes "$CTX"
for t in agente_entrega_ao_receptor_por_http agente_entrega_ao_receptor_por_mtls sem_rede_acumula_e_reenvia_depois extensao_via_host_nativo_chega_ao_receptor_sem_duplicar; do
  if grep -q "test $t ... ok" "$B_DIR/test.log"; then b_teste "cenario.$t" ok "Cenario do dono: $t"
  else b_teste "cenario.$t" falha "Cenario do dono: $t" "ok" "nao passou ou nao rodou"; fi
done

# ---- 3. RAM e CPU ociosas (medicao/medir-ram.sh, intervalos de 60 s)
if sh "$AG/medicao/medir-ram.sh" "$BIN" "$DUR" 15 >"$B_DIR/ram.txt" 2>&1; then
  awk 'NF==4 && $1 ~ /^[0-9]+$/' "$B_DIR/ram.txt" > "$B_DIR/ram.tab"
  N=$(wc -l < "$B_DIR/ram.tab" | tr -d ' ')
  if [ "$N" -ge 2 ]; then
    CLK=$(sed -n 's/^clk_tck=//p' "$B_DIR/ram.txt")
    RSS_MAX=$(awk '{if($2>m)m=$2} END{print m+0}' "$B_DIR/ram.tab"); PSS_MAX=$(awk '{if($3>m)m=$3} END{print m+0}' "$B_DIR/ram.tab")
    CPU=$(awk -v clk="${CLK:-100}" 'NR==1{t0=$1;k0=$4} {t1=$1;k1=$4} END{ if(t1>t0) printf "%.3f", (k1-k0)/clk/(t1-t0)*100; else print 0 }' "$B_DIR/ram.tab")
    b_medida agente-rss-max "$RSS_MAX" KiB "$CTX;duracao_s=$DUR"
    b_medida agente-pss-max "$PSS_MAX" KiB "$CTX;duracao_s=$DUR"
    b_medida agente-cpu-media "$CPU" percent "$CTX;duracao_s=$DUR"
    b_medida agente-threads "$(sed -n 's/^threads=//p' "$B_DIR/ram.txt")" threads "$CTX"
    b_medida agente-eventos-recebidos "$(sed -n 's/^eventos_recebidos=//p' "$B_DIR/ram.txt")" eventos "$CTX;duracao_s=$DUR"
    b_teste ram-agente ok "medir-ram.sh mediu $N amostras em ${DUR}s"
    DENTRO=$(awk -v p="$PSS_MAX" -v c="$CPU" 'BEGIN{print (p<=15360 && c<=0.5) ? "dentro" : "fora"}')
    b_teste meta-r8 info "Comparacao com a meta PROPOSTA da spec gestao/agente-beta R8 (PSS ate 15 MB, CPU media ate 0,5%; nao decidida)" "PSS<=15360 KiB e CPU<=0,5%" "$DENTRO (PSS max ${PSS_MAX} KiB, CPU ${CPU}%, janela ${DUR}s; a spec pede 30 min: BETA_BANCADA_AGENTE_DUR=1800)"
  else b_teste ram-agente falha "medir-ram.sh produz amostras" ">= 2" "$N"; fi
else b_teste ram-agente falha "medir-ram.sh termina" "saida 0" "$(tail -n 2 "$B_DIR/ram.txt" | tr '\n' ' ')"; fi

# ---- 4. mTLS com certificados gerados agora (nada disto e guardado)
ec() { openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout "$1.key" -out "$1.csr" -subj "/CN=$2" >/dev/null 2>&1; }
(
  cd "$W" || exit 1
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 1 -subj /CN=ca-bancada -keyout ca.key -out ca.pem >/dev/null 2>&1
  ec srv servidor; printf 'subjectAltName=IP:127.0.0.1,DNS:localhost\n' > srv.ext
  openssl x509 -req -in srv.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 1 -out srv.pem -extfile srv.ext >/dev/null 2>&1
  ec cli dispositivo-teste; openssl x509 -req -in cli.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 1 -out cli.pem >/dev/null 2>&1
) 
if [ -s "$W/cli.pem" ] && [ -s "$W/srv.pem" ]; then
  "$BIN/receptor-teste" --saida "$W/recebido.ndjson" --cert "$W/srv.pem" --chave "$W/srv.key" --ca-cliente "$W/ca.pem" >"$W/rx.out" 2>&1 &
  RX=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do grep -q escutando "$W/rx.out" && break; sleep 0.3; done
  ADDR=$(sed -n 's/^escutando //p' "$W/rx.out")
  cfg() { # arquivo com_certificado(0|1)
    cat > "$1" <<CFG
tenant = "bancada"
dispositivo = "d-bancada-$2"
dir_dados = "$W/dados$2"
[envio]
endpoint = "https://$ADDR"
ca = "$W/ca.pem"
timeout_s = 5
backoff_min_s = 1
backoff_max_s = 2
CFG
    [ "$2" = 1 ] && printf 'cert_cliente = "%s"\nchave_cliente = "%s"\n' "$W/cli.pem" "$W/cli.key" >> "$1"
    printf '[intervalos]\namostra_s = 3\njanela_saude_s = 6\nenvio_s = 3\ninventario_s = 5\nestado_s = 5\n' >> "$1"
  }
  # sem certificado de cliente: o receptor exige mTLS e deve recusar
  cfg "$W/sem.toml" 0; "$BIN/beta-agente" --config "$W/sem.toml" >"$W/sem.log" 2>&1 & P=$!; sleep 15; kill $P 2>/dev/null; wait $P 2>/dev/null
  SEM=$(wc -l < "$W/recebido.ndjson" 2>/dev/null | tr -d ' '); SEM=${SEM:-0}
  b_confere mtls.recusa-sem-certificado "mTLS: agente SEM certificado de cliente nao entrega nada" 0 "$SEM"
  cfg "$W/com.toml" 1; "$BIN/beta-agente" --config "$W/com.toml" >"$W/com.log" 2>&1 & P=$!; sleep 20; kill $P 2>/dev/null; wait $P 2>/dev/null
  COM=$(wc -l < "$W/recebido.ndjson" 2>/dev/null | tr -d ' '); COM=${COM:-0}
  if [ "$COM" -gt 0 ]; then b_teste mtls.entrega ok "mTLS: agente COM certificado de cliente entrega eventos ao receptor" ">0 eventos" "$COM"
  else b_teste mtls.entrega falha "mTLS: agente com certificado entrega eventos" ">0 eventos" "0; $(tail -n 2 "$W/com.log" | tr '\n' ' ' | head -c 200)"; fi
  kill $RX 2>/dev/null; wait $RX 2>/dev/null
else
  b_teste mtls.certificados pulado "mTLS com certificados gerados" "" "" "openssl nao gerou os certificados de teste"
fi

# ---- 5. fila sem rede, na pratica: agente apontado para uma porta fechada acumula; ao voltar o receptor, esvazia
PORTA=$((30000 + RANDOM % 20000))
cat > "$W/fila.toml" <<CFG
tenant = "bancada"
dispositivo = "d-bancada-fila"
dir_dados = "$W/dados-fila"
[envio]
endpoint = "http://127.0.0.1:$PORTA"
timeout_s = 2
backoff_min_s = 1
backoff_max_s = 2
[intervalos]
amostra_s = 2
janela_saude_s = 4
envio_s = 2
inventario_s = 4
estado_s = 4
CFG
"$BIN/beta-agente" --config "$W/fila.toml" >"$W/fila.log" 2>&1 & P=$!
sleep 14
TAM1=$(du -sk "$W/dados-fila" 2>/dev/null | cut -f1)
"$BIN/receptor-teste" --saida "$W/fila-recebido.ndjson" --escutar "127.0.0.1:$PORTA" >"$W/rx2.out" 2>&1 & RX2=$!
sleep 20
kill $P $RX2 2>/dev/null; wait $P $RX2 2>/dev/null
N2=$(wc -l < "$W/fila-recebido.ndjson" 2>/dev/null | tr -d ' '); N2=${N2:-0}
[ "${TAM1:-0}" -gt 0 ] && b_teste fila.acumula ok "Sem receptor, o agente guarda eventos em disco (${TAM1} KiB em dados)" || b_teste fila.acumula falha "Sem receptor, o agente guarda eventos em disco" ">0 KiB" "${TAM1:-0}"
[ "$N2" -gt 0 ] && b_teste fila.reenvia ok "Quando o receptor volta, a fila e entregue ($N2 eventos)" || b_teste fila.reenvia falha "Quando o receptor volta, a fila e entregue" ">0 eventos" "0"
b_humano 1 agente.servico "Numa maquina ou VM x86 com 2 GB de RAM, rode este modulo com BETA_BANCADA_AGENTE_DUR=1800 (30 min, como pede o CA6 da spec gestao/agente-beta) e, se possivel, instale o servico de verdade (alicerce/agente/empacotamento/linux: beta-agente.service, sysusers, tmpfiles) e anote 'systemctl status beta-agente'." "O relatorio traz PSS maximo e CPU media de 30 min em maquina de 2 GB; o dono compara com a meta proposta. O servico nao reinicia sozinho no periodo."
b_fim
