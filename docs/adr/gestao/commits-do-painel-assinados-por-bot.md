# Commits do painel: bot com chave própria e trailer Solicitado-por

- **Domínio:** gestao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #46, #45, #43 (fundacaobeta/distro-estacao-beta); decisão D27 delegada

## Contexto
O painel para órgãos sem TI abre pull requests no repositório do tenant. A regra de autoria exige que o commit seja assinado por quem fez o trabalho, e o bot não pode usar a chave de uma pessoa.

## Decisão
O **bot do painel assina com chave própria de bot**, e o nome de quem pediu entra no **trailer `Solicitado-por:`**. O PR é **revisado por pessoa do órgão ou da Beta**, e quem aprova não é quem pediu.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O trailer `Requested-By` das specs passa a ser `Solicitado-por`.
- A chave do bot é gerida com SOPS e age, e rotacionada pela cerimônia de chaves (`gestao/assinatura-minisign-e-segredos-age`).
- O mesmo bot pode abrir os PRs do comparador de folha (`identidade/governanca-de-identidade-minima-com-rh`).
- A proteção de branch continua exigindo commit assinado e dois olhos nas mudanças de trava `[humano]`.
