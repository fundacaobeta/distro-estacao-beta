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
- **Modelo das avaliações por IA (D18):** **GitHub Models** com o `GITHUB_TOKEN` (permissão `models: read`), **sem chave no repositório**.
- **Meta do Scorecard (D18):** nota **7 em 60 dias**, ou seja, até **15/02/2027**.
- **Onde rodam:** no **GitHub Actions**. As determinísticas rodam a cada push, e as avaliações por IA rodam por agenda semanal.

## Status
Aceito (decisão do dono, 17/12/2026). Modelo das avaliações por IA e meta do Scorecard: Aceito (delegado) em 17/12/2026 (decisão D18), por delegação do dono. O dono pode revê-los a qualquer momento.

## Consequências
- Uma decisão nova do dono que proíbe algo precisa entrar em `config/proibidos.yaml`, além da ADR.
- Pular um teste novo exige atualizar a linha de base no mesmo PR, de forma visível na revisão.
- As avaliações por IA usam o GitHub Models com o `GITHUB_TOKEN`, sem segredo novo. Se o GitHub Models sair do ar ou mudar de condição, o workflow só avisa e não bloqueia.
