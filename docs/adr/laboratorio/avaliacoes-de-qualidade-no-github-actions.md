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
- **Avaliações por IA e meta do Scorecard (D18):** o modelo das avaliações por IA e a meta do Scorecard estão em `laboratorio/avaliacoes-por-ia-e-meta-do-scorecard` (Aceito (delegado)).
- **Onde rodam:** as determinísticas rodam no **GitHub Actions** a cada push e no job semanal. O job semanal também pontua o JSONL de respostas do golden set mais recente que estiver versionado, sem chamar modelo.

## Status
Aceito (decisão do dono, 17/12/2026). O modelo das avaliações por IA e a meta do Scorecard são Aceito (delegado) em 17/12/2026 (decisão D18), ver `laboratorio/avaliacoes-por-ia-e-meta-do-scorecard`.

## Consequências
- Uma decisão nova do dono que proíbe algo precisa entrar em `config/proibidos.yaml`, além da ADR.
- Pular um teste novo exige atualizar a linha de base no mesmo PR, de forma visível na revisão.
