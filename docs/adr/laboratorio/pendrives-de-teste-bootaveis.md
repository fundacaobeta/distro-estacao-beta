# Pendrives de teste bootáveis, um por distro candidata

- **Domínio:** laboratorio
- **Data:** 2026-12-16
- **Status:** Aceito (existência dos pendrives); Proposto (formato e conteúdo)
- **Fontes:** issues #53, #64 (fundacaobeta/distro-estacao-beta)

## Contexto
O Mac de desenvolvimento é arm64 e roda tudo em contêiner. Ele não prova `fapolicyd`, `auditd`, USBGuard, polkit com sessão, Secure Boot, boot e atualização de imagens, RAM de 2 GB, o Wine (a emulação amd64 aborta no `wineboot`) nem o desempenho em x86 real. O Danilo fará esses testes em máquina dele, e o dono definiu que ele **dará boot por pendrive**, com vários pendrives, um por distro a testar.

## Decisão
Cada distro candidata tem um **pendrive de teste bootável** (UEFI, x86-64) que inicia a imagem real da edição, **sem gravar nos discos internos da máquina de teste**, executa automaticamente os módulos da bancada (`lab/bancada-x86`) e grava os resultados numa partição do próprio pendrive. **Proposta de conjunto inicial:** Debian 13, Fedora bootc e AlmaLinux 10 Atomic (x86-64-v2), na edição Lite, mais um pendrive de bancada universal (Linux ativo na memória) para inventário e testes de hardware em qualquer máquina. As imagens são geradas por CI e distribuídas com manifesto e assinatura, e um gravador seguro escreve o pendrive.

## Status
Aceito (existência). Proposto (formato, conteúdo e conjunto).

## Consequências
- **A Beta não entrega pendrive físico:** entrega imagem, manifesto assinado e gravador. Uma pessoa grava e entrega os pendrives `[humano]`.
- As imagens precisam ser x86-64. Construí-las no Mac exige emulação lenta; o caminho recomendado é o CI em runner x86, sujeito ao armazenamento disponível para artefatos e pacotes.
- O gravador é a parte mais perigosa do fluxo: recusa discos que não sejam USB removível, exige confirmação do identificador do dispositivo e verifica após gravar.
- Nenhum dado pessoal ou segredo entra no pendrive. Credenciais de teste são descartáveis.
- O pendrive precisa de capacidade suficiente (a definir; imagens bootc raw tendem a pedir 16 a 32 GB).
