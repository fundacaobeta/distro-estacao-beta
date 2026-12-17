#!/bin/sh
# Teste curto da bancada x86 para `make test-lab`: sem rede, sem Docker, sem root, sem alterar o sistema.
#   - sintaxe de todos os scripts (bash -n; sh -n no que e POSIX) e py_compile dos .py;
#   - esquema beta.bancada/v1: exemplos validos e invalidos, privacidade, constantes x JSON Schema;
#   - bibliotecas, cabecalho dos modulos, preparar.sh e coletar-relatorio.sh em pasta temporaria.
# BETA_COM_DOCKER=1 roda tambem testes/docker/rodar.sh (logica de preparar, 01 e 03 num conteiner Debian 13).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
for f in "$AQUI"/preparar.sh "$AQUI"/coletar-relatorio.sh "$AQUI"/lib/*.sh "$AQUI"/modulos/*.sh "$AQUI"/testes/docker/*.sh; do
  bash -n "$f" || { echo "FALHA sintaxe: $f" >&2; exit 1; }
done
sh -n "$0"
for f in "$AQUI"/*.py "$AQUI"/lib/*.py "$AQUI"/testes/*.py; do
  python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "$f" || { echo "FALHA py: $f" >&2; exit 1; }
done
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s "$AQUI/testes" -q
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then sh "$AQUI/testes/docker/rodar.sh"; else echo "testes em conteiner pulados (BETA_COM_DOCKER=1 para rodar)"; fi

# Caminho de instalacao Debian + politicas da Beta (estatico; a VM roda a parte)
sh "$(dirname "$0")/instalar-debian/testar.sh"
