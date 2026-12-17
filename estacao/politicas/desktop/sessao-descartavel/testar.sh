#!/bin/sh
# Teste curto da sessao descartavel do aluno (edicao Escolar). POSIX sh, sem rede, sem Docker por padrao.
#   BETA_COM_DOCKER=1  roda tambem a prova em conteiner com systemd (logout, duas sessoes, reinicio; professor persiste).
# O mesmo teste estatico roda dentro de estacao/politicas/testar.sh.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
POL=$(cd "$AQUI/../.." && pwd)
sh -n "$AQUI/libexec/aluno-home"
python3 "$POL/testes/validar_escolar.py" "$POL"
[ "${BETA_COM_DOCKER:-0}" = 1 ] || { echo "sessao descartavel: conteiner pulado (BETA_COM_DOCKER=1 para rodar)"; exit 0; }
bash "$POL/testes/test_sessao_descartavel.sh"
