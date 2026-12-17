# Windows 7 e XP: sem o BETA Agente, só inventário passivo e isolamento de rede

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #62, #37 (fundacaobeta/distro-estacao-beta); decisão D22 delegada

## Contexto
O Rust não suporta o XP, e o Windows 7 só tem o target `x86_64-win7-windows-msvc` em tier 3. O Chromium atual não roda em nenhum dos dois. A spec `estacao/kit-windows` admitia o agente no 7 se houvesse build funcional.

## Decisão
O **BETA Agente não é instalado no Windows 7 nem no XP**. Esses sistemas têm só **inventário passivo** (feito de fora, pela rede ou pelo registro manual) e **isolamento de rede**. O nível isolado do kit continua valendo, com data de saída por máquina.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- Some a exceção condicional do Windows 7 no R2 de `estacao/kit-windows`.
- O inventário dessas máquinas não tem telemetria contínua. A conformidade é por declaração e por varredura passiva.
- Cada máquina precisa de justificativa registrada e data de saída, como já diz `estacao/kit-windows-niveis-por-versao`.
