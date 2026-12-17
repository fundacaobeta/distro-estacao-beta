#!/usr/bin/env bash
# bancada-titulo: ArtCraft (nightly x86-64) contra o corpus por manifesto: lab/corpus/baixar.py e lab/office/bench_office.py
# bancada-tempo: 30-60 min (download do corpus, build da imagem e benchmark)
# bancada-risco: leitura
# bancada-requer: x86_64 motor rede disco10g nao-conteiner
# bancada-comandos: python3 curl sha256sum
# bancada-pacotes-debian: python3 curl podman
# bancada-pacotes-fedora: python3 curl podman
# bancada-nota: nao altera o sistema. Baixa os .deb do ArtCraft (releases publicas do GitHub) e o corpus (URL + sha256) para saida/ e instala os .deb DENTRO de uma imagem de contêiner (beta-bancada-artcraft, cerca de 1,5 GB). Sala limpa: nao rode outra suite de escritorio nem compare capturas de tela com ela; o LibreOffice so existe como regua no laboratorio do dono.
#
# Uso: lab/bancada-x86/modulos/09-artcraft.sh
#   BETA_BANCADA_ARTCRAFT_DEBS=DIR   usa wordcraft.deb, gridcraft.deb, deckcraft.deb e pdfcraft.deb deste diretorio (em vez de baixar)
#   BETA_BANCADA_CANAL=nightly|estavel   (padrao: nightly, que e o que a rodada 1 usou)
#   BETA_BANCADA_CORPUS_LIMITE=40    arquivos por grupo (pncp e poi); 0 = o corpus inteiro
#   BETA_BANCADA_SEM_GUI=1           nao roda o bench_gui.sh (apps com janela sob Xvfb)
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "09-artcraft" "$0"

M=docker; [ "$AMB_DOCKER" = 0 ] && M=podman
LAB=$(b_repo lab)
[ -f "$LAB/office/bench_office.py" ] || { b_teste repo-lab falha "lab/office/bench_office.py existe" "" "ausente"; b_fim; exit $?; }
CANAL=${BETA_BANCADA_CANAL:-nightly}; LIM=${BETA_BANCADA_CORPUS_LIMITE:-40}
CORPUS=${BETA_BANCADA_CORPUS:-$BANCADA_DIR/saida/corpus}
PK=$B_DIR/pkgs; mkdir -p "$PK" "$CORPUS" "$B_DIR/out"

# ---- 1. pacotes
if [ -n "${BETA_BANCADA_ARTCRAFT_DEBS:-}" ]; then
  for a in wordcraft gridcraft deckcraft pdfcraft; do cp "$BETA_BANCADA_ARTCRAFT_DEBS/$a.deb" "$PK/" 2>/dev/null; done
  b_teste pacotes ok "Usando os .deb de $BETA_BANCADA_ARTCRAFT_DEBS" "4 pacotes" "$(ls "$PK"/*.deb 2>/dev/null | wc -l)"
else
  python3 "$AQUI/../lib/baixar_artcraft.py" "$PK" --canal "$CANAL" >"$B_DIR/pacotes.txt" 2>&1; RC=$?
  while read -r st app tag sha; do
    case "$st" in OK) b_teste "pacote.$app" ok "$app $tag baixado e conferido contra SHA256SUMS.txt" ;; FALHA) b_teste "pacote.$app" falha "Baixar $app ($CANAL)" "deb x86_64 com sha256 conferido" "$tag $sha" ;; esac
  done < "$B_DIR/pacotes.txt"
fi
[ "$(ls "$PK"/*.deb 2>/dev/null | wc -l)" -eq 4 ] || { b_teste pacotes falha "Os quatro .deb do ArtCraft estao disponiveis" "4" "$(ls "$PK"/*.deb 2>/dev/null | wc -l)"; b_fim; exit $?; }
[ -f "$PK/pacotes.json" ] && b_teste pacotes-versoes info "Versoes e sha256 usados (para fixar em execucao.json)" "" "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print("; ".join(k+" "+v["tag"]+" "+v["sha256"][:16] for k,v in d.items()))' "$PK/pacotes.json")"

# ---- 2. corpus por manifesto (URL + sha256)
for g in poi pncp; do
  LIMITE=(); [ "$LIM" != 0 ] && LIMITE=(--limite "$LIM")
  python3 "$LAB/corpus/baixar.py" --destino "$CORPUS" --grupo "$g" "${LIMITE[@]}" >"$B_DIR/corpus-$g.txt" 2>&1
  OK=$(grep -c -E '^(ok|ja-existe)' "$B_DIR/corpus-$g.txt"); FA=$(grep -c -E '^falha' "$B_DIR/corpus-$g.txt")
  b_medida "corpus-$g-ok" "$OK" arquivos "limite=$LIM"
  [ "$FA" -eq 0 ] && b_teste "corpus.$g" ok "baixar.py: grupo $g sem falha de download nem de sha256 ($OK arquivos)" || b_teste "corpus.$g" falha "baixar.py: grupo $g" "0 falhas" "$FA falhas (o PNCP pode ter retirado anexos; veja corpus-$g.txt)"
done

# ---- 3. imagem com os .deb (contexto temporario; nada em lab/office e alterado)
CTX=$B_DIR/contexto; rm -rf "$CTX"; mkdir -p "$CTX/pkgs"; cp "$LAB"/office/Dockerfile "$LAB"/office/*.py "$LAB"/office/*.sh "$CTX/" 2>/dev/null; cp "$PK"/*.deb "$CTX/pkgs/"
IMG=beta-bancada-artcraft
if "$M" build -q -t "$IMG" -f "$CTX/Dockerfile" "$CTX" >"$B_DIR/build.log" 2>&1; then b_teste imagem ok "Imagem $IMG construida de lab/office/Dockerfile com os .deb"
else b_teste imagem falha "Construir a imagem $IMG" "build ok" "$(tail -n 3 "$B_DIR/build.log" | tr '\n' ' ')"; b_fim; exit $?; fi

# ---- 4. benchmark
VOL=(-v "$CORPUS:/corpus:ro" -v "$B_DIR/out:/out" -v "$LAB/office:/lab:ro")
t0=$SECONDS
if "$M" run --rm "${VOL[@]}" "$IMG" python3 /lab/bench_office.py tudo >"$B_DIR/bench.log" 2>&1; then b_teste bench-office ok "bench_office.py tudo termina"; else b_teste bench-office falha "bench_office.py tudo termina" "saida 0" "$(tail -n 3 "$B_DIR/bench.log" | tr '\n' ' ')"; fi
b_medida bench-office-tempo $((SECONDS - t0)) s "limite=$LIM"
if [ -s "$B_DIR/out/office.jsonl" ]; then
  python3 "$AQUI/../lib/resumo_office.py" "$B_DIR/out/office.jsonl" "$LAB/resultados/rodada-1/office.jsonl" > "$B_DIR/resumo.tsv"
  while IFS=$'\t' read -r k v u c; do b_medida "$k" "$v" "$u" "$c"; done < "$B_DIR/resumo.tsv"
  mkdir -p "$B_DIR/sanitizado" && cp "$B_DIR/out/office.jsonl" "$B_DIR/sanitizado/" && python3 "$LAB/resultados/sanear.py" "$B_DIR/sanitizado" "$B_DIR/sanitizado-saida" >/dev/null 2>&1 \
    && b_teste sanear ok "office.jsonl passou por lab/resultados/sanear.py (sem texto de documento) para ir no relatorio"
  DIV=$(awk -F'\t' '$1 ~ /^divergentes-rodada1/ {s+=$2} END{print s+0}' "$B_DIR/resumo.tsv")
  b_teste comparacao-rodada1 info "Documentos com resultado diferente da rodada 1 (arm64, contêiner), nos arquivos em comum" "" "$DIV divergentes (ver medidas divergentes-rodada1-*)"
else b_teste bench-saida falha "office.jsonl foi gerado" "arquivo" "ausente"; fi
if [ "${BETA_BANCADA_SEM_GUI:-0}" != 1 ] && [ -f "$LAB/office/bench_gui.sh" ]; then
    "$M" run --rm "${VOL[@]}" -e CORPUS=/corpus "$IMG" bash /lab/bench_gui.sh >"$B_DIR/gui.jsonl" 2>"$B_DIR/gui.err"
  VIVOS=$(grep -c '"vivo":true' "$B_DIR/gui.jsonl"); TOT=$(grep -c '"app"' "$B_DIR/gui.jsonl")
  b_medida gui-apps-vivos "$VIVOS" apps "total=$TOT;espera_s=25"
  [ "$TOT" -gt 0 ] && [ "$VIVOS" -eq "$TOT" ] && b_teste gui ok "Os $TOT apps com janela seguem vivos apos 25 s sob Xvfb" || b_teste gui falha "Apps com janela vivos apos 25 s" "$TOT" "$VIVOS"
  awk -F'"pss_kib":' '/pss_kib/ {split($2,a,"}"); print a[1]}' "$B_DIR/gui.jsonl" | sort -n | tail -1 | { read -r m; [ -n "$m" ] && b_medida gui-pss-maximo "$m" KiB "apps=$TOT"; }
fi

# ---- 5. GPU e uso real
GPU=$(command -v lspci >/dev/null && lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed 's/^[^ ]* //' | head -2 | tr '\n' ';')
b_teste gpu info "Placa de video (modelo, sem serial)" "" "${GPU:-lspci indisponivel}"
b_humano 1 artcraft.nativo "Instale os quatro .deb numa VM ou maquina descartavel com ambiente grafico (sudo apt install ./saida/<execucao>/09-artcraft/pkgs/*.deb), abra um .docx, um .xlsx, um .pptx e um .pdf do corpus (saida/corpus/) e role, selecione, imprima em PDF." "Os quatro abrem sem fechar sozinhos; a rolagem e fluida (sem engasgos visiveis) e o texto sai nitido. Anote a GPU e se o app usou a aceleracao (log do app)."
b_humano 2 artcraft.2gb "Repita a abertura de um .docx de ~1 MB numa maquina ou VM de 2 GB de RAM com o navegador aberto." "O app abre em menos de 5 s e a maquina nao entra em swap pesado (vmstat 1 mostra si/so quase zero)."
echo "Nada foi removido. Imagem criada: $IMG ($M rmi $IMG para apagar). Dados em saida/ (ignorado pelo git)."
b_fim
