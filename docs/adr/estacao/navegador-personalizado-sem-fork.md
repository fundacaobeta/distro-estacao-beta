# Chromium personalizado para a Beta, sem fork

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #6, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer "um Chrome personalizado para nós" e ao mesmo tempo não quer manter um fork, para não ter o trabalho das atualizações. Um fork ou rebuild do Chromium exige acompanhar correções de segurança quase semanais.

## Decisão
A personalização é feita **sem fork e sem recompilar**: usa-se o pacote Chromium da base, com políticas gerenciadas, `initial_preferences`, página inicial e favoritos da prefeitura, tema por extensão forçada, web apps por política e branding no próprio conteúdo (página inicial e nova aba da Beta). As atualizações de segurança vêm do upstream da base.

## Status
Aceito.

## Consequências
- Não há binário próprio, então o ícone e o nome do executável continuam "Chromium".
- A nova aba e a página inicial podem ser servidas por um app web da Beta, que entra na edição servidor.
- A tela de "sobre" do navegador fica a do Chromium.
