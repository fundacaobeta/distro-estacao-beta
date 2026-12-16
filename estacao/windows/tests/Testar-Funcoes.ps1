# Testes das funcoes puras de scripts/BetaWin.psm1. Sem Pester: asserts simples, sai com 1 se algo falhar.
# Uso: pwsh -NoProfile -File Testar-Funcoes.ps1
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../scripts/BetaWin.psm1') -Force
$falhas = 0
function Confere($nome, [bool]$ok) {
    if ($ok) { Write-Host "ok   $nome" } else { Write-Host "FALHA $nome"; $script:falhas++ }
}
function Lanca($nome, [scriptblock]$bloco) {
    try { & $bloco | Out-Null; Confere $nome $false } catch { Confere $nome $true }
}

# Niveis por versao
$n = Get-BetaNivelSuporte -Versao ([version]'10.0.22631'); Confere 'Win11 completo' ($n.Nivel -eq 'completo' -and $n.Nome -eq 'Windows 11' -and $n.Agente)
$n = Get-BetaNivelSuporte -Versao ([version]'10.0.19045'); Confere 'Win10 completo' ($n.Nivel -eq 'completo' -and $n.Nome -eq 'Windows 10')
$n = Get-BetaNivelSuporte -Versao ([version]'6.1.7601');  Confere 'Win7 isolado' ($n.Nivel -eq 'isolado' -and $n.Nome -eq 'Windows 7')
$n = Get-BetaNivelSuporte -Versao ([version]'5.1.2600');  Confere 'XP isolado sem agente' ($n.Nivel -eq 'isolado' -and -not $n.Agente)
$n = Get-BetaNivelSuporte -Versao ([version]'6.3.9600');  Confere '8.1 nao suportado' ($n.Nivel -eq 'nao-suportado')

# Catalogo
$hash = ('ab' * 32)
$ok = '{"pacotes":[{"id":"a","tipo":"msi","url":"https://origem.exemplo.org/a.msi","sha256":"' + $hash + '","nomeExibicao":"A*"}]}'
Confere 'catalogo valido' ((ConvertFrom-BetaCatalogo -Json $ok).Count -eq 1)
Lanca 'catalogo http recusado' { ConvertFrom-BetaCatalogo -Json ($ok -replace 'https://', 'http://') }
Lanca 'catalogo sem sha256 recusado' { ConvertFrom-BetaCatalogo -Json ($ok -replace $hash, 'curto') }
Lanca 'catalogo hash zerado recusado' { ConvertFrom-BetaCatalogo -Json ($ok -replace $hash, ('0' * 64)) }
Lanca 'catalogo .invalid recusado' { ConvertFrom-BetaCatalogo -Json ($ok -replace 'origem.exemplo.org', 'x.invalid') }
Lanca 'catalogo tipo invalido' { ConvertFrom-BetaCatalogo -Json ($ok -replace '"msi"', '"zip"') }
Lanca 'catalogo vazio' { ConvertFrom-BetaCatalogo -Json '{"pacotes":[]}' }
$dup = '{"pacotes":[{"id":"a","tipo":"msi","url":"https://o.org/a","sha256":"' + $hash + '","nomeExibicao":"A"},{"id":"a","tipo":"msi","url":"https://o.org/b","sha256":"' + $hash + '","nomeExibicao":"B"}]}'
Lanca 'catalogo id repetido' { ConvertFrom-BetaCatalogo -Json $dup }
Lanca 'modelo de exemplo e recusado ate ser preenchido' { ConvertFrom-BetaCatalogo -Json (Get-Content -Raw (Join-Path $PSScriptRoot '../scripts/catalogo.exemplo.json')) }

# Ja instalado (idempotencia)
$inst = @([pscustomobject]@{ DisplayName = 'ArtCraft 1.2.0'; DisplayVersion = '1.2.0' }, [pscustomobject]@{ DisplayName = 'Outro'; DisplayVersion = '9.0' })
Confere 'instalado por nome' (Test-BetaJaInstalado -Instalados $inst -Nome 'ArtCraft*')
Confere 'instalado com versao minima' (Test-BetaJaInstalado -Instalados $inst -Nome 'ArtCraft*' -VersaoMinima '1.0.0')
Confere 'versao antiga reinstala' (-not (Test-BetaJaInstalado -Instalados $inst -Nome 'ArtCraft*' -VersaoMinima '2.0.0'))
Confere 'ausente' (-not (Test-BetaJaInstalado -Instalados $inst -Nome 'BETA Agente*'))
Confere 'lista vazia' (-not (Test-BetaJaInstalado -Instalados @() -Nome 'X'))

# Hash
$tmp = New-TemporaryFile
Set-Content -LiteralPath $tmp -Value 'abc' -NoNewline
$esperado = 'BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD'
Confere 'sha256 confere' (Test-BetaSha256 -Caminho $tmp -Esperado $esperado)
Confere 'sha256 minusculo' (Test-BetaSha256 -Caminho $tmp -Esperado $esperado.ToLower())
Confere 'sha256 diferente' (-not (Test-BetaSha256 -Caminho $tmp -Esperado ('0' * 64)))
Confere 'sha256 arquivo ausente' (-not (Test-BetaSha256 -Caminho "$tmp.nao-existe" -Esperado $esperado))
Remove-Item -LiteralPath $tmp -Force

if ($falhas) { Write-Host "$falhas falha(s)"; exit 1 }
Write-Host 'todos os testes passaram'
