# Kit Windows: níveis de suporte por versão

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado) em 17/12/2026, por delegação do dono. O dono pode revê-la a qualquer momento.
- **Fontes:** issues #37, #54, #5 (fundacaobeta/distro-estacao-beta)

## Contexto
`estacao/kit-windows-convivencia` (Aceito) decide que a Beta entrega um kit de instalação e configuração para Windows XP, 7, 10 e 11. O XP está sem suporte desde 2014 e o 7 desde 2020, sem correções de segurança. Chromium atual e Rust estável não suportam XP. O 7 só tem suporte de Rust em nível tier 3. O Windows 10 está sem suporte desde outubro de 2025.

## Decisão
**Níveis (aceitos por delegação em 17/12/2026):** Windows 10 e 11 têm suporte completo, e o Windows 10 só até o prazo de saída de cada máquina (`estacao/prazo-de-saida-do-windows-10`, D21). Windows 7 e XP ficam como **nível isolado**, só para máquinas que não podem sair deles (equipamentos e sistemas legados), em VLAN separada, sem internet, com endurecimento máximo e gestão limitada, sem BETA Agente no 7 nem no XP (`estacao/windows-7-e-xp-sem-agente`, D22).

## Status
Aceito (delegado) em 17/12/2026. A existência do kit e as versões atendidas estão Aceitas em `estacao/kit-windows-convivencia`.

## Consequências
- O XP e o 7 aumentam o risco de ransomware no parque. Cada máquina nesses níveis precisa de justificativa registrada e data de saída.
- **Windows 10 está sem suporte desde outubro de 2025.** O suporte estendido (ESU) é pago e conflita com `produto/custo-zero-de-licenca`. As máquinas Windows 10 precisam de prazo de saída (para Estação Beta ou Windows 11, quando o hardware permitir). Decidido em 17/12/2026 (D21, delegada): prazo de saída por máquina, sem ESU pago, ver `estacao/prazo-de-saida-do-windows-10`. O Windows 7 e o XP não recebem o BETA Agente (D22), ver `estacao/windows-7-e-xp-sem-agente`.
