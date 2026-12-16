#!/bin/sh
# Testes curtos da area estacao/windows. Sem rede, sem Docker (so Python 3 padrao).
# Verificacao PowerShell (sintaxe, PSScriptAnalyzer e funcoes puras) precisa de rede na 1a vez:
#   BETA_WIN_PWSH=1 sh estacao/windows/testar.sh
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
cd "$AQUI"
python3 -m unittest discover -s tests -p 'test_*.py'
sh -n gpo/samba/importar-gpo.sh
sh -n tests/pwsh.sh
if [ "${BETA_WIN_PWSH:-0}" = 1 ]; then
  sh tests/pwsh.sh
else
  echo "(pulado) checagem PowerShell: use BETA_WIN_PWSH=1"
fi
