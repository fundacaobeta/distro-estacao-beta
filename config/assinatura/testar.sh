#!/bin/sh
# Testes da assinatura para `make test-config`. Sem rede e sem Docker.
# Precisa de: Python com as dependencias de config/ferramentas/requirements.txt, e do
# `minisign` no PATH (ou em BETA_BIN). Sem minisign, os testes de ponta a ponta sao pulados
# (e o script avisa); com BETA_EXIGIR_FERRAMENTAS=1 a falta vira erro.
set -eu
RAIZ=$(cd "$(dirname "$0")/../.." && pwd)
PY=${PY:-}
if [ -z "$PY" ]; then
  if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
fi
[ -z "${BETA_BIN:-}" ] || PATH="$BETA_BIN:$PATH"
export PATH BETA_PYTHON="$PY"
if ! "$PY" -c 'import yaml, jsonschema' 2>/dev/null; then
  echo "assinatura: faltam dependencias. Rode: python3 -m venv .venv && .venv/bin/pip install -r config/ferramentas/requirements.txt" >&2
  exit 1
fi
for f in minisign age sops; do
  if ! command -v "$f" >/dev/null 2>&1; then
    if [ "${BETA_EXIGIR_FERRAMENTAS:-0}" = 1 ]; then echo "assinatura: falta o programa $f" >&2; exit 1; fi
    echo "assinatura: AVISO: $f nao encontrado; testes que dependem dele serao pulados" >&2
  fi
done
cd "$RAIZ/config/assinatura"
"$PY" -m unittest discover -s tests -q
sh -n assinar.sh && sh -n puxar.sh && sh -n segredos/segredos.sh
echo "assinatura: ok"
