<#
.SYNOPSIS
  Aplica as politicas LGPO text (e o modelo de seguranca) na politica LOCAL da maquina.
.DESCRIPTION
  Serve para maquina fora do dominio, para maquina de referencia (de onde se exporta o backup
  de GPO) e para teste em VM. No dominio, a GPO vem do AD ou do UCS.
  LGPO.exe NAO fica no repositorio: baixe do Microsoft Security Compliance Toolkit
  (https://www.microsoft.com/en-us/download/details.aspx?id=55319) e informe o caminho.
.PARAMETER LgpoExe     Caminho do LGPO.exe.
.PARAMETER Politicas   Arquivos LGPO text (.txt) a aplicar. Padrao: todos de gpo\lgpo.
.PARAMETER ModeloSeguranca Modelo de seguranca (.inf). Padrao: gpo\seguranca\contas-locais.inf.
.PARAMETER ExportarBackup  Pasta onde salvar um backup de GPO da politica local (LGPO /b),
                           para importar no AD com Import-GPO.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$LgpoExe,
    [string[]]$Politicas,
    [string]$ModeloSeguranca,
    [string]$ExportarBackup
)
$ErrorActionPreference = 'Stop'
$raiz = $PSScriptRoot
if (-not (Test-Path -LiteralPath $LgpoExe)) { throw "LGPO.exe nao encontrado: $LgpoExe" }
if (-not $Politicas) { $Politicas = Get-ChildItem -LiteralPath (Join-Path $raiz 'lgpo') -Filter *.txt | ForEach-Object FullName }
if (-not $ModeloSeguranca) { $ModeloSeguranca = Join-Path $raiz 'seguranca/contas-locais.inf' }

foreach ($arq in $Politicas) {
    if ($PSCmdlet.ShouldProcess($arq, 'LGPO /t')) {
        & $LgpoExe /t $arq
        if ($LASTEXITCODE -ne 0) { throw "LGPO falhou em $arq (codigo $LASTEXITCODE)" }
    }
}
if (Test-Path -LiteralPath $ModeloSeguranca) {
    if ($PSCmdlet.ShouldProcess($ModeloSeguranca, 'LGPO /s')) {
        & $LgpoExe /s $ModeloSeguranca
        if ($LASTEXITCODE -ne 0) { throw "LGPO falhou no modelo de seguranca (codigo $LASTEXITCODE)" }
    }
}
if ($ExportarBackup) {
    New-Item -ItemType Directory -Force -Path $ExportarBackup | Out-Null
    if ($PSCmdlet.ShouldProcess($ExportarBackup, 'LGPO /b')) {
        & $LgpoExe /b $ExportarBackup /n 'Beta-Estacao-Windows'
        if ($LASTEXITCODE -ne 0) { throw "LGPO /b falhou (codigo $LASTEXITCODE)" }
    }
}
