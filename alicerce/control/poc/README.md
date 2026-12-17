# alicerce/control/poc

PoC do BETA Control (spec `gestao/beta-control-uem`, ADR `gestao/beta-control-uem-multiplataforma`). Pela decisão delegada D5 (17/12), o painel é o **Fleet Free compilado pela Beta sem `ee/`**, com SSO SAML no Keycloak; o OpenUEM fica como fallback. Resultados, fontes e o que não foi verificado estão em [ESTUDO.md](ESTUDO.md).

## Retomada

Provado em 17/12 (duas retomadas):
- as estações Debian 13 e Fedora 42 se inscrevem no Fleet, e o login SAML com o Keycloak 26.4 funciona;
- o OpenUEM subiu com uma estação inscrita, RAM e CPU foram medidas, e o teste foi **encerrado** (fica como fallback documentado);
- `--disable_tables` barra tabelas no agente;
- o servidor Fleet compila e roda **sem `ee/`**, agora com o **painel web** (tag `full`) e o cache em **Valkey 8.1.13** (BSD-3) no lugar do Redis 7.4;
- o **agente fleetd/orbit** também compila sem `ee/` (3 substitutos), vira um pacote Debian arm64 e uma estação se inscreveu com ele;
- o painel abre e o login SAML funciona nele num Chrome real, sob https;
- a carga T3 rodou com 200, 500, 1.000 e 2.000 agentes simulados contra o servidor sem `ee/`, com projeção para 7.000 (ESTUDO §15).

Falta: carga em x86 real e o teste de reinício coletivo de 7.000 agentes; assinar e publicar os binários e rodar o `go list -deps` no CI; um `fleetctl` do administrador sem `ee/`; o teste que compara o `--disable_tables` do pacote com o `command_line_flags` do GitOps. A lista de limpeza proposta está no ESTUDO §12.

## Conteúdo

| Caminho | O que é | Estado |
|---|---|---|
| `testar.sh` | Testes curtos, sem rede e sem Docker. `BETA_COM_DOCKER=1` confere Fleet, SAML e T12 | verde |
| `tabelas/conferir-tabelas.sh` | T11/CA10: falha se uma consulta usa tabela do osquery fora da lista | provado |
| `tabelas/osquery-tabelas-proposta.txt` | Cópia de trabalho da proposta da seção 3.1 de `gestao/inventario-auditoria-lgpd` | proposta, não aprovada |
| `fleet/compose.yml`, `fleet/subir.sh` | Fleet Free v5.0.0 oficial (MySQL 8, Valkey 8.1.13, servidor amd64), sem chave de licença | provado |
| `fleet/build-semee.sh`, `fleet/semee/` | Build do servidor e do agente (orbit) a partir da tag, sem `ee/`, com 23 pacotes de substituto da Beta | provado (darwin e linux arm64; orbit arm64 e amd64) |
| `fleet/build-painel.sh` | Gera o painel web (yarn, webpack, go-bindata) e compila o servidor com a tag `full` | provado |
| `fleet/testar-painel.mjs`, `fleet/proxy-tls/` | Chrome sem interface: `/login`, SSO SAML e lista de hosts. Proxy TLS de laboratório (o painel só guarda sessão em https) | provado |
| `agentes/empacotar-orbit-semee.sh` | `.deb` arm64 com o orbit da Beta e sem atualização automática | provado |
| `fleet/subir-semee.sh` | Põe o servidor sem `ee/` (com painel) no lugar do oficial, no mesmo banco | provado |
| `fleet/keycloak-saml.sh`, `fleet/testar-saml.py` | T10: Keycloak 26.4, cliente SAML, usuário observer e login sem navegador | provado |
| `agentes/` | Estações Debian 13 e Fedora 42 com systemd e fleetd | provado |
| `openuem/subir.sh`, `openuem/inscrever-agente.sh` | OpenUEM pelo compose oficial e agente 0.11.0 arm64 | provado |
| `ferramentas/medir.sh` | RAM/CPU dos servidores; PSS e CPU dos agentes | provado |
| `ferramentas/consulta-viva.sh` | Consulta ao vivo pela API (o `fleetctl` 5.0.0 exige wss) | provado |
| `ferramentas/conferir-premium.sh` | Respostas das rotas Premium e Free | provado |
| `ferramentas/medir-carga.py` | T3: osquery-perf com N agentes, amostras do servidor e do MySQL, latência da API | provado (200 a 2.000) |
| `ferramentas/carga-fleet.sh` | Versão antiga do T3, só com `fleetctl` | substituída por `medir-carga.py` |
| `resultados/` | Medições, T10, T12, build sem `ee/` e extratos de fonte | — |

`segredos/` e `bin/` ficam fora do Git (`.gitignore`): senhas geradas na hora, segredo de inscrição, pacotes, `fleetctl`, fonte do Fleet, cache Go e binários.

## Uso

```sh
sh alicerce/control/poc/testar.sh
sh alicerce/control/poc/fleet/subir.sh                 # rede e Docker; gera pacotes fleetd
sh alicerce/control/poc/agentes/inscrever-fleet.sh 1
sh alicerce/control/poc/fleet/build-semee.sh           # rede, ~4 GB em segredos/ (servidor e orbit)
sh alicerce/control/poc/fleet/build-painel.sh          # node 24 e yarn; gera o painel e o servidor com a tag full
sh alicerce/control/poc/agentes/empacotar-orbit-semee.sh  # .deb do agente da Beta
sh alicerce/control/poc/fleet/subir-semee.sh
sh alicerce/control/poc/fleet/keycloak-saml.sh
python3 alicerce/control/poc/fleet/testar-saml.py alicerce/control/poc/segredos/keycloak-auditor-senha
BETA_COM_DOCKER=1 sh alicerce/control/poc/testar.sh
python3 alicerce/control/poc/ferramentas/medir-carga.py 1000 300 180   # T3, precisa de 12 GB livres
```

Quando `docs/dados/osquery-tabelas-aprovadas.md` existir, passe esse arquivo como LISTA de `tabelas/conferir-tabelas.sh`.
