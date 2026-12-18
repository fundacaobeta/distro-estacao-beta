# BETA Workspace na versão 1.0, com a edição servidor e os módulos OpenTofu

- **Domínio:** servidores
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #57, #18 (fundacaobeta/distro-estacao-beta)

## Contexto
O Workspace (e-mail, arquivos, vídeo e chat) foi proposto como edição opcional posterior (#57). O dono decidiu incluí-lo na 1.0, junto com a edição servidor e os módulos de infraestrutura como código (pergunta 23).

## Decisão
O **BETA Workspace entra na versão 1.0**, entregue pela edição servidor e por módulos OpenTofu. Ele continua opcional por prefeitura: quem já usa Microsoft 365 ou Google mantém o seu. O escritório online não usa LibreOffice nem Collabora (`aplicativos/escritorio-somente-artcraft`).

## Status
Aceito.

## Consequências
- E-mail próprio é a peça de maior operação (reputação de IP, SPF/DKIM/DMARC, antispam e backup) e precisa caber na operação gerenciada.
- Escritório online sem LibreOffice depende da versão web dos apps ArtCraft (WebAssembly) ou fica fora da 1.0. Decidido depois por delegação: sem editor online no MVP (`servidores/workspace-sem-editor-nat-e-jitsi-por-oidc`).
- Os módulos OpenTofu do Workspace seguem o contrato do tenant (`gestao/configuracao-como-codigo`).
