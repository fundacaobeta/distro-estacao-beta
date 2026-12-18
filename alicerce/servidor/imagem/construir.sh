#!/usr/bin/env bash
# Constrói a imagem do servidor da Estação Beta.
# Uso: ./construir.sh [debian] [fedora-bootc]   (sem argumentos: as duas)
# Variáveis: PLATAFORMA (linux/arm64), ROTULO (base), PREFIXO (beta-servidor), MOTOR (docker), ALVO (servidor; "varredura" inclui o OpenSCAP),
#   SEM_CACHE=1, SAIDA (saida/ ao lado do script; não versionado).
set -euo pipefail
aqui=$(cd "$(dirname "$0")" && pwd)
PLATAFORMA=${PLATAFORMA:-linux/arm64}; ROTULO=${ROTULO:-base}; PREFIXO=${PREFIXO:-beta-servidor}
MOTOR=${MOTOR:-docker}; ALVO=${ALVO:-servidor}; SAIDA=${SAIDA:-$aqui/saida}; SEM_CACHE=${SEM_CACHE:-0}
mkdir -p "$SAIDA"
alvos=("$@"); [ ${#alvos[@]} -eq 0 ] && alvos=(debian fedora-bootc)
status=0
for nome in "${alvos[@]}"; do
  arq="$aqui/$nome/Containerfile"
  [ -f "$arq" ] || { echo "base desconhecida: $nome" >&2; exit 2; }
  tag="$PREFIXO/$nome:$ROTULO"; [ "$ALVO" != servidor ] && tag="$PREFIXO/$nome-$ALVO:$ROTULO"
  log="$SAIDA/$nome.$ALVO.$ROTULO.log"
  extra=(); [ "$SEM_CACHE" = 1 ] && extra+=(--no-cache)
  echo ">> construindo $tag ($PLATAFORMA)"
  ini=$(date +%s)
  if "$MOTOR" build --platform "$PLATAFORMA" --target "$ALVO" "${extra[@]+"${extra[@]}"}" -f "$arq" -t "$tag" "$aqui" >"$log" 2>&1; then r=ok; else r=falha; status=1; fi
  fim=$(date +%s)
  echo "   $r em $((fim - ini)) s (log: $log)"
  printf '%s %s %s %s %s\n' "$(date -u +%FT%TZ)" "$nome" "$ALVO" "$r" "$((fim - ini))" >>"$SAIDA/historico-tempos.txt"
done
exit $status
