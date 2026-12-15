# Desenvolver o mínimo e integrar projetos existentes

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #50, #54, #56 (fundacaobeta/distro-estacao-beta)

## Contexto
A conversa sobre o MDM chegou a propor um agente e um plano de controle próprios em Rust. O dono pediu "desenvolver o mínimo possível", mas também aceitou hard fork "se precisar" (#50, #56).

## Decisão
A Beta integra projetos livres maduros e escreve código só onde houver lacuna real e relevante para governo. Rust é a linguagem preferida quando houver código novo de sistema. O produto da Beta é **distribuição, configuração, automação, integração, documentação e operação**. Hard fork só é feito com gatilho explícito (mudança de licença, abandono do upstream, incompatibilidade bloqueante sem solução), patrocinador e orçamento. Fork de distro inteira está descartado.

## Status
Aceito.

## Consequências
- O valor está na integração e na operação, não em reescrever ferramentas.
- Cada componente precisa ter API, atualização e console próprios, para não exigir desenvolvimento.
- O portal BETA começa como catálogo autenticado de links e só vira console unificado se houver ganho medido.
