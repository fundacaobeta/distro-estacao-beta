#!/usr/bin/env bash
# Checagem do golden set no repositório real. Aviso não bloqueia: sai 0 mesmo com divergência de fonte.
# Com RESPONDER="comando" (ou RESPOSTAS=arquivo.jsonl) também pontua as respostas.
set -u
cd "$(dirname "$0")/../../.." || exit 1
PY=.venv/bin/python
[ -x "$PY" ] || PY=python3
mkdir -p ferramentas/avaliacao/saida
rc=0
"$PY" ferramentas/avaliacao/perguntas/perguntas.py || {
  echo "AVISO: o golden set diverge das fontes (ver acima). Não bloqueia." >&2
  rc=0
}
if [ -n "${RESPONDER:-}" ]; then
  "$PY" ferramentas/avaliacao/perguntas/perguntas.py --responder "$RESPONDER" || true
elif [ -n "${RESPOSTAS:-}" ]; then
  "$PY" ferramentas/avaliacao/perguntas/perguntas.py --respostas "$RESPOSTAS" || true
fi
exit "$rc"
