# PoC do servidor de aplicação: Dokploy só com o núcleo Apache-2.0

Prova em contêiner (Mac arm64) da spec [servidores/servidor-de-aplicacao](../../../docs/specs/servidores/servidor-de-aplicacao/spec.md). Resultado e fontes em [ESTUDO.md](ESTUDO.md).

**Resultado curto:** a imagem oficial `dokploy/dokploy` distribui o código `/proprietary` (compilado e nos source maps). O build só com o núcleo exige um patch pequeno, que está em `nucleo/` e funcionou: deploy, redeploy, rollback, banco gerenciado e backup para S3 local. O login OIDC nativo do painel não tem caminho suportado no núcleo, e o oauth2-proxy com Keycloak resolve (só o grupo `beta-ti` entra). O módulo `alicerce/infra/modulos/aplicacao` foi corrigido e aplicado com `tofu apply`. O botão "atualizar servidor" do painel foi desligado (a rota recusa com "atualize pelo pipeline da Beta"), e a imagem não puxa mais `dokploy/*` nem chama serviço da Dokploy Inc. (ESTUDO §14). Deploy e rollback pelo registry do módulo foram repetidos com a imagem nova.

## Arquivos

| Arquivo | Para quê |
|---|---|
| `nucleo/aplicar-nucleo.sh` | Exporta uma tag do Dokploy sem as pastas `proprietary` (`git archive`, sem apagar) e aplica os stubs |
| `nucleo/stubs/` | Código Beta que substitui os módulos pagos (licença sempre falsa, auditoria vazia, rotas neutras, telas vazias) |
| `nucleo/neutralizar-saidas.sh` | Desliga a atualização do painel (T31), a checagem de versão no Docker Hub, o monitoramento `dokploy/monitoring`, a licença e o PostHog. Falha se o trecho mudar |
| `nucleo/construir-nucleo.sh` | Clona, aplica, constrói com o Dockerfile do Dokploy e varre a imagem (sem `/proprietary`, sem símbolos pagos, sem `dokploy/dokploy:` nem serviço da Dokploy Inc.) |
| `api-dentro.sh` | Chama a API do painel por dentro do contêiner, no dind do módulo (que não publica porta) |
| `subir.sh` | `docker:28-dind` privilegiado com Swarm, Postgres, Dokploy e Traefik |
| `git-lab.sh` | Gitea (MIT) com o repositório de exemplo, e `commit <n>` para publicar versões |
| `s3-lab.sh` | Garage (AGPL-3.0) com o bucket `backups` |
| `dok.py` | Cliente mínimo da API do Dokploy (cria admin e chave, chama rotas tRPC) |
| `esperar-deploy.sh`, `restaurar-banco.sh` | Espera o deploy; restaura o backup do S3 num banco novo |
| `medir.sh`, `medir-cenarios.sh` | RAM e CPU por contêiner e por cenário |
| `oidc-teste.py`, `oidc-dentro.py` | Prova do login OIDC com Keycloak (ver ESTUDO §5) |
| `proxy-subir.sh`, `proxy-testar.sh`, `proxy-teste.py` | Keycloak do laboratório (cliente `painel-apps`, grupo `beta-ti`) e oauth2-proxy na frente do painel; prova de redirecionamento, login e grupo (ESTUDO §5.1) |
| `proxy-medir.sh`, `proxy-carga.py` | RAM do oauth2-proxy parado e sob 300 requisições |
| `aplicar-modulo.sh`, `tofu-aplicacao/` | `tofu plan` e `apply` do módulo `aplicacao` contra um dind com Swarm (ESTUDO §12). Sem `destroy` |
| `testar.sh` | Testes curtos (sem rede e sem Docker). `BETA_COM_DOCKER=1` confere o laboratório em pé |

## Como repetir

Pré-requisitos: Docker Desktop (arm64) com cerca de 6 GB livres para o dind e 7 GB de disco. Estado e senhas geradas ficam em `/tmp/beta-dokploy/estado` (fora do repositório, `BETA_DOKPLOY_ESTADO`).

```sh
sh poc/nucleo/construir-nucleo.sh v0.31.12   # imagem sem /proprietary (clona o Dokploy em /tmp/beta-dokploy/fonte)
sh poc/subir.sh                              # dind + Swarm + Dokploy + Traefik; painel em http://127.0.0.1:13000
python3 poc/dok.py init                      # admin e chave de API
sh poc/git-lab.sh iniciar && sh poc/s3-lab.sh
sh poc/testar.sh                             # sem Docker
BETA_COM_DOCKER=1 sh poc/testar.sh           # com o laboratório montado
```

O roteiro do app, do banco e do backup está descrito na ESTUDO.md §4 com as chamadas de `dok.py` (`application.create`, `saveGitProvider`, `saveBuildType`, `domain.create`, `deploy`, `registry.create`, `postgres.create`, `destination.create`, `backup.create`).

## Limites

Prova de uma máquina, sem Docker real do host, Swarm de um nó, host sob carga. Nada aqui é medida de hardware mínimo. Itens não provados estão em ESTUDO.md §9.
