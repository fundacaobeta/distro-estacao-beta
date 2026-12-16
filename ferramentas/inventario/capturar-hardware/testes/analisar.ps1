# PSScriptAnalyzer sobre capturar-hardware.ps1 (precisa de rede para baixar o modulo; so no conteiner de teste).
param([string]$Arquivo = '/w/capturar-hardware.ps1')
$ErrorActionPreference = 'Stop'
if (-not (Get-Module -ListAvailable PSScriptAnalyzer)) {
    Install-Module PSScriptAnalyzer -Scope CurrentUser -Force -Repository PSGallery
}
Import-Module PSScriptAnalyzer
$r = @(Invoke-ScriptAnalyzer -Path $Arquivo -Severity Error, Warning -ExcludeRule PSAvoidUsingWriteHost, PSUseShouldProcessForStateChangingFunctions, PSUseSingularNouns)
$r | Format-Table RuleName, Severity, Line, Message -AutoSize -Wrap | Out-String -Width 200 | Write-Host
$erros = @($r | Where-Object { $_.Severity -eq 'Error' }).Count
Write-Host ("PSScriptAnalyzer: {0} erro(s), {1} aviso(s)" -f $erros, ($r.Count - $erros))
if ($erros -gt 0) { exit 1 }
