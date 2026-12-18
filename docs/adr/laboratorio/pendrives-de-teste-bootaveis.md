# Pendrive universal de teste, com todas as distros candidatas

- **Domínio:** laboratorio
- **Data:** 2026-12-16 (revisada em 2026-12-17: boot direto, sem live)
- **Status:** Aceito (um pendrive universal; edições Lite e Comum; boot direto sem live, D8 "Aceito (delegado)")
- **Fontes:** issues #53, #64 (fundacaobeta/distro-estacao-beta)

## Contexto
O Mac de desenvolvimento é arm64 e roda tudo em contêiner. Ele não prova `fapolicyd`, `auditd`, USBGuard, polkit com sessão, Secure Boot, boot e atualização de imagens, RAM de 2 GB, o Wine (a emulação amd64 aborta no `wineboot`) nem o desempenho em x86 real. O Danilo fará esses testes em máquina dele, e o dono definiu que ele **dará boot por pendrive**. Primeiro previa-se um pendrive por distro. Depois o dono decidiu (16/12/2026): **um pendrive universal**, com pendrives de **32 GB e de 64 GB** disponíveis, **edições Lite e Comum**, e que o pendrive universal entra no primeiro lote. O hardware do Danilo **não é conhecido**.

## Decisão
Há **um pendrive universal** (UEFI, x86-64) com duas partições: `BETA-BOOT` (FAT32, ESP) e `BETA-RES` (FAT32, resultados). **Não há sistema live separado** (D8, "pendrive não tem live"): a raiz de cada candidata sobe em RAM a partir do próprio kernel e initramfs, sem um segundo sistema para iniciar a bancada. Um menu GRUB único, com o shim e o GRUB assinados do Debian, dá **boot direto** em cada candidata (Debian 13, Fedora bootc e AlmaLinux 10 Atomic x86-64-v2, nas edições Lite e Comum). Cada candidata é um kernel, um initramfs e uma raiz squashfs; a raiz sobe somente leitura com um **overlay em RAM**. A bancada (`lab/bancada-x86`) roda **dentro** de cada candidata, no hardware real, e grava em `BETA-RES`. As imagens são geradas por CI e distribuídas com manifesto assinado (`beta.pendrive/v2`, ver `laboratorio/pendrive-manifesto-v2`), e um gravador seguro escreve o pendrive. O pendrive de **64 GB** leva todas as candidatas, e o de **32 GB** leva as que couberem.

**Isolamento dos discos internos:** nenhum disco da máquina é montado, ativado ou gravado. Argumentos de kernel (`systemd.gpt_auto=0`, `fstab=no`, `noresume`, swap mascarado e, nas bases RPM, sem LVM, RAID, LUKS e multipath), um initramfs sem esses módulos, `blockdev --setro` em tudo que não é o pendrive (no boot e por regra udev) e `UDISKS_IGNORE`.

**Firmware não livre** entra só nestas imagens de laboratório, nunca na imagem de produto.

**Secure Boot:** só a base Debian passa pelo shim assinado do Debian. Fedora e Alma pedem Secure Boot desligado nesta rodada; encadear o shim de cada base é um passo posterior.

**Substitui** o desenho de 16/12/2026 (live Debian na RAM + imagens qcow2 subidas como VM com KVM). Esse desenho e o esquema `beta.pendrive/v1` estão em `lab/pendrive/obsoleto/` e nunca foram publicados.

## Status
Aceito (um pendrive universal, Lite e Comum; boot direto sem live, por delegação do dono). O formato interno do manifesto `v2` está Proposto em `laboratorio/pendrive-manifesto-v2`.

## Consequências
- **A Beta não entrega pendrive físico:** entrega imagem, manifesto assinado e gravador. Uma pessoa grava e entrega o pendrive `[humano]`.
- As imagens precisam ser x86-64 e cada arquivo precisa ter menos de 4 GiB (limite do FAT32). Construí-las no Mac exige emulação lenta. O caminho é o CI em runner x86. O plano da Fundação no GitHub é **free** (500 MB de armazenamento em repositório privado), que **não comporta as imagens**: o CI com artefatos e pacotes grandes exige repositório **público**. Tornar o repositório público é decisão do dono e expõe issues e documentos (ver #67).
- O gravador é a parte mais perigosa do fluxo: recusa discos que não sejam USB removível, exige confirmação do identificador do dispositivo e verifica após gravar.
- Nenhum dado pessoal ou segredo entra no pendrive. Credenciais de teste são descartáveis.
- A tabela de capacidade de 32 GB e de 64 GB sai do tamanho real das imagens comprimidas, medido no primeiro CI.
- **Perde-se** o teste de `bootc upgrade` e `rollback` no pendrive (a raiz é live, sem disco): fica com o módulo `05-imagens-bootc`. **Ganha-se** o hardware real: drivers, firmware, GPU, Wi-Fi e tempo de boot medidos na máquina de teste, sem VM.
- A RAM da máquina de teste passa a ser parte do resultado: a raiz e o overlay vivem nela (mínimo de 4 GB).
- Fedora e Alma não passam pelo Secure Boot do Debian; o laboratório não mede o Secure Boot dessas duas bases nesta rodada.
