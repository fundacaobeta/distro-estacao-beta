<#
 Instala o BETA Agente como Windows Service. Execute como administrador.
 Parametros: -Instalacao (pasta dos binarios), -Config (agente.toml). Sem caminhos fixos de maquina.
 NAO TESTADO em Windows de verdade: so a sintaxe foi verificada (veja RESULTADOS.md).
#>
param(
  [string]$Instalacao = "$env:ProgramFiles\BetaAgente",
  [string]$Config = "$env:ProgramData\BetaAgente\agente.toml",
  [string]$Nome = "BetaAgente"
)
$ErrorActionPreference = "Stop"
$exe = Join-Path $Instalacao "beta-agente.exe"
if (-not (Test-Path $exe)) { throw "Nao achei $exe" }
if (-not (Test-Path $Config)) { throw "Nao achei $Config" }

$dados = Join-Path $env:ProgramData "BetaAgente"
New-Item -ItemType Directory -Force -Path $dados, (Join-Path $dados "entrada") | Out-Null
# Spool da extensao: usuarios comuns criam arquivos; so o servico le e apaga.
icacls (Join-Path $dados "entrada") /grant "*S-1-5-32-545:(OI)(CI)(RX,WD,AD)" | Out-Null

$bin = "`"$exe`" --servico --config `"$Config`""
if (Get-Service -Name $Nome -ErrorAction SilentlyContinue) {
  sc.exe config $Nome binPath= $bin start= auto | Out-Null
} else {
  New-Service -Name $Nome -BinaryPathName $bin -DisplayName "BETA Agente" `
    -Description "Inventario, saude e telemetria da Estacao Beta" -StartupType Automatic | Out-Null
}
# Reinicia sozinho em falha (60 s), e zera o contador de falhas depois de 1 dia
sc.exe failure $Nome reset= 86400 actions= restart/60000 | Out-Null
Start-Service -Name $Nome
Get-Service -Name $Nome
