# O comando para capturar o hardware

Escolha **uma** das variantes. Todas mostram na tela o que será salvo e só gravam se você responder `S`. Nenhuma envia nada pela rede.

## Variante A: offline (a recomendada)

Você recebe a pasta `capturar-hardware` (com o `capturar-hardware.ps1`). Abra o PowerShell, entre na pasta e cole:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\capturar-hardware.ps1
```

Só para ver sem gravar: acrescente `-Revisar` no fim. O `-ExecutionPolicy Bypass` vale só para esse comando e não muda a configuração do computador.

## Variante B: baixar pela internet (só quando o repositório estiver público)

> **Hoje o repositório é privado: esta variante ainda não funciona.** Ela só vale depois que `fundacaobeta/distro-estacao-beta` for público.

**Aviso de segurança:** executar um script baixado da internet roda um código que você não leu. Só use se confiar na origem e confira o hash SHA-256 antes. O hash correto deste arquivo é:

```
3b30f1bc47dd800b64a1510b8552fe2a3e00b73951e4d8d0b525f1c61ae8e405
```

(também publicado em `capturar-hardware.ps1.sha256`, ao lado do script).

**B1. Baixa, confere o hash e só então executa (recomendada).** Uma linha:

```powershell
$f="$env:TEMP\capturar-hardware.ps1"; iwr https://raw.githubusercontent.com/fundacaobeta/distro-estacao-beta/main/ferramentas/inventario/capturar-hardware/capturar-hardware.ps1 -OutFile $f; if ((Get-FileHash $f -Algorithm SHA256).Hash -eq '3b30f1bc47dd800b64a1510b8552fe2a3e00b73951e4d8d0b525f1c61ae8e405') { powershell -NoProfile -ExecutionPolicy Bypass -File $f } else { Write-Host 'HASH DIFERENTE: NAO executado. Avise a equipe.' -ForegroundColor Red }
```

**B2. Executa direto, sem conferir (`irm | iex`).** Use só se aceitar o risco:

```powershell
irm https://raw.githubusercontent.com/fundacaobeta/distro-estacao-beta/main/ferramentas/inventario/capturar-hardware/capturar-hardware.ps1 | iex
```

Para passar opções (por exemplo `-Revisar`) por URL:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/fundacaobeta/distro-estacao-beta/main/ferramentas/inventario/capturar-hardware/capturar-hardware.ps1))) -Revisar
```

Conferir o hash de um arquivo que você já tem: `Get-FileHash .\capturar-hardware.ps1 -Algorithm SHA256`.

## Variante C: sem rodar script (versão curta)

Se o computador não deixa rodar scripts, cole estes comandos no PowerShell, um bloco por vez. Eles mostram o essencial na tela, escolhendo só campos que não identificam você (sem nome do computador, usuário, série, MAC ou IP). Copie o resultado e cole na issue.

```powershell
# Fabricante, modelo e memoria (bytes) e se o Windows usa hipervisor
Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, TotalPhysicalMemory, HypervisorPresent
# BIOS e versao
Get-CimInstance Win32_BIOS | Select-Object Manufacturer, SMBIOSBIOSVersion, ReleaseDate
# CPU, nucleos, threads, virtualizacao ligada no firmware, SLAT
Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed, VirtualizationFirmwareEnabled, SecondLevelAddressTranslationExtensions
# UEFI ou BIOS legado: se a chave existir, e UEFI. UEFISecureBootEnabled = 1 e Secure Boot ligado
Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State'
(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction SilentlyContinue).UEFISecureBootEnabled
# Discos: tipo e tabela de particao (GPT ou MBR)
Get-Disk | Select-Object FriendlyName, PartitionStyle, BusType, @{n='GB';e={[math]::Round($_.Size/1e9)}}
Get-PhysicalDisk | Select-Object FriendlyName, MediaType, BusType
# Video
Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, AdapterRAM, CurrentHorizontalResolution, CurrentVerticalResolution
# USB: controladoras (nomes dizem USB 2 ou 3)
Get-CimInstance Win32_USBController | Select-Object Name
# Windows
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, OSArchitecture
# Notebook? (True se tem bateria)
[bool](Get-CimInstance Win32_Battery)
```

Se abrir o PowerShell **como administrador**, estes dois comandos completam o quadro (opcional):

```powershell
Confirm-SecureBootUEFI
manage-bde -status C:
```

Cuidado: a saída do `manage-bde -status` não mostra a chave de recuperação, mas **não cole a chave de recuperação do BitLocker em lugar nenhum** além do cofre que a TI indicar.

## Antes de testar com pendrive

Se o resultado mostrar BitLocker ligado, anote a chave de recuperação antes de mexer no firmware (Secure Boot, ordem de boot). Veja o bloco RECOMENDACOES do `resumo.txt`.

## O que enviar

O arquivo `BetaHardware-<data>.zip` da área de trabalho: anexe na issue combinada ou envie pelo canal combinado. Nada é enviado pelo script.
