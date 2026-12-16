#!/usr/bin/env bash
# Uso: ./rodar.sh [--rodada N] [--apps id1,id2] [--plataforma linux/amd64] [--baixar] [--espera S] [--imagem NOME]
# Roda a matriz Wine num contêiner. Em x86 real, use --plataforma linux/amd64 (padrao) sem emulacao.
set -euo pipefail
AQUI=$(cd "$(dirname "$0")" && pwd)
RODADA=1; APPS=""; PLAT=linux/amd64; BAIXAR=0; ESPERA=60; IMG=${IMAGEM:-beta-lab-wine:1}
CACHE=${CACHE:-$AQUI/cache}; SAIDA_DIR=${SAIDA_DIR:-$AQUI/resultados}
while [ $# -gt 0 ]; do case $1 in
  --rodada) RODADA=$2; shift 2;; --apps) APPS=$2; shift 2;; --plataforma) PLAT=$2; shift 2;;
  --baixar) BAIXAR=1; shift;; --espera) ESPERA=$2; shift 2;; --imagem) IMG=$2; shift 2;;
  *) echo "argumento desconhecido: $1" >&2; exit 2;; esac; done
mkdir -p "$CACHE" "$SAIDA_DIR"
if [ $BAIXAR = 1 ]; then
  tail -n +2 "$AQUI/apps.tsv" | while IFS=$'\t' read -r id _ _ _ arq url _; do
    [ -s "$CACHE/$arq" ] && continue
    echo "baixando $id"; curl -fsSL -m 900 -A 'Mozilla/5.0' -o "$CACHE/$arq" "$url" || { echo "FALHOU $id (segue sem ele)"; rm -f "$CACHE/$arq"; }
    sleep 5   # nao sobrecarregar servidores oficiais (alguns respondem 429)
  done
fi
docker image inspect "$IMG" >/dev/null 2>&1 || docker build --platform "$PLAT" -t "$IMG" "$AQUI/imagem"
docker run --rm --platform "$PLAT" --network "${REDE:-none}" --memory "${MEM:-6g}" \
  -v "$CACHE:/cache:ro" -v "$SAIDA_DIR:/saida" -v "$AQUI:/lab:ro" \
  -e RODADA="$RODADA" -e APPS="$APPS" -e ESPERA_ABRIR="$ESPERA" -e PLATAFORMA="$PLAT" \
  --name "beta-wine-lab-$$" "$IMG" bash /lab/container/rodar-dentro.sh
echo "saida: $SAIDA_DIR/rodada-$RODADA.jsonl"
