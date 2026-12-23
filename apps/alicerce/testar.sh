#!/bin/sh
# Uso: sh apps/alicerce/testar.sh   (ou: make test-apps)
# Testes do site do BETA Alicerce, sem rede. Sempre roda o sync e os testes de node (não dependem do Next).
# Com node_modules instalado, roda também a checagem de tipos e o lint; sem ele, avisa "pulado".
set -eu
cd "$(dirname "$0")"

if ! command -v node >/dev/null 2>&1; then
  echo "pulado: node ausente, os testes do site do Alicerce não rodaram"
  exit 0
fi

node scripts/sync-content.mjs
echo "ok sync: content/docs, content/produto, lib/alicerce-data.json e lib/versao.json gerados"

node --test --test-concurrency=1 "test/*.test.mjs"
echo "ok testes de conteúdo e de código"

if [ -x node_modules/.bin/tsc ] && [ -x node_modules/.bin/eslint ]; then
  [ -d .source ] || node_modules/.bin/fumadocs-mdx >/dev/null
  node_modules/.bin/tsc --noEmit
  echo "ok tipos (tsc --noEmit)"
  node_modules/.bin/eslint . --max-warnings 0
  echo "ok lint (eslint)"
else
  echo "pulado: node_modules ausente, tipos e lint não rodaram (rode yarn install em apps/alicerce)"
fi
echo "alicerce-site: ok"
