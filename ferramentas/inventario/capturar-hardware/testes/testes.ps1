# Testes de capturar-hardware.ps1 (rodam em PowerShell 7 no Linux; nenhuma secao de Windows e executada).
# Uso: pwsh -File testes/testes.ps1 -Pasta <pasta>   (a pasta recebe os JSON gerados)
param([string]$Pasta = (Join-Path ([IO.Path]::GetTempPath()) 'beta-capturar-hardware-testes'))
$ErrorActionPreference = 'Stop'
$aqui = Split-Path -Parent $MyInvocation.MyCommand.Path
$caminho = Join-Path (Split-Path -Parent $aqui) 'capturar-hardware.ps1'
. $caminho -SomenteFuncoes
New-Item -ItemType Directory -Force -Path $Pasta | Out-Null

$falhas = 0
$total = 0
function Verifica([string]$nome, $obtido, $esperado) {
    $script:total++
    if ("$obtido" -eq "$esperado") { Write-Host "ok    $nome" }
    else { $script:falhas++; Write-Host "FALHA $nome (obtido '$obtido', esperado '$esperado')" }
}

# --- nivel x86-64 ---
$todas = @{ sse2 = $true; sse3 = $true; cx16 = $true; ssse3 = $true; sse41 = $true; sse42 = $true; avx = $true; avx2 = $true; avx512f = $true }
Verifica 'nivel v4' (Get-BetaNivelX86 $true $todas).nivel 4
$v3 = $todas.Clone(); $v3.avx512f = $false
Verifica 'nivel v3' (Get-BetaNivelX86 $true $v3).nivel 3
$v2 = $v3.Clone(); $v2.avx2 = $false
Verifica 'nivel v2' (Get-BetaNivelX86 $true $v2).nivel 2
$v1 = $v2.Clone(); $v1.sse42 = $false
Verifica 'nivel v1' (Get-BetaNivelX86 $true $v1).nivel 1
Verifica 'cpu 32 bits' (Get-BetaNivelX86 $false $todas).nivel 0

# --- classificadores ---
Verifica 'usb xhci' (Get-BetaVersaoUsb 'Intel(R) USB 3.0 eXtensible Host Controller - 1.0 (Microsoft)') 'usb3'
Verifica 'usb ehci' (Get-BetaVersaoUsb 'Standard Enhanced PCI to USB Host Controller') 'usb2'
Verifica 'usb root hub 3' (Get-BetaVersaoUsb 'USB Root Hub (USB 3.0)') 'usb3'
Verifica 'usb uhci' (Get-BetaVersaoUsb 'Intel(R) 82371AB/EB PCI to USB Universal Host Controller') 'usb1'
Verifica 'usb desconhecido' (Get-BetaVersaoUsb 'Controlador qualquer') 'desconhecido'
Verifica 'memoria DDR4' (Get-BetaTipoMemoria 26) 'DDR4'
Verifica 'memoria DDR5' (Get-BetaTipoMemoria 34) 'DDR5'
Verifica 'disco NVMe' (Get-BetaTipoDisco 'SSD' 'NVMe' 'x') 'NVMe'
Verifica 'disco HDD' (Get-BetaTipoDisco 'HDD' 'SATA' 'x') 'HDD'
Verifica 'disco SSD pelo modelo' (Get-BetaTipoDisco 'Unspecified' 'SATA' 'Foo SSD 500') 'SSD'
Verifica 'particao GPT' (Get-BetaEstiloParticao 'GPT') 'GPT'
Verifica 'particao MBR' (Get-BetaEstiloParticao 'MBR') 'MBR'
Verifica 'chassi notebook' (Get-BetaTipoChassi @(10)) 'notebook'
Verifica 'chassi desktop' (Get-BetaTipoChassi @(3)) 'desktop'
Verifica 'chassi all-in-one' (Get-BetaTipoChassi @(13)) 'all-in-one'
Verifica 'erro admin (en)' (Test-BetaErroAdmin 'Access is denied' '') 'True'
Verifica 'erro admin (pt)' (Test-BetaErroAdmin 'Acesso negado' '') 'True'
Verifica 'erro comum' (Test-BetaErroAdmin 'objeto nao encontrado' 'System.Exception') 'False'
Verifica 'lixo de OEM' (ConvertTo-BetaTexto 'To Be Filled By O.E.M.') ''
Verifica 'id aleatorio' ((New-BetaIdCaptura) -match '^[0-9a-f]{8}$') 'True'
Verifica 'id muda a cada vez' ((New-BetaIdCaptura) -ne (New-BetaIdCaptura)) 'True'

# --- privacidade dos conversores: MAC, IP e serie nao passam ---
$rede = ConvertTo-BetaRede ([pscustomobject]@{ Name = 'Intel(R) Wi-Fi 6 AX201 160MHz'; Speed = 866700000; MACAddress = 'AA:BB:CC:DD:EE:FF'; NetConnectionID = 'Wi-Fi-MinhaCasa' })
$jr = $rede | ConvertTo-Json
Verifica 'rede wifi' $rede.tipo 'wifi'
Verifica 'rede velocidade' $rede.velocidade_mbps 867
Verifica 'rede sem MAC' ($jr -match 'AA:BB|MinhaCasa') 'False'
$gpu = ConvertTo-BetaGpu ([pscustomobject]@{ Name = 'NVIDIA GeForce GTX 1650'; Fabricante = 'NVIDIA'; DriverVersion = '31.0.15.3623'; VramBytes = 4294967296 })
Verifica 'gpu vram' $gpu.vram_mb 4096
$mod = ConvertTo-BetaModulo ([pscustomobject]@{ Capacity = 8589934592; SMBIOSMemoryType = 26; Speed = 3200; FormFactor = 12; SerialNumber = 'SERIE-SECRETA' })
Verifica 'modulo sem serie' (($mod | ConvertTo-Json) -match 'SERIE') 'False'

# --- secao com falha nao aborta ---
$r = Invoke-BetaSecao 'teste_falha' { throw 'erro qualquer' }
Verifica 'falha vira nulo' ($null -eq $r) 'True'
Verifica 'falha registrada' $Estado.Secoes['teste_falha'] 'aviso'
$r = Invoke-BetaSecao 'teste_admin' { throw 'Access is denied' }
Verifica 'admin registrado' $Estado.Secoes['teste_admin'] 'exige_admin'
Verifica 'admin na lista' ($Estado.ExigeAdmin -contains 'teste_admin') 'True'
$r = Invoke-BetaSecao 'teste_ok' { 42 }
Verifica 'secao ok' $r 42
if ($IsLinux -or $IsMacOS) {
    $r = Invoke-BetaSecao 'teste_so_windows' { throw 'nao deveria rodar' } -SoWindows
    Verifica 'secao de Windows pulada fora do Windows' $Estado.Secoes['teste_so_windows'] 'so_windows'
}
# limpa o estado das secoes de teste
$Estado.Secoes.Clear(); $Estado.Avisos.Clear(); $Estado.ExigeAdmin.Clear()

# --- execucao parcial (Linux): todas as secoes de Windows registram aviso e o documento sai ---
$s = Get-BetaColeta
$coletor = [ordered]@{ nome = 'capturar-hardware.ps1'; versao = $VersaoColetor; powershell = [string]$PSVersionTable.PSVersion; edicao_ps = [string]$PSVersionTable.PSEdition; plataforma = 'outro'; executou_como_admin = $null }
$doc = Build-BetaDocumento $s (New-BetaIdCaptura) ((Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')) $coletor
$jsonParcial = ConvertTo-Json -InputObject $doc -Depth 8
Set-Content -Path (Join-Path $Pasta 'parcial.json') -Value $jsonParcial -Encoding utf8
Verifica 'parcial: veredito indeterminado' $doc.recomendacoes.veredito 'indeterminado'
Verifica 'parcial: avisos registrados' (@($doc.avisos).Count -gt 0) 'True'
$resumoParcial = Get-BetaResumo $doc
Verifica 'parcial: resumo gerado' ($resumoParcial -match 'VEREDITO') 'True'
$Estado.Secoes.Clear(); $Estado.Avisos.Clear(); $Estado.ExigeAdmin.Clear()

# --- documento sintetico completo (dados inventados, so para exercitar esquema e recomendacoes) ---
function Novo-Sintetico([string]$modo, [string]$sb, $ram, $bl, $vt, $hv, [int]$nivel) {
    $s = @{}
    $s['sistema'] = [ordered]@{ fabricante = 'Fabricante Teste'; modelo = 'Modelo 1'; tipo_chassi = 'notebook'; notebook = $true; bateria_presente = $true; executando_em_vm = $false }
    $s['firmware'] = [ordered]@{ modo = $modo; bios_fabricante = 'Teste'; bios_versao = '1.0'; bios_data = '2021-05-01' }
    $s['secure_boot'] = [ordered]@{ estado = $sb; metodo = 'registro' }
    $s['tpm'] = [ordered]@{ presente = $true; versao = '2.0'; metodo = 'Win32_Tpm' }
    $s['cpu'] = [ordered]@{ modelo = 'CPU Teste'; fabricante = 'GenuineIntel'; nucleos = 4; threads = 8; mhz_max = 3400; arquitetura = 'x86_64'; cpu_64bits = $true; nivel_x86_64 = $nivel; nivel_metodo = 'IsProcessorFeaturePresent'; flags_nivel = [ordered]@{ v1 = $true; v2 = ($nivel -ge 2); v3 = ($nivel -ge 3); v4 = ($nivel -ge 4) } }
    $s['virtualizacao'] = [ordered]@{ vt_firmware = $vt; vt_metodo = 'Win32_Processor'; slat = $true; hypervisor_ativo = $hv; hyperv_instalado = $hv; vbs_ativo = $hv; memory_integrity = $false }
    $s['ram'] = [ordered]@{ total_mb = $ram; modulos_total = 1; modulos = @($mod) }
    $s['discos'] = @((ConvertTo-BetaDisco ([pscustomobject]@{ Modelo = 'Disco Teste'; Media = 'SSD'; Barramento = 'NVMe'; Tamanho = 512110190592; Estilo = 'GPT'; LivreBytes = 200e9; NaoAlocadoBytes = 1e9 })))
    $s['usb'] = [ordered]@{ controladoras = [ordered]@{ usb1 = 0; usb2 = 0; usb3 = 1; usb4 = 0; desconhecido = 0 }; hubs_raiz = [ordered]@{ usb1 = 0; usb2 = 1; usb3 = 1; usb4 = 0; desconhecido = 0 }; armazenamento_usb_visto = $false; armazenamento_usb_quantidade = 0 }
    $s['gpus'] = @($gpu)
    $s['telas'] = @([ordered]@{ largura = 1920; altura = 1080 })
    $s['rede'] = @($rede)
    $s['windows'] = [ordered]@{ nome = 'Microsoft Windows 11 Pro'; edicao = 'Pro'; versao = '23H2'; build = '22631'; versao_nt = '10.0.22631'; arquitetura = 'x86_64' }
    $s['bitlocker'] = [ordered]@{ ligado = $bl; volumes = @([ordered]@{ unidade = 'C:'; estado = $(if ($bl) { 'ligado' } else { 'desligado' }) }); metodo = 'Win32_EncryptableVolume' }
    $c = [ordered]@{ nome = 'capturar-hardware.ps1'; versao = '1.0.0'; powershell = '5.1.19041.1'; edicao_ps = 'Desktop'; plataforma = 'windows'; executou_como_admin = $false }
    $Estado.Secoes.Clear(); $Estado.Avisos.Clear(); $Estado.ExigeAdmin.Clear()
    foreach ($k in $s.Keys) { $Estado.Secoes[$k] = 'ok' }
    return (Build-BetaDocumento $s (New-BetaIdCaptura) '2025-01-01T12:00:00Z' $c)
}
$a = Novo-Sintetico 'UEFI' 'desligado' 16000 $false $true $false 3
Verifica 'sintetico bom: boot sim' $a.recomendacoes.boot_pendrive_uefi.serve 'sim'
Verifica 'sintetico bom: kvm sim' $a.recomendacoes.vm_kvm.serve 'sim'
Verifica 'sintetico bom: secure boot com ressalvas' $a.recomendacoes.teste_secure_boot.serve 'com_ressalvas'
Verifica 'sintetico bom: desenho uefi gpt' ($a.recomendacoes.desenho_pendrive.firmware_alvo + '/' + $a.recomendacoes.desenho_pendrive.tabela_particao) 'uefi/GPT'
$b = Novo-Sintetico 'UEFI' 'ligado' 16000 $true $true $true 3
Verifica 'secure boot + bitlocker: boot com ressalvas' $b.recomendacoes.boot_pendrive_uefi.serve 'com_ressalvas'
Verifica 'bitlocker avisado' (($b.recomendacoes.boot_pendrive_uefi.antes -join ' ') -match 'BitLocker') 'True'
Verifica 'secure boot avisado' (($b.recomendacoes.boot_pendrive_uefi.antes -join ' ') -match 'Secure Boot') 'True'
Verifica 'hyper-v ativo: kvm sim (VT inferido) e aviso' (($b.recomendacoes.vm_kvm.motivos -join ' ') -match 'hipervisor') 'True'
Verifica 'secure boot ligado: teste sim' $b.recomendacoes.teste_secure_boot.serve 'sim'
$c2 = Novo-Sintetico 'BIOS' 'nao_suportado' 8000 $false $false $false 2
Verifica 'bios legado: boot nao' $c2.recomendacoes.boot_pendrive_uefi.serve 'nao'
Verifica 'bios legado: desenho mbr' $c2.recomendacoes.desenho_pendrive.tabela_particao 'MBR'
Verifica 'bios legado: vt desligada -> kvm nao' $c2.recomendacoes.vm_kvm.serve 'nao'
$d2 = Novo-Sintetico 'UEFI' 'desligado' 1500 $false $true $false 1
Verifica 'ram < 2 GB: boot nao' $d2.recomendacoes.boot_pendrive_uefi.serve 'nao'
$e = Novo-Sintetico 'UEFI' 'desligado' 3000 $false $true $false 1
Verifica 'ram 3 GB e v1: com ressalvas' $e.recomendacoes.boot_pendrive_uefi.serve 'com_ressalvas'
foreach ($par in @(@('bom', $a), @('sb-bitlocker-hyperv', $b), @('bios', $c2), @('pouca-ram', $d2))) {
    $j = ConvertTo-Json -InputObject $par[1] -Depth 8
    Set-Content -Path (Join-Path $Pasta ('sintetico-' + $par[0] + '.json')) -Value $j -Encoding utf8
}
# o resumo sintetico nao pode ter MAC/IP
$txt = Get-BetaResumo $a
Verifica 'resumo sem MAC' ($txt -match '([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}') 'False'
Verifica 'resumo sem IP' ($txt -match '\b\d{1,3}(\.\d{1,3}){3}\b') 'False'

# --- o script inteiro (-Revisar e -Sim) ---
$bin = (Get-Command pwsh).Source
$rev = & $bin -NoProfile -File $caminho -Revisar 2>&1 | Out-String
Verifica 'script -Revisar roda e nao grava' (($rev -match 'nada foi gravado') -and -not (Test-Path (Join-Path $Pasta 'BetaHardware-*') -PathType Container -ErrorAction SilentlyContinue)) 'True'
$null = & $bin -NoProfile -File $caminho -Sim -Saida $Pasta 2>&1
$pastas = @(Get-ChildItem -Path $Pasta -Directory -Filter 'BetaHardware-*')
Verifica 'script -Sim cria a pasta' $pastas.Count 1
if ($pastas.Count -eq 1) {
    Verifica 'hardware.json criado' (Test-Path (Join-Path $pastas[0].FullName 'hardware.json')) 'True'
    Verifica 'resumo.txt criado' (Test-Path (Join-Path $pastas[0].FullName 'resumo.txt')) 'True'
    Verifica 'zip criado' (Test-Path ($pastas[0].FullName + '.zip')) 'True'
    Copy-Item (Join-Path $pastas[0].FullName 'hardware.json') (Join-Path $Pasta 'execucao-real-parcial.json') -Force
    # privacidade: nenhum dado do usuario/maquina de teste no arquivo gravado
    $conteudo = Get-Content -Raw (Join-Path $pastas[0].FullName 'hardware.json')
    $host1 = [System.Net.Dns]::GetHostName()
    Verifica 'sem hostname no JSON' ($conteudo -match [regex]::Escape($host1)) 'False'
    Verifica 'sem usuario no JSON' ($conteudo -match [regex]::Escape([Environment]::UserName)) 'False'
}
# sem entrada (stdin fechado): nao grava
$antes = @(Get-ChildItem -Path $Pasta -Directory -Filter 'BetaHardware-*').Count
$null = ('' | & $bin -NoProfile -File $caminho -Saida $Pasta 2>&1)
Verifica 'sem confirmacao nao grava' (@(Get-ChildItem -Path $Pasta -Directory -Filter 'BetaHardware-*').Count) $antes

Write-Host "`n$($total - $falhas)/$total verificacoes passaram."
if ($falhas -gt 0) { exit 1 }
