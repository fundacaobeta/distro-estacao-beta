#!/bin/sh
# Testes de capturar-hardware (sem rede e sem Docker por padrao).
# Com BETA_COM_DOCKER=1 roda tambem os testes em PowerShell 7 no conteiner e o PSScriptAnalyzer.
set -eu
cd "$(dirname "$0")"
AQUI=$(pwd)
RAIZ=$(cd ../../.. && pwd)

hash_arquivo() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

echo "-- script so com ASCII (Windows PowerShell 5.1 le arquivo sem BOM como ANSI)"
if LC_ALL=C grep -n '[^ -~	]' capturar-hardware.ps1 | grep -v '^[0-9]*:$' | head -1 | grep -q .; then
  echo "FALHA: capturar-hardware.ps1 tem caractere fora de ASCII" >&2; exit 1
fi

echo "-- hash publicado"
H=$(hash_arquivo capturar-hardware.ps1)
[ "$(cut -d' ' -f1 capturar-hardware.ps1.sha256)" = "$H" ] || { echo "FALHA: capturar-hardware.ps1.sha256 desatualizado (esperado $H)" >&2; exit 1; }
grep -q "$H" COMANDO.md || { echo "FALHA: COMANDO.md sem o hash atual $H" >&2; exit 1; }

echo "-- esquema e exemplos"
PY=python3
[ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python"
rc=0
"$PY" testes/validar.py testes/exemplos/*.json || rc=$?
case $rc in
  0) ;;
  2) echo "(aviso) sem o pacote jsonschema: so campos obrigatorios foram conferidos" ;;
  *) exit 1 ;;
esac

echo "-- exemplos sem MAC, IP ou serie"
if grep -Eq '([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}|[0-9]{1,3}(\.[0-9]{1,3}){3}[^0-9.]' testes/exemplos/*.json; then
  echo "FALHA: exemplo com MAC ou IP" >&2; exit 1
fi

if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  echo "-- conteiner PowerShell 7 (testes + PSScriptAnalyzer)"
  SAIDA=$(mktemp -d)
  chmod 777 "$SAIDA"
  docker run --rm --name beta-capturar-hardware-teste -e DOTNET_EnableWriteXorExecute=0 \
    -v "$AQUI":/w:ro -v "$SAIDA":/out mcr.microsoft.com/powershell:lts-ubuntu-22.04 \
    pwsh -NoProfile -Command '& /w/testes/testes.ps1 -Pasta /out; if ($LASTEXITCODE) { exit $LASTEXITCODE }; & /w/testes/analisar.ps1'
  "$PY" testes/validar.py "$SAIDA"/parcial.json "$SAIDA"/execucao-real-parcial.json "$SAIDA"/sintetico-*.json
  echo "(a pasta temporaria $SAIDA pode ser removida a mao)"
fi
echo "ok: capturar-hardware"
