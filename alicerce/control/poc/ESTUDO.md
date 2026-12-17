# Estudo: PoC do BETA Control, Fleet Free × OpenUEM

Spec `gestao/beta-control-uem`, ADR `gestao/beta-control-uem-multiplataforma`. Data das consultas às fontes e das execuções: 2026-12-16/17. Máquina: Mac arm64, Docker Desktop 29.9.3, 7,7 GiB para a VM.

Legenda de evidência: **provado** (comando rodado aqui, resultado abaixo), **fonte** (lido no código-fonte, com arquivo e versão), **documentado** (documentação oficial), **não verificado**.

## 0. Retomada de 2026-12-17

A primeira rodada (16/12) parou com o disco cheio e o Docker em pane. Na retomada, depois do reinício do Docker Desktop pelo dono, rodou:

- **Provado agora:** Fleet Free de volta no mesmo volume (o MySQL reabriu sem recriar), inscrição das estações Debian 13 e Fedora 42 com fleetd, OpenUEM pelo compose oficial com uma estação inscrita, medição de RAM e CPU parada e em consulta, login SAML do Fleet com o Keycloak 26.4, bloqueio de tabelas no agente com `--disable_tables` (T12) e **build do servidor Fleet sem `ee/`**, rodando no lugar do oficial (§11).
- **Não rodou:** a carga T3 com osquery-perf. O disco livre caiu a 9,8 GB durante o build (abaixo do limite de 10 GB) e o uso desta frente passou do teto de 5 GB (§12). O script `ferramentas/carga-fleet.sh` continua só escrito, e não há projeção para 7.000.
- **Incidentes de outras frentes:** durante a rodada, os contêineres parados `beta-control-fleet-server` e `beta-control-fleet-semee` e a imagem `debian:13` sumiram sem que esta frente os removesse. A emulação amd64 também quebrou: o servidor oficial voltou com `exec /usr/bin/fleet: exec format error`. O servidor sem `ee/` é arm64 nativo e não depende dela.

## 1. Licenças (custo zero)

| Componente | Licença conferida | Fonte | Situação |
|---|---|---|---|
| Fleet, fora de `ee/` | MIT Expat; `docs/` em CC BY-SA 4.0 | `LICENSE` na raiz de fleetdm/fleet (main) | dentro |
| Fleet `ee/` | "Fleet Enterprise Edition License": uso em produção só com assinatura; cópia e modificação livres só para desenvolvimento e teste; proibido distribuir | `ee/LICENSE` (tag fleet-v5.0.0) | **fora** |
| fleetd/orbit (`orbit/`) | MIT | `orbit/LICENSE` (fleet-v5.0.0) | dentro |
| osquery | dupla Apache-2.0 / GPL-2.0 (GitHub mostra NOASSERTION) | já registrada no plano; não reconferida aqui | não verificado nesta PoC |
| OpenUEM (console, agent, worker, cert-manager, ocsp, nats-service, docker, ansible, wingetcfg, glazier…) | Apache-2.0; o fork `ssh` é BSD-3-Clause | API do GitHub, campo license de cada repositório da org `open-uem` | dentro |
| MeshCentral | Apache-2.0 | API do GitHub (Ylianst/MeshCentral) | dentro |
| MeshAgent | Apache-2.0 pelo `readme.md` ("This software is licensed under Apache 2.0"); **não há arquivo LICENSE** no repositório | readme.md de Ylianst/MeshAgent | dentro, com ressalva (falta arquivo de licença) |
| RustDesk servidor OSS (hbbs/hbbr) | AGPL-3.0 | API do GitHub (rustdesk/rustdesk-server) | dentro |
| RustDesk Server Pro | comercial | README do rustdesk-server aponta para a página de preço | **fora** |
| MySQL 8.0 (Fleet) | GPL-2.0 da edição Community | o log do contêiner diz `MySQL Community Server - GPL` (8.0.46) | dentro |
| Keycloak 26.4 | Apache-2.0 | não reconferida nesta PoC | não verificado |
| Redis 7 (Fleet) | 7.2 e anteriores BSD-3; 7.4+ RSALv2/SSPL; 8+ inclui AGPL | **provado:** `redis-server --version` na imagem `redis:7-alpine` da PoC devolve `v=7.4.12`; a licença de cada faixa não foi reconferida na fonte | **fora como está**: fixar `redis:7.2` ou trocar por Valkey (BSD-3, não testado) |
| PostgreSQL 17, NATS (OpenUEM) | PostgreSQL License, Apache-2.0 | não verificado na fonte | não verificado |

**Achado L1 (muda o desenho).** O binário oficial do Fleet compila o código de `ee/`: `cmd/fleet/serve.go` (fleet-v5.0.0, linhas 29 a 38) importa `ee/server/service`, `ee/server/licensing`, `ee/server/scim` e outros. A licença EE diz que o Software "may only be used in production" com assinatura. Fleet trata o uso sem chave como gratuito, mas o texto não separa "código presente" de "função ativada". O CA11 ("nenhum componente `ee/` é carregado em produção") **não é atendido pelo binário oficial**. A Fundação, como operadora das instâncias, também distribuiria um binário com código EE. Saídas: parecer jurídico [humano]; ou build próprio sem `ee/` (exige stubs, vira manutenção de fork); ou OpenUEM. **Atualização de 17/12:** o build próprio do servidor foi provado (§11), mas o agente fleetd também leva `ee/` (L9).

## 2. O que subiu

| Passo | Comando | Resultado |
|---|---|---|
| Banco | `fleet prepare db` em `fleetdm/fleet:v5.0.0` | "Migrations completed." (provado em 16/12; em 17/12 o mesmo volume reabriu, `ready for connections`) |
| Saúde | `curl localhost:8412/healthz` | 200 (provado) |
| Setup sem licença | `fleetctl setup --email admin@beta.lab ...` | "Fleet setup successful" (provado) |
| Pacotes | `fleetctl package --type=deb/rpm --arch=arm64 ...` | `.deb` e `.rpm` de 39 MB (provado) |
| Inscrição | `sh agentes/inscrever-fleet.sh 1` | as duas estações `online` em `fleetctl get hosts`, fleetd 1.65.0 e osquery 5.24.1 (provado) |
| Consulta ao vivo | `ferramentas/consulta-viva.sh` | 2 de 2 hosts respondem (provado). O `fleetctl query`/`report` 5.0.0 só abre websocket `wss`, então falha com o servidor em http; o script usa a API síncrona `POST /reports/{id}/run` |
| OpenUEM | `sh openuem/subir.sh` | 6 serviços no ar: db, ocsp, nats, agents-worker, cert-manager-worker, console. Todas as imagens são arm64 (provado) |
| Agente OpenUEM | `sh openuem/inscrever-agente.sh` | o agente 0.11.0 arm64 conecta ao NATS e aparece como `WaitingForAdmission`. Depois da admissão, fica `Enabled` (provado) |
| Imagem do Fleet | `docker image inspect fleetdm/fleet:v5.0.0` | **só amd64**. O build próprio (§11) resolve isso |

Atritos do agente OpenUEM 0.11.0 no Debian 13, todos provados: o pacote faz perguntas por debconf e trava sem preseed; ele pré-depende de `crudini`, e o `postinst` chama `sudo`, que não vem numa imagem mínima. Os certificados do agente (`ca.cer`, `agent.cer`, `agent.key`, `sftp.cer`) são os mesmos para todas as estações, gerados pelo `openuem-certs`. Cada estação precisa então receber a chave privada comum do agente, e a admissão é manual no console. Na PoC, a admissão foi feita por SQL.

Mínimo de serviços: Fleet = 3 (MySQL 8, Redis, servidor). OpenUEM = 6 no ar, mais o cert-manager de execução única. O notification-worker ficou de fora porque só serve para SMTP.

## 3. Matriz de capacidades

Fleet v5.0.0 Free, Linux salvo indicação. Tier tirado de `handbook/company/pricing-features-table.yml` (main, cópia em `resultados/fleet-v5.0.0-tiers-pricing-features-table.txt`) e conferido no código. OpenUEM v0.12.0 (console, 2026-03-07) pela documentação `open-uem/openuem-docs`.

| Capacidade | Fleet Free | Evidência Fleet | OpenUEM | Evidência OpenUEM |
|---|---|---|---|---|
| Inventário | sim | tabela de preço: "Device inventory" Free | sim (hardware, discos, software, impressoras, atualizações pendentes) | documentado (`03-Introduction/02-features.md`) |
| Consultas ao vivo e agendadas | sim (osquery) | tabela: "Reports", "Search inventory" Free | **não existe** (sem osquery; inventário fixo do agente) | fonte: `openuem-agent/go.mod` usa gopsutil e wmi; busca por "osquery" no repo: 0 |
| Políticas e conformidade | sim (políticas osquery sim/não) | tabela: "Policies" Free | parcial: perfis de tarefas, sem verificação contínua | documentado (`04-Console/13-profiles.md`) |
| Execução de script | sim, **só sem times** ("Fleets" é Premium) | fonte: `server/service/scripts.go` `RunHostScript` devolve `ErrMissingLicense` se `TeamID > 0` | sim, "basic shell scripts" em perfil | documentado |
| Scripts no Linux | sim (mesma regra) | tabela: "Enforce OS settings… Using scripts… on Linux" Free | sim | documentado |
| Instalação de pacote | **não** (Premium) | fonte: `server/service/software_installers.go` `InstallSoftwareTitle` e `UploadSoftwareInstaller` só devolvem `ErrMissingLicense` | sim: Flatpak/FlatHub (Linux), Winget, Brew | documentado; **não instala .deb/.rpm** do repositório do tenant |
| Perfis de configuração | sim em Apple, Windows e Android; Linux por script | tabela: "Enforce OS settings", "DDM" Free | sim (tarefas por site) | documentado |
| Bloqueio remoto | **não** (Premium) | fonte: `server/service/scripts.go` `LockHost`/`UnlockHost` devolvem `ErrMissingLicense`; tabela "Send lock and wipe" Premium | **não existe** | documentado: só desligar, reiniciar e WOL; nenhuma ocorrência de lock/wipe na doc |
| Apagamento remoto | **não** (Premium) | fonte: `WipeHost` no mesmo arquivo termina em `ErrMissingLicense` | **não existe** | idem |
| Software Windows/macOS sem `ee/` (T5) | só inventário e scripts; instalar, self-service, "Application management" e atualização forçada de SO são Premium | tabela + fonte acima | Winget (Windows), Brew (macOS) | documentado |
| MDM Apple/Windows | Free ("Multi-platform MDM support"); disco cifrado obrigatório, ADE e atualização de SO forçada são Premium | tabela | não existe (issue #238 pede NanoMDM, aberta) | GitHub open-uem/openuem-console |
| SSO no painel | sim, **só SAML**; **provado com Keycloak 26.4** (§5) | fonte: `server/sso/` só tem `saml_provider.go`; tabela "SSO" Free; "JIT, SCIM" Premium | sim, **OIDC** (Keycloak citado) | documentado (`05-Administration/12-authentication.md`) |
| Papéis | só globais (admin, maintainer, observer); por time é Premium | tabela "Role-based access control" Premium | **não existe** (todos são admin; "OpenUEM will have roles") | documentado (`05-Administration/01-users.md`) |
| Auditoria | log de atividades básico; "Audit logging" Premium | tabela | não verificado | — |
| API | REST, usuário só-API | tabela "REST API", "Grant API-only access" Free | **não verificado**; não achei API REST pública na doc | busca no código do console: só handlers web |
| GitOps (`fleetctl apply`/`gitops`) | sim | tabela "GitOps", "CLI" Free; `fleetctl` 5.0.0 baixado e usado no setup | não existe | — |
| Multi-tenant | Premium | tabela "Multi-tenancy" Premium | organizações e sites, sem papéis | documentado (`04-Console/02-multi-tenancy.md`) |
| Simulador de carga | `cmd/osquery-perf` (MIT, fora de `ee/`), templates `ubuntu_22.04`, `rhel_9` | fonte: flags conferidas em `agent.go` | **não existe** | busca na org |
| Suporte remoto | não | — | VNC, RDP (Gnome Wayland), RustDesk | documentado |

Linhas provadas em funcionamento: inventário e consulta ao vivo (Fleet), SSO SAML (Fleet), inventário básico (agente OpenUEM conectado e admitido). Bloqueio e apagamento devolvem `402 Requires Fleet Premium license` (provado no build sem `ee/`, §11). O resto da tabela vem de fonte ou documentação.

## 4. Medições

Mac arm64, VM do Docker com 7,7 GiB, uma leitura de `docker stats --no-stream` por cenário. Para os agentes: PSS de `/proc/<pid>/smaps_rollup` e CPU em ticks de `/proc/<pid>/stat` numa janela de 10 s (100 ticks = 1 núcleo inteiro; 10 ticks em 10 s = 1% de um núcleo). Comando: `ferramentas/medir.sh`. Os dados brutos ficam em `resultados/bruto/`, fora do Git. "Em consulta" = 10 consultas ao vivo seguidas de `processes JOIN process_memory_map`. São 2 estações, e os números não servem para dimensionar o servidor.

| Componente | Parado | Em consulta | Observação |
|---|---|---|---|
| Fleet oficial (amd64 emulado) | 121,7 MiB, 0,07% CPU | 148,8 MiB, 0,97% | provado |
| Fleet sem `ee/` (arm64 nativo) | 59,4 MiB, 1,28% | 61,9 MiB, 0,02% | provado; a leitura de CPU é instantânea e oscila |
| MySQL 8.0.46 | 452,7 MiB (237 a 263 MiB depois) | 473,5 MiB, 11,7% | provado; `innodb-buffer-pool-size=128M` |
| Redis 7.4.12 | 7 a 9 MiB, <1% | 9,5 MiB, 1,2% | provado |
| Keycloak 26.4 (dev, H2) | 603 a 634 MiB | — | provado; só para o T10 |
| OpenUEM, 6 serviços somados | 199 a 225 MiB (console 62 a 111, ocsp 10 a 37, nats 23 a 27, db 25 a 34, workers 6 a 17) | — | provado. O OpenUEM não tem consulta ao vivo, então não há cenário "em consulta" |
| Agente Fleet, por estação (orbit + 2 osqueryd) | 99 MB PSS na primeira leitura (Debian: 39,5 + 23,4 + 35,6); 37 a 63 MB nas leituras seguintes; 3 a 6 ticks/10 s | até 44 ticks/10 s na Debian (10 + 6 + 28, ou 4,4% de um núcleo); 15 ticks/10 s na Fedora | provado. O PSS cai entre as leituras porque a VM reclama páginas; vale como faixa, não como teto |
| Agente OpenUEM | 30 a 38 MB PSS; 13 a 17 ticks/10 s (1,3 a 1,7% de um núcleo) **parado** | — | provado; ocioso, gasta de 3 a 5 vezes a CPU do fleetd |
| Estação base com systemd, sem agente | 33,4 MiB | — | leitura de 16/12 |

O `fleetctl package` grava `CPUQuota=20%` na unidade systemd (documentado no `--help`, não conferido na unidade instalada).

**T3 (carga) não rodou** e não há projeção para 7.000. O motivo foi o disco (§0). Ressalvas para quando rodar: o servidor deve ser o build arm64 nativo ou x86 real, nunca o amd64 emulado; o `osquery-perf` simula a conversa do agente, não o custo do osquery na estação; e o MySQL desta PoC usa um buffer pool de 128 MB, que precisa ser ajustado antes da extrapolação.

## 5. T10 (Keycloak), T11 e T12 (tabelas)

**T10, provado (`resultados/saml-keycloak-t10.txt`).** `fleet/keycloak-saml.sh` cria no Keycloak 26.4 o realm `beta`, o cliente SAML `fleet-beta` (NameID = e-mail, asserção assinada) e o usuário `auditor`. No Fleet, liga o SSO e cria `auditor@beta.lab` com `sso_enabled` e o papel global `observer`. `fleet/testar-saml.py` faz o fluxo SP-initiated sem navegador: `POST /api/v1/fleet/sso`, formulário do Keycloak, `SAMLResponse` postado em `/api/v1/fleet/sso/callback` (HTTP 200) e `GET /me` com o token, que devolve `auditor@beta.lab`, `observer`, `sso: True`. Uma tentativa de escrita (`POST /reports`) pelo observer devolve **403**. O mesmo teste passou no servidor oficial e no build sem `ee/`.

Achados do T10:
- **SSRF (muda a implantação).** O Fleet 5 recusa `metadata_url` em rede privada: `connections to private network addresses are blocked: beta-control-keycloak resolves to 172.20.0.7` (`pkg/fleethttp/fleethttp.go`). O Keycloak da prefeitura fica em rede interna. A saída sem afrouxar a proteção é colar o XML de metadados no campo `sso_settings.metadata`, que foi o que a PoC fez e testou. A alternativa `FLEET_SERVER_ALLOW_PRIVATE_NETWORK_INTEGRATIONS=true` desliga a proteção para todas as integrações; o `testar.sh` falha se ela aparecer. Custo: ao trocar o certificado de assinatura do Keycloak, o XML precisa ser atualizado pelo GitOps.
- O usuário precisa existir antes no Fleet (JIT é Premium). A provisão vem do repositório do tenant (`fleetctl` ou API), não do Keycloak.
- O papel vem do Fleet, não do grupo no Keycloak (sincronizar papel é Premium). O `beta-auditor` vira "usuário SSO com papel global observer".

**T11.** Sem mudança: `tabelas/conferir-tabelas.sh` barra tabelas fora da lista nas consultas da Beta (provado em `testar.sh`).

**T12, provado (`resultados/disable-tables-t12.txt`): dá para barrar no agente as tabelas que o servidor consulta por conta própria.** Com `--disable_tables=google_chrome_profiles,users,chrome_extensions` em `/opt/orbit/osquery.flags` e o orbit reiniciado, as três consultas devolvem `no such table` na estação, inclusive pela consulta ao vivo do painel. `processes` continua funcionando. No servidor, o refetch do host gerou 3 erros (`fleet_detail_query_software_vscode_extensions`, `..._python_packages_with_users_dir`, `..._jetbrains_plugins`: `no such table: users`), e o host continuou `online`, com 126 pacotes de software e `detail_updated_at` atualizado.

Limites do T12:
- `osquery_registry` continua listando a tabela desligada como `active=1`. A descoberta do Fleet (`discoveryTable`) acha então que ela existe e a consulta. A consulta falha, mas gera erro em log a cada refetch.
- Tirar `users` quebra o inventário de extensões e pacotes por usuário (as CTEs com `cached_users`). A lista precisa ser fechada com esse custo à vista.
- O arquivo vai no pacote com `fleetctl package --osquery-flagfile` (`orbit/pkg/packaging/packaging.go`). Mas o servidor pode sobrescrevê-lo: se as configurações do agente tiverem `command_line_flags`, o orbit troca o `osquery.flags` pelo que vem do Fleet (`orbit/pkg/update/flag_runner.go`). A trava só vale se o GitOps do tenant fixar o mesmo `--disable_tables` em `command_line_flags`, ou se uma política de arquivo na estação (fora do Fleet) conferir o conteúdo. Quem tem admin no Fleet consegue desfazer a trava. Isso não foi testado.

## 6. Outros achados que mudam o desenho

- **L3.** O agente OpenUEM não usa osquery. No Linux, OpenUEM + osquery + Wazuh dariam 3 residentes e violariam o R3. Com OpenUEM, o próprio agente OpenUEM viraria o agente de observação, e a lista de tabelas (R11, CA10) perde o sentido: a coleta passa a ser fixa no código do agente e só se controla por fork ou PR.
- **L4.** Nenhum dos dois faz bloqueio e apagamento remoto sem pagar. O plano diz que o OpenUEM faz "bloqueio e limpeza", mas a documentação não mostra isso. O CA5 fica só com o caminho "script assinado do pacote do tenant", e no Fleet Free esse caminho também serve (execução de script é Free sem times).
- **L5.** A instalação de aplicativo (R5, CA1) é Premium no Fleet. No Linux isso não pesa, porque o plano (L6) já põe a instalação no agente de pull. No Windows e no macOS, o Fleet Free não instala nada sem script.
- **L6.** OpenUEM: no console, `doncicuto` tem 733 commits e os quatro seguintes somam 10; última versão v0.12.0 em 2026-03-07, nove meses atrás, embora haja push em 2026-11-29. O fator ônibus 1 se confirma.
- **L7.** A imagem `fleetdm/fleet` é só amd64. Os pacotes fleetd e o `fleetctl` existem em arm64.

## 7. Recomendação (Proposta)

**Decisão delegada D5 (coordenador, 17/12): Fleet Free compilado pela Beta sem `ee/`, com SSO SAML no Keycloak; OpenUEM como fallback documentado.** A PoC confirma que isso é viável (§11, §5). O texto abaixo é a análise de 16/12, mantida como registro.

Pelos critérios da spec e do plano (L1: menos manutenção e menos dependência de um mantenedor):

- O Fleet cobre, sem pagar, os itens do R5 que o desenho realmente põe no painel: inventário, telemetria por osquery, conformidade e deriva por políticas, GitOps e API. A instalação no Linux fica com o agente de pull. Mantém o limite de 2 residentes (osquery é o próprio agente do Fleet) e tem simulador de carga para o CA12.
- O OpenUEM ganha em OIDC, Flatpak/Winget/Brew e suporte remoto, mas perde em papéis (nenhum), API (não verificada), consultas e lista de tabelas (não existem), R3 (3º residente) e fator ônibus.
- Os dois falham no CA5 sem script próprio, e o Fleet falha no R7 (SAML em vez de OIDC). O R7 deve aceitar SAML, ou a decisão inverte.

Esta recomendação vem de fonte e documentação, não de medição. O CA1 continua aberto.

## 8. Ajustes sugeridos às specs

- `gestao/beta-control-uem` R7: aceitar "OIDC ou SAML 2.0 no Keycloak" (SAML provado), com metadados do IdP colados no GitOps, sem buscar URL privada.
- CA11: "o binário do servidor é compilado pela Beta a partir da tag, sem o diretório `ee/`; `go list -deps ./cmd/fleet` não mostra pacote `.../v4/ee/`". Isso foi provado (§11) e dispensa o parecer jurídico sobre o binário oficial. O parecer continua necessário para o fleetd (§11, L9).
- R3/R11/CA10: incluir o T12. A lista de tabelas barradas vai no `osquery.flags` do pacote e em `command_line_flags` do GitOps, com teste de `no such table` pela consulta ao vivo.
- plan.md: tirar "bloqueio e limpeza" do OpenUEM; registrar que o `redis:7-alpine` hoje é 7.4.12 (fora do custo zero) e fixar `redis:7.2` ou Valkey.
- plan.md, OpenUEM como fallback: registrar a chave privada de agente comum a todas as estações e a admissão manual.
- `gestao/inventario-auditoria-lgpd`: confirmar se `flatpak` é tabela padrão do osquery (não verificado).

## 9. Itens [humano]

- [humano] Aprovar a limpeza listada no §12, ou mandar manter.
- [humano] Parecer jurídico só sobre o **fleetd/orbit**: o `orbit/cmd/orbit` importa `ee/orbit/pkg/{hostidentity,httpsig,securehw}`, então o pacote fleetd oficial também leva código EE (§11). Fica pendente decidir entre parecer e build próprio do orbit.
- [humano] Decidir quem mantém o fork: 20 arquivos de substituto (`fleet/semee/`, 20 pacotes) mais uma reescrita mecânica de imports, a refazer a cada tag.
- [humano] Máquina x86 ou arm64 com disco folgado para a carga T3 e a projeção para 7.000.

## 11. Build do Fleet sem `ee/` (pergunta nova, D5)

**Resposta: sim. O servidor compila sem nenhum arquivo de `ee/` e mantém o que o Free faz, com 20 arquivos curtos de substituto (374 linhas) escritos pela Beta. Uma build tag não resolve; é preciso reescrever imports e pôr substitutos.** Provado em 17/12.

Por que uma build tag não basta (fonte, fleet-v5.0.0):
- O núcleo MIT importa `ee/` diretamente, sem tag: `server/fleet/{datastore,orbit,osquery}.go` (tipo `HostIdentityCertificate`), `server/datastore/mysql/mysql.go` (depósitos SCEP), `server/service/{handler,osquery,orbit,microsoft_mdm,script_variables}.go`, `server/mdm/apple/profile_processor.go`, `server/mdm/maintainedapps/sync.go`, `server/service/calendar` e `cmd/fleet/{serve,cron,cron_registration}.go`. O binário oficial carrega **21 pacotes `ee/`** (`go list -deps`, `resultados/fleet-pacotes-ee-no-binario-oficial.txt`), com 36.392 linhas sem testes.
- Remover só o import quebra a compilação já na resolução de pacotes: com `ee/` apagado, `go build` falha com `no matching versions for query "latest"` em 20 imports (provado).
- O código MIT usa **42 símbolos** desses pacotes (`resultados/fleet-simbolos-ee-usados.txt`). Quase todos rodam só com licença Premium (`if license.IsPremium()` em `serve.go` e `cron.go`). As exceções que rodam no Free são estas: `licensing.LoadLicense` (substituto devolve Free e recusa chave), os construtores de CA (`digicert`, `ejbca`, `est`, `googlecas`, `scep`, que viram serviços que devolvem `ErrMissingLicense`), `ee_android.NewService` (substituto embute o serviço Android MIT), o tipo de linha `HostIdentityCertificate`, o formato JSON do manifesto de apps mantidos e as rotas SCIM que a validação de rotas exige (registradas com 404).

Como foi feito (`fleet/build-semee.sh`): cópia da tag sem `ee/` e sem `frontend/`; `sed` troca `.../v4/ee/` por `.../v4/semee/` nos imports; `fleet/semee/` entra no lugar; `go build`. Cada substituto declara "substituto da Beta" no cabeçalho, e o `testar.sh` confere que nenhum importa `ee/` nem cita a licença EE. Onde um tipo precisou existir (`HostIdentityCertificate`, `FMAManifestApp`), só se reescreveu o formato dos dados (colunas da tabela e chaves do JSON público), sem lógica.

| Verificação | Resultado |
|---|---|
| `go build -tags fts5,netgo ./cmd/fleet` (darwin/arm64, cgo) | ok em 34 s com cache; 157,6 MB (oficial do fonte: 165,9 MB, 3 min 52 s a frio) |
| `CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build ...` | ok em 2 min 34 s; 146,9 MB; sha256 `e58eb6e4…ae58` |
| `go list -deps ./cmd/fleet` no fonte sem `ee/` | 0 pacotes `.../v4/ee/` (20 pacotes `.../v4/semee/`) |
| Servidor sem `ee/` no lugar do oficial, mesmo MySQL e Redis (`fleet/subir-semee.sh`) | sobe sem erro nem migração; `license.tier = free` |
| Estações já inscritas | as duas voltam `online` sem reinstalar nada |
| Consulta ao vivo | 2 de 2 hosts respondem |
| SAML com Keycloak | login ok, observer, escrita 403 |
| `POST /hosts/1/lock`, `/hosts/1/wipe`, `/fleets` | `402 Requires Fleet Premium license`, igual ao oficial (`resultados/fleet-semee-premium.txt`) |
| `POST /scripts/run` | 422 "deploy fleetd with scripts enabled": comportamento Free, porque o pacote foi gerado sem `--enable-scripts` |
| `GET /software/titles`, `/activities` | 200 |
| Painel web `/login` | **cai** (panic `Assets may not be used when running Fleet as a library`) |

O que quebra ou muda:
- **Painel web:** não é efeito da remoção de `ee/`. O build não usou a tag `full` nem gerou os assets (`make generate`, com node/yarn). O `frontend/` é MIT (LICENSE da raiz) e nenhum arquivo `.ts`/`.tsx` importa `ee/` (busca no fonte). Ficou sem testar por causa do disco. É o próximo passo do build.
- **Funções Premium:** continuam indisponíveis, como no oficial sem chave. A diferença é que nem com chave elas voltam, porque o `LoadLicense` substituto recusa qualquer chave.
- **Identidade de host por certificado (SCEP/httpsig):** o substituto falha fechado. Um host marcado com certificado é recusado. Isso só acontece com o Premium.
- **Android MDM:** perde as extensões `ee/` e fica com o serviço MIT. Não foi testado; fora do escopo Linux.
- **Manutenção:** os 42 símbolos são a superfície do fork. A cada tag é preciso rodar `fleet/build-semee.sh`, e um símbolo novo aparece como erro de compilação (assim apareceram 4 nesta rodada: `fleetctl`, `Platform()`, os métodos do `UserCalendar` e a assinatura de `RegisterValidationRoutes`).

**Achado L9 (muda o desenho).** O agente também carrega `ee/`: `orbit/cmd/orbit/orbit.go` importa `ee/orbit/pkg/hostidentity`, `httpsigproxy` e `securehw`, e `orbit/cmd/fetch_cert` importa `ee/orbit/pkg/scep`. O pacote fleetd oficial não atende ao CA11 sem parecer. Um build próprio do orbit segue o mesmo método (não tentado), mas a Beta passaria a operar também o canal de atualização TUF do agente, porque `ORBIT_UPDATE_URL=https://updates.fleetdm.com` baixa o binário oficial.

## 12. Limpeza e recursos

Ficou no ar para quem continuar: `beta-control-fleet-mysql`, `beta-control-fleet-redis`, `beta-control-fleet-semee` (servidor sem `ee/`), `beta-control-keycloak`, `beta-control-est-debian-1` (com `--disable_tables`), `beta-control-est-fedora-1`, `beta-control-est-uem-debian-1`, mais os 6 contêineres `openuem-*`. O compose oficial do OpenUEM fixa `container_name` sem o prefixo da frente; volumes e rede saem com o prefixo `beta-control-openuem_`. Volumes: `beta-control-fleet-mysql`, `beta-control-openuem_pgdata`, `beta-control-openuem_jetstream`. Redes: `beta-control-fleet`, `beta-control-openuem_openuem`.

Disco desta frente (fora do Git, em `segredos/`): `gocache` 2,8 GB, `gomod` 1,8 GB, `fleet-src` 632 MB, `fleet-noee` 541 MB, binários 457 MB, pacotes 90 MB; imagens do OpenUEM 2,1 GB. O total passou do teto de 5 GB. Nada foi apagado sem aprovação; a lista para aprovar está no relatório.

## 13. Fontes

- https://github.com/fleetdm/fleet (pkg/fleethttp/fleethttp.go, server/config/config.go, orbit/pkg/update/flag_runner.go, orbit/pkg/packaging/packaging.go, server/api_endpoints/api_endpoints.go, server/bindata/placeholder.go, Makefile; LICENSE, ee/LICENSE, cmd/fleet/serve.go, server/service/scripts.go, server/service/software_installers.go, server/sso/, server/service/osquery_utils/queries.go, cmd/osquery-perf, handbook/company/pricing-features-table.yml), release fleet-v5.0.0 de 2026-12-08.
- https://apt.openuem.eu/pool/main/ (openuem-agent_0.11.0_arm64.deb); openuem-docs `docs/02-Installation/02-Agent/02-linux.md`.
- https://github.com/open-uem (openuem-docker commit 666f016f, openuem-docs, openuem-agent/go.mod, contribuidores, issues #238, #416, #436).
- https://github.com/Ylianst/MeshCentral, https://github.com/Ylianst/MeshAgent (readme.md), https://github.com/rustdesk/rustdesk-server (README).
