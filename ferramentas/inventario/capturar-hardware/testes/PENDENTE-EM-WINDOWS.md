# O que só se prova em Windows real `[humano]`

**Nenhuma seção específica de Windows foi executada em Windows real.** Os testes rodaram em PowerShell 7 no Linux (contêiner), onde essas seções são puladas (`so_windows`) ou, nos testes, forçadas a falhar para provar que a captura continua. Os dados de Windows nos JSON de exemplo são **sintéticos**.

Marque cada item depois de rodar em Windows 10/11 e, se possível, em Windows PowerShell 5.1 e PowerShell 7:

- [ ] `[humano]` O script executa sem erro de sintaxe no Windows PowerShell 5.1 e no PowerShell 7 do Windows.
- [ ] `[humano]` Todas as seções preenchem (`secoes` com `ok`), sem administrador, numa máquina real; anotar quais saem `exige_admin`.
- [ ] `[humano]` `firmware.modo` bate com o `msinfo32` ("Modo da BIOS") em uma máquina UEFI e em uma BIOS legado.
- [ ] `[humano]` `secure_boot.estado` bate com o `msinfo32` ("Estado da Inicialização Segura") com e sem administrador.
- [ ] `[humano]` `tpm.versao` bate com `tpm.msc`; sem administrador cai no gerenciador de dispositivos.
- [ ] `[humano]` `cpu.nivel_x86_64` bate com a CPU real (conferir com a ficha do fabricante) em uma CPU v2, v3 e, se houver, v4.
- [ ] `[humano]` `virtualizacao`: com o Hyper-V/WSL2 ligado, `hypervisor_ativo` = sim e `vt_firmware` = sim; desligado, confere com o firmware; `vbs_ativo` e `memory_integrity` batem com Segurança do Windows > Isolamento do núcleo.
- [ ] `[humano]` `Win32_DeviceGuard` e `Win32_OptionalFeature` respondem sem administrador (senão ficam nulos ou em `exige_admin`).
- [ ] `[humano]` `ram.modulos` batem com o Gerenciador de Tarefas (tipo, velocidade, formato).
- [ ] `[humano]` `discos`: tipo (SSD/HDD/NVMe), tabela GPT/MBR, livre e não alocado batem com o Gerenciamento de Disco.
- [ ] `[humano]` `usb`: controladoras e hubs raiz batem com o Gerenciador de Dispositivos; com um pendrive conectado, `armazenamento_usb_visto` = sim; nenhum nome ou série de dispositivo aparece no arquivo.
- [ ] `[humano]` `gpus`: VRAM correta em placa com mais de 4 GB (leitura pelo registro) e resolução correta.
- [ ] `[humano]` `rede`: tipo e velocidade corretos; sem MAC, IP ou SSID no arquivo.
- [ ] `[humano]` `bitlocker`: com BitLocker ligado e sem administrador, o resultado é `ligado`; com administrador, também. Conferir o mapeamento do valor `System.Volume.BitLockerProtection` (não verificado).
- [ ] `[humano]` Recomendações coerentes com a máquina (revisar `resumo.txt`).
- [ ] `[humano]` Pasta `BetaHardware-<data>` e `.zip` criados na área de trabalho, inclusive quando ela está no OneDrive.
- [ ] `[humano]` A confirmação aparece e `N` não grava; `-Revisar` não grava; `S` grava.
- [ ] `[humano]` Variante `irm | iex` (com o `param`) e a variante B1 funcionam depois que o repositório ficar público.
- [ ] `[humano]` Rodar numa máquina com antivírus corporativo ou política de scripts restrita (AppLocker, modo restrito da linguagem): anotar o comportamento.
