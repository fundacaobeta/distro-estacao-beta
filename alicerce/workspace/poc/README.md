# alicerce/workspace/poc

Prova de conceito do BETA Workspace em contêiner arm64: e-mail (Stalwart), arquivos, agenda, contatos e chat (Nextcloud e Talk) e vídeo (Jitsi), com login único no Keycloak e antivírus (ClamAV) no e-mail e nos arquivos. Resultados, medidas, licenças e o que ficou sem prova estão em [ESTUDO.md](ESTUDO.md).

Specs: [servidores/beta-workspace](../../../docs/specs/servidores/beta-workspace/spec.md) (plano e tarefas na mesma pasta). Nada daqui é produção: Keycloak em modo `start-dev`, TLS por CA interna do Caddy, direct grant ligado nos clientes de teste.

## Como rodar

```sh
sh alicerce/workspace/poc/testar.sh                    # estático: sintaxe, plano NDJSON, realm, varredura de editor online. Sem rede, sem Docker.
BETA_COM_DOCKER=1 sh alicerce/workspace/poc/testar.sh  # sobe tudo e roda as provas (rede, ~7 GB de imagens, ~2,5 GB de RAM)
```

Pré-requisitos do modo Docker: Docker com `compose`, `gh` autenticado (baixa o `stalwart-cli` da release oficial e confere o sha256), `python3`, e o `.venv` da raiz (renderiza o realm com `config/renderizadores`).

Fases separadas, a partir de `alicerce/workspace/poc/`:

| Comando | O que faz | Saída |
|---|---|---|
| `sh lib/fase-base.sh` | Gera `.env` com segredos aleatórios, renderiza o realm do tenant de exemplo, deriva o realm de laboratório e sobe o Keycloak | `estado/realm.json` |
| `sh lib/fase-email.sh` | Sobe ClamAV e Stalwart, aplica o plano declarativo, roda `lib/prova_stalwart.py` | `resultados/stalwart.txt`, `resultados/ram-email.txt` |
| `sh lib/fase-arquivos.sh` | Sobe Postgres, Valkey, Nextcloud e Caddy, configura apps, OIDC e antivírus, roda `lib/prova_nextcloud.py` | `resultados/nextcloud.txt`, `resultados/nextcloud-apps.txt`, `resultados/ram-arquivos.txt` |
| `sh lib/fase-video.sh` | Sobe Jitsi (web, prosody, jicofo, jvb), roda `lib/prova_jitsi.py` e confere o JVB | `resultados/jitsi.txt`, `resultados/ram-video.txt` |
| `sh lib/carga-nextcloud.sh 20 30` | 20 clientes WebDAV por 30 s, com amostra de RAM | `resultados/carga-nextcloud.txt` |
| `sh lib/medir-ram.sh ROTULO` | RAM por contêiner `beta-workspace-*` e soma | tela |

Nada fica publicado no host. As provas rodam em contêineres descartáveis (`docker run --rm`) ligados à rede `beta-workspace-rede`, e os nomes `nextcloud.teste.beta.test` e `jitsi.teste.beta.test` são aliases do proxy nessa rede. Para abrir no navegador, mapeie esses nomes em `/etc/hosts` para um proxy publicado `[humano]`.

## Mapa

| Caminho | Conteúdo |
|---|---|
| `compose.yaml` | Serviços por perfil: `base`, `email`, `arquivos`, `video`. Contêineres, volumes e rede com prefixo `beta-workspace-` |
| `clamav/` | Imagem do ClamAV em Debian 13 arm64 (a oficial é só amd64): `clamd` na 3310 e `clamav-milter` na 7357 |
| `stalwart/plano.ndjson.in` | Plano declarativo do Stalwart: domínio, diretório OIDC, contas e milter. `config.json` guarda só o repositório de dados |
| `nextcloud/configurar.sh` | Apps, login OIDC, antivírus, STUN interno. `verificar-sem-editor.sh` falha se houver app de edição online |
| `jitsi/` | `jitsi.env` (sem segredos), `gerar-modelo.sh` (acrescenta `cache_keys_url` ao modelo do Prosody), `verificar-jvb.sh` |
| `proxy/Caddyfile` | TLS interno na frente do Nextcloud e do Jitsi |
| `lib/` | Provas em Python, fases, `preparar-realm.py` (realm de laboratório) e utilitários |
| `resultados/` | Saída das provas e das medições desta execução |
| `.env`, `estado/` | Segredos gerados e arquivos derivados. Fora do Git |

## Limpeza

Os contêineres ficam parados no fim e **nada foi removido**. A lista de remoção proposta está no fim do [ESTUDO.md](ESTUDO.md) e espera aprovação.
