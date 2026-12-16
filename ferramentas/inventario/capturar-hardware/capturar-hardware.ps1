<#
.SYNOPSIS
  Captura o hardware desta maquina Windows para o projeto Estacao Beta (esquema beta.hardware/v1).

.DESCRIPTION
  Para Windows PowerShell 5.1 e PowerShell 7. Sem modulos externos, sem instalar nada e,
  em geral, sem administrador (o que exigir administrador fica registrado em "exige_admin"
  e a captura segue).

  Mostra na tela tudo o que sera salvo e pede confirmacao ANTES de gravar.
  Nao envia nada pela rede. Grava na area de trabalho:
    BetaHardware-<data>\hardware.json   (dados, esquema beta.hardware/v1)
    BetaHardware-<data>\resumo.txt      (o mesmo, legivel, com recomendacoes)
    BetaHardware-<data>.zip             (os dois arquivos juntos, para anexar)

  NAO coleta: nome do computador, usuario, conta Microsoft, MAC, IP, SSID, numero de serie,
  nomes ou seriais de dispositivos USB, lista de programas. O campo id_captura e um codigo
  aleatorio gerado agora, que nao deriva de nada da maquina.

  Este arquivo e so ASCII de proposito (o Windows PowerShell 5.1 le arquivo sem BOM como ANSI).

.PARAMETER Revisar
  So mostra na tela. Nao grava nada e nao pergunta.

.PARAMETER Sim
  Grava sem perguntar (para automacao). Sem este parametro a confirmacao e obrigatoria.

.PARAMETER Saida
  Pasta onde criar BetaHardware-<data>. Padrao: area de trabalho.

.PARAMETER SomenteFuncoes
  Apenas define as funcoes (usado nos testes: ". .\capturar-hardware.ps1 -SomenteFuncoes").

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\capturar-hardware.ps1
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\capturar-hardware.ps1 -Revisar
#>
[CmdletBinding()]
param(
    [switch]$Revisar,
    [switch]$Sim,
    [string]$Saida,
    [switch]$SomenteFuncoes
)

$ErrorActionPreference = 'Stop'
$VersaoColetor = '1.0.0'
$EhWindows = ([Environment]::OSVersion.Platform -eq 'Win32NT')

# Estado da execucao. Funcoes so mudam o conteudo (Add/atribuicao de chave), nunca reatribuem.
$Estado = @{
    Avisos     = New-Object System.Collections.ArrayList
    Secoes     = [ordered]@{}
    ExigeAdmin = New-Object System.Collections.ArrayList
}

# ======================================================================
# Funcoes puras (sem acesso a maquina). Testadas no conteiner Linux.
# ======================================================================

function Add-BetaAviso([string]$codigo) {
    if (-not $Estado.Avisos.Contains($codigo)) { [void]$Estado.Avisos.Add($codigo) }
}

function Add-BetaExigeAdmin([string]$secao) {
    if (-not $Estado.ExigeAdmin.Contains($secao)) { [void]$Estado.ExigeAdmin.Add($secao) }
}

# Reconhece erro de permissao (ingles ou portugues).
function Test-BetaErroAdmin([string]$mensagem, [string]$tipo) {
    if ($tipo -match 'UnauthorizedAccess') { return $true }
    return [bool]($mensagem -match 'Access (is )?denied|Acesso negado|AccessDenied|0x80041003|0x80070005|elevat|elevac|administrator|administrador')
}

# Executa uma secao. Falha vira aviso e a captura continua. Devolve $null em falha.
function Invoke-BetaSecao([string]$nome, [scriptblock]$bloco, [switch]$SoWindows) {
    if ($SoWindows -and -not $EhWindows) {
        $Estado.Secoes[$nome] = 'so_windows'
        Add-BetaAviso ('secao_so_windows_' + $nome)
        return $null
    }
    try {
        $r = & $bloco
        if (-not $Estado.Secoes.Contains($nome)) { $Estado.Secoes[$nome] = 'ok' }
        return $r
    }
    catch {
        $msg = [string]$_.Exception.Message
        $tipo = [string]$_.Exception.GetType().FullName
        if (Test-BetaErroAdmin $msg $tipo) {
            $Estado.Secoes[$nome] = 'exige_admin'
            Add-BetaExigeAdmin $nome
            Add-BetaAviso ('exige_admin_' + $nome)
        }
        else {
            $Estado.Secoes[$nome] = 'aviso'
            Add-BetaAviso ('falha_' + $nome)
        }
        return $null
    }
}

# Texto de firmware sem lixo de fabricante ("To be filled by O.E.M." etc).
function ConvertTo-BetaTexto($v) {
    if ($null -eq $v) { return $null }
    $t = (([string]$v) -replace '\s+', ' ').Trim()
    $lixo = @('', 'to be filled by o.e.m.', 'default string', 'system serial number', 'not specified',
              'none', 'n/a', '0', 'unknown', 'not applicable', 'system product name', 'o.e.m.', 'oem', '*')
    if ($lixo -contains $t.ToLowerInvariant()) { return $null }
    return $t
}

# Codigo aleatorio curto (8 hex). Nao deriva de nada da maquina.
function New-BetaIdCaptura {
    return ([guid]::NewGuid().ToString('N')).Substring(0, 8)
}

# Nivel x86-64 (v1..v4) a partir de flags. $Pf: sse2, sse3, cx16, ssse3, sse41, sse42, avx, avx2, avx512f.
# v3 e v4 sao aproximacoes: BMI/FMA/LZCNT/MOVBE e AVX512BW/CD/DQ/VL nao tem flag propria no Windows.
function Get-BetaNivelX86([bool]$Cpu64, [hashtable]$Pf) {
    if (-not $Cpu64) {
        return [ordered]@{ nivel = 0; v1 = $false; v2 = $false; v3 = $false; v4 = $false }
    }
    $v1 = [bool]$Pf['sse2']
    $v2 = $v1 -and [bool]$Pf['cx16'] -and [bool]$Pf['sse3'] -and [bool]$Pf['ssse3'] -and [bool]$Pf['sse41'] -and [bool]$Pf['sse42']
    $v3 = $v2 -and [bool]$Pf['avx'] -and [bool]$Pf['avx2']
    $v4 = $v3 -and [bool]$Pf['avx512f']
    $n = 0
    if ($v1) { $n = 1 }
    if ($v2) { $n = 2 }
    if ($v3) { $n = 3 }
    if ($v4) { $n = 4 }
    return [ordered]@{ nivel = $n; v1 = $v1; v2 = $v2; v3 = $v3; v4 = $v4 }
}

function Get-BetaVersaoUsb([string]$nome) {
    if ($nome -match 'USB ?4') { return 'usb4' }
    if ($nome -match 'xHCI|eXtensible|USB ?3|\b3\.[012]\b') { return 'usb3' }
    if ($nome -match 'Enhanced|EHCI|USB ?2|\b2\.0\b') { return 'usb2' }
    if ($nome -match 'Universal Host|UHCI|Open Host|OHCI|Open HCI|USB ?1') { return 'usb1' }
    return 'desconhecido'
}

function Get-BetaTipoMemoria($smbios) {
    switch ([int]$smbios) {
        20 { return 'DDR' } 21 { return 'DDR2' } 24 { return 'DDR3' } 26 { return 'DDR4' }
        27 { return 'LPDDR' } 28 { return 'LPDDR2' } 29 { return 'LPDDR3' } 30 { return 'LPDDR4' }
        34 { return 'DDR5' } 35 { return 'LPDDR5' }
        default { return 'desconhecido' }
    }
}

function Get-BetaTipoDisco($media, $barramento, $modelo) {
    $b = [string]$barramento
    if ($b -match '^(NVMe|17)$') { return 'NVMe' }
    $m = [string]$media
    if ($m -match '^(SSD|4)$') { return 'SSD' }
    if ($m -match '^(HDD|3)$') { return 'HDD' }
    if ([string]$modelo -match 'NVMe') { return 'NVMe' }
    if ([string]$modelo -match 'SSD|Solid') { return 'SSD' }
    return 'desconhecido'
}

function Get-BetaBarramento($barramento) {
    $b = [string]$barramento
    switch -Regex ($b) {
        '^(NVMe|17)$' { return 'nvme' }
        '^(SATA|ATA|ATAPI|11|3)$' { return 'sata' }
        '^(SD|MMC|12|13)$' { return 'mmc' }
        '^(SAS|SCSI|RAID|1|8|10)$' { return 'scsi' }
        '^(USB|7)$' { return 'usb' }
        default { return 'desconhecido' }
    }
}

function Get-BetaEstiloParticao($estilo) {
    $s = [string]$estilo
    if ($s -match '^(GPT|2)$') { return 'GPT' }
    if ($s -match '^(MBR|1)$') { return 'MBR' }
    if ($s -match '^(RAW|0)$') { return 'RAW' }
    return 'desconhecido'
}

function ConvertTo-BetaGb($bytes) {
    if ($null -eq $bytes) { return $null }
    return [math]::Round(([double]$bytes) / 1e9, 1)
}

# Registro normalizado -> item de disco. Entrada: Modelo, Media, Barramento, Tamanho, Estilo, LivreBytes, NaoAlocadoBytes.
function ConvertTo-BetaDisco($r) {
    return [ordered]@{
        modelo         = (ConvertTo-BetaTexto $r.Modelo)
        tipo           = (Get-BetaTipoDisco $r.Media $r.Barramento $r.Modelo)
        barramento     = (Get-BetaBarramento $r.Barramento)
        tamanho_gb     = (ConvertTo-BetaGb $r.Tamanho)
        particao       = (Get-BetaEstiloParticao $r.Estilo)
        livre_gb       = (ConvertTo-BetaGb $r.LivreBytes)
        nao_alocado_gb = (ConvertTo-BetaGb $r.NaoAlocadoBytes)
    }
}

# Adaptador de rede -> so tipo, modelo e velocidade. Nunca MAC, IP ou SSID.
function ConvertTo-BetaRede($a) {
    $nome = [string]$a.Name
    $tipo = 'outro'
    if ($nome -match 'Wireless|Wi-?Fi|802\.11|WLAN|Wireless-') { $tipo = 'wifi' }
    elseif ($nome -match 'Ethernet|Gigabit|GbE|Realtek PCIe|Family Controller|LAN|RTL81') { $tipo = 'ethernet' }
    $vel = $null
    if ($null -ne $a.Speed -and [double]$a.Speed -gt 0 -and [double]$a.Speed -lt 1e13) { $vel = [int]([double]$a.Speed / 1e6) }
    return [ordered]@{ tipo = $tipo; modelo = (ConvertTo-BetaTexto $nome); velocidade_mbps = $vel }
}

function ConvertTo-BetaGpu($g) {
    $vram = $null
    if ($null -ne $g.VramBytes -and [double]$g.VramBytes -gt 0) { $vram = [int][math]::Round([double]$g.VramBytes / 1MB) }
    $nome = [string]$g.Name
    return [ordered]@{
        modelo       = (ConvertTo-BetaTexto $nome)
        fabricante   = (ConvertTo-BetaTexto $g.Fabricante)
        driver_versao = (ConvertTo-BetaTexto $g.DriverVersion)
        vram_mb      = $vram
        virtual      = [bool]($nome -match 'Basic Display|Remote Display|Hyper-V|Virtual|Parsec|Citrix|Mirage|Indirect')
    }
}

function ConvertTo-BetaModulo($m) {
    $mhz = $null
    if ($m.Speed) { $mhz = [int]$m.Speed }
    $ff = 'outro'
    switch ([int]$m.FormFactor) { 8 { $ff = 'DIMM' } 12 { $ff = 'SODIMM' } 0 { $ff = 'desconhecido' } default { $ff = 'outro' } }
    return [ordered]@{
        tamanho_gb  = [math]::Round(([double]$m.Capacity) / 1GB, 1)
        tipo        = (Get-BetaTipoMemoria $m.SMBIOSMemoryType)
        velocidade_mhz = $mhz
        formato     = $ff
    }
}

# Chassi SMBIOS: 8 portatil, 9 laptop, 10 notebook, 11 handheld, 14 sub notebook, 30 tablet, 31 conversivel, 32 destacavel.
function Get-BetaTipoChassi($tipos) {
    $t = @($tipos | ForEach-Object { [int]$_ })
    if ($t.Count -eq 0) { return $null }
    foreach ($x in $t) {
        if (@(8, 9, 10, 11, 14, 30, 31, 32) -contains $x) { return 'notebook' }
    }
    foreach ($x in $t) {
        if (@(13, 34, 35, 36) -contains $x) { return 'all-in-one' }
        if (@(17, 23, 25, 28) -contains $x) { return 'servidor' }
    }
    foreach ($x in $t) {
        if (@(3, 4, 5, 6, 7, 15, 16, 24, 33) -contains $x) { return 'desktop' }
    }
    return 'outro'
}

function Get-BetaPior([string]$a, [string]$b) {
    $ordem = @{ sim = 0; com_ressalvas = 1; indeterminado = 2; nao = 3 }
    if ($ordem[$b] -gt $ordem[$a]) { return $b }
    return $a
}

# Bloco de recomendacoes, calculado so a partir do documento (hashtable ou objeto vindo de JSON).
function Get-BetaRecomendacoes($d) {
    $arq = $d.cpu.arquitetura
    $nivel = $d.cpu.nivel_x86_64
    $modo = $d.firmware.modo
    $sb = $d.secure_boot.estado
    $ram = $d.ram.total_mb
    $bl = $d.bitlocker.ligado
    $vtfw = $d.virtualizacao.vt_firmware
    $slat = $d.virtualizacao.slat
    $emVm = $d.sistema.executando_em_vm
    $hv = $d.virtualizacao.hypervisor_ativo

    # ---------- (a) boot por pendrive UEFI ----------
    $sa = 'sim'; $ma = @(); $aa = @(); $ra = @()
    if ($arq -and $arq -ne 'x86_64') { $sa = 'nao'; $ma += "CPU nao e x86-64 (arquitetura: $arq)." }
    elseif (-not $arq) { $sa = Get-BetaPior $sa 'indeterminado'; $ma += 'Arquitetura da CPU nao foi lida.' }
    if ($modo -eq 'BIOS') {
        $sa = 'nao'; $ma += 'Firmware em modo BIOS legado: nao ha boot UEFI neste modo. Use o desenho de pendrive bios_mbr.'
    }
    elseif (-not $modo) {
        $sa = Get-BetaPior $sa 'indeterminado'; $ma += 'Nao foi possivel saber se o boot e UEFI ou BIOS legado.'
    }
    if ($sa -ne 'nao') {
        if ($null -eq $ram) { $sa = Get-BetaPior $sa 'indeterminado'; $ma += 'RAM nao foi lida.' }
        elseif ($ram -lt 2000) { $sa = 'nao'; $ma += "RAM de $ram MB esta abaixo do minimo de 2 GB." }
        elseif ($ram -lt 3800) { $sa = Get-BetaPior $sa 'com_ressalvas'; $ma += "RAM de ${ram} MB: serve so para a edicao Lite." }
        if ($null -ne $nivel -and $nivel -lt 2 -and $sa -ne 'nao') {
            $sa = Get-BetaPior $sa 'com_ressalvas'; $ma += "CPU nivel x86-64-v${nivel}: bases que exigem v2 nao iniciam."
        }
    }
    if ($sa -eq 'sim') { $ma += 'CPU x86-64, firmware UEFI e RAM suficientes para boot por pendrive.' }
    if ($sb -eq 'ligado') {
        $sa = Get-BetaPior $sa 'com_ressalvas'
        $aa += 'Secure Boot esta LIGADO: desligue-o no firmware, ou use so uma imagem com shim assinado.'
        $ra += 'Desligar o Secure Boot pode fazer o BitLocker pedir a chave e e proibido em maquina gerida por outra organizacao.'
    }
    if ($bl -eq $true) {
        $sa = Get-BetaPior $sa 'com_ressalvas'
        $aa += 'BitLocker esta LIGADO: anote e guarde a chave de recuperacao (conta Microsoft ou TI) ANTES de mexer no firmware ou na ordem de boot.'
        $ra += 'Mudar Secure Boot ou a ordem de boot pode exigir a chave de recuperacao; sem ela o Windows nao abre.'
    }
    elseif ($null -eq $bl) {
        $aa += 'Nao deu para saber se o BitLocker esta ligado. Se estiver, tenha a chave de recuperacao antes de mexer no firmware.'
    }
    $aa += 'Entre no menu de boot (F12, Esc, F10 ou F2, conforme o fabricante) e escolha o pendrive; se nao aparecer, ajuste a ordem de boot.'
    $aa += 'Reinicie pelo Windows ("Reiniciar", nao "Desligar") para evitar a inicializacao rapida, que atrapalha o menu de boot.'
    if ($d.usb.armazenamento_usb_visto -eq $false -and ($d.usb.controladoras.usb1 + $d.usb.controladoras.usb2 + $d.usb.controladoras.usb3 + $d.usb.controladoras.usb4) -eq 0) {
        $ra += 'Nenhuma controladora USB foi reconhecida: confirme as portas antes do teste.'
    }

    # ---------- (b) VM com KVM ----------
    $sk = 'sim'; $mk = @(); $ak = @(); $rk = @()
    if ($arq -and $arq -ne 'x86_64') { $sk = 'nao'; $mk += 'CPU nao e x86-64.' }
    if ($emVm -eq $true) {
        $sk = Get-BetaPior $sk 'com_ressalvas'
        $mk += 'A captura rodou DENTRO de uma maquina virtual: os dados de virtualizacao valem para ela, nao para o equipamento fisico.'
    }
    if ($hv -eq $true) { $vtEfetivo = $true } else { $vtEfetivo = $vtfw }
    if ($vtEfetivo -eq $false) {
        $sk = 'nao'; $mk += 'Virtualizacao (VT-x/AMD-V) esta desligada no firmware.'
        $ak += 'Ligue "Intel Virtualization Technology" ou "SVM Mode" (AMD) no firmware.'
    }
    elseif ($null -eq $vtEfetivo) { $sk = Get-BetaPior $sk 'indeterminado'; $mk += 'Nao foi possivel saber se a virtualizacao esta ligada.' }
    if ($slat -eq $false) { $sk = 'nao'; $mk += 'A CPU nao tem SLAT (EPT/NPT), necessario para o KVM.' }
    elseif ($null -eq $slat -and $hv -ne $true) { $sk = Get-BetaPior $sk 'indeterminado'; $mk += 'SLAT nao foi lido.' }
    if ($null -ne $ram) {
        if ($ram -lt 3800) { $sk = 'nao'; $mk += "RAM de $ram MB e insuficiente para VM." }
        elseif ($ram -lt 7500) { $sk = Get-BetaPior $sk 'com_ressalvas'; $mk += "RAM de ${ram} MB: so VM pequena (ate cerca de 2 GB)." }
    }
    if ($sk -eq 'sim') { $mk += 'VT-x/AMD-V, SLAT e RAM adequados para KVM.' }
    if ($hv -eq $true -or $d.virtualizacao.vbs_ativo -eq $true -or $d.virtualizacao.memory_integrity -eq $true) {
        $mk += 'O Windows esta usando o hipervisor dele (Hyper-V, VBS, Memory Integrity, WSL2 ou Sandbox).'
        $ak += 'Para medir KVM, inicie o Linux direto do pendrive: o Hyper-V do Windows nao interfere nesse caso.'
        $rk += 'KVM dentro do Windows nao e possivel com o Hyper-V ativo; VirtualBox e VMware ficam lentos ou nao iniciam. Nao desligue VBS/Memory Integrity so por causa deste teste.'
    }
    $rk += 'Se o notebook for corporativo, a TI pode ter bloqueado a virtualizacao no firmware por senha.'

    # ---------- (c) teste de Secure Boot ----------
    $ss = 'sim'; $ms = @(); $as = @(); $rs = @()
    if ($modo -eq 'BIOS') { $ss = 'nao'; $ms += 'BIOS legado: nao existe Secure Boot.' }
    elseif (-not $modo) { $ss = 'indeterminado'; $ms += 'Modo de boot desconhecido.' }
    else {
        switch ($sb) {
            'ligado' { $ms += 'Secure Boot ligado: permite testar shim e a cadeia de assinatura.' }
            'desligado' {
                $ss = 'com_ressalvas'; $ms += 'UEFI com Secure Boot desligado: da para ligar no firmware e testar.'
                $as += 'Ligue o Secure Boot no firmware (chaves de fabrica) e anote a chave do BitLocker antes.'
            }
            'nao_suportado' { $ss = 'nao'; $ms += 'O firmware nao suporta Secure Boot.' }
            default {
                $ss = 'indeterminado'; $ms += 'Estado do Secure Boot nao lido (pode exigir administrador).'
                $as += 'Rode de novo como administrador, ou confira nas configuracoes do firmware.'
            }
        }
        if ($d.tpm.presente -eq $false) { $ms += 'Sem TPM: nao da para testar medicao de boot.' }
        elseif ($d.tpm.versao -eq '2.0') { $ms += 'TPM 2.0 presente: da para testar medicao de boot.' }
    }
    if ($bl -eq $true -and $ss -ne 'nao') { $rs += 'Com BitLocker ligado, mexer no Secure Boot pede a chave de recuperacao.' }
    $rs += 'Chaves personalizadas (MOK/db) podem ser mexidas so em maquina de teste.'

    # ---------- desenho do pendrive ----------
    $obs = @()
    $tab = 'GPT'; $alvo = 'uefi'; $esp = $true; $efi = 'BOOTX64.EFI'; $acaoSb = 'manter_se_imagem_assinada'
    if ($modo -eq 'BIOS') { $tab = 'MBR'; $alvo = 'bios'; $esp = $false; $efi = $null; $acaoSb = 'nao_se_aplica'
        $obs += 'Pendrive com tabela MBR e carregador BIOS (syslinux/grub-pc).' }
    elseif (-not $modo) { $tab = 'GPT'; $alvo = 'hibrido'; $esp = $true
        $obs += 'Modo desconhecido: use pendrive hibrido (GPT com particao ESP FAT32 e particao BIOS boot).' }
    elseif ($sb -eq 'ligado') { $acaoSb = 'desligar_ou_imagem_assinada' }
    elseif ($sb -eq 'desligado') { $acaoSb = 'ja_desligado' }
    if ($alvo -eq 'uefi') {
        $obs += 'ESP em FAT32 com EFI/BOOT/BOOTX64.EFI; o restante do pendrive em ext4 ou exFAT.'
        if ($d.windows.arquitetura -eq 'x86') {
            $obs += 'Windows de 32 bits em CPU de 64 bits: o firmware UEFI pode ser de 32 bits (comum em tablets); se nao iniciar, adicione BOOTIA32.EFI.'
        }
    }
    $obs += 'Um pendrive de 16 GB ou mais (USB 3 de preferencia; use porta USB 2 se a 3.0 nao reconhecer no boot).'

    $aa += 'Teste so pelo pendrive: nao instale, particione nem formate o disco interno (o Windows fica intacto).'
    return [ordered]@{
        veredito          = $sa
        boot_pendrive_uefi = [ordered]@{ serve = $sa; motivos = $ma; antes = $aa; riscos = $ra }
        vm_kvm            = [ordered]@{ serve = $sk; motivos = $mk; antes = $ak; riscos = $rk }
        teste_secure_boot = [ordered]@{ serve = $ss; motivos = $ms; antes = $as; riscos = $rs }
        desenho_pendrive  = [ordered]@{
            firmware_alvo = $alvo; tabela_particao = $tab; esp_fat32 = $esp
            arquivo_efi = $efi; secure_boot_acao = $acaoSb; observacoes = $obs
        }
    }
}

function Get-BetaLista($x) {
    if ($null -eq $x) { return , @() }
    return , @($x)
}

# Junta as secoes ja coletadas no documento final. $s e uma hashtable nome -> valor (ou $null).
function Build-BetaDocumento([hashtable]$s, [string]$id, [string]$quando, $coletor) {
    $doc = [ordered]@{
        esquema      = 'beta.hardware/v1'
        id_captura   = $id
        coletado_em  = $quando
        coletor      = $coletor
        sistema      = $s['sistema']
        firmware     = $s['firmware']
        secure_boot  = $s['secure_boot']
        tpm          = $s['tpm']
        cpu          = $s['cpu']
        virtualizacao = $s['virtualizacao']
        ram          = $s['ram']
        discos       = (Get-BetaLista $s['discos'])
        usb          = $s['usb']
        gpus         = (Get-BetaLista $s['gpus'])
        telas        = (Get-BetaLista $s['telas'])
        rede         = (Get-BetaLista $s['rede'])
        windows      = $s['windows']
        bitlocker    = $s['bitlocker']
        recomendacoes = $null
        secoes       = $Estado.Secoes
        exige_admin  = @($Estado.ExigeAdmin)
        avisos       = @($Estado.Avisos)
    }
    $doc.recomendacoes = Get-BetaRecomendacoes $doc
    return $doc
}

function Get-BetaItens($x) {
    return @($x | Where-Object { $null -ne $_ })
}

function Format-BetaSimNao($v) {
    if ($null -eq $v) { return 'nao lido' }
    if ($v -eq $true) { return 'sim' }
    if ($v -eq $false) { return 'nao' }
    return [string]$v
}

function Format-BetaTexto($x) {
    if ($null -eq $x -or [string]$x -eq '') { return 'nao lido' }
    return [string]$x
}

# Resumo legivel (ASCII) do documento.
function Get-BetaResumo($d) {
    $L = New-Object System.Collections.ArrayList
    function L([string]$t) { [void]$L.Add($t) }
    L '=== Estacao Beta: captura de hardware ==='
    L ('Codigo da captura: ' + $d.id_captura + '   Data (UTC): ' + $d.coletado_em)
    L ('Coletor: ' + $d.coletor.nome + ' ' + $d.coletor.versao + ' | PowerShell ' + $d.coletor.powershell + ' | administrador: ' + (Format-BetaSimNao $d.coletor.executou_como_admin))
    L ''
    L ('VEREDITO: ' + $d.recomendacoes.veredito.ToUpper() + '  (boot por pendrive UEFI)')
    L ''
    L '--- Maquina ---'
    L ('Fabricante / modelo: ' + (Format-BetaTexto $d.sistema.fabricante) + ' / ' + (Format-BetaTexto $d.sistema.modelo))
    L ('Tipo: ' + (Format-BetaTexto $d.sistema.tipo_chassi) + '; notebook: ' + (Format-BetaSimNao $d.sistema.notebook) + '; bateria: ' + (Format-BetaSimNao $d.sistema.bateria_presente) + '; dentro de VM: ' + (Format-BetaSimNao $d.sistema.executando_em_vm))
    L ('BIOS: ' + (Format-BetaTexto $d.firmware.bios_fabricante) + ' versao ' + (Format-BetaTexto $d.firmware.bios_versao) + ' de ' + (Format-BetaTexto $d.firmware.bios_data))
    L ('Modo de boot: ' + (Format-BetaTexto $d.firmware.modo))
    L ('Secure Boot: ' + (Format-BetaTexto $d.secure_boot.estado))
    L ('TPM: presente ' + (Format-BetaSimNao $d.tpm.presente) + '; versao ' + (Format-BetaTexto $d.tpm.versao))
    L ''
    L '--- CPU e memoria ---'
    L ('CPU: ' + (Format-BetaTexto $d.cpu.modelo) + ' (' + (Format-BetaTexto $d.cpu.arquitetura) + ')')
    L ('Nucleos ' + (Format-BetaTexto $d.cpu.nucleos) + ', threads ' + (Format-BetaTexto $d.cpu.threads) + ', ate ' + (Format-BetaTexto $d.cpu.mhz_max) + ' MHz; nivel x86-64: v' + (Format-BetaTexto $d.cpu.nivel_x86_64))
    L ('RAM total: ' + (Format-BetaTexto $d.ram.total_mb) + ' MB em ' + (Format-BetaTexto $d.ram.modulos_total) + ' modulo(s)')
    foreach ($m in (Get-BetaItens $d.ram.modulos)) { L ('  - ' + $m.tamanho_gb + ' GB ' + $m.tipo + ' ' + (Format-BetaTexto $m.velocidade_mhz) + ' MHz ' + $m.formato) }
    L ''
    L '--- Virtualizacao ---'
    L ('VT-x/AMD-V ligada no firmware: ' + (Format-BetaSimNao $d.virtualizacao.vt_firmware) + ' (' + (Format-BetaTexto $d.virtualizacao.vt_metodo) + ')')
    L ('SLAT: ' + (Format-BetaSimNao $d.virtualizacao.slat) + '; hipervisor do Windows ativo: ' + (Format-BetaSimNao $d.virtualizacao.hypervisor_ativo))
    L ('Hyper-V instalado: ' + (Format-BetaSimNao $d.virtualizacao.hyperv_instalado) + '; VBS ativo: ' + (Format-BetaSimNao $d.virtualizacao.vbs_ativo) + '; Memory Integrity: ' + (Format-BetaSimNao $d.virtualizacao.memory_integrity))
    L ''
    L '--- Discos ---'
    foreach ($k in (Get-BetaItens $d.discos)) {
        L ('  - ' + (Format-BetaTexto $k.modelo) + ' | ' + $k.tipo + '/' + $k.barramento + ' | ' + (Format-BetaTexto $k.tamanho_gb) + ' GB | ' + $k.particao + ' | livre nos volumes ' + (Format-BetaTexto $k.livre_gb) + ' GB, nao alocado ' + (Format-BetaTexto $k.nao_alocado_gb) + ' GB')
    }
    L ('BitLocker ligado: ' + (Format-BetaSimNao $d.bitlocker.ligado))
    foreach ($v in (Get-BetaItens $d.bitlocker.volumes)) { L ('  - ' + $v.unidade + ' ' + $v.estado) }
    L ''
    L '--- USB ---'
    L ('Controladoras: USB1 ' + $d.usb.controladoras.usb1 + ', USB2 ' + $d.usb.controladoras.usb2 + ', USB3 ' + $d.usb.controladoras.usb3 + ', USB4 ' + $d.usb.controladoras.usb4 + ', outras ' + $d.usb.controladoras.desconhecido)
    L ('Portas raiz (hubs): USB1 ' + $d.usb.hubs_raiz.usb1 + ', USB2 ' + $d.usb.hubs_raiz.usb2 + ', USB3 ' + $d.usb.hubs_raiz.usb3 + ', USB4 ' + $d.usb.hubs_raiz.usb4 + ', outras ' + $d.usb.hubs_raiz.desconhecido)
    L ('Armazenamento USB removivel visto pelo Windows: ' + (Format-BetaSimNao $d.usb.armazenamento_usb_visto) + ' (quantidade ' + (Format-BetaTexto $d.usb.armazenamento_usb_quantidade) + ')')
    L ''
    L '--- Video, rede e sistema ---'
    foreach ($g in (Get-BetaItens $d.gpus)) { L ('GPU: ' + (Format-BetaTexto $g.modelo) + ' | driver ' + (Format-BetaTexto $g.driver_versao) + ' | VRAM ' + (Format-BetaTexto $g.vram_mb) + ' MB') }
    foreach ($t in (Get-BetaItens $d.telas)) { L ('Resolucao: ' + $t.largura + 'x' + $t.altura) }
    foreach ($r in (Get-BetaItens $d.rede)) { L ('Rede: ' + $r.tipo + ' | ' + (Format-BetaTexto $r.modelo) + ' | ' + (Format-BetaTexto $r.velocidade_mbps) + ' Mbps') }
    L ('Windows: ' + (Format-BetaTexto $d.windows.nome) + ' (edicao ' + (Format-BetaTexto $d.windows.edicao) + ') versao ' + (Format-BetaTexto $d.windows.versao) + ' build ' + (Format-BetaTexto $d.windows.build) + ' ' + (Format-BetaTexto $d.windows.arquitetura))
    L ''
    L '=== RECOMENDACOES ==='
    foreach ($par in @(@('boot_pendrive_uefi', '(a) Boot por pendrive UEFI'), @('vm_kvm', '(b) VM com KVM'), @('teste_secure_boot', '(c) Teste de Secure Boot'))) {
        $b = $d.recomendacoes.($par[0])
        L ($par[1] + ': ' + $b.serve.ToUpper())
        foreach ($x in @($b.motivos)) { L ('   * ' + $x) }
        foreach ($x in @($b.antes)) { L ('   > ANTES: ' + $x) }
        foreach ($x in @($b.riscos)) { L ('   ! RISCO: ' + $x) }
    }
    $p = $d.recomendacoes.desenho_pendrive
    L ('Desenho do pendrive: firmware ' + $p.firmware_alvo + ', tabela ' + $p.tabela_particao + ', ESP FAT32 ' + (Format-BetaSimNao $p.esp_fat32) + ', arquivo EFI ' + (Format-BetaTexto $p.arquivo_efi) + ', Secure Boot: ' + $p.secure_boot_acao)
    foreach ($x in @($p.observacoes)) { L ('   * ' + $x) }
    L ''
    L '--- Itens que nao puderam ser lidos ---'
    if (@($d.exige_admin).Count -gt 0) { L ('Exigem administrador (opcional): ' + (@($d.exige_admin) -join ', ')) }
    if (@($d.avisos).Count -gt 0) { L ('Avisos: ' + (@($d.avisos) -join ', ')) } else { L 'Nenhum aviso.' }
    L ''
    L 'Nao constam neste arquivo: nome do computador, usuario, conta Microsoft, MAC, IP, SSID, numeros de serie, nomes de dispositivos USB, programas instalados.'
    return ($L -join "`r`n")
}

# ======================================================================
# Coleta (so funciona em Windows). Cada funcao devolve uma secao.
# ======================================================================

function Get-BetaCim([string]$classe, [string]$filtro, [string]$ns) {
    $p = @{ ClassName = $classe; ErrorAction = 'Stop' }
    if ($filtro) { $p['Filter'] = $filtro }
    if ($ns) { $p['Namespace'] = $ns }
    return @(Get-CimInstance @p)
}

function Initialize-BetaApi {
    if (-not ('BetaHwWin32' -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class BetaHwWin32 {
    [DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);
    [DllImport("kernel32.dll")] public static extern bool GetFirmwareType(ref uint t);
}
"@
    }
}

function Get-BetaCpuColeta {
    $p = Get-BetaCim 'Win32_Processor'
    $c = $p[0]
    $arq = $null
    switch ([int]$c.Architecture) { 0 { $arq = 'x86' } 5 { $arq = 'arm' } 9 { $arq = 'x86_64' } 12 { $arq = 'aarch64' } }
    $cpu64 = ([int]$c.DataWidth -eq 64)
    if ($arq -eq 'x86' -and $cpu64) { $arq = 'x86_64' }
    $nuc = 0; $thr = 0
    foreach ($x in $p) { $nuc += [int]$x.NumberOfCores; $thr += [int]$x.NumberOfLogicalProcessors }
    $nivel = $null; $flags = [ordered]@{ v1 = $null; v2 = $null; v3 = $null; v4 = $null }; $metodo = 'indisponivel'
    if ($arq -eq 'x86_64' -or $arq -eq 'x86') {
        Initialize-BetaApi
        $pf = @{
            sse2 = [BetaHwWin32]::IsProcessorFeaturePresent(10);  sse3 = [BetaHwWin32]::IsProcessorFeaturePresent(13)
            cx16 = [BetaHwWin32]::IsProcessorFeaturePresent(14);  ssse3 = [BetaHwWin32]::IsProcessorFeaturePresent(36)
            sse41 = [BetaHwWin32]::IsProcessorFeaturePresent(37); sse42 = [BetaHwWin32]::IsProcessorFeaturePresent(38)
            avx = [BetaHwWin32]::IsProcessorFeaturePresent(39);   avx2 = [BetaHwWin32]::IsProcessorFeaturePresent(40)
            avx512f = [BetaHwWin32]::IsProcessorFeaturePresent(41)
        }
        $n = Get-BetaNivelX86 $cpu64 $pf
        $nivel = $n.nivel; $metodo = 'IsProcessorFeaturePresent'
        $flags = [ordered]@{ v1 = $n.v1; v2 = $n.v2; v3 = $n.v3; v4 = $n.v4 }
        if ([Environment]::OSVersion.Version.Major -lt 10) { Add-BetaAviso 'nivel_pode_estar_subestimado_windows_antigo' }
    }
    return [ordered]@{
        modelo = (ConvertTo-BetaTexto $c.Name); fabricante = (ConvertTo-BetaTexto $c.Manufacturer)
        nucleos = $nuc; threads = $thr; mhz_max = [int]$c.MaxClockSpeed
        arquitetura = $arq; cpu_64bits = $cpu64
        nivel_x86_64 = $nivel; nivel_metodo = $metodo; flags_nivel = $flags
    }
}

function Get-BetaFirmwareColeta {
    $bios = (Get-BetaCim 'Win32_BIOS')[0]
    $modo = $null
    try {
        Initialize-BetaApi
        [uint32]$ft = 0
        if ([BetaHwWin32]::GetFirmwareType([ref]$ft)) {
            if ($ft -eq 1) { $modo = 'BIOS' } elseif ($ft -eq 2) { $modo = 'UEFI' }
        }
    } catch { }
    if (-not $modo) {
        if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State') { $modo = 'UEFI' }
        else { Add-BetaAviso 'modo_boot_nao_confirmado' }
    }
    $data = $null
    if ($bios.ReleaseDate) { try { $data = ([datetime]$bios.ReleaseDate).ToString('yyyy-MM-dd') } catch { } }
    return [ordered]@{
        modo = $modo
        bios_fabricante = (ConvertTo-BetaTexto $bios.Manufacturer)
        bios_versao = (ConvertTo-BetaTexto $bios.SMBIOSBIOSVersion)
        bios_data = $data
    }
}

function Get-BetaSecureBootColeta([string]$modo) {
    if ($modo -eq 'BIOS') { return [ordered]@{ estado = 'nao_suportado'; metodo = 'modo_bios' } }
    try {
        $r = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop
        if ([int]$r.UEFISecureBootEnabled -eq 1) { $e = 'ligado' } else { $e = 'desligado' }
        return [ordered]@{ estado = $e; metodo = 'registro' }
    } catch { }
    try {
        $v = Confirm-SecureBootUEFI -ErrorAction Stop
        if ($v) { $e = 'ligado' } else { $e = 'desligado' }
        return [ordered]@{ estado = $e; metodo = 'Confirm-SecureBootUEFI' }
    }
    catch {
        $msg = [string]$_.Exception.Message
        if (Test-BetaErroAdmin $msg ([string]$_.Exception.GetType().FullName)) {
            $Estado.Secoes['secure_boot'] = 'exige_admin'; Add-BetaExigeAdmin 'secure_boot'
            return [ordered]@{ estado = 'desconhecido'; metodo = 'exige_admin' }
        }
        if ($msg -match 'not supported|nao suportad|Cmdlet not supported') {
            return [ordered]@{ estado = 'nao_suportado'; metodo = 'Confirm-SecureBootUEFI' }
        }
        throw
    }
}

function Get-BetaTpmColeta {
    try {
        $t = Get-BetaCim 'Win32_Tpm' $null 'root\cimv2\Security\MicrosoftTpm'
        if ($t.Count -gt 0) {
            $v = $null
            if ([string]$t[0].SpecVersion -match '^2\.') { $v = '2.0' } elseif ([string]$t[0].SpecVersion -match '^1\.2') { $v = '1.2' }
            return [ordered]@{ presente = $true; versao = $v; metodo = 'Win32_Tpm' }
        }
        return [ordered]@{ presente = $false; versao = $null; metodo = 'Win32_Tpm' }
    }
    catch {
        if (Test-BetaErroAdmin ([string]$_.Exception.Message) ([string]$_.Exception.GetType().FullName)) {
            $Estado.Secoes['tpm'] = 'exige_admin'; Add-BetaExigeAdmin 'tpm'
        }
    }
    # Sem administrador: o gerenciador de dispositivos mostra o TPM.
    $pnp = Get-BetaCim 'Win32_PnPEntity' "Name LIKE '%Trusted Platform Module%'"
    if ($pnp.Count -gt 0) {
        $v = $null
        if ([string]$pnp[0].Name -match '2\.0') { $v = '2.0' } elseif ([string]$pnp[0].Name -match '1\.2') { $v = '1.2' }
        return [ordered]@{ presente = $true; versao = $v; metodo = 'Win32_PnPEntity' }
    }
    return [ordered]@{ presente = $false; versao = $null; metodo = 'Win32_PnPEntity' }
}

function Get-BetaSistemaColeta {
    $cs = (Get-BetaCim 'Win32_ComputerSystem')[0]
    $tipos = @()
    $bat = $null
    try { $enc = Get-BetaCim 'Win32_SystemEnclosure'; $tipos = @($enc | ForEach-Object { $_.ChassisTypes }) } catch { Add-BetaAviso 'falha_chassi' }
    try { $bat = (@(Get-BetaCim 'Win32_Battery')).Count -gt 0 } catch { Add-BetaAviso 'falha_bateria'; $Estado.Secoes['bateria'] = 'aviso' }
    $chassi = Get-BetaTipoChassi $tipos
    $nb = $null
    if ($chassi) { $nb = ($chassi -eq 'notebook') }
    if ($bat -eq $true) { $nb = $true }
    $fab = ConvertTo-BetaTexto $cs.Manufacturer
    $mod = ConvertTo-BetaTexto $cs.Model
    $vm = [bool](([string]$mod + ' ' + [string]$fab) -match 'Virtual Machine|VMware|VirtualBox|KVM|QEMU|Bochs|Xen|Parallels|innotek')
    return [ordered]@{
        fabricante = $fab; modelo = $mod; tipo_chassi = $chassi; notebook = $nb
        bateria_presente = $bat; executando_em_vm = $vm
    }
}

function Get-BetaVirtualizacaoColeta {
    $cs = (Get-BetaCim 'Win32_ComputerSystem')[0]
    $p = (Get-BetaCim 'Win32_Processor')[0]
    $hv = $null
    if ($null -ne $cs.HypervisorPresent) { $hv = [bool]$cs.HypervisorPresent }
    $vt = $null; $met = 'Win32_Processor'
    if ($null -ne $p.VirtualizationFirmwareEnabled) { $vt = [bool]$p.VirtualizationFirmwareEnabled }
    if ($hv -eq $true -and $vt -ne $true) { $vt = $true; $met = 'inferido_hipervisor_ativo' }
    $slat = $null
    if ($null -ne $p.SecondLevelAddressTranslationExtensions) { $slat = [bool]$p.SecondLevelAddressTranslationExtensions }
    elseif ($hv -eq $true) { $slat = $true; Add-BetaAviso 'slat_inferido_hipervisor_ativo' }
    $inst = $null
    try {
        $f = Get-BetaCim 'Win32_OptionalFeature' "Name='Microsoft-Hyper-V-All'"
        if ($f.Count -gt 0) { $inst = ([int]$f[0].InstallState -eq 1) }
    } catch { Add-BetaAviso 'hyperv_instalado_nao_lido' }
    $vbs = $null; $mi = $null
    try {
        $dg = (Get-BetaCim 'Win32_DeviceGuard' $null 'root\Microsoft\Windows\DeviceGuard')[0]
        $vbs = ([int]$dg.VirtualizationBasedSecurityStatus -eq 2)
        $mi = (@($dg.SecurityServicesRunning) -contains 2)
    }
    catch {
        if (Test-BetaErroAdmin ([string]$_.Exception.Message) ([string]$_.Exception.GetType().FullName)) {
            Add-BetaExigeAdmin 'virtualizacao_vbs'
        } else { Add-BetaAviso 'vbs_nao_lido' }
    }
    return [ordered]@{
        vt_firmware = $vt; vt_metodo = $met; slat = $slat
        hypervisor_ativo = $hv; hyperv_instalado = $inst; vbs_ativo = $vbs; memory_integrity = $mi
    }
}

function Get-BetaRamColeta {
    $cs = (Get-BetaCim 'Win32_ComputerSystem')[0]
    $mods = @()
    try { $mods = @(Get-BetaCim 'Win32_PhysicalMemory' | ForEach-Object { ConvertTo-BetaModulo $_ }) }
    catch { Add-BetaAviso 'modulos_ram_nao_lidos' }
    return [ordered]@{
        total_mb = [int][math]::Floor([double]$cs.TotalPhysicalMemory / 1MB)
        modulos_total = $mods.Count
        modulos = $mods
    }
}

function Get-BetaDiscosColeta {
    $out = @()
    $ok = $false
    try {
        $discos = @(Get-Disk -ErrorAction Stop)
        $fis = @()
        try { $fis = @(Get-PhysicalDisk -ErrorAction Stop) } catch { Add-BetaAviso 'media_disco_por_heuristica' }
        foreach ($d in $discos) {
            if ([string]$d.BusType -match '^(USB|7)$') { continue }
            $media = $null
            foreach ($f in $fis) { if ([string]$f.DeviceId -eq [string]$d.Number) { $media = [string]$f.MediaType } }
            $livre = $null; $naoAloc = $null
            try {
                $parts = @(Get-Partition -DiskNumber $d.Number -ErrorAction Stop)
                $soma = 0; $livre = 0
                foreach ($pt in $parts) {
                    $soma += [double]$pt.Size
                    try { $vol = Get-Volume -Partition $pt -ErrorAction Stop; if ($vol.SizeRemaining) { $livre += [double]$vol.SizeRemaining } } catch { }
                }
                $naoAloc = [math]::Max(0, [double]$d.Size - $soma)
            } catch { Add-BetaAviso 'espaco_livre_nao_lido' }
            $out += ConvertTo-BetaDisco ([pscustomobject]@{
                Modelo = $d.FriendlyName; Media = $media; Barramento = [string]$d.BusType; Tamanho = $d.Size
                Estilo = [string]$d.PartitionStyle; LivreBytes = $livre; NaoAlocadoBytes = $naoAloc })
        }
        $ok = $true
    } catch { $ok = $false }
    if (-not $ok) {
        Add-BetaAviso 'discos_por_win32_diskdrive'
        $dd = Get-BetaCim 'Win32_DiskDrive'
        foreach ($d in $dd) {
            if ([string]$d.InterfaceType -eq 'USB' -or [string]$d.MediaType -match 'Removable|External') { continue }
            $estilo = $null
            try {
                $parts = @(Get-BetaCim 'Win32_DiskPartition' ("DiskIndex=" + [int]$d.Index))
                if ($parts.Count -gt 0) { if (@($parts | Where-Object { [string]$_.Type -match '^GPT' }).Count -gt 0) { $estilo = 'GPT' } else { $estilo = 'MBR' } }
            } catch { }
            $out += ConvertTo-BetaDisco ([pscustomobject]@{
                Modelo = $d.Model; Media = $null; Barramento = [string]$d.InterfaceType; Tamanho = $d.Size
                Estilo = $estilo; LivreBytes = $null; NaoAlocadoBytes = $null })
        }
    }
    return , @($out)
}

function Get-BetaUsbColeta {
    $ctl = [ordered]@{ usb1 = 0; usb2 = 0; usb3 = 0; usb4 = 0; desconhecido = 0 }
    $hub = [ordered]@{ usb1 = 0; usb2 = 0; usb3 = 0; usb4 = 0; desconhecido = 0 }
    foreach ($c in (Get-BetaCim 'Win32_USBController')) { $ctl[(Get-BetaVersaoUsb ([string]$c.Name))]++ }
    try {
        foreach ($h in (Get-BetaCim 'Win32_USBHub' "Name LIKE 'USB Root Hub%'")) { $hub[(Get-BetaVersaoUsb ([string]$h.Name))]++ }
    } catch { Add-BetaAviso 'hubs_usb_nao_lidos' }
    # So contagem: nenhum nome ou serie de dispositivo e lido para o resultado.
    $qtd = $null
    try {
        $qtd = @(Get-BetaCim 'Win32_DiskDrive' "InterfaceType='USB'").Count
        $rem = @(Get-BetaCim 'Win32_LogicalDisk' 'DriveType=2').Count
        if ($rem -gt $qtd) { $qtd = $rem }
    } catch { Add-BetaAviso 'armazenamento_usb_nao_lido' }
    $visto = $null
    if ($null -ne $qtd) { $visto = ($qtd -gt 0) }
    return [ordered]@{ controladoras = $ctl; hubs_raiz = $hub; armazenamento_usb_visto = $visto; armazenamento_usb_quantidade = $qtd }
}

function Get-BetaGpuColeta {
    $vc = Get-BetaCim 'Win32_VideoController'
    $regVram = @{}
    try {
        $base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        foreach ($k in (Get-ChildItem $base -ErrorAction Stop | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
            $pr = Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue
            if ($pr -and $pr.DriverDesc -and $pr.'HardwareInformation.qwMemorySize') { $regVram[[string]$pr.DriverDesc] = [double]$pr.'HardwareInformation.qwMemorySize' }
        }
    } catch { }
    $gpus = @(); $telas = @()
    foreach ($g in $vc) {
        $v = $g.AdapterRAM
        if ($regVram.ContainsKey([string]$g.Name)) { $v = $regVram[[string]$g.Name] }
        elseif ($v -and [double]$v -ge 4294000000) { Add-BetaAviso 'vram_limitada_a_4gb_pela_api' }
        $gpus += ConvertTo-BetaGpu ([pscustomobject]@{ Name = $g.Name; Fabricante = $g.AdapterCompatibility; DriverVersion = $g.DriverVersion; VramBytes = $v })
        if ($g.CurrentHorizontalResolution -and $g.CurrentVerticalResolution) {
            $telas += [ordered]@{ largura = [int]$g.CurrentHorizontalResolution; altura = [int]$g.CurrentVerticalResolution }
        }
    }
    return [ordered]@{ gpus = $gpus; telas = $telas }
}

function Get-BetaRedeColeta {
    $na = Get-BetaCim 'Win32_NetworkAdapter' 'PhysicalAdapter=True'
    $r = @()
    foreach ($a in $na) {
        if ([string]$a.Name -match 'Bluetooth') { continue }
        $r += ConvertTo-BetaRede $a
    }
    return , @($r)
}

function Get-BetaWindowsColeta {
    $os = (Get-BetaCim 'Win32_OperatingSystem')[0]
    $nome = ([string]$os.Caption).Trim()
    $edicao = $null
    if ($nome -match 'Windows [\d\.]+ (.+)$') { $edicao = $Matches[1] }
    elseif ($nome -match 'Windows (?:Vista|XP|Server \S+) ?(.*)$') { $edicao = $Matches[1] }
    $arq = [string]$os.OSArchitecture
    if ($arq -match '64') { $arq = 'x86_64' } elseif ($arq -match '32') { $arq = 'x86' }
    $disp = $null
    try {
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        if ($cv.DisplayVersion) { $disp = [string]$cv.DisplayVersion } elseif ($cv.ReleaseId) { $disp = [string]$cv.ReleaseId }
    } catch { }
    return [ordered]@{ nome = $nome; edicao = $edicao; versao = $disp; build = [string]$os.BuildNumber; versao_nt = [string]$os.Version; arquitetura = $arq }
}

# BitLocker: Win32_EncryptableVolume exige administrador; sem admin tenta a propriedade do Explorer.
function Get-BetaBitLockerColeta {
    $vols = @()
    $metodo = $null
    try {
        $ev = Get-BetaCim 'Win32_EncryptableVolume' $null 'root\cimv2\Security\MicrosoftVolumeEncryption'
        foreach ($v in $ev) {
            $est = 'desconhecido'
            switch ([int]$v.ProtectionStatus) { 0 { $est = 'desligado_ou_suspenso' } 1 { $est = 'ligado' } 2 { $est = 'protecao_suspensa_ou_bloqueado' } }
            $vols += [ordered]@{ unidade = [string]$v.DriveLetter; estado = $est }
        }
        $metodo = 'Win32_EncryptableVolume'
    }
    catch {
        if (Test-BetaErroAdmin ([string]$_.Exception.Message) ([string]$_.Exception.GetType().FullName)) {
            $Estado.Secoes['bitlocker'] = 'exige_admin'; Add-BetaExigeAdmin 'bitlocker'
        }
        $vols = @()
        $sh = New-Object -ComObject Shell.Application
        foreach ($ld in (Get-BetaCim 'Win32_LogicalDisk' 'DriveType=3')) {
            $raw = $null
            try { $raw = $sh.NameSpace([string]$ld.DeviceID + '\').Self.ExtendedProperty('System.Volume.BitLockerProtection') } catch { }
            $est = 'desconhecido'
            if ($null -ne $raw) {
                switch ([int]$raw) { 1 { $est = 'ligado' } 3 { $est = 'ligado' } 5 { $est = 'ligado' } 2 { $est = 'desligado' } 0 { $est = 'desligado' } }
            }
            $vols += [ordered]@{ unidade = [string]$ld.DeviceID; estado = $est }
        }
        $metodo = 'Shell.Application'
        Add-BetaAviso 'bitlocker_via_explorer_menos_preciso'
    }
    $lig = $null
    if ($vols.Count -gt 0) {
        $lig = (@($vols | Where-Object { $_.estado -eq 'ligado' }).Count -gt 0)
        if (-not $lig -and (@($vols | Where-Object { $_.estado -match 'desconhecido|suspensa' }).Count -gt 0)) { $lig = $null }
        if (-not $lig -and (@($vols | Where-Object { $_.estado -eq 'desligado_ou_suspenso' }).Count -gt 0)) { Add-BetaAviso 'bitlocker_status0_inclui_suspenso_ou_parcial' }
    }
    return [ordered]@{ ligado = $lig; volumes = $vols; metodo = $metodo }
}

function Test-BetaAdmin {
    if (-not $EhWindows) { return $null }
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $null }
}

function Get-BetaColeta {
    $s = @{}
    $s['sistema'] = Invoke-BetaSecao 'sistema' { Get-BetaSistemaColeta } -SoWindows
    $s['firmware'] = Invoke-BetaSecao 'firmware' { Get-BetaFirmwareColeta } -SoWindows
    $modo = $null
    if ($s['firmware']) { $modo = $s['firmware'].modo }
    $s['secure_boot'] = Invoke-BetaSecao 'secure_boot' { Get-BetaSecureBootColeta $modo } -SoWindows
    $s['tpm'] = Invoke-BetaSecao 'tpm' { Get-BetaTpmColeta } -SoWindows
    $s['cpu'] = Invoke-BetaSecao 'cpu' { Get-BetaCpuColeta } -SoWindows
    $s['virtualizacao'] = Invoke-BetaSecao 'virtualizacao' { Get-BetaVirtualizacaoColeta } -SoWindows
    $s['ram'] = Invoke-BetaSecao 'ram' { Get-BetaRamColeta } -SoWindows
    $s['discos'] = Invoke-BetaSecao 'discos' { Get-BetaDiscosColeta } -SoWindows
    $s['usb'] = Invoke-BetaSecao 'usb' { Get-BetaUsbColeta } -SoWindows
    $g = Invoke-BetaSecao 'gpu' { Get-BetaGpuColeta } -SoWindows
    if ($g) { $s['gpus'] = $g.gpus; $s['telas'] = $g.telas }
    $s['rede'] = Invoke-BetaSecao 'rede' { Get-BetaRedeColeta } -SoWindows
    $s['windows'] = Invoke-BetaSecao 'windows' { Get-BetaWindowsColeta } -SoWindows
    $s['bitlocker'] = Invoke-BetaSecao 'bitlocker' { Get-BetaBitLockerColeta } -SoWindows
    if (-not $Estado.Secoes.Contains('bateria')) { $Estado.Secoes['bateria'] = $Estado.Secoes['sistema'] }
    return $s
}

function Get-BetaPastaDesktop([string]$saida) {
    if ($saida) { return $saida }
    $d = [Environment]::GetFolderPath('Desktop')
    if ($d -and (Test-Path $d)) { return $d }
    $d = [Environment]::GetFolderPath('UserProfile')
    if ($d -and (Test-Path $d)) { return $d }
    return (Get-Location).Path
}

function Invoke-BetaHardware([bool]$soRevisar, [bool]$semPerguntar, [string]$saida) {
    Write-Host ''
    Write-Host 'Estacao Beta - captura de hardware' -ForegroundColor Cyan
    Write-Host 'Lendo o hardware (nada e enviado pela rede)...'
    $s = Get-BetaColeta
    $admin = Test-BetaAdmin
    $coletor = [ordered]@{
        nome = 'capturar-hardware.ps1'; versao = $VersaoColetor
        powershell = [string]$PSVersionTable.PSVersion
        edicao_ps = [string]$PSVersionTable.PSEdition
        plataforma = $(if ($EhWindows) { 'windows' } else { 'outro' })
        executou_como_admin = $admin
    }
    $id = New-BetaIdCaptura
    $quando = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $doc = Build-BetaDocumento $s $id $quando $coletor
    $json = ConvertTo-Json -InputObject $doc -Depth 8
    $resumo = Get-BetaResumo $doc

    Write-Host ''
    Write-Host '----- O QUE SERA SALVO (resumo) -----' -ForegroundColor Yellow
    Write-Host $resumo
    if ($soRevisar) {
        Write-Host ''
        Write-Host '----- JSON COMPLETO (hardware.json) -----' -ForegroundColor Yellow
        Write-Host $json
        Write-Host ''
        Write-Host 'Modo -Revisar: nada foi gravado.' -ForegroundColor Green
        return $doc
    }
    if (-not $semPerguntar) {
        while ($true) {
            $r = $null
            try { $r = Read-Host 'Gravar estes dados na area de trabalho? [S]im / [N]ao / [V]er JSON completo' }
            catch { Write-Host 'Terminal sem entrada: nada foi gravado. Rode com -Revisar para so ver.'; return $doc }
            if ($r -match '^[Vv]') { Write-Host $json; continue }
            if ($r -match '^[SsYy]') { break }
            Write-Host 'Nada foi gravado.' -ForegroundColor Green
            return $doc
        }
    }
    $raiz = Get-BetaPastaDesktop $saida
    $nome = 'BetaHardware-' + (Get-Date).ToString('yyyy-MM-dd')
    $pasta = Join-Path $raiz $nome
    if (Test-Path $pasta) { $nome = $nome + '-' + (Get-Date).ToString('HHmmss'); $pasta = Join-Path $raiz $nome }
    [void](New-Item -ItemType Directory -Path $pasta -Force)
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText((Join-Path $pasta 'hardware.json'), $json, $utf8)
    [System.IO.File]::WriteAllText((Join-Path $pasta 'resumo.txt'), $resumo, $utf8)
    $zip = $pasta + '.zip'
    Compress-Archive -Path (Join-Path $pasta '*') -DestinationPath $zip -Force
    Write-Host ''
    Write-Host 'Pronto. Arquivos gravados:' -ForegroundColor Green
    Write-Host ('  ' + $pasta)
    Write-Host ('  ' + $zip)
    Write-Host 'Anexe o .zip na issue combinada ou envie pelo canal combinado. Nada foi enviado pela rede.'
    Write-Host 'Para apagar depois, mova a pasta e o .zip para a Lixeira.'
    return $doc
}

if (-not $SomenteFuncoes) {
    [void](Invoke-BetaHardware ([bool]$Revisar) ([bool]$Sim) $Saida)
}
