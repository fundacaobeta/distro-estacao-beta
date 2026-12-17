# Bitwarden nas estações com servidor Vaultwarden

- **Domínio:** servidores
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issue #70; estudo em `alicerce/senhas/ESTUDO.md`

## Contexto
O dono decidiu em 16/12 que todas as estações terão o Bitwarden. O estudo de 17/12 comparou as três opções de servidor:
- **Bitwarden em nuvem:** organização grátis só com 2 usuários. SSO e políticas ficam no plano Enterprise, cerca de US$ 504 mil por ano para 7 mil usuários a preço de tabela.
- **Bitwarden self-hosted:** exige licença para organizações, e o `LICENSE_BITWARDEN.txt` §2.1 limita SSO e SCIM a desenvolvimento e teste.
- **Vaultwarden 1.37.5 (AGPL-3.0):** organizações, coleções e SSO OIDC sem custo, mas não é afiliado à Bitwarden.

O app desktop é Electron, e a RAM dele ainda não foi medida.

## Decisão
- O servidor é o **Vaultwarden**, uma instância por tenant, com os **clientes oficiais do Bitwarden**.
- A **extensão** vai em todas as edições, instalada à força pelo Chromium e com a URL do servidor por managed storage.
- O **app desktop** entra só na edição **Comum**. A **Lite** e a **Escolar** ficam só com a extensão.
- O app desktop é a build `oss-` em `.deb`, reempacotada no repositório apt assinado da Beta. Flatpak, snap e AppImage não entram.

## Status
Aceito (decisão do dono, 17/12/2026).

## Consequências
- A Bitwarden não dá suporte a clientes oficiais contra o Vaultwarden, então uma mudança de protocolo nos clientes pode quebrar a combinação. É preciso fixar versões e testar na atualização (risco #48).
- Os grupos `sec-*` do Keycloak não viram coleções sozinhos. Falta decidir entre um sincronizador e a gestão manual.
- O salvamento de senhas do próprio Chromium deve ser desligado (`PasswordManagerEnabled=false`) para não haver dois cofres.
- O bootstrap da organização é por API, porque o `bw` não cria organização.
