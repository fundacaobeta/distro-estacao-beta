#!/usr/bin/env bash
# bancada-titulo: Matriz de compatibilidade Wine (aplicativos Windows publicos) em x86 de verdade, via lab/wine/rodar.sh
# bancada-tempo: 20-60 min (primeira vez: build da imagem e download dos instaladores oficiais)
# bancada-risco: leitura
# bancada-requer: x86_64 motor rede disco10g nao-conteiner
# bancada-comandos: docker python3 curl sha256sum
# bancada-pacotes-debian: docker.io python3 curl
# bancada-pacotes-fedora: docker python3 curl
# bancada-nota: nao altera o sistema; o Wine roda dentro do contêiner e sem rede. Baixa instaladores oficiais (Receita, etc.) para lab/bancada-x86/saida/cache-wine/ (ignorado pelo git; BETA_BANCADA_CACHE_WINE muda o lugar). O lab/wine/rodar.sh usa o comando docker; com Podman, instale podman-docker.
#
# Uso: lab/bancada-x86/modulos/06-wine.sh [--apps id1,id2] [--sem-baixar]
#   BETA_BANCADA_RODADA=2   numero da rodada (os resultados vao para saida/, nao para lab/wine/resultados)
#   BETA_BANCADA_WINE_ESPERA=60   segundos de espera ao abrir cada app
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "06-wine" "$0"

APPS=""; BAIXAR=--baixar
while [ $# -gt 0 ]; do case "$1" in --apps) APPS=$2; shift 2 ;; --sem-baixar) BAIXAR=""; shift ;; *) echo "opcao desconhecida: $1" >&2; exit 2 ;; esac; done
RODADA=${BETA_BANCADA_RODADA:-2}
WINE=$(b_repo lab/wine)
[ -f "$WINE/rodar.sh" ] || { b_teste repo-wine falha "lab/wine/rodar.sh existe" "" "ausente"; b_fim; exit $?; }
SAIDA_WINE=$B_DIR/wine; mkdir -p "$SAIDA_WINE"

# O Wine nao funciona em arm64 emulado; aqui o chamador ja garantiu x86_64 pelo cabecalho.
CACHE_WINE=${BETA_BANCADA_CACHE_WINE:-$BANCADA_DIR/saida/cache-wine}; mkdir -p "$CACHE_WINE"
if CACHE=$CACHE_WINE SAIDA_DIR=$SAIDA_WINE bash "$WINE/rodar.sh" --rodada "$RODADA" --plataforma linux/amd64 --espera "${BETA_BANCADA_WINE_ESPERA:-60}" ${BAIXAR} ${APPS:+--apps "$APPS"} >"$B_DIR/rodar.log" 2>&1; then
  b_teste wine.rodar ok "lab/wine/rodar.sh termina (rodada $RODADA, linux/amd64)"
else
  b_teste wine.rodar falha "lab/wine/rodar.sh termina" "saida 0" "$(tail -n 3 "$B_DIR/rodar.log" | tr '\n' ' ')"
fi
SAIDA=$SAIDA_WINE/rodada-$RODADA.jsonl
if [ ! -s "$SAIDA" ]; then b_teste wine.saida falha "Existe a saida rodada-$RODADA.jsonl" "arquivo" "vazio ou ausente"; b_fim; exit $?; fi

# Cada linha do harness vira um teste. funciona = ok; nao_baixado = pulado; o resto = falha (o app nao serve no Wine).
python3 - "$SAIDA" > "$B_DIR/matriz.tsv" <<'PY'
import json, sys
for l in open(sys.argv[1], encoding="utf-8"):
    if not l.strip():
        continue
    o = json.loads(l)
    print("\t".join(str(o.get(k, "")).replace("\t", " ").replace("\n", " ")[:200] for k in
          ("app", "resultado", "wine_versao", "janelas_visiveis", "erro")))
PY
N=0
while IFS=$'\t' read -r app res wv jan erro; do
  N=$((N+1))
  case "$res" in
    funciona) b_teste "wine.$app" ok "Wine: $app instala e abre janela ($wv, janelas=$jan)" "funciona" "$res" ;;
    nao_baixado) b_teste "wine.$app" pulado "Wine: $app" "" "" "instalador nao baixado: $erro" ;;
    inconclusivo_ambiente) b_teste "wine.$app" falha "Wine: $app (o Wine nem inicia neste ambiente)" "funciona" "$res: $erro" ;;
    *) b_teste "wine.$app" falha "Wine: $app nao funciona" "funciona" "$res: $erro" ;;
  esac
done < "$B_DIR/matriz.tsv"
b_teste wine.versao info "Versao do Wine usada" "" "$(awk -F'\t' 'NR==1 {print $3}' "$B_DIR/matriz.tsv")"
b_medida wine-apps-testados "$N" apps "rodada=$RODADA"
b_humano 1 wine.captura "Para cada app que 'funciona', abra-o de verdade num Wine instalado no sistema (fora do contêiner), use uma funcao real (emitir/transmitir sem enviar dados) e compare com o que o harness viu." "Anote por app: abre, tela correta, funcao principal. O harness so mede janela aberta; ele nao prova que o programa funciona."
b_fim
