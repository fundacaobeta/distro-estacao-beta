# Upstream first com o ArtCraft

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #52, #58, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
O escritório é só ArtCraft (`aplicativos/escritorio-somente-artcraft`), e a suíte está em alfa. O dono pediu para abrir issues no projeto explicando o uso e pedindo ajuda. Em 15/12/2026 foram publicadas storytold/artcraft#3128 e storytold/wordcraft#11088, e comentários em pdfcraft#8192, gridcraft#735 e wordcraft#5827.

## Decisão
A Beta contribui com o ArtCraft no upstream, com relatos reproduzíveis, corpus por manifesto, testes de nightly, tradução pt-BR e código quando couber. Não faz fork. Os relatos seguem as regras do projeto (`standards/clean-room.md`): sem números de outras suítes, sem capturas e com arquivos públicos citados por URL e sha256.

## Status
Aceito.

## Consequências
- Os critérios de prontidão do escritório viram a lista de prioridades das contribuições.
- Quem contribui com código para o ArtCraft não pode ler código GPL, LGPL ou AGPL (regra do upstream).
- As respostas do upstream precisam ser acompanhadas por uma pessoa `[humano]` ou por um agente agendado.
