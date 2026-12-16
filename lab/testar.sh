#!/bin/sh
# Verificação curta do laboratório para `make test-lab` (sem rede, sem benchmark).
set -eu
cd "$(dirname "$0")"
sh ./verificar.sh
