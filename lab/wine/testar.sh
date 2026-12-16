#!/bin/sh
# Verificação curta do laboratório Wine para `make test-lab` (sem Docker, sem rede).
set -eu
cd "$(dirname "$0")"
sh ./verificar.sh
