# Avaliações por IA em sessões do agente e meta do Scorecard

- **Domínio:** laboratorio
- **Data:** 2026-12-17
- **Status:** Aceito (delegado) em 17/12/2026 (decisão D18), por delegação do dono. O dono pode revê-la a qualquer momento.
- **Fontes:** spec `laboratorio/avaliacao-de-qualidade`; decisão D18 delegada

## Contexto
`laboratorio/avaliacoes-de-qualidade-no-github-actions` (Aceito) decide o que bloqueia o CI e onde as avaliações determinísticas rodam. Faltava decidir qual modelo roda as avaliações por IA e qual é a meta do Scorecard.

## Decisão
- **Avaliações por IA (D18, revista em 17/12/2026):** rodam em **sessões do agente** (Kiro), sem chave nem custo no repositório. Cada rodada grava relatórios datados em `lab/resultados/avaliacoes/` e um JSONL de respostas do golden set. O GitHub Models, previsto antes, foi **desativado em 30/07/2026** (https://docs.github.com/en/github-models).
- **Meta do Scorecard (D18):** nota **7 em 60 dias**, ou seja, até **15/02/2027**.

## Status
Aceito (delegado) em 17/12/2026 (decisão D18), por delegação do dono. O dono pode revê-la a qualquer momento.

## Consequências
- As avaliações por IA dependem de alguém (pessoa ou agente) rodar a sessão e versionar o resultado. O placar mostra a data da última rodada, e uma rodada com mais de 30 dias gera aviso.
- Um provedor de modelo no Actions (Azure AI Foundry ou camada gratuita com chave) exigiria segredo e possível custo. Fica fora enquanto valerem `produto/custo-zero-de-licenca` e a regra de não guardar segredo no repositório.
