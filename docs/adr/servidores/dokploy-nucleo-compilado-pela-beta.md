# Dokploy compilado pela Beta só com o núcleo Apache, com login pelo oauth2-proxy

- **Domínio:** servidores
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issue #17; prova em `alicerce/servidor/poc/`; ADR `servidores/edicoes-servidor-keycloak-dokploy`

## Contexto
A ADR `servidores/edicoes-servidor-keycloak-dokploy` manda usar só o núcleo Apache-2.0 do Dokploy. A prova de 17/12/2026 achou três coisas:
- A imagem oficial (`dokploy/dokploy:v0.31.12`) traz o código das pastas `/proprietary` (licença DSAL). Ele aparece nos source maps e nas rotas, bloqueadas por `hasValidLicense`.
- O núcleo importa essas pastas em 39 linhas de 20 arquivos. Com 24 substitutos pequenos, a imagem compila e roda sem elas, e o deploy, o rollback, os bancos e o backup funcionam.
- O login OIDC do painel existe no núcleo (plugin `sso()` do better-auth, MIT), mas só é configurável pelo `/proprietary`.

## Decisão
- A Beta compila a imagem do Dokploy a partir da tag, sem as pastas `/proprietary`, pelo patch de `alicerce/servidor/poc/nucleo/`. A imagem é publicada com SBOM e assinatura (cosign com chave própria), como o Fleet em `gestao/fleet-free-compilado-pela-beta`.
- O login do painel passa pelo **oauth2-proxy** (MIT) com o Keycloak na frente do painel. O SSO não é configurado por INSERT no banco.
- O Redis do módulo `alicerce/infra/modulos/aplicacao` sai. O Dokploy 0.31 não usa Redis. Quando houver necessidade de Redis, entra o Valkey.
- O registry local (`registry:2`, Apache-2.0) faz parte da edição servidor, porque o rollback depende dele.
- O backup vai para o Garage (AGPL-3.0). O MinIO fica fora, porque o repositório foi arquivado em 24/04/2026.

## Status
Aceito (delegado), em 17/12/2026, por delegação do dono. O dono pode revê-lo a qualquer momento.

## Consequências
- Cada versão nova do Dokploy exige reaplicar o patch e conferir que nenhum símbolo pago entrou. A varredura da prova faz isso.
- Sem HA: o painel tem uma réplica e um Postgres. Com o painel parado, os apps e o Traefik continuam servindo.
- O Dokploy roda migrações a cada partida e não tem reversão de esquema. Antes de atualizar, é obrigatório fazer backup do Postgres do painel.
- Se o patch ficar caro de manter, a alternativa a avaliar é o Coolify (T4).
