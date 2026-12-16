# Estacao Beta - Kit Windows - funcoes do pos-instalacao.
# Funcoes "puras" (sem efeito no sistema) ficam testaveis em qualquer sistema com PowerShell 7.
# As que mexem na maquina estao marcadas e so rodam em Windows.
Set-StrictMode -Version Latest

function Get-BetaNivelSuporte {
    <#
    .SYNOPSIS  Classifica a versao do Windows no nivel do kit (pura).
    .OUTPUTS   Objeto com Nome, Nivel (completo, isolado, nao-suportado) e Agente (BETA Agente permitido).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][version]$Versao)
    if ($Versao.Major -eq 10 -and $Versao.Build -ge 22000) {
        return [pscustomobject]@{ Nome = 'Windows 11'; Nivel = 'completo'; Agente = $true }
    }
    if ($Versao.Major -eq 10 -and $Versao.Build -ge 10240) {
        return [pscustomobject]@{ Nome = 'Windows 10'; Nivel = 'completo'; Agente = $true }
    }
    if ($Versao.Major -eq 6 -and $Versao.Minor -eq 1) {
        return [pscustomobject]@{ Nome = 'Windows 7'; Nivel = 'isolado'; Agente = $true }
    }
    if ($Versao.Major -eq 5 -and $Versao.Minor -ge 1) {
        return [pscustomobject]@{ Nome = 'Windows XP'; Nivel = 'isolado'; Agente = $false }
    }
    [pscustomobject]@{ Nome = "Windows $Versao"; Nivel = 'nao-suportado'; Agente = $false }
}

function ConvertFrom-BetaCatalogo {
    <#
    .SYNOPSIS  Le e valida o catalogo de pacotes (JSON) do tenant (pura).
    .DESCRIPTION
      Cada item exige: id, tipo (msi, exe, fonte), url https, sha256 (64 hex), nomeExibicao.
      Opcionais: argumentos, versaoMinima. URL que nao seja https ou hash invalido falha.
      O catalogo traz so enderecos e hashes. Nunca o binario.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Json)
    $dados = $Json | ConvertFrom-Json
    $itens = @($dados.pacotes)
    if ($itens.Count -eq 0) { throw 'catalogo sem pacotes' }
    $ids = @{}
    foreach ($p in $itens) {
        foreach ($campo in 'id', 'tipo', 'url', 'sha256', 'nomeExibicao') {
            if (-not $p.PSObject.Properties[$campo] -or [string]::IsNullOrWhiteSpace([string]$p.$campo)) {
                throw "pacote sem o campo '$campo'"
            }
        }
        if ($ids.ContainsKey($p.id)) { throw "id repetido: $($p.id)" }
        $ids[$p.id] = $true
        if ($p.tipo -notin 'msi', 'exe', 'fonte') { throw "tipo invalido em $($p.id): $($p.tipo)" }
        if ($p.url -notmatch '^https://[^/\s]+/') { throw "url de $($p.id) precisa ser https" }
        if ($p.sha256 -notmatch '^[0-9a-fA-F]{64}$') { throw "sha256 invalido em $($p.id)" }
        if ($p.sha256 -match '^0{64}$') { throw "sha256 de exemplo em $($p.id): preencha com o hash real" }
        if (([uri]$p.url).Host -match '\.invalid$') { throw "url de exemplo em $($p.id): preencha com a origem oficial" }
    }
    $itens
}

function Test-BetaJaInstalado {
    <#
    .SYNOPSIS  Diz se um programa consta na lista de instalados, com versao minima opcional (pura).
    .PARAMETER Instalados  Objetos com DisplayName e DisplayVersion (ver Get-BetaProgramaInstalado).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Instalados,
        [Parameter(Mandatory)][string]$Nome,
        [string]$VersaoMinima
    )
    foreach ($i in $Instalados) {
        if ($i.DisplayName -and $i.DisplayName -like $Nome) {
            if (-not $VersaoMinima) { return $true }
            $v = $null
            if ([version]::TryParse([string]$i.DisplayVersion, [ref]$v) -and $v -ge [version]$VersaoMinima) { return $true }
        }
    }
    $false
}

function Test-BetaSha256 {
    <# .SYNOPSIS  Confere o SHA-256 de um arquivo. Devolve $true ou $false. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Caminho, [Parameter(Mandatory)][string]$Esperado)
    if (-not (Test-Path -LiteralPath $Caminho)) { return $false }
    (Get-FileHash -LiteralPath $Caminho -Algorithm SHA256).Hash -eq $Esperado.ToUpperInvariant()
}

function Get-BetaProgramaInstalado {
    <# .SYNOPSIS  (Windows) Lista programas dos hives de desinstalacao 64 e 32 bits. #>
    [CmdletBinding()] param()
    $chaves = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
              'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty -Path $chaves -ErrorAction SilentlyContinue |
        Where-Object { $_.PSObject.Properties['DisplayName'] } |
        Select-Object DisplayName, DisplayVersion
}

function Save-BetaPacote {
    <#
    .SYNOPSIS  Baixa o pacote para a pasta de cache e confere o hash. Apaga o arquivo se o hash falhar.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)]$Pacote, [Parameter(Mandatory)][string]$Cache)
    New-Item -ItemType Directory -Force -Path $Cache | Out-Null
    $nome = [IO.Path]::GetFileName(([uri]$Pacote.url).AbsolutePath)
    if (-not $nome) { $nome = $Pacote.id }
    $destino = Join-Path $Cache $nome
    if (Test-BetaSha256 -Caminho $destino -Esperado $Pacote.sha256) { return $destino }
    if ($PSCmdlet.ShouldProcess($Pacote.url, 'baixar')) {
        Invoke-WebRequest -Uri $Pacote.url -OutFile $destino -UseBasicParsing
        if (-not (Test-BetaSha256 -Caminho $destino -Esperado $Pacote.sha256)) {
            Remove-Item -LiteralPath $destino -Force
            throw "sha256 nao confere para $($Pacote.id); arquivo descartado"
        }
    }
    $destino
}

function Install-BetaPacote {
    <#
    .SYNOPSIS  (Windows) Instala um pacote do catalogo se ainda nao estiver instalado. Idempotente.
    .OUTPUTS   'ja-instalado', 'instalado' ou 'simulado'.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)]$Pacote, [Parameter(Mandatory)][string]$Cache, [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Instalados)
    $min = if ($Pacote.PSObject.Properties['versaoMinima']) { $Pacote.versaoMinima } else { $null }
    if ($Pacote.tipo -ne 'fonte' -and (Test-BetaJaInstalado -Instalados $Instalados -Nome $Pacote.nomeExibicao -VersaoMinima $min)) {
        return 'ja-instalado'
    }
    if ($Pacote.tipo -eq 'fonte') {
        $fonteDestino = Join-Path $env:WINDIR ('Fonts\' + [IO.Path]::GetFileName(([uri]$Pacote.url).AbsolutePath))
        if (Test-Path -LiteralPath $fonteDestino) { return 'ja-instalado' }
    }
    if (-not $PSCmdlet.ShouldProcess($Pacote.id, 'instalar')) { return 'simulado' }
    $arq = Save-BetaPacote -Pacote $Pacote -Cache $Cache
    $argumentos = if ($Pacote.PSObject.Properties['argumentos']) { [string]$Pacote.argumentos } else { '' }
    switch ($Pacote.tipo) {
        'msi' {
            $p = Start-Process msiexec.exe -ArgumentList ('/i "{0}" /qn /norestart {1}' -f $arq, $argumentos) -Wait -PassThru
        }
        'exe' {
            $p = Start-Process -FilePath $arq -ArgumentList $argumentos -Wait -PassThru
        }
        'fonte' {
            Copy-Item -LiteralPath $arq -Destination $fonteDestino -Force
            $reg = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
            New-ItemProperty -Path $reg -Name ([IO.Path]::GetFileNameWithoutExtension($arq) + ' (TrueType)') `
                -Value ([IO.Path]::GetFileName($arq)) -PropertyType String -Force | Out-Null
            return 'instalado'
        }
    }
    if ($p.ExitCode -notin 0, 3010) { throw "instalacao de $($Pacote.id) falhou (codigo $($p.ExitCode))" }
    'instalado'
}

Export-ModuleMember -Function Get-BetaNivelSuporte, ConvertFrom-BetaCatalogo, Test-BetaJaInstalado,
    Test-BetaSha256, Get-BetaProgramaInstalado, Save-BetaPacote, Install-BetaPacote
