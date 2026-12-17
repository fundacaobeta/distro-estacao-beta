#!/bin/sh
# Analisa a sintaxe dos .ps1/.psm1 do kit, roda o PSScriptAnalyzer e os testes das funcoes puras.
# Usa o pwsh local, se houver; senao um contêiner mcr.microsoft.com/powershell (precisa de rede
# na 1a vez, para baixar a imagem e o modulo PSScriptAnalyzer). Por isso NAO roda no `make test`
# padrao: use BETA_WIN_PWSH=1 sh estacao/windows/testar.sh  ou  sh estacao/windows/tests/pwsh.sh
# Variaveis: BETA_WIN_PWSH_IMAGEM (padrao mcr.microsoft.com/powershell:lts-ubuntu-22.04),
#            BETA_WIN_PWSH_PLATAFORMA (opcional, ex.: linux/amd64).
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
IMAGEM=${BETA_WIN_PWSH_IMAGEM:-mcr.microsoft.com/powershell:lts-ubuntu-22.04}

# CA11 estacao/kit-windows [conteiner]
CMD='
$ErrorActionPreference = "Stop"
$bad = 0
foreach ($f in Get-ChildItem /kit -Recurse -Include *.ps1,*.psm1) {
  $t=$null;$e=$null
  [System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$t,[ref]$e) | Out-Null
  if ($e.Count) { $bad++; $e | ForEach-Object { "SINTAXE $($f.Name): $($_.Message)" } } else { "sintaxe ok $($f.Name)" }
}
if ($bad) { exit 1 }
if (-not (Get-Module -ListAvailable PSScriptAnalyzer)) { Install-Module PSScriptAnalyzer -Scope CurrentUser -Force -Repository PSGallery }
$r = Invoke-ScriptAnalyzer -Path /kit -Recurse -Severity Error,Warning -ExcludeRule PSAvoidUsingWriteHost
$r | Format-Table RuleName,Severity,ScriptName,Line,Message -AutoSize -Wrap | Out-String -Width 200
if (@($r | Where-Object Severity -eq "Error").Count) { exit 1 }
& /kit/tests/Testar-Funcoes.ps1
'

if command -v pwsh >/dev/null 2>&1; then
  exec pwsh -NoProfile -Command "$(printf '%s' "$CMD" | sed "s#/kit#$AQUI#g")"
fi

command -v docker >/dev/null 2>&1 || { echo "sem pwsh e sem docker: pulando a checagem PowerShell" >&2; exit 0; }
NOME="kitwin-pwsh-$$"
PLAT=${BETA_WIN_PWSH_PLATAFORMA:+--platform $BETA_WIN_PWSH_PLATAFORMA}
# shellcheck disable=SC2086
docker run --rm --name "$NOME" $PLAT -v "$AQUI:/kit:ro" "$IMAGEM" pwsh -NoProfile -Command "$CMD"
