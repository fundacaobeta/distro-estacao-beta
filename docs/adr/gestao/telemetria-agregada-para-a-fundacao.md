# Telemetria para a Fundação: só contagens agregadas por tenant

- **Domínio:** gestao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #9, #54 (fundacaobeta/distro-estacao-beta); decisão D34 delegada

## Contexto
`gestao/telemetria-de-todo-o-parque` diz que a Fundação vê só dados agregados e anônimos, e a spec de inventário dizia "nenhuma telemetria vai à Fundação", o que contradizia o painel agregado de `gestao/beta-control-uem`.

## Decisão
A Fundação **não recebe nenhum dado individual**. Recebe **só contagens agregadas por tenant**, como a **versão do núcleo** e o **número de máquinas por edição**.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O painel agregado de R1 de `gestao/beta-control-uem` mostra só essas contagens.
- Máquina, usuário, IP, hostname e evento individual nunca saem do tenant.
- A spec `gestao/inventario-auditoria-lgpd` R7 passa a dizer isso, e o teste de CA2 de `gestao/beta-control-uem` confere o conteúdo do relatório.
