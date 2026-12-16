# Estudo: captura de hardware em Windows

Objetivo: descobrir, com um comando colado pelo usuário, se uma máquina desconhecida serve para os testes da Estação Beta. Este estudo registra o que foi confirmado em fonte primária e o que mudou no desenho.

## Fontes consultadas

| Tema | Fonte | O que confirmou |
|---|---|---|
| Secure Boot | <https://learn.microsoft.com/en-us/powershell/module/secureboot/confirm-securebootuefi> | `Confirm-SecureBootUEFI` exige PowerShell como administrador; em BIOS legado ou sem suporte responde "Cmdlet not supported on this platform". |
| CPU e virtualização | <https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-processor> | `Win32_Processor` tem `VirtualizationFirmwareEnabled`, `SecondLevelAddressTranslationExtensions`, `VMMonitorModeExtensions`; as duas primeiras só existem a partir do Windows 8 / Server 2012. |
| BitLocker | <https://learn.microsoft.com/en-us/windows/win32/secprov/win32-encryptablevolume> | `Win32_EncryptableVolume` (namespace `root\cimv2\Security\MicrosoftVolumeEncryption`) exige administrador. `ProtectionStatus` 0 inclui "parcialmente cifrado ou chave em claro" (suspenso); 2 é "desconhecido", por exemplo volume bloqueado. |
| Tipo de firmware | <https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-getfirmwaretype> | `GetFirmwareType` (kernel32, Windows 8+): 1 = BIOS, 2 = UEFI. (Página consultada não devolveu o trecho; valores conhecidos do `coletar.ps1` do repositório, não reconfirmados.) |
| Flags de CPU | `ferramentas/inventario/coletar.ps1` (repositório) | Números de `IsProcessorFeaturePresent` 10, 13, 14, 36 a 41 e as aproximações de v3 e v4. |

## Não verificado (não reconfirmado em fonte primária)

- Nome e valores de `System.Volume.BitLockerProtection` (usado só sem administrador, via `Shell.Application`). O mapeamento 1, 3, 5 = ligado e 0, 2 = desligado é suposição; o arquivo registra o aviso `bitlocker_via_explorer_menos_preciso`.
- Se `Win32_Processor.VirtualizationFirmwareEnabled` volta `False` com o Hyper-V ativo. O script trata hipervisor ativo como virtualização ligada (`vt_metodo = inferido_hipervisor_ativo`), porque o Hyper-V não inicia sem ela.
- Leitura de `Win32_DeviceGuard` (VBS e Memory Integrity) sem administrador, e `Win32_OptionalFeature` em Windows 11 (pode vir vazio; fica nulo).
- Se o texto de `param(...)` funciona via `irm | iex`. A variante com `[scriptblock]::Create` é a segura.

## O que mudou no desenho

1. **Hyper-V e KVM.** O pedido associa Hyper-V ao KVM de outro SO. O KVM só existe quando o Linux inicia direto no hardware (pendrive). Com o Hyper-V ativo no Windows, o hardware já está virtualizado, então o script registra `hypervisor_ativo` e a recomendação (b) manda medir o KVM pelo boot do pendrive.
2. **Camadas contra falha.** Cada seção roda em `try/catch`. Erro de permissão vira `exige_admin` (padrão em inglês e português); outro erro vira `falha_<secao>`. Seções só de Windows são puladas fora do Windows (`so_windows`).
3. **Sem administrador.** Secure Boot lê o registro (`HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\State`) antes de tentar `Confirm-SecureBootUEFI`. TPM cai para o gerenciador de dispositivos. BitLocker cai para a propriedade do Explorer.
4. **Privacidade.** Nada que identifique pessoa ou máquina. Sem série, mesmo em hash (um hash do serial é reversível por quem tem a lista de seriais): `id_captura` é aleatório.
5. **Só ASCII.** O Windows PowerShell 5.1 lê script sem BOM como ANSI; por isso o código não tem acentos.
6. **Esquema dentro do diretório da ferramenta.** `esquema/beta.hardware.v1.schema.json` fica em `ferramentas/inventario/capturar-hardware/esquema/`, ao lado do script.
7. **Unidades.** `tamanho_gb` e `livre_gb` usam GB decimal (10^9), como os fabricantes de disco; `ram.modulos[].tamanho_gb` usa GiB (2^30), como a RAM é vendida.
