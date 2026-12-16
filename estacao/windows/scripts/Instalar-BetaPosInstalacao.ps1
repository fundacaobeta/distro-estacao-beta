<#
.SYNOPSIS
  Pos-instalacao da Estacao Beta no Windows 10 e 11: BETA Agente, navegador, ArtCraft e fontes.
.DESCRIPTION
  Idempotente: pode rodar quantas vezes precisar. Cada pacote so e instalado se faltar.
  Le o catalogo do tenant (catalogo.json em -ConfigDir), baixa por HTTPS, confere o SHA-256 e instala.
  Nao carrega binario nem endereco proprio: tudo vem do catalogo, que fica no repositorio do tenant.
  Windows 7 e XP (nivel isolado) nao usam este script: veja gpo\legado\aplicar-isolado.cmd.
.PARAMETER ConfigDir   Pasta com catalogo.json (copiada da midia ou do repositorio do tenant).
.PARAMETER Cache       Pasta de download. Padrao: %ProgramData%\EstacaoBeta\cache.
.PARAMETER Ids         Instala so estes ids do catalogo. Padrao: todos.
.PARAMETER RemoverTarefaAoConcluir  Remove a tarefa agendada EstacaoBeta\PosInstalacao se tudo deu certo.
.PARAMETER Log         Arquivo de log. Padrao: %ProgramData%\EstacaoBeta\posinstalacao.log.
.EXAMPLE
  .\Instalar-BetaPosInstalacao.ps1 -ConfigDir C:\EstacaoBeta\config -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ConfigDir,
    [string]$Cache,
    [string[]]$Ids,
    [switch]$RemoverTarefaAoConcluir,
    [string]$Log
)
$ErrorActionPreference = 'Stop'
$dados = if ($env:ProgramData) { $env:ProgramData } else { [IO.Path]::GetTempPath() }
if (-not $Cache) { $Cache = Join-Path $dados 'EstacaoBeta\cache' }
if (-not $Log) { $Log = Join-Path $dados 'EstacaoBeta\posinstalacao.log' }
New-Item -ItemType Directory -Force -Path (Split-Path $Log) | Out-Null
function Escreve([string]$m) { $l = '{0:s} {1}' -f (Get-Date), $m; Add-Content -LiteralPath $Log -Value $l; Write-Verbose $l }

Import-Module (Join-Path $PSScriptRoot 'BetaWin.psm1') -Force

$nivel = Get-BetaNivelSuporte -Versao ([Environment]::OSVersion.Version)
Escreve "Sistema: $($nivel.Nome), nivel $($nivel.Nivel)"
if ($nivel.Nivel -ne 'completo') {
    throw "Este script e do nivel completo (Windows 10 e 11). Nivel detectado: $($nivel.Nivel)."
}

$arqCatalogo = Join-Path $ConfigDir 'catalogo.json'
$pacotes = ConvertFrom-BetaCatalogo -Json (Get-Content -LiteralPath $arqCatalogo -Raw -Encoding UTF8)
if ($Ids) { $pacotes = @($pacotes | Where-Object { $_.id -in $Ids }) }

$instalados = @(Get-BetaProgramaInstalado)
$falhas = 0
foreach ($p in $pacotes) {
    try {
        $r = Install-BetaPacote -Pacote $p -Cache $Cache -Instalados $instalados
        Escreve "$($p.id): $r"
    } catch {
        $falhas++
        Escreve "$($p.id): FALHOU - $($_.Exception.Message)"
    }
}
if ($falhas -eq 0 -and $RemoverTarefaAoConcluir -and -not $WhatIfPreference) {
    schtasks.exe /Delete /F /TN 'EstacaoBeta\PosInstalacao' | Out-Null
    Escreve 'tarefa agendada removida'
}
if ($falhas -gt 0) { exit 1 }
