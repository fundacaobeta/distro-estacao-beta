#!/bin/sh
# Uso: sh ci/areas-alteradas.sh [BASE]
# Lista as áreas do monorepo alteradas entre BASE (padrão: origin/main) e HEAD,
# para o CI rodar só os testes necessários. Mudança em ci/ ou no Makefile roda tudo.
set -eu
BASE=${1:-origin/main}
cd "$(dirname "$0")/.."
if ! git rev-parse --verify -q "$BASE" >/dev/null; then
  echo "docs config ferramentas estacao alicerce lab pesquisa apps"; exit 0
fi
git diff --name-only "$BASE"...HEAD | awk -F/ '
  $1=="ci" || $1=="Makefile" {todas=1}
  $1=="docs"||$1=="config"||$1=="ferramentas"||$1=="estacao"||$1=="alicerce"||$1=="lab"||$1=="pesquisa"||$1=="apps" {a[$1]=1}
  $1=="AGENTS.md"||$1=="README.md" {a["docs"]=1}
  END {
    if (todas) {print "docs config ferramentas estacao alicerce lab pesquisa apps"; exit}
    s=""; for (k in a) s=s k " "; print s
  }'
