# Pendrive universal de teste, com todas as distros candidatas

- **Domínio:** laboratorio
- **Data:** 2026-12-16
- **Status:** Aceito (um pendrive universal; edições Lite e Comum); Proposto (formato interno)
- **Fontes:** issues #53, #64 (fundacaobeta/distro-estacao-beta)

## Contexto
O Mac de desenvolvimento é arm64 e roda tudo em contêiner. Ele não prova `fapolicyd`, `auditd`, USBGuard, polkit com sessão, Secure Boot, boot e atualização de imagens, RAM de 2 GB, o Wine (a emulação amd64 aborta no `wineboot`) nem o desempenho em x86 real. O Danilo fará esses testes em máquina dele, e o dono definiu que ele **dará boot por pendrive**. Primeiro previa-se um pendrive por distro. Depois o dono decidiu (16/12/2026): **um pendrive universal**, com pendrives de **32 GB e de 64 GB** disponíveis, **edições Lite e Comum**, e que o pendrive universal entra no primeiro lote. O hardware do Danilo **não é conhecido**.

## Decisão
Há **um pendrive universal** (UEFI, x86-64) com três áreas: um sistema **ativo na memória** (live) com a bancada (`lab/bancada-x86`), uma partição com as **imagens das candidatas** (Debian 13, Fedora bootc e AlmaLinux 10 Atomic, nas edições Lite e Comum, comprimidas) e uma partição de **resultados**. **Proposta:** o live sobe cada candidata como **VM com KVM** (kernel x86 real, RAM limitada a 2 GB e 4 GB, disco copy-on-write) e roda os módulos da bancada, **sem gravar nos discos internos** da máquina. O boot nativo de uma candidata é um passo posterior e separado (segundo pendrive ou disco externo, nunca o disco interno por padrão). As imagens são geradas por CI e distribuídas com manifesto assinado, e um gravador seguro escreve o pendrive. O pendrive de **64 GB** leva todas as imagens, e o de **32 GB** leva o live e as imagens que couberem.

## Status
Aceito (um pendrive universal, Lite e Comum). Proposto (formato interno).

## Consequências
- **A Beta não entrega pendrive físico:** entrega imagem, manifesto assinado e gravador. Uma pessoa grava e entrega o pendrive `[humano]`.
- As imagens precisam ser x86-64. Construí-las no Mac exige emulação lenta. O caminho é o CI em runner x86. O plano da Fundação no GitHub é **free** (500 MB de armazenamento em repositório privado), que **não comporta as imagens**: o CI com artefatos e pacotes grandes exige repositório **público**. Tornar o repositório público é decisão do dono e expõe issues e documentos (ver #67).
- O gravador é a parte mais perigosa do fluxo: recusa discos que não sejam USB removível, exige confirmação do identificador do dispositivo e verifica após gravar.
- Nenhum dado pessoal ou segredo entra no pendrive. Credenciais de teste são descartáveis.
- A tabela de capacidade de 32 GB e de 64 GB sai do tamanho real das imagens comprimidas, medido no primeiro CI.
