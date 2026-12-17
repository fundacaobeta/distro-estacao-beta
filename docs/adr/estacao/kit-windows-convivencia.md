# Kit de instalação Windows (XP, 7, 10 e 11) para as máquinas em convivência

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #37, #54, #5 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu que a Estação também terá instalador para Windows XP, 7, 10 e 11, com toda a configuração de GPO, para as máquinas que continuarão em Windows (`aplicativos/compatibilidade-windows-wine`). O XP está sem suporte desde 2014 e o 7 desde 2020, sem correções de segurança. Chromium atual e Rust estável não suportam XP. O 7 só tem suporte de Rust em nível tier 3.

## Decisão
A Beta entrega um **kit de instalação e configuração Windows**: arquivos de resposta para instalação desatendida, GPO como código, ingresso no domínio, BETA Agente, navegador gerenciado, ArtCraft (que tem build Windows) e fontes. O kit é **só configuração**, aplicada à mídia e às licenças que a prefeitura já possui. A Beta não redistribui o Windows. O nível de suporte de cada versão está em `estacao/kit-windows-niveis-por-versao`.

## Status
Aceito (existência e versões). Os níveis por versão são Aceito (delegado) em 17/12/2026, ver `estacao/kit-windows-niveis-por-versao`.

## Consequências
- O kit entra no BETA Control como plataforma gerenciada (`gestao/beta-control-uem-multiplataforma`).
- GPO como código: as baselines e as políticas ficam versionadas no repositório e são importadas no AD da prefeitura ou no UCS.
- Mídia e chaves Windows são da prefeitura e nunca entram no repositório.
- O risco de ransomware do XP e do 7, o fim do suporte do Windows 10 e o prazo de saída por máquina estão em `estacao/kit-windows-niveis-por-versao`.
- O Windows 11 exige 4 GB de RAM, TPM 2.0 e UEFI com Secure Boot. Parte do parque não atende, e essas máquinas são candidatas diretas à Estação Beta.
