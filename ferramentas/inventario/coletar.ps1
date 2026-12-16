<#
.SYNOPSIS
  Inventario de hardware de uma maquina Windows, esquema beta.inventario/v1.

.DESCRIPTION
  Compativel com Windows PowerShell 5.1. Sem modulos externos e, em geral, sem
  administrador. Grava <Saida>\<id_maquina>.json em UTF-8 sem BOM.
  Nao coleta nome de usuario. O hostname so entra com -IncluirHostname.

  Nivel x86-64 (v1..v4): usa IsProcessorFeaturePresent (kernel32), que le o que o
  Windows ja detectou por CPUID. Regras:
    v1: CPU de 64 bits (Win32_Processor.DataWidth = 64) e SSE2.
    v2: v1 + CMPXCHG16B (PF 14) + SSE3 (13) + SSSE3 (36) + SSE4.1 (37) + SSE4.2 (38).
        POPCNT e LAHF/SAHF nao tem PF proprio; toda CPU com SSE4.2 tem os dois.
    v3: v2 + AVX (39) + AVX2 (40). BMI1/2, FMA, F16C, LZCNT e MOVBE nao tem PF
        proprio; toda CPU com AVX2 vendida ate hoje os tem (aproximacao).
    v4: v3 + AVX-512F (41). BW/CD/DQ/VL nao tem PF proprio (aproximacao).
  Windows 7/8 pode nao reportar os PF 36 a 41: o coletor registra o aviso
  "nivel_pode_estar_subestimado_so_antigo" nesses casos.

.PARAMETER Saida
  Diretorio de saida. Padrao: variavel BETA_INVENTARIO_SAIDA ou .\inventario-saida.
  Pode ser caminho de rede (GPO) ou pendrive.

.PARAMETER IncluirHostname
  Grava o nome do computador. Padrao: nao grava.

.PARAMETER SemMac
  Nao grava os enderecos MAC (o campo fica nulo).

.PARAMETER ParaStdout
  Escreve o JSON na saida padrao em vez de gravar arquivo.

.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\coletar.ps1 -Saida \\servidor\inventario$
#>
[CmdletBinding()]
param(
    [string]$Saida = $(if ($env:BETA_INVENTARIO_SAIDA) { $env:BETA_INVENTARIO_SAIDA } else { '.\inventario-saida' }),
    [switch]$IncluirHostname,
    [switch]$SemMac,
    [switch]$ParaStdout
)

$ErrorActionPreference = 'Stop'
$VersaoColetor = '1.0.0'
$Avisos = New-Object System.Collections.ArrayList
function Add-Aviso([string]$t) { [void]$Avisos.Add($t) }

$EhWindows = ([Environment]::OSVersion.Platform -eq 'Win32NT')

# Executa um bloco; em falha registra aviso e devolve $null (a coleta continua).
function Tentar([string]$secao, [scriptblock]$bloco) {
    try { return (& $bloco) }
    catch { Add-Aviso ("falha_" + $secao); return $null }
}

function Texto-Util($v) {
    if ($null -eq $v) { return $null }
    $t = ([string]$v).Trim()
    $baixo = $t.ToLowerInvariant()
    $lixo = @('', 'to be filled by o.e.m.', 'default string', 'system serial number', 'not specified',
              'none', 'n/a', '0', 'unknown', 'not applicable', 'system product name', 'o.e.m.', 'oem',
              '123456789', '0123456789', '*')
    if ($lixo -contains $baixo) { return $null }
    return $t
}

function Cim([string]$classe, [string]$filtro) {
    if ($filtro) { return @(Get-CimInstance -ClassName $classe -Filter $filtro) }
    return @(Get-CimInstance -ClassName $classe)
}

# ---- P/Invoke (so no Windows) ----
$ApiOk = $false
if ($EhWindows) {
    try {
        if (-not ('BetaWin32' -as [type])) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class BetaWin32 {
    [DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);
    [DllImport("kernel32.dll")] public static extern bool GetFirmwareType(ref uint t);
}
"@
        }
        $ApiOk = $true
    } catch { Add-Aviso 'falha_add_type' }
}
function Pf([uint32]$n) { return [BetaWin32]::IsProcessorFeaturePresent($n) }

# ---- identificacao ----
$cs   = Tentar 'computersystem' { (Cim 'Win32_ComputerSystem')[0] }
$bios = Tentar 'bios'           { (Cim 'Win32_BIOS')[0] }
$prod = Tentar 'computersystemproduct' { (Cim 'Win32_ComputerSystemProduct')[0] }
$fabricante = if ($cs) { Texto-Util $cs.Manufacturer } else { $null }
$modelo     = if ($cs) { Texto-Util $cs.Model } else { $null }
if (-not $modelo -and $prod) { $modelo = Texto-Util $prod.Version }
$serial     = if ($bios) { Texto-Util $bios.SerialNumber } else { $null }
$uuid       = if ($prod) { Texto-Util $prod.UUID } else { $null }
if ($uuid -and $uuid -match '^[Ff]{8}-([Ff]{4}-){3}[Ff]{12}$') { $uuid = $null }
if (-not $serial) { Add-Aviso 'serial_indisponivel' }

# ---- CPU ----
$procs = Tentar 'cpu' { Cim 'Win32_Processor' }
if ($procs) { $procs = @($procs) }
$cpuModelo = $null; $cpuFab = $null; $fis = $null; $log = $null; $arq = $null; $cpu64 = $null
if ($procs -and $procs.Count -gt 0) {
    $cpuModelo = (([string]$procs[0].Name) -replace '\s+', ' ').Trim()
    $cpuFab = ([string]$procs[0].Manufacturer).Trim()
    $fis = 0; $log = 0
    foreach ($p in $procs) { $fis += [int]$p.NumberOfCores; $log += [int]$p.NumberOfLogicalProcessors }
    # Architecture: 0 x86, 5 ARM, 9 x64, 12 ARM64. DataWidth = 64 indica CPU de 64 bits
    # mesmo com Windows de 32 bits.
    switch ([int]$procs[0].Architecture) { 0 { $arq = 'x86' } 5 { $arq = 'arm' } 9 { $arq = 'x86_64' } 12 { $arq = 'aarch64' } default { $arq = $null } }
    if ($arq -eq 'x86' -and [int]$procs[0].DataWidth -eq 64) { $arq = 'x86_64' }
    $cpu64 = ([int]$procs[0].DataWidth -eq 64)
}
$nivel = $null; $metodo = 'indisponivel'
$f = @{ v1 = $null; v2 = $null; v3 = $null; v4 = $null }
if ($arq -eq 'x86_64' -or $arq -eq 'x86') {
    if ($cpu64 -eq $false) {
        $nivel = 0; $metodo = 'IsProcessorFeaturePresent'
        $f = @{ v1 = $false; v2 = $false; v3 = $false; v4 = $false }
    }
    elseif ($ApiOk) {
        $r = Tentar 'nivel_cpu' {
            $v1 = [bool](Pf 10)
            $v2 = $v1 -and (Pf 14) -and (Pf 13) -and (Pf 36) -and (Pf 37) -and (Pf 38)
            $v3 = $v2 -and (Pf 39) -and (Pf 40)
            $v4 = $v3 -and (Pf 41)
            @{ v1 = [bool]$v1; v2 = [bool]$v2; v3 = [bool]$v3; v4 = [bool]$v4 }
        }
        if ($r) {
            $f = $r
            $nivel = 1
            if ($r.v2) { $nivel = 2 }
            if ($r.v3) { $nivel = 3 }
            if ($r.v4) { $nivel = 4 }
            $metodo = 'IsProcessorFeaturePresent'
        }
    }
}
elseif ($arq) { Add-Aviso 'arquitetura_nao_x86_nivel_nao_se_aplica' }

# ---- RAM ----
$ramMb = $null
if ($cs -and $cs.TotalPhysicalMemory) { $ramMb = [int][math]::Floor([double]$cs.TotalPhysicalMemory / 1MB) }

# ---- discos ----
function Tipo-Disco($media, $bus, $modeloDisco) {
    $t = 'desconhecido'
    if ($media -eq 'SSD' -or $media -eq 4) { $t = 'SSD' }
    elseif ($media -eq 'HDD' -or $media -eq 3) { $t = 'HDD' }
    if ($t -eq 'desconhecido' -and ($bus -eq 'NVMe' -or $bus -eq 17)) { $t = 'SSD' }
    if ($t -eq 'desconhecido' -and $modeloDisco -match 'SSD|NVMe|M\.2|Solid') { $t = 'SSD' }
    return $t
}
function Barramento([string]$bus) {
    switch -Regex ($bus) {
        '^(NVMe|17)$' { return 'nvme' }
        '^(SATA|ATA|ATAPI|11|3)$' { return 'sata' }
        '^(SD|MMC|sd|mmc|12|13)$' { return 'mmc' }
        '^(SAS|SCSI|RAID|1|8|10)$' { return 'scsi' }
        default { return 'desconhecido' }
    }
}
$discos = @()
$pd = $null
try { $pd = @(Get-PhysicalDisk -ErrorAction Stop) } catch { $pd = $null }
if ($pd -and $pd.Count -gt 0) {
    foreach ($d in $pd) {
        $bus = [string]$d.BusType
        if ($bus -eq 'USB' -or $bus -eq '7') { continue }
        $discos += [ordered]@{
            tipo = (Tipo-Disco ([string]$d.MediaType) $bus ([string]$d.FriendlyName))
            barramento = (Barramento $bus)
            tamanho_gb = [int][math]::Round([double]$d.Size / 1e9)
        }
    }
}
else {
    $dd = Tentar 'discos' { Cim 'Win32_DiskDrive' }
    if ($dd) {
        Add-Aviso 'disco_tipo_por_heuristica_sem_get_physicaldisk'
        foreach ($d in $dd) {
            if ($d.InterfaceType -eq 'USB' -or $d.MediaType -match 'Removable|External') { continue }
            $discos += [ordered]@{
                tipo = (Tipo-Disco $null $null ([string]$d.Model))
                barramento = (Barramento ([string]$d.InterfaceType))
                tamanho_gb = [int][math]::Round([double]$d.Size / 1e9)
            }
        }
    }
}

# ---- GPU ----
$gpus = @()
$vc = Tentar 'gpu' { Cim 'Win32_VideoController' }
if ($vc) {
    foreach ($g in $vc) {
        $gpus += [ordered]@{
            fabricante = (Texto-Util $g.AdapterCompatibility)
            modelo = (Texto-Util $g.Name)
            driver = (Texto-Util $g.InstalledDisplayDrivers)
            driver_versao = (Texto-Util $g.DriverVersion)
        }
    }
}

# ---- TPM (sem admin: Win32_Tpm exige admin; o PnP nao) ----
$tpmPres = $null; $tpmVer = $null; $tpmMet = $null
try {
    $t = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop
    if ($t) {
        $tpmPres = $true; $tpmMet = 'Win32_Tpm'
        if ([string]$t.SpecVersion -match '^2\.') { $tpmVer = '2.0' } elseif ([string]$t.SpecVersion -match '^1\.2') { $tpmVer = '1.2' }
    }
} catch { }
if ($null -eq $tpmPres) {
    try {
        $pnp = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "Name LIKE 'Trusted Platform Module%'" -ErrorAction Stop)
        $tpmMet = 'Win32_PnPEntity'
        if ($pnp.Count -gt 0) {
            $tpmPres = $true
            if ($pnp[0].Name -match '2\.0') { $tpmVer = '2.0' } elseif ($pnp[0].Name -match '1\.2') { $tpmVer = '1.2' }
        } else { $tpmPres = $false }
    } catch { Add-Aviso 'falha_tpm' }
}

# ---- UEFI/BIOS e Secure Boot (sem admin) ----
$firmware = $null
if ($ApiOk) {
    try {
        [uint32]$ft = 0
        if ([BetaWin32]::GetFirmwareType([ref]$ft)) {
            if ($ft -eq 1) { $firmware = 'BIOS' } elseif ($ft -eq 2) { $firmware = 'UEFI' }
        }
    } catch { }
}
$sb = $null
if ($EhWindows) {
    try {
        $reg = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop
        if (-not $firmware) { $firmware = 'UEFI' }
        $sb = ([int]$reg.UEFISecureBootEnabled -eq 1)
    } catch {
        if ($firmware -eq 'UEFI') { Add-Aviso 'secure_boot_nao_lido' }
    }
}
if (-not $firmware -and $EhWindows) { Add-Aviso 'firmware_nao_detectado' }

# ---- sistema operacional ----
$os = Tentar 'so' { (Cim 'Win32_OperatingSystem')[0] }
$soNome = $null; $soVer = $null; $soBuild = $null; $soArq = $null; $soExibida = $null
if ($os) {
    $soNome = ([string]$os.Caption).Trim()
    $soVer = [string]$os.Version
    $soBuild = [string]$os.BuildNumber
    $soArq = [string]$os.OSArchitecture
    if ($soArq -match '64') { $soArq = 'x86_64' } elseif ($soArq -match '32') { $soArq = 'x86' }
    try {
        $cv = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        if ($cv.DisplayVersion) { $soExibida = [string]$cv.DisplayVersion } elseif ($cv.ReleaseId) { $soExibida = [string]$cv.ReleaseId }
    } catch { }
    if ($soVer -match '^(6\.[0-3])') { Add-Aviso 'nivel_pode_estar_subestimado_so_antigo' }
}

# ---- impressoras ----
$impr = @()
$pr = Tentar 'impressoras' { Cim 'Win32_Printer' }
if ($pr) {
    foreach ($p in $pr) {
        $porta = [string]$p.PortName
        # Portas de rede aparecem como IP_x.x.x.x ou WSD-guid; guardamos so o tipo.
        $portaGrava = $porta
        if ($porta -match '^IP_') { $portaGrava = 'IP' }
        elseif ($porta -match '^WSD-') { $portaGrava = 'WSD' }
        $virtual = ($porta -match '^(PORTPROMPT|nul|FILE|SHRFAX|XPSPort|PDF)' -or
                    [string]$p.DriverName -match 'PDF|XPS|Fax|OneNote|Image Writer|Virtual')
        $impr += [ordered]@{
            nome = (Texto-Util $p.Name)
            driver = (Texto-Util $p.DriverName)
            porta = (Texto-Util $portaGrava)
            virtual = [bool]$virtual
        }
    }
}

# ---- rede ----
$rede = @()
$primeiroMac = $null
$na = Tentar 'rede' { Cim 'Win32_NetworkAdapter' 'PhysicalAdapter=True' }
if ($na) {
    foreach ($a in $na) {
        if (-not $a.MACAddress) { continue }
        $mac = ([string]$a.MACAddress).ToLowerInvariant().Replace('-', ':')
        if ($mac -notmatch '^([0-9a-f]{2}:){5}[0-9a-f]{2}$') { continue }
        $tipo = 'outro'
        if ($a.Name -match 'Wireless|Wi-?Fi|802\.11|WLAN') { $tipo = 'wifi' }
        elseif ($a.Name -match 'Ethernet|Gigabit|GbE|Realtek PCIe|Family Controller|LAN') { $tipo = 'ethernet' }
        if (-not $primeiroMac) { $primeiroMac = $mac }
        $rede += [ordered]@{ tipo = $tipo; mac = $(if ($SemMac) { $null } else { $mac }) }
    }
}

# ---- id da maquina: SHA-256 (16 primeiros hex) do serial, senao uuid, senao MAC ----
$origem = $null; $base = $null
if ($serial) { $origem = 'serial'; $base = $serial }
elseif ($uuid) { $origem = 'uuid'; $base = $uuid }
elseif ($primeiroMac) { $origem = 'mac'; $base = $primeiroMac }
else {
    $origem = 'machine-id'
    $base = 'sem-id-' + [guid]::NewGuid().ToString('N')
    Add-Aviso 'id_aleatorio_sem_serial_uuid_mac'
}
$sha = [System.Security.Cryptography.SHA256]::Create()
$bytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($base.ToLowerInvariant()))
$idMaquina = (($bytes | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 16)

# ---- admin? ----
$admin = $null
try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $admin = (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
} catch { }

# ---- documento ----
$doc = [ordered]@{
    esquema = 'beta.inventario/v1'
    id_maquina = $idMaquina
    id_origem = $origem
    coletado_em = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    coletor = [ordered]@{ nome = 'coletar.ps1'; versao = $VersaoColetor; plataforma = 'windows'; executou_como_admin = $admin }
}
if ($IncluirHostname) { $doc['hostname'] = [Environment]::MachineName }
$doc['fabricante'] = $fabricante
$doc['modelo'] = $modelo
$doc['serial'] = $serial
$doc['cpu'] = [ordered]@{
    modelo = $cpuModelo; fabricante = $cpuFab; nucleos_fisicos = $fis; nucleos_logicos = $log
    arquitetura = $arq; cpu_64bits = $cpu64; nivel_x86_64 = $nivel; nivel_metodo = $metodo
    flags_nivel = [ordered]@{ v1 = $f.v1; v2 = $f.v2; v3 = $f.v3; v4 = $f.v4 }
}
$doc['ram_mb'] = $ramMb
$doc['discos'] = @($discos)
$doc['gpus'] = @($gpus)
$doc['tpm'] = [ordered]@{ presente = $tpmPres; versao = $tpmVer; metodo = $tpmMet }
$doc['firmware'] = $firmware
$doc['secure_boot'] = $sb
$doc['so'] = [ordered]@{ familia = 'windows'; nome = $soNome; versao = $soVer; versao_exibida = $soExibida; build = $soBuild; arquitetura = $soArq }
$doc['impressoras'] = @($impr)
$doc['rede'] = @($rede)
$doc['avisos'] = @($Avisos)

# ConvertTo-Json 5.1 nao achata arrays aninhados em hashtable; -Depth cobre 4 niveis.
$json = ConvertTo-Json -InputObject $doc -Depth 6

if ($ParaStdout) { $json; exit 0 }

try {
    if (-not (Test-Path -LiteralPath $Saida)) { New-Item -ItemType Directory -Path $Saida -Force | Out-Null }
    $dir = (Resolve-Path -LiteralPath $Saida).ProviderPath
    $destino = Join-Path $dir ($idMaquina + '.json')
    [System.IO.File]::WriteAllText($destino, $json, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output $destino
} catch {
    Write-Error ("nao consegui gravar em " + $Saida + ": " + $_.Exception.Message)
    exit 1
}
