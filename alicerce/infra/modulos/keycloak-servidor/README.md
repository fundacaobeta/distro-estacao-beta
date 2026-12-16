# keycloak-servidor

Contêiner Keycloak do tenant. Modo `dev` (H2, só laboratório) ou `producao` (exige `db_url` e `hostname`). Só termina quando o healthcheck da porta de gestão responde. Em produção o servidor roda em VM instalada por Ansible. Este módulo serve ao laboratório e ao nó único de porte P.

**Provedores:** kreuzwerker/docker

**Teste:** `alicerce/infra/tofu.sh modulos/keycloak-servidor test`
