#!/bin/sh
# Testes do site da Estação (spec produto/site-da-estacao) para `make test-apps`. Sem rede.
#   Sempre: gera o conteúdo (scripts/sync-content.mjs) e roda os testes `node --test` (não dependem do Next).
#   Com node_modules: também confere tipos (tsc) e lint (eslint).
#   BETA_COM_BUILD=1: roda também `next build` (precisa de node_modules; leva alguns minutos).
set -eu
cd "$(dirname "$0")"
OK=0; FALHOU=0; PULADO=0

if ! command -v node >/dev/null 2>&1; then
  echo "pulado: node não encontrado, site da Estação não testado"
  echo "RESUMO ok=0 falhou=0 pulado=1"
  exit 0
fi

node scripts/sync-content.mjs

SAIDA=$(mktemp "${TMPDIR:-/tmp}/beta-site-estacao.XXXXXX")
trap 'rm -f "$SAIDA"' EXIT INT TERM
if node --test --test-concurrency=1 "test/*.test.mjs" >"$SAIDA" 2>&1; then rc=0; else rc=$?; fi
cat "$SAIDA"
P=$(awk '/^ℹ pass /{print $3}' "$SAIDA" | tail -1); F=$(awk '/^ℹ fail /{print $3}' "$SAIDA" | tail -1)
OK=$((OK + ${P:-0})); FALHOU=$((FALHOU + ${F:-0}))
[ "$rc" = 0 ] || [ "${F:-0}" != 0 ] || FALHOU=$((FALHOU + 1))

if [ -x node_modules/.bin/tsc ] && [ -x node_modules/.bin/eslint ]; then
  # .source e next-env.d.ts são gerados pelo fumadocs-mdx e pelo next; o postinstall já os criou
  if node_modules/.bin/tsc --noEmit; then echo "ok typecheck"; OK=$((OK + 1)); else echo "erro typecheck"; FALHOU=$((FALHOU + 1)); fi
  if node_modules/.bin/eslint .; then echo "ok lint"; OK=$((OK + 1)); else echo "erro lint"; FALHOU=$((FALHOU + 1)); fi
  if [ "${BETA_COM_BUILD:-0}" = 1 ]; then
    if node_modules/.bin/next build; then echo "ok build"; OK=$((OK + 1)); else echo "erro build"; FALHOU=$((FALHOU + 1)); fi
  else
    echo "pulado: next build (BETA_COM_BUILD=1 para rodar)"; PULADO=$((PULADO + 1))
  fi
else
  echo "pulado: typecheck, lint e build (sem node_modules; rode 'yarn install' em apps/estacao)"; PULADO=$((PULADO + 1))
fi

echo "RESUMO ok=$OK falhou=$FALHOU pulado=$PULADO"
[ "$FALHOU" = 0 ] || { echo "erro: site da Estação com $FALHOU falha(s)"; exit 1; }
echo "estacao-site: ok"
