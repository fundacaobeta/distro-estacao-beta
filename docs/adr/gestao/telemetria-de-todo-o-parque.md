# Telemetria de todo o parque

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito (escopo); Aceito (delegado) (dados que vão à Fundação); Proposto (demais regras de dados)
- **Fontes:** issues #9, #54 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer telemetria de todo o parque. A proposta anterior em #9 previa telemetria zero por padrão para a Fundação e coleta mínima.

## Decisão
Todas as máquinas gerenciadas (Estação Beta, Windows em convivência, macOS, e celulares pelo UEM) enviam telemetria ao BETA Control da prefeitura: inventário, saúde, conformidade, segurança e uso de serviços. **Proposta de regras:** os dados pertencem à prefeitura, que é a controladora, e a Beta atua como operadora. A Fundação vê só contagens agregadas por tenant, sem dado individual (`gestao/telemetria-agregada-para-a-fundacao`). A retenção é definida por tipo de evento, e o acesso por papel, com auditoria.

## Status
Aceito (escopo). Dados que vão à Fundação: Aceito (delegado), ver `gestao/telemetria-agregada-para-a-fundacao`. Proposto: retenção por tipo de evento e demais regras de dados.

## Consequências
- A regra anterior de "telemetria zero por padrão" fica restrita ao que vai para a Fundação.
- O dimensionamento de armazenamento e ingestão entra no estudo de observabilidade (#51, `servidores/dns-e-filtragem` e `servidores/servidor-de-aplicacao`).
- Exige RIPD e política de privacidade por prefeitura `[humano]`.
