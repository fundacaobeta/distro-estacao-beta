# Telemetria: regras de dados (titularidade, retenção e acesso)

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Proposto: retenção por tipo de evento e demais regras de dados.
- **Fontes:** issues #9, #54 (fundacaobeta/distro-estacao-beta)

## Contexto
`gestao/telemetria-de-todo-o-parque` (Aceito) decide o escopo: todas as máquinas gerenciadas enviam telemetria ao BETA Control da prefeitura. As regras sobre de quem são os dados, por quanto tempo ficam e quem os acessa estavam na mesma ADR como proposta e continuam dependendo de confirmação. O que vai à Fundação já está decidido em `gestao/telemetria-agregada-para-a-fundacao` (Aceito (delegado)).

## Decisão
**Proposta de regras:** os dados pertencem à prefeitura, que é a controladora, e a Beta atua como operadora. A Fundação vê só contagens agregadas por tenant, sem dado individual (`gestao/telemetria-agregada-para-a-fundacao`). A retenção é definida por tipo de evento, e o acesso por papel, com auditoria.

## Status
Proposto: retenção por tipo de evento e demais regras de dados. O escopo da telemetria está Aceito em `gestao/telemetria-de-todo-o-parque`.

## Consequências
- Exige RIPD e política de privacidade por prefeitura `[humano]`.
