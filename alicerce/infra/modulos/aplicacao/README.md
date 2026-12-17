# aplicacao

Papel Aplicação: Dokploy (build Beta sem `/proprietary`), Postgres do painel, Traefik, registry local e oauth2-proxy com Keycloak. Desligado por padrão.

- **Swarm.** Cria a rede overlay `dokploy-network`, os secrets e os serviços `dokploy` e `dokploy-postgres`. O Docker do host precisa já ser manager Swarm (`docker swarm init`, fora do módulo). `/etc/dokploy` é bind do host (`dir_dokploy`).
- **Imagem.** `imagem_dokploy` sem padrão. Recusa `dokploy/dokploy` (também com registro explícito). Em produção use `nome@sha256:...` e `exigir_digest = true`.
- **Painel.** Não publica porta (o Swarm só publica em todas as interfaces). O acesso é pelo oauth2-proxy em `127.0.0.1:<porta_proxy_host>`, criado quando `oidc` e `oidc_client_secret` são definidos. Só o grupo `oidc.grupo_permitido` (padrão `beta-ti`) passa, com PKCE S256.
- **Registry.** `registry:2` em `127.0.0.1:<porta_registry_host>`. O rollback do Dokploy só existe com ele.
- **Sem Redis.** O Dokploy 0.31 não usa.
- **Pendente (T31):** o botão "atualizar servidor" do painel troca a imagem para a oficial.

Prova real (`tofu apply` em dind com Swarm): `alicerce/servidor/poc/ESTUDO.md` §12 e `aplicar-modulo.sh`.

**Provedores:** kreuzwerker/docker, hashicorp/random

**Teste:** `alicerce/infra/tofu.sh modulos/aplicacao test`
