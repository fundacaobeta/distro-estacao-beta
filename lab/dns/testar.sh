#!/bin/sh
# Verificação curta do laboratório de DNS para `make test-lab` (sem Docker, sem rede).
set -eu
cd "$(dirname "$0")"
for f in dns/*.sh; do bash -n "$f"; done
python3 -m py_compile dns/gen-data.py observabilidade/gen-logs.py observabilidade/push-loki.py
test -s dns/MANIFESTO-LISTAS.txt
echo "lab/dns: ok"
