# Edições servidor com Keycloak e Dokploy no núcleo Apache

- **Domínio:** servidores
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #15, #17, #47 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono definiu as edições servidor (identidade e aplicação) com Keycloak e Dokploy (#15). O SSO, a auditoria e o SCIM do Dokploy ficam na pasta `/proprietary`, sob licença source available (#17, #47).

## Decisão
Há edições servidor de **identidade** (diretório e Keycloak) e de **aplicação** (Dokploy). O Dokploy é usado **só no núcleo Apache-2.0**, sem a pasta `/proprietary`. SSO e auditoria do painel ficam fora dele (Keycloak com oauth2-proxy, logs do host). Coolify e k3s entram na prova de conceito como alternativas.

## Status
Aceito.

## Consequências
- O build precisa remover ou ignorar `/proprietary` e provar que nada usado depende dela.
- Com a equipe mínima, preferir nó único e Docker Compose no porte pequeno.
