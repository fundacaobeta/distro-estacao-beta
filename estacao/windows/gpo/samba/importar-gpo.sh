#!/bin/sh
# Cria (se faltar) uma GPO no Samba AD / UCS e carrega nela as politicas dos arquivos LGPO text.
# Uso: sh importar-gpo.sh NOME_DA_GPO ARQUIVO.txt [ARQUIVO.txt ...]
# Variaveis:
#   BETA_SAMBA_URL   URL LDB do DC (padrao: ldap://localhost). Rode no DC, como root.
#   BETA_GPO_VINCULO DN do container para vincular a GPO (opcional; ex.: OU=Estacoes,DC=...)
#   BETA_DRY_RUN=1   so mostra os comandos
# Pre-requisito: o Samba precisa ser 4.x com "samba-tool gpo load" (confira "samba-tool gpo --help").
# Referencia: https://www.samba.org/samba/docs/current/man-html/samba-tool.8.html
# No UCS, a administracao grafica das GPOs usa o RSAT em uma maquina Windows; este script
# cobre a carga por codigo. Nao e idempotente para a criacao: se a GPO ja existir, ele a reutiliza.
set -eu
[ "$#" -ge 2 ] || { echo "uso: $0 NOME_DA_GPO ARQ.txt [ARQ.txt...]" >&2; exit 2; }
NOME=$1; shift
URL=${BETA_SAMBA_URL:-ldap://localhost}
AQUI=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

run() { if [ "${BETA_DRY_RUN:-0}" = 1 ]; then echo "+ $*"; else "$@"; fi; }

python3 "$AQUI/../lgpo.py" samba-json "$@" > "$TMP"

if [ "${BETA_DRY_RUN:-0}" = 1 ]; then
  echo "+ samba-tool gpo create '$NOME' -H $URL   (se ainda nao existir)"
  GUID='{GUID-DA-GPO}'
else
  GUID=$(samba-tool gpo listall -H "$URL" 2>/dev/null | awk -v n="$NOME" '
    /^GPO[ ]+:/ {g=$3} /^display name[ ]+:/ {sub(/^display name[ ]+: /,""); if ($0==n) print g}' | head -n1)
  if [ -z "$GUID" ]; then
    GUID=$(samba-tool gpo create "$NOME" -H "$URL" | sed -n 's/.*\({[0-9A-Fa-f-]*}\).*/\1/p' | head -n1)
  fi
  [ -n "$GUID" ] || { echo "nao consegui obter o GUID da GPO" >&2; exit 1; }
fi
run samba-tool gpo load "$GUID" --content="$TMP" --replace -H "$URL"
if [ -n "${BETA_GPO_VINCULO:-}" ]; then
  run samba-tool gpo setlink "$BETA_GPO_VINCULO" "$GUID" -H "$URL"
fi
