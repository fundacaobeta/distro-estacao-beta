# alicerce/workspace/poc

Prova de conceito do BETA Workspace em contêiner arm64: e-mail (Stalwart), arquivos, agenda, contatos e chat (Nextcloud e Talk) e vídeo (Jitsi, com o adaptador OIDC `jitsi-contrib/jitsi-oidc-adapter`), com login único no Keycloak e antivírus (ClamAV) no e-mail e nos arquivos. O Nextcloud fica sem nenhum editor no navegador. Resultados, medidas, licenças e o que ficou sem prova estão em [ESTUDO.md](ESTUDO.md).

Specs: [servidores/beta-workspace](../../../docs/specs/servidores/beta-workspace/spec.md) (plano e tarefas na mesma pasta). Nada daqui é produção: Keycloak em modo `start-dev`, TLS por CA interna do Caddy, direct grant ligado nos clientes de teste (menos o `app-jitsi`).

## Como rodar

```sh
sh alicerce/workspace/poc/testar.sh                    # estático: sintaxe, plano NDJSON, realm, varredura de editor online. Sem rede, sem Docker.
BETA_COM_DOCKER=1 sh alicerce/workspace/poc/testar.sh  # sobe tudo e roda as provas (rede, ~7 GB de imagens, ~2,5 GB de RAM)
```

Pré-requisitos do modo Docker: Docker com `compose`, `gh` autenticado (baixa o `stalwart-cli` da release oficial e confere o sha256), `python3`, e o `.venv` da raiz (renderiza o realm com `config/renderizadores`).

Fases separadas, a partir de `alicerce/workspace/poc/`:

| Comando | O que faz | Saída |
|---|---|---|
| `sh lib/fase-base.sh` | Gera `.env` com segredos aleatórios, renderiza o realm de um tenant de laboratório (o de exemplo com o domínio `teste.beta.test`), acrescenta só o que o renderizador não tem (clientes de Stalwart, ArtCraft e Jitsi, usuários de teste) e sobe o Keycloak. O redirect do Nextcloud vem do renderizador e o script falha se não for o do `user_oidc` | `estado/realm.json` |
| `sh lib/fase-email.sh` | Sobe ClamAV e Stalwart, aplica o plano declarativo, roda a checagem R2 (`stalwart/verificar-sem-enterprise.sh`: falha com `Tenant`, domínio de tenant ou chave Enterprise) e `lib/prova_stalwart.py` | `resultados/stalwart.txt`, `resultados/stalwart-enterprise.txt`, `resultados/ram-email.txt` |
| `sh lib/fase-arquivos.sh` | Sobe Postgres, Valkey, Nextcloud e Caddy, configura apps, OIDC e antivírus, roda `lib/prova_nextcloud.py` e `lib/prova_nat.py` (força bruta atrás de NAT) | `resultados/nextcloud.txt`, `resultados/nat.txt`, `resultados/nextcloud-apps.txt`, `resultados/ram-arquivos.txt` |
| `sh lib/fase-video.sh` | Sobe Jitsi (web, prosody, jicofo, jvb) e o adaptador OIDC, roda `lib/prova_jitsi.py` (login pelo Keycloak antes da sala, grupo e token por sala) e confere o JVB | `resultados/jitsi.txt`, `resultados/ram-video.txt` |
| `sh lib/carga-nextcloud.sh 20 30` | 20 clientes WebDAV por 30 s, com amostra de RAM | `resultados/carga-nextcloud.txt` |
| `sh lib/medir-ram.sh ROTULO` | RAM por contêiner `beta-workspace-*` e soma | tela |

Nada fica publicado no host. As provas rodam em contêineres descartáveis (`docker run --rm`) ligados à rede `beta-workspace-rede`, e os nomes `nextcloud.teste.beta.test` e `jitsi.teste.beta.test` são aliases do proxy nessa rede. Para abrir no navegador, mapeie esses nomes em `/etc/hosts` para um proxy publicado `[humano]`.

## Mapa

| Caminho | Conteúdo |
|---|---|
| `compose.yaml` | Serviços por perfil: `base`, `email`, `arquivos`, `video`. Contêineres, volumes e rede com prefixo `beta-workspace-` |
| `clamav/` | Imagem do ClamAV em Debian 13 arm64 (a oficial é só amd64): `clamd` na 3310 e `clamav-milter` na 7357 |
| `stalwart/plano.ndjson.in` | Plano declarativo do Stalwart: domínio, diretório OIDC, contas e milter. `config.json` guarda só o repositório de dados |
| `stalwart/verificar-sem-enterprise.sh` | R2: o binário aceita `Tenant` sem licença, então esta checagem é nossa. Modo `--plano` (estático) e modo ao vivo (API em modo de recuperação) |
| `nextcloud/configurar.sh` | Apps (sem `text` nem `office`), login OIDC, antivírus, STUN interno, faixa de NAT na exceção de força bruta (`BETA_FAIXA_NAT`). `verificar-sem-editor.sh` falha se houver app de edição online, `text` ou `office` |
| `jitsi/` | `jitsi.env` (sem segredos), `verificar-jvb.sh`. `gerar-modelo.sh` é obsoleto (JWKS direto, antes do adaptador OIDC) |
| `proxy/Caddyfile` | TLS interno na frente do Nextcloud e do Jitsi; `/oidc/*` do Jitsi vai ao adaptador |
| `lib/` | Provas em Python, fases, `preparar-realm.py` (realm de laboratório) e utilitários |
| `resultados/` | Saída das provas e das medições desta execução |
| `.env`, `estado/` | Segredos gerados e arquivos derivados. Fora do Git |

## Limpeza

Os contêineres ficam parados no fim e **nada foi removido pela limpeza**. O `docker compose up` recria contêineres desta frente quando a definição muda (ESTUDO, seção 10). A lista de remoção proposta está no fim do [ESTUDO.md](ESTUDO.md) e espera aprovação.
