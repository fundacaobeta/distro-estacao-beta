#!/bin/sh
# Testes unitarios da extensao (node:test, sem rede). Uso: sh alicerce/extensao-navegador/testar.sh
# O teste de integracao com Chromium esta em teste-integracao/rodar.sh (usa Docker; nao roda no make test).
set -eu
cd "$(dirname "$0")"
command -v node >/dev/null 2>&1 || { echo "node nao encontrado (>= 20)"; exit 1; }
node --test test/*.test.js
node -e "JSON.parse(require('fs').readFileSync('manifest.json','utf8')); JSON.parse(require('fs').readFileSync('politica.schema.json','utf8')); console.log('manifest e schema: JSON valido')"
