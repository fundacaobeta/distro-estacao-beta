# Telemetria de todo o parque

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #9, #54 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer telemetria de todo o parque. A proposta anterior em #9 previa telemetria zero por padrão para a Fundação e coleta mínima. As regras de dados (titularidade, retenção e acesso) ficam numa ADR própria, ainda proposta: `gestao/telemetria-regras-de-dados`.

## Decisão
Todas as máquinas gerenciadas (Estação Beta, Windows em convivência, macOS, e celulares pelo UEM) enviam telemetria ao BETA Control da prefeitura: inventário, saúde, conformidade, segurança e uso de serviços. A Fundação vê só contagens agregadas por tenant, sem dado individual (`gestao/telemetria-agregada-para-a-fundacao`, Aceito (delegado)). As regras de dados estão em `gestao/telemetria-regras-de-dados`.

## Status
Aceito (escopo). Os dados que vão à Fundação estão em `gestao/telemetria-agregada-para-a-fundacao` (Aceito (delegado)). A retenção por tipo de evento e as demais regras de dados estão em `gestao/telemetria-regras-de-dados` (Proposto).

## Consequências
- A regra anterior de "telemetria zero por padrão" fica restrita ao que vai para a Fundação.
- O dimensionamento de armazenamento e ingestão entra no estudo de observabilidade (#51, `servidores/dns-e-filtragem` e `servidores/servidor-de-aplicacao`).
