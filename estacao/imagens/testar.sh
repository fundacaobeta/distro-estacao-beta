#!/bin/sh
# Teste curto da area imagens. Sem Docker e sem rede por padrao.
# BETA_COM_DOCKER=1 roda tambem a verificacao da camada comum nas imagens ja construidas
# (PREFIXO, ROTULO e BASES configuraveis). Roda de qualquer diretorio.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
cd "$AQUI"
falhas=0
erro() { echo "FALHA: $*" >&2; falhas=$((falhas + 1)); }

# 1. Sintaxe dos scripts (sh -n; os .sh com bash usam bash -n quando existe)
for f in testar.sh comum/rootfs/usr/libexec/beta/verificar-camada-comum comum/rootfs/usr/libexec/beta/noexec-home; do
  sh -n "$f" || erro "sintaxe: $f"
done
if command -v bash >/dev/null 2>&1; then
  for f in construir.sh medir.sh; do bash -n "$f" || erro "sintaxe: $f"; done
fi

# 2. Containerfiles nao vazios, com FROM
for b in debian fedora-bootc alma-atomic; do
  [ -s "$b/Containerfile" ] || { erro "Containerfile vazio ou ausente: $b"; continue; }
  grep -q '^FROM ' "$b/Containerfile" || erro "sem FROM: $b"
done

# 3. JSONL valido (jq, ou python3 como alternativa)
for j in resultados/*.jsonl; do
  [ -f "$j" ] || continue
  if command -v jq >/dev/null 2>&1; then
    jq -e -c 'select(.base != null and .rodada != null and .build != null)' "$j" >/dev/null || erro "JSONL invalido: $j"
    [ "$(jq -c . "$j" | wc -l)" -eq "$(grep -c . "$j")" ] || erro "linha invalida: $j"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys; [json.loads(l) for l in open(sys.argv[1]) if l.strip()]' "$j" || erro "JSONL invalido: $j"
  else
    echo "aviso: sem jq nem python3, JSONL nao validado" >&2
  fi
done

# 4. Opcional: verificacao da camada comum em contêiner efemero
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  PREFIXO=${PREFIXO:-beta-proto}; ROTULO=${ROTULO:-base}
  BASES=${BASES:-"debian fedora-bootc alma-atomic"}
  for b in $BASES; do
    echo "==> verificar-camada-comum em $PREFIXO/$b:$ROTULO"
    docker run --rm --entrypoint sh \
      -v "$AQUI/comum/rootfs/usr/libexec/beta/verificar-camada-comum:/verificar.sh:ro" \
      "$PREFIXO/$b:$ROTULO" /verificar.sh || erro "camada comum reprovada em $b"
  done
fi

[ "$falhas" -eq 0 ] && echo "imagens: ok" || { echo "imagens: $falhas falha(s)" >&2; exit 1; }
