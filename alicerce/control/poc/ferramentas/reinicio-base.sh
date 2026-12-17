#!/bin/sh
# Reinício coletivo com 2.000 agentes no servidor e no MySQL como estão (ESTUDO.md §16.2). Roda em sequência e grava resultados/reinicio-*.txt.
# Pré-requisito: fleet/subir-semee.sh no ar. Leva cerca de 40 minutos. Uso: reinicio-base.sh [N]
set -eu
cd "$(dirname "$0")/.."
N=${1:-2000}
m() { python3 ferramentas/medir-reinicio.py "$@" >/dev/null; echo "$(date +%H:%M:%S) fim $2 $3"; }
m segunda $N base-$N-segunda
m servidor $N base-$N-servidor
m segunda $N base-$N-semchaves --sem-chaves
