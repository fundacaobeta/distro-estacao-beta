# Avaliações de qualidade no GitHub Actions, com bloqueio gradual

- **Domínio:** laboratorio
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** spec `laboratorio/avaliacao-de-qualidade`

## Contexto
A spec define avaliações determinísticas e avaliações por IA (proibidos, testes pulados, rastreabilidade, evidências, mutação, golden set e placar). Faltava decidir o que bloqueia o CI e onde as avaliações rodam.

## Decisão
- **Bloqueiam o CI desde já:** os proibidos (R1) e o aumento de testes pulados (R3). As demais avaliações começam como aviso.
- **Imagens base e ações sem hash fixo:** dão aviso agora e passam a bloquear 30 dias depois desta ADR, em 16/01/2027.
- **Onde rodam:** no **GitHub Actions**. As determinísticas rodam a cada push, e as avaliações por IA rodam por agenda semanal.

## Status
Aceito (decisão do dono, 17/12/2026). O modelo das avaliações por IA no Actions e a meta do Scorecard ainda estão em aberto.

## Consequências
- Uma decisão nova do dono que proíbe algo precisa entrar em `config/nucleo/proibidos.yaml`, além da ADR.
- Pular um teste novo exige atualizar a linha de base no mesmo PR, de forma visível na revisão.
- As avaliações por IA no Actions precisam de um modelo acessível pelo runner sem chave no repositório.
