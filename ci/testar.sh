#!/bin/sh
# Uso: sh ci/testar.sh <area>
# Roda a verificação de uma área do monorepo. Script portável (POSIX sh), usado
# localmente pelo Makefile e pelo CI de qualquer forja (GitHub Actions, Forgejo).
# Uma área sem testes ainda é registrada como "sem testes" e não falha.
#
# A saída de cada comando continua na tela, em tempo real, e o código de saída é mantido.
# Uma cópia da saída vai para ferramentas/avaliacao/regras/pulados.py, que grava a contagem de
# testes ok, com falha e pulados em ferramentas/avaliacao/saida/pulados.json (spec
# laboratorio/avaliacao-de-qualidade, R3). Sem python3, a contagem é omitida e o teste roda igual.
set -eu
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
cd "$RAIZ"
AREA=${1:?informe a area}

CONTADOR=ferramentas/avaliacao/regras/pulados.py
PYC=
if [ -f "$CONTADOR" ]; then
  if [ -n "${PY:-}" ]; then PYC=$PY
  elif [ -x "$RAIZ/.venv/bin/python" ]; then PYC="$RAIZ/.venv/bin/python"
  elif command -v python3 >/dev/null 2>&1; then PYC=python3
  fi
fi
TMP=
if [ -n "$PYC" ]; then
  TMP=$(mktemp -d "${TMPDIR:-/tmp}/beta-ci-testar.XXXXXX")
  trap 'rm -rf "$TMP"' EXIT INT TERM
fi

rodar() {
  echo "==> [$AREA] $*"
  if [ -z "$TMP" ]; then "$@"; return; fi
  # Pipeline: o comando roda num subshell e o seu código de saída passa por arquivo.
  { rc=0; "$@" 2>&1 || rc=$?; echo "$rc" >"$TMP/rc"; } | tee "$TMP/saida" || true
  rc=$(cat "$TMP/rc" 2>/dev/null || echo 1)
  $PYC "$CONTADOR" --registrar --area "$AREA" --comando "$*" --rc "$rc" --arquivo "$TMP/saida" ||
    echo "aviso: contagem de pulados nao gravada" >&2
  return "$rc"
}

case "$AREA" in
  docs)
    rodar python3 ferramentas/docs/validar.py
    rodar sh ferramentas/docs/testar.sh ;;
  config|ferramentas|estacao|alicerce|lab|pesquisa|apps)
    # Cada subdiretório pode ter um testar.sh próprio; rodar todos os encontrados.
    achou=0
    for t in $(find "$AREA" -name testar.sh -type f -not -path "*/node_modules/*" -not -path "ferramentas/docs/*" | sort); do
      achou=1; rodar sh "$t"
    done
    [ "$achou" = 1 ] || echo "==> [$AREA] sem testes ainda" ;;
  ci)
    # ci/testar.sh é este arquivo; só os testar.sh dos subdiretórios (ci/cadeia).
    achou=0
    for t in $(find "$AREA" -path 'ci/*/testar.sh' -type f | sort); do
      achou=1; rodar sh "$t"
    done
    [ "$achou" = 1 ] || echo "==> [$AREA] sem testes ainda" ;;
  *)
    echo "area desconhecida: $AREA" >&2; exit 2 ;;
esac
