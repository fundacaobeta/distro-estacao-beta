# Kit de instalação Windows (XP, 7, 10 e 11) para as máquinas em convivência

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito (existência e versões); Aceito (delegado) (níveis por versão)
- **Fontes:** issues #37, #54, #5 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu que a Estação também terá instalador para Windows XP, 7, 10 e 11, com toda a configuração de GPO, para as máquinas que continuarão em Windows (`aplicativos/compatibilidade-windows-wine`). O XP está sem suporte desde 2014 e o 7 desde 2020, sem correções de segurança. Chromium atual e Rust estável não suportam XP. O 7 só tem suporte de Rust em nível tier 3.

## Decisão
A Beta entrega um **kit de instalação e configuração Windows**: arquivos de resposta para instalação desatendida, GPO como código, ingresso no domínio, BETA Agente, navegador gerenciado, ArtCraft (que tem build Windows) e fontes. O kit é **só configuração**, aplicada à mídia e às licenças que a prefeitura já possui. A Beta não redistribui o Windows. **Níveis (aceitos por delegação em 17/12/2026):** Windows 10 e 11 têm suporte completo, e o Windows 10 só até o prazo de saída de cada máquina. Windows 7 e XP ficam como **nível isolado**, só para máquinas que não podem sair deles (equipamentos e sistemas legados), em VLAN separada, sem internet, com endurecimento máximo e gestão limitada, sem BETA Agente no 7 nem no XP.

## Status
Aceito (existência e versões). Níveis por versão: Aceito (delegado) em 17/12/2026, ver `estacao/prazo-de-saida-do-windows-10` e `estacao/windows-7-e-xp-sem-agente`.

## Consequências
- O kit entra no BETA Control como plataforma gerenciada (`gestao/beta-control-uem-multiplataforma`).
- GPO como código: as baselines e as políticas ficam versionadas no repositório e são importadas no AD da prefeitura ou no UCS.
- O XP e o 7 aumentam o risco de ransomware no parque. Cada máquina nesses níveis precisa de justificativa registrada e data de saída.
- Mídia e chaves Windows são da prefeitura e nunca entram no repositório.
- **Windows 10 está sem suporte desde outubro de 2025.** O suporte estendido (ESU) é pago e conflita com `produto/custo-zero-de-licenca`. As máquinas Windows 10 precisam de prazo de saída (para Estação Beta ou Windows 11, quando o hardware permitir). Decidido em 17/12/2026 (D21, delegada): prazo de saída por máquina, sem ESU pago, ver `estacao/prazo-de-saida-do-windows-10`. O Windows 7 e o XP não recebem o BETA Agente (D22), ver `estacao/windows-7-e-xp-sem-agente`.
- O Windows 11 exige 4 GB de RAM, TPM 2.0 e UEFI com Secure Boot. Parte do parque não atende, e essas máquinas são candidatas diretas à Estação Beta.
