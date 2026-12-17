#!/usr/bin/env bash
# Constroi as imagens-prototipo da Estacao Beta (edicao Lite + camada comum).
#
# Uso: ./construir.sh [fedora-bootc] [alma-atomic] [debian]   (sem argumentos: as tres)
#
# Variaveis (todas opcionais):
#   PLATAFORMA    linux/arm64 (padrao). Para amd64: PLATAFORMA=linux/amd64
#                 Para a Alma em x86-64-v2: PLATAFORMA=linux/amd64/v2 ./construir.sh alma-atomic
#   EDICAO        lite (padrao), comum ou workstation. A Comum usa <base>/Containerfile.comum (Plasma) e a mesma camada comum.
#                 A Workstation usa <base>/Containerfile.workstation (Plasma da Comum mais a camada Workstation)
#   ROTULO        etiqueta da imagem (padrao: base)
#   PREFIXO       prefixo do nome da imagem (padrao: beta-proto)
#   PACOTE_EXTRA  um pacote a instalar na camada de variacao (usado por medir.sh)
#   SAIDA         diretorio de logs e tempos (padrao: ./saida ao lado deste script)
#   MOTOR         docker (padrao) ou podman
#   SEM_CACHE     1 para --no-cache
set -euo pipefail

aqui=$(cd "$(dirname "$0")" && pwd)
PLATAFORMA=${PLATAFORMA:-linux/arm64}
EDICAO=${EDICAO:-lite}
ROTULO=${ROTULO:-base}
PREFIXO=${PREFIXO:-beta-proto}
PACOTE_EXTRA=${PACOTE_EXTRA:-}
SAIDA=${SAIDA:-$aqui/saida}
MOTOR=${MOTOR:-docker}
SEM_CACHE=${SEM_CACHE:-0}

mkdir -p "$SAIDA"
alvos=("$@")
[ ${#alvos[@]} -eq 0 ] && alvos=(fedora-bootc alma-atomic debian)

status=0
for nome in "${alvos[@]}"; do
  case "$EDICAO" in
    lite) arquivo="$aqui/$nome/Containerfile"; sufixo="" ;;
    comum) arquivo="$aqui/$nome/Containerfile.comum"; sufixo="-comum" ;;
    workstation) arquivo="$aqui/$nome/Containerfile.workstation"; sufixo="-workstation" ;;
    *) echo "edicao desconhecida: $EDICAO (use lite, comum ou workstation)" >&2; exit 2 ;;
  esac
  [ -f "$arquivo" ] || { echo "base ou edicao desconhecida: $nome ($EDICAO)" >&2; exit 2; }
  tag="$PREFIXO/$nome$sufixo:$ROTULO"
  log="$SAIDA/$nome$sufixo.$ROTULO.log"
  extra=()
  [ "$SEM_CACHE" = 1 ] && extra+=(--no-cache)
  [ -n "$PACOTE_EXTRA" ] && extra+=(--build-arg "PACOTE_EXTRA=$PACOTE_EXTRA")
  echo ">> construindo $tag ($PLATAFORMA)"
  inicio=$(date +%s)
  if "$MOTOR" build --platform "$PLATAFORMA" "${extra[@]+"${extra[@]}"}" \
        -f "$arquivo" -t "$tag" "$aqui" >"$log" 2>&1; then
    resultado=ok
  else
    resultado=falha
    status=1
  fi
  fim=$(date +%s)
  printf '%s %s %s\n' "$resultado" "$((fim - inicio))" "$PLATAFORMA" >"$SAIDA/$nome$sufixo.$ROTULO.tempo"
  printf '%s %s %s %s %s\n' "$(date -u +%FT%TZ)" "$nome$sufixo" "$ROTULO" "$resultado" "$((fim - inicio))" >>"$SAIDA/historico-tempos.txt"
  echo "   $resultado em $((fim - inicio)) s (log: $log)"
done
exit $status
