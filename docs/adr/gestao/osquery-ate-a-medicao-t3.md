# osquery continua como coletor de inventário até a medição T3 de RAM

- **Domínio:** gestao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #55, #54, #61 (fundacaobeta/distro-estacao-beta); decisão D30 delegada

## Contexto
`gestao/agente-beta-em-rust` propõe que o BETA Agente substitua o osquery como agente residente, e isso depende da medição T3 de RAM em máquina real. As specs `gestao/beta-control-uem` e `gestao/inventario-auditoria-lgpd` tratavam o osquery como fonte única, e uma spec de estação citava duas fontes.

## Decisão
O **osquery continua como coletor** até a **medição T3 de RAM em máquina real** (2 GB e 4 GB). As specs de gestão dizem que a **fonte de inventário é decidida pela medição**. Até lá há uma só fonte: o osquery. O Wazuh não é segunda fonte de inventário.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O contrato `beta.telemetria/v1` (dono: `gestao/agente-beta`) pode receber `inventario.*` do osquery ou do agente, e o consumidor não depende de quem produz.
- Se a medição T3 aprovar o BETA Agente, uma ADR nova substitui esta.
- A redação das specs fica uniforme (C04 e C14 do relatório de consistência de 17/12/2026).
