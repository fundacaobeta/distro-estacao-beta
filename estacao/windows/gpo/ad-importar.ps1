<#
.SYNOPSIS
  Importa o backup de GPO (gerado por aplicar-local.ps1 -ExportarBackup) no AD da prefeitura,
  em maquina com RSAT (modulo GroupPolicy). Tambem importa a politica do AppLocker em auditoria.
.PARAMETER Backup       Pasta do backup de GPO.
.PARAMETER NomeGpo      Nome da GPO de destino (criada se faltar).
.PARAMETER Vinculo      DN da OU a vincular (opcional).
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Backup,
    [Parameter(Mandatory)][string]$NomeGpo,
    [string]$Vinculo
)
$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy
if ($PSCmdlet.ShouldProcess($NomeGpo, 'Import-GPO')) {
    Import-GPO -BackupGpoName 'Beta-Estacao-Windows' -Path $Backup -TargetName $NomeGpo -CreateIfNeeded | Out-Null
    if ($Vinculo) { New-GPLink -Name $NomeGpo -Target $Vinculo -ErrorAction SilentlyContinue | Out-Null }
}
