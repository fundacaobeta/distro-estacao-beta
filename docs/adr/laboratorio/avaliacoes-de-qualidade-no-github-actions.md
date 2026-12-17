# Avaliações de qualidade no GitHub Actions, com bloqueio gradual

- **Domínio:** laboratorio
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** spec `laboratorio/avaliacao-de-qualidade`; decisão D18 delegada

## Contexto
A spec define avaliações determinísticas e avaliações por IA (proibidos, testes pulados, rastreabilidade, evidências, mutação, golden set e placar). Faltava decidir o que bloqueia o CI e onde as avaliações rodam.

## Decisão
- **Bloqueiam o CI desde já:** os proibidos (R1) e o aumento de testes pulados (R3). As demais avaliações começam como aviso.
- **Imagens base e ações sem hash fixo:** dão aviso agora e passam a bloquear 30 dias depois desta ADR, em 16/01/2027.
- **Avaliações por IA (D18, revista em 17/12/2026):** rodam em **sessões do agente** (Kiro), sem chave nem custo no repositório. Cada rodada grava relatórios datados em `lab/resultados/avaliacoes/` e um JSONL de respostas do golden set. O GitHub Models, previsto antes, foi **desativado em 30/07/2026** (https://docs.github.com/en/github-models).
- **Meta do Scorecard (D18):** nota **7 em 60 dias**, ou seja, até **15/02/2027**.
- **Onde rodam:** as determinísticas rodam no **GitHub Actions** a cada push e no job semanal. O job semanal também pontua o JSONL de respostas do golden set mais recente que estiver versionado, sem chamar modelo.

## Status
Aceito (decisão do dono, 17/12/2026). Modelo das avaliações por IA e meta do Scorecard: Aceito (delegado) em 17/12/2026 (decisão D18), por delegação do dono. O dono pode revê-los a qualquer momento.

## Consequências
- Uma decisão nova do dono que proíbe algo precisa entrar em `config/proibidos.yaml`, além da ADR.
- Pular um teste novo exige atualizar a linha de base no mesmo PR, de forma visível na revisão.
- As avaliações por IA dependem de alguém (pessoa ou agente) rodar a sessão e versionar o resultado. O placar mostra a data da última rodada, e uma rodada com mais de 30 dias gera aviso.
- Um provedor de modelo no Actions (Azure AI Foundry ou camada gratuita com chave) exigiria segredo e possível custo. Fica fora enquanto valerem `produto/custo-zero-de-licenca` e a regra de não guardar segredo no repositório.
