#!/bin/sh
# Uso: sh ci/testar.sh <area>
# Roda a verificação de uma área do monorepo. Script portável (POSIX sh), usado
# localmente pelo Makefile e pelo CI de qualquer forja (GitHub Actions, Forgejo).
# Uma área sem testes ainda é registrada como "sem testes" e não falha.
set -eu
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
cd "$RAIZ"
AREA=${1:?informe a area}

rodar() { echo "==> [$AREA] $*"; "$@"; }

case "$AREA" in
  docs)
    rodar python3 ferramentas/docs/validar.py ;;
  config|ferramentas|estacao|alicerce|lab|pesquisa)
    # Cada subdiretório pode ter um testar.sh próprio; rodar todos os encontrados.
    achou=0
    for t in $(find "$AREA" -name testar.sh -type f | sort); do
      achou=1; rodar sh "$t"
    done
    [ "$achou" = 1 ] || echo "==> [$AREA] sem testes ainda" ;;
  *)
    echo "area desconhecida: $AREA" >&2; exit 2 ;;
esac
