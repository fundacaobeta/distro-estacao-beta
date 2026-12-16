#!/usr/bin/env bash
# Verificacao curta (sem Docker, sem rede, sem rodar a matriz): para `make test`.
set -euo pipefail
cd "$(dirname "$0")"
bash -n rodar.sh; bash -n container/rodar-dentro.sh; bash -n verificar.sh
# apps.tsv: 11 colunas por linha, ids unicos, URLs https
awk -F'\t' 'NR>1 { if (NF!=11) { print "apps.tsv linha " NR ": " NF " colunas"; bad=1 }
  if ($6 !~ /^https:\/\//) { print "apps.tsv linha " NR ": url nao https"; bad=1 }
  if (seen[$1]++) { print "id repetido " $1; bad=1 } } END { exit bad }' apps.tsv
# esquema do JSONL
campos='rodada data app nome versao fornecedor fonte_url arquivo baixado sha256 sha256_publicado wine_versao plataforma resultado instalou abriu_janela janelas_visiveis executavel_aberto erro tempo_instalacao_s tempo_abertura_s nativo web degrau_sugerido degraus_alternativos motivo exige_licenca_windows'
for j in resultados/rodada-*.jsonl; do
  [ -e "$j" ] || continue
  while IFS= read -r l; do
    for c in $campos; do echo "$l" | jq -e "has(\"$c\")" >/dev/null || { echo "$j: falta campo $c"; exit 1; }; done
    echo "$l" | jq -e '.resultado|IN("funciona","instala_nao_abre","nao_instala","inconclusivo_ambiente","nao_baixado")' >/dev/null || { echo "$j: resultado invalido"; exit 1; }
    echo "$l" | jq -e '.degrau_sugerido|IN("nativo","web","wine","convivencia","indeterminado")' >/dev/null || { echo "$j: degrau invalido"; exit 1; }
    echo "$l" | jq -e '.exige_licenca_windows==false' >/dev/null || { echo "$j: registro exige licenca Windows"; exit 1; }
  done < "$j"
done
# sha256 do JSONL x cache (so quando o cache existe)
for j in resultados/rodada-*.jsonl; do [ -e "$j" ] || continue
  jq -r 'select(.sha256!=null)|[.arquivo,.sha256]|@tsv' "$j" | while IFS=$'\t' read -r a h; do
    if [ -f "cache/$a" ]; then [ "$(shasum -a 256 "cache/$a" | cut -d' ' -f1)" = "$h" ] || { echo "sha256 diverge: $a"; exit 1; }; fi; done
done
echo "lab/wine: verificacao ok"
