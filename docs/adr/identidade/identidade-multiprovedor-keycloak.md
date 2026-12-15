# Identidade multiprovedor com Keycloak como broker

- **Domínio:** identidade
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #4, #16, #47 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono disse que o AD é só uma das formas: há Google, Entra, Keycloak, SAML e OIDC, porque cada prefeitura está num cenário (#16). Login de aplicativo (SAML ou OIDC) é diferente de login na máquina (LDAP, Kerberos, SSSD).

## Decisão
A Beta aceita a fonte de identidade que a prefeitura já tem (AD, LDAP, Entra, Google) e oferece diretório próprio quando ela não tem. O **Keycloak** é o broker para aplicativos (OIDC e SAML). O login na estação usa SSSD com o diretório (AD ou LDAP com Kerberos) e cache offline. **O login na estação com conta Entra ou Google é suportado** (decisão do dono, pergunta 24a), via Keycloak como intermediário.

## Status
Aceito.

## Consequências
- O contrato de identidade (atributos, grupos, realms) é definido em `identidade/servidor-de-identidade`.
- gov.br serve ao cidadão, não ao login do servidor na estação.
- Login de estação com Entra e Google precisa de caminho testado via Keycloak, com o provedor `idp` do SSSD ou equivalente, e entra nos critérios de aceite de `identidade/identidade-na-estacao`.
