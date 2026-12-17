# ESTUDO: Dokploy só com o núcleo Apache-2.0

Spec: `servidores/servidor-de-aplicacao` (T1, T2, parte de T3, T6 e T24; R1, R2, R7, R8, CA1, CA10 parcial). ADR: `servidores/edicoes-servidor-keycloak-dokploy`.
Data da prova: 17/12/2026. Versão testada: Dokploy **v0.31.12** (commit `62552c32d3f70d9fd07f790e5bc278154ecb1fbe`).
Ambiente: macOS arm64, Docker Desktop com 8 GB e 10 CPUs compartilhados com outras frentes (carga média do host entre 9 e 12 durante a prova). Tudo rodou num contêiner `docker:28-dind` privilegiado (`beta-dokploy-dind`) com Swarm próprio.

## 1. Resumo

| Pergunta | Resposta | Prova |
|---|---|---|
| A imagem oficial contém `/proprietary`? | **Sim.** Não como pasta, mas como código compilado e como fonte nos source maps. | §3.1 |
| Dá para tirar `/proprietary` do build? | **Sim, mas só com patch.** O núcleo importa o código pago em 39 linhas de 20 arquivos, então apagar as pastas quebra o build. Um patch de 13 stubs de servidor (5 serviços e 8 rotas) e 11 de interface resolve. | §3.2 |
| O Dokploy sem `/proprietary` funciona? | **Sim** no que o piloto usa: deploy, redeploy, rollback, banco gerenciado, backup S3, domínios. | §4 |
| O login do painel por OIDC com Keycloak funciona no núcleo? | **O fluxo de login funciona, mas o cadastro do provedor, o botão e a lista de origens confiáveis são do `/proprietary`.** Só consegui por INSERT no banco. Não recomendo. | §5 |
| oauth2-proxy na frente do painel, só o grupo `beta-ti`? | **Sim**, provado em §5.1 e de novo no Dokploy subido pelo módulo (§12). 6 a 9 MiB de RAM. | §5.1 |
| Custo | RAM do painel entre 140 e 225 MiB. Núcleo completo (painel, Postgres, Traefik e dockerd) entre 360 e 440 MiB parado. | §6 |

## 2. Licença (T1, T6)

Lido em `LICENSE.MD` do repositório oficial na tag v0.31.12:

> All content that resides under a "/proprietary" directory of this repository, if that directory exists, is licensed under the license defined in "LICENSE_PROPRIETARY". Content outside of the above mentioned directories or restrictions above is available under the "Apache License 2.0".

`LICENSE_PROPRIETARY.md` (Dokploy Source Available License, DSAL 1.0): o código pode ser usado em produção **só com acordo comercial válido** com a Dokploy; é proibido copiar, publicar e distribuir fora do uso de desenvolvimento e teste. Vale só para pastas `/proprietary`. O `gh api repos/Dokploy/dokploy/license` devolve `NOASSERTION` (licença mista).

Não existe uma pasta `/proprietary` na raiz. Existem **três**, espalhadas:

| Pasta | O que tem |
|---|---|
| `packages/server/src/services/proprietary/` | `audit-log`, `forward-auth`, `license-key`, `sso`, `whitelabeling` |
| `apps/dokploy/server/api/routers/proprietary/` | rotas `audit-log`, `cloud-server`, `custom-role`, `forward-auth`, `license-key`, `scim`, `sso`, `whitelabeling` |
| `apps/dokploy/src/components/proprietary/` | telas de SSO, auditoria, papéis, marca, licença, `enterprise-feature-gate` e também os botões de login com **GitHub e Google** |

O escopo comercial exato (o que a Dokploy vende) está na documentação deles e **não foi verificado**. O que se verificou é o que está no código.

Licenças dos componentes que a imagem do Dokploy traz ou que o laboratório usou (campo `license` da API do GitHub, via `gh`): nixpacks MIT, railpack MIT, rclone MIT, pack Apache-2.0, docker/cli Apache-2.0, buildx Apache-2.0, Traefik MIT, Gitea MIT, Valkey BSD-3-Clause, Keycloak Apache-2.0, oauth2-proxy MIT, restic BSD-2-Clause, nginx BSD-2-Clause, `distribution/distribution` (registry:2) Apache-2.0, `@better-auth/sso` MIT. Garage AGPL-3.0, lido no `LICENSE` da fonte (git.deuxfleurs.fr). Postgres: licença PostgreSQL (tipo BSD, OSI); o GitHub não classifica (`NOASSERTION`) e **não li o arquivo**, então fica "não verificado na fonte".

**MinIO está fora.** O repositório `minio/minio` é AGPL-3.0, mas está **arquivado** (`archived: true`, último push em 24/04/2026) e a última versão publicada é `RELEASE.2025-10-15T17-29-55Z`. Não recebe correção de segurança. Usei Garage.

**Redis 7.4+ está fora.** A tag `redis:7-alpine` hoje é a 7.4.12 (conferido com `redis-server --version`), com licença RSALv2/SSPL. O laboratório usa Valkey 8.1.13 (BSD-3-Clause).

## 3. Build (T1)

### 3.1 O que a imagem oficial inclui

`dokploy/dokploy:v0.31.12` (arm64, digest `sha256:1d4836323ae6db0ee0600d58fb097f974cf4e3915edcfd876733b87b56ff6df7`, 1,68 GB):

- `find / -ipath '*proprietary*'` devolve 0 caminhos, porque o código vem empacotado. Só essa varredura de caminho daria falso negativo.
- Os source maps `dist-server/chunks/*.map` listam as fontes `packages/server/src/services/proprietary/*.ts` e `apps/dokploy/server/api/routers/proprietary/*.ts` e **têm `sourcesContent`**, ou seja, o texto das fontes pagas. Nome de função só do código pago (`getForwardAuthServerStatus`) aparece no conteúdo dos maps.
- `dist/server/assets/` traz os pedaços de interface `sso-*.js`, `audit-logs-*.js`, `license-*.js` e `whitelabeling-*.js`.
- Em execução, as rotas existem e a checagem de licença (`hasValidLicense`) é que as bloqueia.

Conclusão: a imagem oficial **distribui** o código DSAL. Por isso o módulo `alicerce/infra/modulos/aplicacao` recusa `dokploy/dokploy` (variável `imagem_dokploy`, validação com `aceitar_imagem_upstream`). A recusa está correta pelo que se mediu aqui.

### 3.2 O núcleo importa o código pago

Fora das pastas `proprietary` (e dos testes), há 39 linhas de importação delas, em 20 arquivos: `packages/server/src/lib/auth.ts` (`createAuditLog`, `resolveOrganizationDefaultRole`), `services/permission.ts`, `services/server.ts`, `services/git-provider.ts`, `services/ownership-transfer.ts`, `src/index.ts` (`export *` de quatro arquivos), `routers/{server,user,git-provider,organization,application}.ts`, `api/root.ts` (oito rotas), `api/utils/audit.ts`, `server.ts`, `utils/billing.ts`, e na interface `routes/index.tsx`, `routes/register.tsx`, as rotas de configurações e `users/add-permissions.tsx`. A interface também chama `api.licenseKey`, `api.customRole`, `api.whitelabeling`, `api.forwardAuth` e `api.sso` fora das pastas pagas.

Por isso `rm -rf proprietary` não serve: o build quebra. A estratégia que funcionou, em `nucleo/`:

1. `aplicar-nucleo.sh` exporta a tag com `git archive` **excluindo** as três pastas (não apaga nada) e copia `stubs/`.
2. Os stubs vivem em pastas `beta-nucleo/` com o mesmo nome de arquivo, e o script troca por `perl` os caminhos `…/proprietary/…` por `…/beta-nucleo/…`.
3. Os stubs são código novo, sem texto copiado: `hasValidLicense` devolve sempre `false`; `createAuditLog` não faz nada; `getOrganizationOwnerId` é uma consulta de 5 linhas; as rotas `licenseKey`, `customRole`, `whitelabeling`, `forwardAuth` e `sso` devolvem valores neutros ou `FORBIDDEN`; `scim`, `auditLog` e `cloudServer` ficam vazias; os 11 componentes de interface renderizam `null` ou um aviso.
4. O `Dockerfile` do próprio Dokploy constrói a imagem, sem alteração.

Resultado (`nucleo/construir-nucleo.sh`): `beta-dokploy-nucleo:v0.31.12`, 1,68 GB, **construída em 2 min 25 s** na segunda execução, com cache de camadas (a primeira levou poucos minutos; não cronometrei). Varredura da imagem: 0 caminhos `proprietary`, 0 arquivos com os símbolos do código pago. Resta a palavra "proprietary" num comentário de `db/schema/user.ts`. Para comparação, a oficial dá 2 arquivos com os símbolos pagos.

Custo de manter: o patch cobre 39 linhas de importação em 20 arquivos nesta versão. Uma versão nova que importe mais um símbolo pago faz o build **falhar** (exportação inexistente), então a quebra é visível. Cada atualização do Dokploy exige reaplicar, construir e rodar `testar.sh` com `BETA_COM_DOCKER=1`. Também fica uma divergência de comportamento: a interface mostra "Recurso indisponível" nas páginas SSO, auditoria, marca, licença e papéis, e os botões de login GitHub e Google somem.

A Beta passa a distribuir uma imagem derivada do código Apache-2.0, o que a licença permite. Falta publicar com SBOM e assinatura (T10, `seguranca/cadeia-de-software-segura`).

## 4. Laboratório e implantação (T2, T3 parcial)

Montagem (`subir.sh`, reproduz o `install.sh` oficial lido em dezembro de 2026): dind, `swarm init`, rede overlay `dokploy-network`, secrets, serviço `dokploy-postgres` (postgres:16), serviço `dokploy` com o socket do Docker e `/etc/dokploy` montados, contêiner `dokploy-traefik` (traefik:v3.8.0). O painel respondeu em `http://127.0.0.1:13000`. Admin e chave de API criados por `dok.py init`, com senhas geradas na hora, fora do repositório.

| Prova | Resultado | Como conferir |
|---|---|---|
| Git local | **Gitea 1.24 (MIT)** em contêiner. O HTTP "burro" (nginx) falhou: `dumb http transport does not support shallow capabilities` (o Dokploy clona com `--depth 1`). O `git://` falhou: `You are trying to clone a ssh repository without a ssh key` (o Dokploy trata como SSH). | `git-lab.sh` |
| Deploy | App `Dockerfile` (nginx:alpine + `index.html`) clonado de `http://beta-dokploy-git:3000/lab/app.git`, construído e servido pelo Traefik no host `app.beta.test`. Resposta `app-exemplo versao=1`. | `curl -H 'Host: app.beta.test' http://127.0.0.1:18080/` |
| Atualização | Novo commit no Gitea e `application.deploy`: a resposta mudou para `versao=2`, depois 3, 4, 6. | idem |
| **`redeploy` não busca o Git** | Com commit novo no Gitea, `application.redeploy` reconstruiu e continuou em `versao=4`. Só `application.deploy` clona de novo. | `dok.py m application.redeploy` |
| Rollback | Exige **registry** configurado (`rollbackRegistryId`) e `rollbackActive=true`. Com um `registry:2` local (Apache-2.0, `localhost:5000` dentro do dind), cada deploy empurrou `localhost:5000/lab/<app>:vN` e gravou uma linha na tabela `rollback`. `rollback.rollback` na versão 1 (que era a `versao=3` do app) trocou a imagem do serviço e a resposta voltou de `versao=4` para `versao=3`. Sem registry **não há** rollback. | tabela `rollback` no Postgres do Dokploy |
| Banco gerenciado | `postgres:16` criado por `postgres.create` e `postgres.deploy`, 1000 linhas inseridas. | `psql` no serviço `beta-pg-exemplo-*` |
| Valkey como "Redis" | `redis.create` com `dockerImage=valkey/valkey:8.1.13-alpine3.25` subiu e respondeu `SET`/`INFO` (`valkey_version:8.1.13`, `redis_version:7.2.4` de compatibilidade). | `redis.deploy` |
| Backup para S3 | Destino Garage (`http://beta-dokploy-s3:3900`, bucket `backups`), `destination.testConnection` ok, `backup.create` com agenda `0 3 * * *` e `manualBackupPostgres`. Arquivo `…sql.gz` de 2957 bytes no bucket. | `s3-lab.sh`, `dok.py q backup.listBackupFilesByBackupId` |
| Restauração | O dump é **formato custom do `pg_dump`** (`PGDMP`), então restaura com `pg_restore`, não `psql`. Restaurado num banco novo: `1000 linhas, linha 1 .. linha 999`. | `restaurar-banco.sh` |
| Painel parado | `docker service scale dokploy=0`: o painel deixou de responder (000) e o app continuou servindo `versao=6` pelo Traefik. Depois da volta, o painel respondeu 200. | feito à mão |

Nenhuma etapa pediu licença nem chave. As funções usadas no piloto (T2) e a origem delas:

| Função | Origem |
|---|---|
| projetos, ambientes, aplicações, build por Dockerfile, domínios, Traefik | núcleo |
| deploy, redeploy, logs de deploy | núcleo |
| rollback (com registry) | núcleo (`routers/rollbacks.ts`) |
| bancos Postgres e Valkey, volumes | núcleo |
| destinos S3 e backup de banco, restauração manual | núcleo |
| chaves de API | núcleo (`user.createApiKey`, com `rateLimitEnabled:false`, veja §8) |
| SSO, auditoria, papéis customizados, SCIM, forward-auth, marca, chave de licença, login GitHub e Google | `/proprietary` (nenhum usado) |

**Não provado:** remoção do app (CA1 pede "removido sem erro de licença"). Não removi nada por causa da regra de exclusão; fica para depois da lista aprovada. O Swarm também reiniciou os serviços uma vez durante a prova (heartbeat do gerenciador estourou com o host a carga 10), o que não é defeito do Dokploy, mas é um risco do Swarm em nó único sobrecarregado.

## 5. Identidade (T3 parcial)

Keycloak 26.4 (Apache-2.0) no dind, realm `beta`, cliente confidencial `dokploy`, usuária `maria`.

1. `POST /api/auth/sso/register` devolve **404**. O `auth.ts` do núcleo lista `/sso/register` em `disabledPaths`. O cadastro só passa pela rota tRPC `sso` do `/proprietary`, que é a que confere a licença.
2. O plugin `sso()` (`@better-auth/sso`, MIT) **está ligado** no núcleo. Inseri uma linha em `sso_provider` por SQL e o `POST /api/auth/sign-in/sso` primeiro recusou: `The tokenEndpoint host … resolves to a non-publicly-routable address`. Para liberar, gravei `trustedOrigins` na tabela `user` por SQL. A tela e a rota que gerenciam isso também são do `/proprietary`.
3. Com a linha e a origem no banco, o fluxo completo funcionou (`oidc-teste.py`, `oidc-dentro.py`): Dokploy gerou a URL do Keycloak, a usuária entrou, voltou ao Dokploy e a sessão ficou como `maria@beta.local`, com papel `member` na organização.

Achado: **o login OIDC existe no núcleo, mas o cadastro, a tela e as origens confiáveis ficam do lado pago.** Usar por SQL é um caminho que o fornecedor não suporta, quebra a cada migração e exige decisão `[humano]` sobre o risco de licença (o código executado está fora de `/proprietary`, mas a intenção comercial da Dokploy é vender isso). O desenho do plano continua certo: **oauth2-proxy na frente do painel (R3)**. O botão de login do Dokploy continua local, então o painel terá dois logins (o do proxy e o do Dokploy) e uma conta de emergência (T14). O oauth2-proxy foi provado depois, em §5.1 a §5.3.

### 5.1 oauth2-proxy na frente do painel (provado em 17/12/2026)

oauth2-proxy v7.15.6 (MIT, arm64, `quay.io/oauth2-proxy/oauth2-proxy@sha256:c3415e8660af553f5e18f5d90db050614c02493c0ac6260ac59442f6d9b12048`) com Keycloak 26.4.7 (`start-dev`). Cliente `painel-apps` confidencial, PKCE S256, mapper de grupos (`groups`, sem caminho completo), grupo `beta-ti` com a usuária `maria`; `joao` existe no realm e fica fora do grupo. Flags que decidem o resultado: `--provider=keycloak-oidc --code-challenge-method=S256 --allowed-group=beta-ti --oidc-groups-claim=groups --skip-provider-button=true --upstream=http://dokploy:3000`. O segredo do cliente e o do cookie vão por variável de ambiente (`proxy-subir.sh`). `proxy-testar.sh` roda `proxy-teste.py` na rede do dind e imprime uma linha por prova:

| Prova | Resultado |
|---|---|
| Sem sessão, `GET /` | 302 para `/oauth2/start`, depois 302 para o `auth` do Keycloak com `code_challenge_method=S256`. Nenhum byte do Dokploy. |
| Sem sessão, `/api/auth/get-session`, `/api/trpc/user.get`, `/dashboard/projects` (com `Accept: application/json`) | 401 nos três |
| `maria` (grupo `beta-ti`), login no Keycloak | 200, página do Dokploy pelo proxy; `/oauth2/userinfo` traz `maria@beta.local` e `groups=[beta-ti, ...]` |
| Login local do Dokploy por trás do proxy (`/api/auth/sign-in/email`, `Origin` do proxy) | 200. O Dokploy aceita o `Origin` do endereço do proxy. |
| `joao` (fora do grupo), login correto no Keycloak | **403** e, depois, 401 nas rotas da API. Log do proxy: `[AuthFailure] Invalid authentication via OAuth2: unauthorized` |
| Log de auditoria | `AuthSuccess` com `maria@beta.local`; cada requisição leva usuário, host (`beta-dokploy-proxy:4180`), caminho e hora. O IP do cliente aparece como o da rede overlay (`10.0.1.14`); o IP real exige `--trusted-proxy-ip` e o Traefik na frente. |

Os mesmos 11 resultados saíram duas vezes: no laboratório da prova (Dokploy instalado por `subir.sh`) e no Dokploy subido pelo módulo `aplicacao` com `tofu apply` (§12).

Limite: o teste usa `http` e nomes de rede do dind, porque o Keycloak do laboratório só existe lá. Não provei `https` nem o navegador real. O teste confere o redirecionamento e o código, não o aspecto da tela. A prova de controle (mesmo `joao` com o proxy sem `--allowed-group`) não foi feita; o motivo do 403 está no log do proxy.

### 5.2 O limite de taxa do Dokploy

Com 300 chamadas seguidas a `/api/auth/get-session` pelo proxy, o Dokploy respondeu **429**. É o limite do better-auth, não do proxy. Testes e automação devem usar `/` ou a chave de API sem limite (§7).

### 5.3 Como o usuário do Dokploy se liga ao usuário do Keycloak

**Decisão:** não existe ligação técnica, e isso é de propósito. Conferi o código do núcleo: ele não aceita cabeçalho de usuário confiável (`X-Forwarded-Email` e parecidos não aparecem), e `/sso/register` está em `disabledPaths`. Então o proxy decide **quem entra na porta**, e o Dokploy decide **quem é o administrador lá dentro**, com a conta local dele.

- A conta local do Dokploy é uma **conta da TI**, criada na instalação com senha gerada, guardada no cofre do órgão. É a mesma conta de emergência de T14. O painel só é alcançável pelo proxy; sem Keycloak o acesso de emergência é pela máquina (rede interna ou VPN), por procedimento de T14.
- A chave que une os dois lados é o **e-mail**. O log do proxy diz quem abriu o painel e quando (`maria@beta.local`). O Dokploy não registra pessoa por ação neste núcleo (a auditoria dele é `/proprietary`). Quem usa a conta compartilhada fica identificado só pelo horário da sessão no log do proxy.
- Por que não uma conta Dokploy por pessoa: criar conta exige o convite do painel (não testei) e cada pessoa passa a ter duas senhas, sem ganho de segurança que o log do proxy já não dê. Se o órgão tiver mais de uma pessoa na TI e quiser ação por pessoa, é uma decisão `[humano]` a registrar depois, com teste do convite.
- Proteção contra desvio do proxy: o painel não publica porta (§12). A única entrada é o proxy no loopback e o Traefik.

## 6. Medidas (T5 parcial, CA10 só como referência)

`medir.sh` e `medir-cenarios.sh`: `docker stats --no-stream`, média de 3 amostras com 10 s de intervalo, dentro do dind (limite de 5 GB e 4 CPUs). A CPU é percentual de um núcleo. O "total dind" é o contêiner inteiro no host (inclui `dockerd` e `containerd`).

| Cenário | Dokploy | Postgres do Dokploy | Traefik | Total dind |
|---|---|---|---|---|
| Recém-subido, sem app (antes de qualquer deploy) | 197 MiB | 42 MiB | 30 MiB | 362 MiB |
| Núcleo sem app, depois dos testes | 224 MiB | 33 MiB | 77 MiB | 440 MiB |
| Núcleo com 1 app (nginx, 9 MiB) | 138 MiB | 49 MiB | 61 MiB | 398 MiB |
| Núcleo, 1 app, Postgres gerenciado (24 MiB) e Valkey (4 MiB) | 142 MiB | 33 MiB | 34 MiB | 431 MiB |
| Pico durante um deploy (clone e build) | 333 MiB | 48 MiB | 34 MiB | 591 MiB (com Gitea, registry e Garage ligados) |

CPU parada: 0,0 a 0,8% por contêiner e 1 a 2% no total. Pico de CPU do Dokploy no deploy: 3,2%.
oauth2-proxy v7.15.6 (`proxy-medir.sh`, média de 3 amostras): **6,2 MiB parado** e **8,8 MiB** depois de 300 requisições autenticadas ao painel; CPU 0,0%. Soma insignificante frente ao Dokploy.
Outros componentes do laboratório: Keycloak em `start-dev` 560 a 577 MiB, Gitea 87 a 125 MiB, registry 9 a 25 MiB, Garage 5 a 7 MiB.

Leitura: o Dokploy núcleo, com Postgres e Traefik, fica em torno de **250 a 350 MiB** e o total com o Docker em **360 a 440 MiB** sem apps. Os números oscilam (o Node coleta lixo a seu tempo), e o host estava sob carga. Eles **não** servem como hardware mínimo do porte P: isso exige máquina real e a medição com identidade na mesma caixa (CA10, `[humano]` T21).

Disco: dind 545 MB, volume do dind 3,3 GB, imagem oficial 1,68 GB e imagem núcleo 1,68 GB no host (349 MB em camadas comuns), `redis:7-alpine` 59 MB. Total da frente em torno de 7 GB.

## 7. Limites para uma prefeitura (item 6)

| Tema | O que se viu | Efeito |
|---|---|---|
| **HA do painel** | O `install.sh` cria o serviço `dokploy` com `--replicas 1` e `--constraint node.role==manager`, e um único `dokploy-postgres` com volume local. Não há modo ativo-ativo. | O painel é ponto único de falha. Com ele parado, os apps e o Traefik **continuam servindo** (provado, §4), mas ninguém implanta, faz rollback ou muda backup. |
| **Multi-nó** | Existem servidores remotos por SSH e nós Swarm (`cluster.ts`), mas o Swarm tenta **puxar** a imagem do app como `beta-app-exemplo:latest` num registry que não existe (visto em `pulling image failed … denied` no log do dockerd). Em vários nós, toda imagem precisa de registry. O Postgres e o `/etc/dokploy` do painel ficam num nó só. | Porte M com mais de um nó exige registry próprio (o `registry:2` serve) e backup do Postgres do Dokploy. **Não testei** com mais de um nó. |
| **Atualização do Dokploy** | O contêiner roda `migration.mjs` (migrações do Drizzle) a cada partida, antes do servidor. O `update-order` é `stop-first`: o painel fica fora enquanto troca. Não há retorno automático de esquema de banco. **Não testei** uma atualização entre versões. | Atualizar = snapshot do volume `dokploy-postgres` e de `/etc/dokploy`, troca da imagem, e voltar o snapshot se falhar (T19). Cada versão exige reconstruir a imagem núcleo (§3.2). |
| **Saída do fornecedor** | Os apps são serviços Swarm de imagens OCI comuns. O estado do painel (projetos, domínios, variáveis, destinos) está no Postgres do Dokploy e em `/etc/dokploy`. O código sob Apache-2.0 fica com a Beta. A Dokploy pode mudar a licença das versões futuras. | Guardar a tag v0.31.12 e o patch (`nucleo/`) com a imagem construída, e manter o catálogo em compose comum (R6, R11). A prova com Coolify ou k3s (T4) **não foi feita aqui**. |
| **Registry obrigatório para rollback** | Sem `rollbackRegistryId`, o rollback não existe (§4). | O servidor precisa de um registry local no pacote. |
| **Chaves de API** | `user.createApiKey` sem `rateLimitEnabled:false` cria chave com o limite padrão do better-auth, que deu `UNAUTHORIZED` depois de poucas chamadas. | Automação (T11, T16) deve criar chaves sem limite ou com limite alto. |
| **Dois logins** | Sem o SSO do painel, vale o login local do Dokploy mais o do oauth2-proxy. | Aceito pela spec (R3, T14). |
| **Swarm sob carga** | Uma vez o gerenciador perdeu o heartbeat e o Swarm reiniciou os três serviços, com o painel indisponível por alguns segundos (não cronometrei). | Reservar CPU e RAM; monitorar (R10). |

## 8. O módulo `alicerce/infra/modulos/aplicacao` (corrigido em 17/12/2026)

A primeira leitura (código, sem execução) achou cinco problemas. O módulo foi reescrito e executado (§12).

| Achado | Correção |
|---|---|
| Subia `redis:7-alpine` (7.4.12, RSALv2/SSPL) e passava `REDIS_URL`. O Dokploy 0.31 não usa Redis. | Redis removido (variável, imagem, volume, contêiner). Teste `sem_redis`. |
| Postgres e Dokploy como contêineres comuns, com `DATABASE_URL`. | Serviços Swarm `dokploy-postgres` e `dokploy` e secrets `POSTGRES_PASSWORD_FILE` e `BETTER_AUTH_SECRET_FILE`, como o `install.sh`. Rede overlay `dokploy-network` (attachable). Nomes fixos: o Dokploy os procura. |
| `/etc/dokploy` como volume nomeado. | Bind do host, mesmo caminho nos dois lados (`dir_dokploy`). O Swarm não cria a origem do bind: um contêiner `...-apps-preparo`, que nunca executa, faz o Docker criar o diretório. |
| Sem Traefik e sem registry. | `dokploy-traefik` (lê o `traefik.yml` que o Dokploy grava; reinicia até o arquivo existir) e registry `registry:2` no loopback (rollback). |
| Painel publicado em `127.0.0.1:3000` pelo contêiner. | **Swarm só publica porta em todas as interfaces**, então o painel **não publica porta**. Só o oauth2-proxy publica, em `127.0.0.1:4180`. |
| Imagem sem digest. | Aceita a imagem Beta por digest (`exigir_digest = true` recusa tag). A oficial continua recusada, também com registro explícito (`docker.io/dokploy/dokploy@sha256:...`). |

O oauth2-proxy entra quando `oidc` é definido (cliente, emissor, URL pública, `oidc_client_secret` sensitive). Grupo vazio é recusado: liberaria o realm todo. Sem `oidc`, o painel fica sem acesso externo.

Pré-requisito que o módulo **não** cumpre: o Docker do host já é manager Swarm (o provedor não faz `swarm init`). [humano] ou playbook.

## 9. Não verificado

- Escopo comercial exato do `/proprietary` e o que a Dokploy cobra.
- Licença do Postgres lida na fonte; licenças de componentes menores dentro da imagem (apt, Node, pnpm).
- Remoção de app e de banco pelo Dokploy (CA1, parte final).
- Atualização entre versões do Dokploy, falha injetada e retorno (CA6).
- Multi-nó, servidor remoto por SSH, HA.
- Cloudflare Access (T7). O oauth2-proxy está provado só em http, sem navegador real (§5.1).
- Coolify e k3s com o mesmo app (T4, CA8).
- O módulo `aplicacao` em Linux amd64, em máquina real e com mais de um nó (só arm64, dind de um nó, §12). Destruição (`tofu destroy`): não executada, exige lista aprovada.
- Imagem oficial em execução: só inspecionada, não subida. Por isso o botão "atualizar servidor" não foi exercitado contra a imagem oficial (§14.4): a recusa foi provada na imagem Beta, e o comportamento antigo foi lido no código e na varredura da imagem anterior (4 arquivos com `dokploy/dokploy:` e serviços da Dokploy Inc.).
- `tofu apply` do módulo com o digest da imagem de T31 (§14.4): o plano troca também o oauth2-proxy e o `docker_image`, o que apaga recursos.
- Hardware mínimo do porte P, com e sem Incus (CA10).
- Comportamento de um usuário `member` criado por SSO sobre os projetos (só vi o papel).

## 10. Itens `[humano]`

- Decidir se a TI usa uma conta Dokploy por pessoa (§5.3). O padrão provado é uma conta da TI, com a senha no cofre.
- T24: decidir entre imagem Beta (núcleo + patch) e troca por Coolify. Com os dados, a imagem Beta é viável (build de poucos minutos, patch pequeno), mas é manutenção a cada versão.
- Decidir se o caminho SSO por SQL (§5) pode ser usado. Recomendo não usar.
- Publicar a imagem Beta com SBOM e assinatura e fixar o digest.
- Conferir com a Dokploy ou com jurídico se distribuir a imagem derivada está dentro da DSAL, que só trata dos arquivos `/proprietary` (a Beta não os inclui).

## 12. O módulo aplicado de verdade (T28, T29)

Ambiente: segundo dind, `beta-dokploy-dind-tofu` (volume `beta-dokploy-dind-tofu-data`), Swarm de um nó. Raiz de laboratório em `tofu-aplicacao/` e `aplicar-modulo.sh` (sem `destroy`). OpenTofu `ghcr.io/opentofu/opentofu:1.13`, provedor `kreuzwerker/docker` ~> 4.0. A imagem Beta foi enviada a um registry de origem (`localhost:5000/beta/dokploy-nucleo`) e o módulo a puxou **por digest** (`sha256:769025ed...c6d9`) com `exigir_digest = true`.

| Prova | Resultado |
|---|---|
| `tofu plan` | 20 recursos a criar |
| `tofu apply` | 20 criados, 0 erros, na primeira execução. Dokploy `1/1` (healthy), `dokploy-postgres` `1/1`, Traefik e proxy em pé, registry em `127.0.0.1:5001` |
| Segundo `tofu plan` | **No changes** (depois de ignorar no ciclo de vida o que o Swarm preenche: plataformas e digest do Postgres) |
| Painel | O serviço `dokploy` não tem porta publicada (`Endpoint.Ports` nulo) |
| Traefik | Responde 404 em `:80` (sem rota), contêiner com 0 reinícios |
| Registry | `GET /v2/` devolve `{}`; `docker push localhost:5001/lab/teste:v1` ok |
| oauth2-proxy do módulo | Os 11 testes de §5.1 passaram contra o Dokploy do módulo |
| `BETA_COM_DOCKER=1 sh alicerce/infra/testar.sh` | `infra: ok`; `tofu test` do módulo: 12 passaram, 0 falharam; os demais módulos e os tenants também passaram |

Achado que muda o desenho: **o botão "atualizar servidor" do painel troca a imagem para a oficial.** `packages/server/src/services/settings.ts` linha 301 executa `docker service update --force --image dokploy/dokploy:<tag> dokploy`. Quem clicar instala a imagem com `/proprietary` e desfaz a decisão da ADR. Mitigação feita na T31, em §14.

Achado menor: o `traefik.yml` gerado pelo Dokploy traz `api.insecure: true` e o e-mail ACME `test@localhost.com`. O painel do Traefik não é publicado, mas o e-mail de ACME precisa vir do tenant.

Não provado: o rollback do Dokploy usando o registry do módulo (provado no laboratório anterior, §4, com outro registry), TLS/ACME, multi-nó, atualização do módulo para uma imagem nova.

## 14. Atualização pelo painel e saídas para a Dokploy Inc. (T31)

### 14.1 Escolha

Duas opções: (a) a rota de atualização falha com mensagem clara; (b) a atualização aponta para uma imagem configurável por variável, com digest obrigatório. Escolhi **(a)**. A Beta atualiza por `tofu apply` do módulo com o digest da imagem assinada (T10, T27); então não existe atualização pelo painel para proteger, e (b) acrescentaria código novo no painel (validar digest, ler variável, garantir que o painel tem acesso ao registry) para um caminho que ninguém deve usar. A recusa não tem configuração que possa ser mal posta. Só no monitoramento (14.2) usei a variável com digest, porque ali a imagem é uma opção de produto que a Beta ainda pode querer.

### 14.2 O que o patch faz (`nucleo/neutralizar-saidas.sh`, chamado por `aplicar-nucleo.sh`)

Cada troca confere o resultado e o script **falha** se o trecho não existir mais (versão nova do Dokploy), em vez de seguir com o código antigo.

| Ponto no núcleo | Antes | Agora |
|---|---|---|
| `routers/settings.ts` `updateServer` (o botão) | `docker service update --image dokploy/dokploy:<última>` | `FORBIDDEN`: "Atualização pelo painel desativada: atualize pelo pipeline da Beta (imagem compilada)." O painel mostra a mensagem num aviso. |
| `services/settings.ts` `reloadDockerResource("dokploy")` (rota `reloadServer`, "reiniciar servidor") | também usava `--image dokploy/dokploy:<versão>`; **achado novo**, não estava na T31 | `docker service update --force dokploy`, sem `--image` |
| `services/settings.ts` `getUpdateData` | consulta `hub.docker.com/v2/repositories/dokploy/dokploy/tags` e anuncia atualização | devolve "sem atualização" sem sair para a rede (o aviso de versão nova some) |
| `setup/monitoring-setup.ts` | puxa `dokploy/monitoring:latest` (ou `canary`) | só roda com `BETA_IMAGEM_MONITORAMENTO=<imagem>@sha256:<64 hex>`; sem ela, erro explicando |
| `utils/crons/enterprise.ts` (`LICENSE_KEY_URL`) | `https://licenses-api.dokploy.com` | `https://licencas.invalid` |
| `utils/tracking/posthog.ts` | só nuvem (`IS_CLOUD`), host `us.i.posthog.com` e chave do projeto da Dokploy | host `telemetria.invalid`, chave vazia; fica desligado mesmo com `IS_CLOUD=true` |

### 14.3 Varredura: o que mais fala com a Dokploy Inc.

Registrado e decidido:

- **Já inerte no autohospedado (`IS_CLOUD` falso):** PostHog no servidor e no navegador, GTM e tag HubSpot (`components/shared/analytics.tsx`, só com `isCloud`), envio de contato ao HubSpot em `lib/auth.ts`, `app.dokploy.com` em e-mails e `services/admin.ts`, cobrança Stripe e servidores em nuvem. Conferido em execução: `settings.isCloud` devolve `false` e `settings.getPostHogConfig` devolve `null`. A biblioteca `posthog-js` do navegador continua no bundle com o host padrão dela, mas só roda com chave vinda do servidor (nula). A varredura de `us.i.posthog.com` olha só `dist-server`.
- **Licença:** o cron `initEnterpriseBackupCronJobs` só consulta usuários com licença válida marcada; no núcleo nenhum, porque `hasValidLicense` é sempre falso. `apps/dokploy/server/utils/enterprise.ts` (validar, ativar e desativar licença) fica sem chamador, pois as rotas de licença são stubs; a URL agora é `.invalid` de qualquer forma.
- **Catálogo de templates:** `templates.dokploy.com` é buscado quando a pessoa abre o catálogo de templates do painel (`fetchTemplatesList`). Só leitura, mas traz `docker-compose` de terceiros para dentro do servidor. **Não neutralizei**: isso depende do catálogo da Beta (T9). Enquanto isso, bloquear a saída para `templates.dokploy.com` no firewall do servidor. `[humano]`
- **Instalação de servidor remoto (`setup/server-setup.ts`):** baixa Docker de `get.docker.com`/`download.docker.com` e o plugin compose do GitHub. É Docker Inc., não Dokploy, e só vale com servidor remoto por SSH, fora do escopo de nó único.
- **Docker Hub:** o Dokploy puxa `traefik` e `postgres` de nomes oficiais, não de `dokploy/*`. Quem fixa digest dessas imagens é o módulo (T10).
- **Build da imagem:** o `Dockerfile` do Dokploy baixa em tempo de build `nixpacks.com`, `railpack.com` e `rclone.org` com `curl | bash`, e `download.docker.com`. São da Railway e de terceiros, não da Dokploy Inc., mas sem versão nem digest fixados. Fica para a cadeia de software segura (`seguranca/cadeia-de-software-segura`, T10).
- **Marca e links:** links para `github.com/dokploy/dokploy` e `docs.dokploy.com` na interface. Não são chamadas.

### 14.4 Provas (imagem reconstruída, mesmo nome `beta-dokploy-nucleo:v0.31.12`; a anterior ficou com a tag `…-antes-t31`)

1. **Varredura da imagem** (`nucleo/construir-nucleo.sh`, agora com 3 contagens): 0 caminhos `proprietary`, 0 arquivos com símbolos do código pago, 0 arquivos com `dokploy/dokploy:`, `hub.docker.com/v2/repositories/dokploy`, `licenses-api.dokploy.com` ou `dokploy/monitoring:` em `/app/dist` e `/app/dist-server`, mais 0 com `us.i.posthog.com` ou a chave `phc_…` em `/app/dist-server`. A imagem anterior dá 4 arquivos na contagem de imagem e serviço, então a varredura realmente reprova. A mesma varredura rodou **dentro do contêiner em execução** no laboratório: `proprietary=0 simbolos=0 imagem_ou_servico_dokploy=0 posthog_servidor=0`, e `IS_CLOUD=true` ausente.
2. **Imagem no laboratório `beta-dokploy-dind-tofu`**: enviada ao registry de origem `localhost:5000/beta/dokploy-nucleo`, digest `sha256:79a0ef1a6856a37bb6081785a9e97341311de3a525c1a598bb28d864b21f6478`, e o serviço `dokploy` atualizado para esse digest (`docker service update --image`, 1/1 healthy). O banco do laboratório anterior abriu sem erro de migração, a conta de admin entrou.
3. **Botão e rotas** (`api-dentro.sh`, chave de API nova):
   - `settings.updateServer` devolveu `HTTP 403` com a mensagem da Beta; a imagem do serviço continuou igual.
   - `settings.getUpdateData` devolveu `{"latestVersion":null,"updateAvailable":false}`.
   - `settings.reloadServer` reiniciou o serviço e a imagem continuou o mesmo digest.
   - `admin.setupMonitoring` devolveu o erro de "Monitoramento desativado" (e só apareceria uma imagem com a variável por digest).
   - `settings.isCloud` = `false`; `settings.getPostHogConfig` = `null`.
4. **Deploy e rollback pelo registry do módulo** (`registry:2` em `127.0.0.1:5001`, aplicado pelo módulo na §12): projeto, app de Dockerfile do Gitea do laboratório, `rollbackActive=true`, registry `localhost:5001`. Três deploys deram `versao=1`, `2`, `3` (tags `v1 v2 v3` no registry, três linhas de rollback). `rollback.rollback` na `v1` trocou a imagem do serviço para `localhost:5001/lab/beta-dokploy-t31-yaebnr:v1` e a resposta voltou de `versao=3` para `versao=1`.
5. `sh testar.sh` (sem Docker) e `BETA_COM_DOCKER=1` conferem a presença da neutralização e da varredura e, com o laboratório em pé, a recusa de `updateServer` e a imagem do serviço inalterada.

### 14.5 Limites

- **Módulo:** o `tofu apply` com o digest novo **não** foi feito. O plano trocava, além do serviço, o `docker_image` (apaga a imagem antiga no dind) e o contêiner do oauth2-proxy (porta `127.0.0.1:4180` sumiu do estado depois de reiniciar o dind, e o proxy estava em reinício porque o Keycloak do laboratório está parado). Os dois são remoções, então exigem lista aprovada. Atualizei só o serviço por `docker service update --image <digest>`, que é o mesmo efeito do módulo sobre o serviço. O estado do OpenTofu no laboratório ficou com o digest antigo e vai mostrar a diferença no próximo plano.
- `admin.setupMonitoring` gravou a configuração de métricas de teste no banco do laboratório antes de falhar no `getMonitoringImage`; é dado de laboratório. Em produção, o formulário de métricas do painel falha do mesmo jeito até existir imagem Beta de monitoramento, e o cadastro de servidor remoto com métricas ligadas também.
- O botão não foi exercitado pela interface (sem navegador); foi pela rota tRPC que ele chama. O componente mostra `error.message` num aviso (lido em `update-webserver.tsx`).
- Rotas de atualização do Traefik (`reloadTraefik`) e outras não foram alteradas: usam `traefik:<versão>` oficial do Docker Hub, não `dokploy/*`.
- A recusa vale para esta versão (v0.31.12). Cada atualização do Dokploy reaplica o patch; se o código mudar, o script falha na hora, e a varredura reprova se aparecer outro `--image dokploy/dokploy:`.
- `git-lab.sh` agora aceita `BETA_DOKPLOY_DIND` e **sobrescreveu** `/tmp/beta-dokploy/estado/gitea.pw` com a senha do Gitea do dind-tofu; a senha do Gitea do primeiro laboratório (`beta-dokploy-dind`, parado) se perdeu. É dado de laboratório; o Gitea de lá só abre com `gitea admin user change-password` dentro do contêiner.

## 13. Limpeza proposta

Nada foi apagado. Contêineres `beta-dokploy-dind` e `beta-dokploy-dind-tofu` parados (o segundo ainda guarda o app `t31`, o Gitea e a imagem nova). Proposta, que só vale depois de aprovação da lista pelo dono:

| Recurso | Tamanho | Motivo |
|---|---|---|
| contêiner `beta-dokploy-dind` | 430 kB (camada) | laboratório da prova de §4 e §5 |
| contêiner `beta-dokploy-dind-tofu` | 770 kB (camada) | laboratório do módulo (§12) |
| volume `beta-dokploy-dind-data` | 3,3 GB | Docker interno do primeiro laboratório |
| volume `beta-dokploy-dind-tofu-data` | 3,2 GB | Docker interno do segundo laboratório |
| imagem `beta-dokploy-nucleo:v0.31.12` | 1,68 GB | imagem Beta de T31; só apagar depois de publicada (T27) |
| imagem `beta-dokploy-nucleo:v0.31.12-antes-t31` | 1,68 GB (camadas quase todas compartilhadas) | imagem anterior, mantida só para provar que a varredura reprova; apagar depois de T31 aceita |
| `/tmp/beta-dokploy/nucleo-v0.31.12/` | 53 MB | árvore exportada e corrigida de T31 (a `nucleo/` antiga é a de antes) |
| `/tmp/beta-dokploy/{build-t31.log,dt.sh,api.sh,app.out}` e `estado/{k.json,api.key.t31,app-t31.id}` | menos de 100 kB | logs, atalhos e chave de API do laboratório de T31 |
| dentro do dind-tofu: contêiner `beta-dokploy-git`, volume `beta-dokploy-git-data`, serviço `beta-dokploy-t31-yaebnr`, imagens `gitea/gitea:1.24`, `curlimages/curl`, `nginx:alpine`, `beta-dokploy-nucleo` (as duas tags) | menos de 1,5 GB, somem com o volume do dind | prova de T31; somem junto com `beta-dokploy-dind-tofu-data` |
| `/tmp/beta-dokploy/` (`nucleo`, `nucleo-repro`, `fonte`, `build.log`, `schema.json`, `install.sh`) | cerca de 165 MB | fontes e logs de build |
| `/tmp/beta-dokploy/estado/` | 112 kB | senhas e chaves do laboratório (geradas na hora) |

Dentro dos dind há `beta-dokploy-proxy`, `beta-lab-apps-proxy`, Keycloak, registries, Gitea e Garage; somem junto com os volumes.
