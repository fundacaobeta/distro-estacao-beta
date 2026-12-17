# Painel do BETA Control: Fleet Free compilado pela Beta, com SSO SAML 2.0

- **Domínio:** gestao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #54, #48, #16 (fundacaobeta/distro-estacao-beta); decisão D5 delegada

## Contexto
`gestao/beta-control-uem-multiplataforma` manda decidir o painel por prova de conceito entre Fleet Free e OpenUEM. O Fleet mistura código livre (MIT) e código comercial no diretório `ee/`, e o Fleet Premium está fora pela regra de custo zero (`produto/custo-zero-de-licenca`). O Keycloak do tenant fala OIDC e SAML 2.0.

## Decisão
O painel padrão do BETA Control é o **Fleet Free compilado pela Beta a partir do fonte, sem o código de `ee/`**. O SSO dos operadores é **SAML 2.0 com o Keycloak**, e a spec passa a aceitar "OIDC ou SAML 2.0". Se o build sem `ee/` se mostrar inviável, o fallback é o **OpenUEM**. A prova de conceito com 50 máquinas continua valendo para confirmar o padrão e medir o fallback.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O pacote do Fleet que a Beta distribui é build próprio, assinado pela cadeia da Beta (`seguranca/cadeia-de-software-segura`). A Beta passa a manter o build e a acompanhar as versões do Fleet.
- A varredura de CA11 de `gestao/beta-control-uem` precisa provar que nada de `ee/` é carregado.
- Funções que o Fleet vende (bloqueio e limpeza remota, papéis) continuam cobertas por componentes livres, como já diz a spec.
- Verificar na T2 se o Fleet Free sem `ee/` oferece SAML; se não oferecer, o painel cai no fallback OpenUEM, que é a saída já prevista.
