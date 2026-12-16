#!/bin/sh
# Testes do inventário de hardware para `make test-ferramentas`.
set -eu
cd "$(dirname "$0")"
python3 -m unittest discover -s testes -q
