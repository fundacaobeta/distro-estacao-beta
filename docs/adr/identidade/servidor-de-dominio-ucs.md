# Servidor de domínio: UCS como primeira opção

- **Domínio:** identidade
- **Data:** 2026-12-15
- **Status:** Aceito (escolha delegada pelo dono; sujeita à prova de conceito)
- **Fontes:** issues #16, #47 (fundacaobeta/distro-estacao-beta)

## Contexto
Para o servidor de domínio, as opções eram usar o UCS da Univention (Debian com Samba AD, App Center e Keycloak, código majoritariamente AGPL) ou montar Samba AD com Keycloak (#47). O dono delegou a escolha (pergunta 8c). Com a equipe mínima, um produto integrado reduz trabalho de integração e manutenção.

## Decisão
A primeira opção é o **UCS (Nubus), na edição gratuita**. Ele é validado numa prova de conceito de duas semanas com estes critérios eliminatórios: custo zero confirmado nos termos de uso, compatibilidade com AD (ingresso de Windows e Linux, GPO para Windows), Keycloak integrado, uma instância por prefeitura, atualização e backup documentados. Se algum critério falhar, a Beta monta Samba AD com Keycloak por OpenTofu.

## Status
Aceito (escolha delegada pelo dono; sujeita à prova de conceito).

## Consequências
- Dependência do roteiro da Univention, que em 2026 passou a priorizar a marca Nubus. Exige espelho da última versão aberta (`produto/politica-de-licencas-osi-fsf`).
- A prova de conceito precisa ler os termos de uso para operação de várias prefeituras `[humano]`.
