#!/bin/bash
# Abre cada app de escritório do ArtCraft sob Xvfb, espera 25 s e mede o PSS (smem) se o app continua vivo.
# Uso:  bench_gui.sh            (dentro do contêiner beta-lab; saída JSONL na saída padrão)
# Env:  CORPUS (padrão /corpus), ESPERA (padrão 25 s), LOGDIR (padrão: diretório temporário)
# Exemplo: docker run --rm -v "$PWD/../corpus/dados:/corpus:ro" -v "$PWD:/lab:ro" beta-lab:<tag> /lab/bench_gui.sh
CORPUS=${CORPUS:-/corpus}; ESPERA=${ESPERA:-25}; LOGDIR=${LOGDIR:-$(mktemp -d)}
export DISPLAY=:1; Xvfb :1 -screen 0 1366x768x24 >/dev/null 2>&1 & sleep 2
export WORDCRAFT_NO_PREFS=1
run(){ app=$1; arq=$2; $app "$arq" >"$LOGDIR/$app.log" 2>&1 & pid=$!; sleep "$ESPERA"
 if kill -0 $pid 2>/dev/null; then P=$(smem -P "$app" -c pss -H | awk '{s+=$1}END{print s+0}'); echo "{\"app\":\"$app\",\"arquivo\":\"$(basename "$arq")\",\"vivo\":true,\"pss_kib\":$P}"; kill $pid; else echo "{\"app\":\"$app\",\"vivo\":false,\"log\":\"$(tail -c 200 "$LOGDIR/$app.log" | tr '\n\"' '  ')\"}"; fi; sleep 2; }
run wordcraft-nightly "$CORPUS/pncp/docx/0001.docx"
run wordcraft-nightly "$CORPUS/pncp/docx/0050.docx"
run gridcraft-nightly "$CORPUS/pncp/xlsx/0001.xlsx"
run deckcraft-nightly "$(printf '%s\n' "$CORPUS"/poi/pptx/*.pptx | grep -v fuzz | head -1)"
run pdfcraft-nightly "$CORPUS/pncp/pdf/001.pdf"
