# Governança de identidade mínima: folha de pagamento comparada com o diretório, sem midPoint

- **Domínio:** identidade
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #74, #46, #16 (fundacaobeta/distro-estacao-beta); decisão D13 delegada

## Contexto
A #74 trata do ciclo de vida de contas pelo RH (entrada, saída, afastamento, terceiros). Um produto completo de IGA, como o midPoint, é pesado para a equipe mínima (`produto/equipe-ia-e-comunidade`). A spec `identidade/servidor-de-identidade` deixava o RH fora de escopo.

## Decisão
A governança de identidade é **mínima, sem midPoint**. A folha de pagamento é importada (arquivo ou API) e comparada com o diretório. O sistema abre um **pull request no repositório do tenant** que desativa as contas de quem saiu e põe data de fim em terceiros. A decisão final de merge é de pessoa do órgão, como em qualquer mudança do tenant.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- Segue o modelo "tudo como código": o desligamento de conta fica em Git, com revisão e trilha de auditoria (`gestao/tudo-como-codigo`).
- O PR do comparador é aberto por bot, com a regra de autoria de `gestao/commits-do-painel-assinados-por-bot`.
- Não cobre recertificação periódica nem fluxo de aprovação de acessos. Isso fica para depois, se houver demanda.
- Tratamento de dados da folha exige base legal, RIPD e acesso restrito `[humano]`.
