# Estudo: PoC do BETA Control, Fleet Free × OpenUEM

Spec `gestao/beta-control-uem`, ADR `gestao/beta-control-uem-multiplataforma`. Data das consultas às fontes e das execuções: 2026-12-16/17. Máquina: Mac arm64, Docker Desktop 29.9.3, 7,7 GiB para a VM.

Legenda de evidência: **provado** (comando rodado aqui, resultado abaixo), **fonte** (lido no código-fonte, com arquivo e versão), **documentado** (documentação oficial), **não verificado**.

## 0. Retomada de 2026-12-17

A primeira rodada (16/12) parou com o disco cheio e o Docker em pane. Na retomada, depois do reinício do Docker Desktop pelo dono, rodou:

- **Provado agora:** Fleet Free de volta no mesmo volume (o MySQL reabriu sem recriar), inscrição das estações Debian 13 e Fedora 42 com fleetd, OpenUEM pelo compose oficial com uma estação inscrita, medição de RAM e CPU parada e em consulta, login SAML do Fleet com o Keycloak 26.4, bloqueio de tabelas no agente com `--disable_tables` (T12) e **build do servidor Fleet sem `ee/`**, rodando no lugar do oficial (§11).
- **Não rodou na primeira retomada (rodou na segunda, §15):** a carga T3 com osquery-perf. O disco livre caiu a 9,8 GB durante o build (abaixo do limite de 10 GB) e o uso desta frente passou do teto de 5 GB (§12). O script `ferramentas/carga-fleet.sh` continua só escrito, e não há projeção para 7.000.
- **Incidentes de outras frentes:** durante a rodada, os contêineres parados `beta-control-fleet-server` e `beta-control-fleet-semee` e a imagem `debian:13` sumiram sem que esta frente os removesse. A emulação amd64 também quebrou: o servidor oficial voltou com `exec /usr/bin/fleet: exec format error`. O servidor sem `ee/` é arm64 nativo e não depende dela.

**Segunda retomada, 17/12 (decisões D5 e do coordenador).** Provado agora: Valkey no lugar do Redis (§14.1), fleetd/orbit compilado sem `ee/` e inscrito numa estação Debian (§14.2), painel web no build sem `ee/` com login SAML num Chrome real (§14.3), carga T3 com 200, 500, 1.000 e 2.000 agentes simulados (§15) e OpenUEM encerrado como teste. Nada foi apagado.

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
| Redis 7 (Fleet) | 7.2 e anteriores BSD-3; 7.4+ RSALv2/SSPL; 8+ inclui AGPL | **provado:** `redis-server --version` na imagem `redis:7-alpine` da PoC devolve `v=7.4.12`; a licença de cada faixa não foi reconferida na fonte | **resolvido em 17/12:** Valkey 8.1.13 (BSD-3-Clause: `COPYING` da tag 8.1.13 e API do GitHub), provado com o Fleet sem `ee/` (§14.1) |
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

**T3 (carga):** rodou na segunda retomada, com projeção para 7.000 e as ressalvas (§15). O servidor foi o build arm64 nativo, o MySQL ficou com buffer pool de 1 GiB, e o `osquery-perf` simula a conversa do agente, não o custo do osquery na estação.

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

## 8. Ajustes às specs

Aplicados em 17/12 (segunda retomada) em `docs/specs/gestao/beta-control-uem/` e no ADR `gestao/fleet-free-compilado-pela-beta`:
- R5: o build próprio vale para o servidor e para o agente; Valkey no lugar do Redis; OpenUEM como fallback documentado.
- R6, T13 e plano: bloqueio e limpeza saem do OpenUEM e ficam com o script assinado do pacote do tenant.
- R7: SAML 2.0 provado (metadados colados, usuário criado antes, papel vem do Fleet, painel só em https).
- R11 e CA10: a trava `--disable_tables` também em `command_line_flags` do GitOps (teste de igualdade ainda por escrever).
- CA11: binário compilado pela Beta, conferido por `go list -deps` no servidor (tag `full`) e no orbit.
- CA12 e T3: carga rodada até 2.000 agentes simulados; falta x86 real e o teste de reinício coletivo.
- Plano: L7 (agente), L8 (Valkey), L9 (https) e a linha do OpenUEM.

Ainda abertos:
- plano, OpenUEM como fallback: registrar a chave privada de agente comum a todas as estações e a admissão manual (§2);
- `gestao/inventario-auditoria-lgpd`: confirmar se `flatpak` é tabela padrão do osquery (não verificado).

## 9. Itens [humano]

- [humano] Aprovar a limpeza listada no §12, ou mandar manter.
- [humano] Decidir quem mantém o fork: 23 pacotes de substituto (`fleet/semee/`: 20 do servidor e 3 do agente) mais a reescrita mecânica de imports, a refazer a cada tag, e a cadeia de atualização do agente (§14.2).
- [humano] Máquina x86 com disco folgado para repetir a carga T3, o teste de reinício coletivo de 7.000 agentes e os 7 dias de PSS (T1).
- [humano] Ao aprovar o fim da PoC, decidir se o `fleetctl` do administrador também será compilado pela Beta (hoje é o oficial, com `ee/`).
- Resolvido: o parecer jurídico sobre o fleetd/orbit deixa de ser necessário, porque o agente da Beta é compilado sem `ee/` (§14.2).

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
- **Painel web:** não é efeito da remoção de `ee/`. Esse build não usou a tag `full` nem gerou os assets. O `frontend/` é MIT (LICENSE da raiz) e nenhum arquivo `.ts`/`.tsx` importa `ee/`. **Resolvido em 17/12 (§14.3).**
- **Funções Premium:** continuam indisponíveis, como no oficial sem chave. A diferença é que nem com chave elas voltam, porque o `LoadLicense` substituto recusa qualquer chave.
- **Identidade de host por certificado (SCEP/httpsig):** o substituto falha fechado. Um host marcado com certificado é recusado. Isso só acontece com o Premium.
- **Android MDM:** perde as extensões `ee/` e fica com o serviço MIT. Não foi testado; fora do escopo Linux.
- **Manutenção:** os 42 símbolos são a superfície do fork. A cada tag é preciso rodar `fleet/build-semee.sh`, e um símbolo novo aparece como erro de compilação (assim apareceram 4 nesta rodada: `fleetctl`, `Platform()`, os métodos do `UserCalendar` e a assinatura de `RegisterValidationRoutes`).

**Achado L9 (muda o desenho; resolvido em §14.2).** O agente também carrega `ee/`: `orbit/cmd/orbit/orbit.go` importa `ee/orbit/pkg/hostidentity`, `httpsigproxy` e `securehw`, e `orbit/cmd/fetch_cert` importa `ee/orbit/pkg/scep`. O pacote fleetd oficial não atende ao CA11 sem parecer. Um build próprio do orbit segue o mesmo método (não tentado), mas a Beta passaria a operar também o canal de atualização TUF do agente, porque `ORBIT_UPDATE_URL=https://updates.fleetdm.com` baixa o binário oficial.

## 12. Limpeza e recursos

**Estado em 17/12, fim da segunda retomada.** No ar: `beta-control-fleet-mysql` (buffer pool 1 GiB), `beta-control-fleet-valkey`, `beta-control-fleet-semee` (servidor sem `ee/`, com painel), `beta-control-keycloak`, `beta-control-est-debian-1` (com `--disable_tables`), `beta-control-est-fedora-1` e `beta-control-est-semee-1` (agente da Beta sem `ee/`). **Parados** (não removidos) por ordem do coordenador, porque o OpenUEM foi encerrado como teste: `openuem-console`, `openuem-cert-manager-worker`, `openuem-agents-worker`, `openuem-nats-server`, `openuem-ocsp-responder`, `openuem-db` e `beta-control-est-uem-debian-1`. Foi removido só `beta-control-fleet-redis` (troca pelo Valkey, prefixo da frente). Nenhum `prune`, nenhum `rmi`, nenhum `docker rm` fora do prefixo `beta-control-`.

**Proposta de remoção (depende de aprovação do coordenador; nada foi apagado):**

| Item | Tamanho | Motivo |
|---|---|---|
| contêineres `openuem-console`, `openuem-cert-manager-worker`, `openuem-agents-worker`, `openuem-nats-server`, `openuem-ocsp-responder`, `openuem-db` (parados) | 14 MB de camada gravável; 1,1 GB de imagens abaixo | OpenUEM encerrado como teste |
| contêiner `beta-control-est-uem-debian-1` (parado) | 1,46 GB de camada gravável | estação do agente OpenUEM |
| imagens `openuem/openuem-console`, `openuem/openuem-worker`, `openuem/openuem-ocsp-responder` | 401, 327 e 354 MB (1,08 GB) | só o OpenUEM as usa |
| volumes `beta-control-openuem_pgdata` e `beta-control-openuem_jetstream` | 51 MB e 2 KB | estado do OpenUEM |
| rede `beta-control-openuem_openuem` | 0 | rede do OpenUEM |
| imagem `redis:7-alpine` | 59 MB | substituída pelo Valkey (7.4.12, RSALv2/SSPL) |
| `segredos/fleet-ui/node_modules` | 917 MB | só serve para refazer o painel; o build de `fleet/build-painel.sh` o recria em cerca de 75 s |
| `segredos/fleet-noee.bin`, `segredos/fleet-noee-linux-arm64`, `segredos/fleet-comee.bin` | 150, 140 e 158 MB | versões antigas do servidor (sem painel, nativo mac e com `ee/`). O `fleet-comee.bin` só serviu à comparação de §11 |
| `segredos/pacotes/openuem-agent_0.11.0_arm64.deb` | 15 MB | só o OpenUEM |
| `/tmp/beta-control-pptr` (fora do repositório; `puppeteer-core`, capturas e logs do proxy) | 33 MB | ferramenta de teste do painel; recria-se com `npm i puppeteer-core` |

**Não proponho** remover `postgres:17` (742 MB) e `nats:latest` (25 MB): o compose do OpenUEM os baixou, mas outras frentes podem usá-los. Também fica o que a frente ainda usa: `segredos/gocache` (4,4 GB) e `segredos/gomod` (1,8 GB), necessários para recompilar sem rede; `segredos/fleet-src` (632 MB) e `segredos/fleet-noee` (653 MB), fonte e árvore sem `ee/`; as imagens `beta-control-estacao-*`; o volume `beta-control-fleet-mysql` (672 MB, agora com cerca de 4.500 hosts simulados). Para esvaziar só os hosts simulados do banco, o caminho é a API do Fleet, não o volume.

**Disco desta frente** (fora do Git, em `segredos/`): `gocache` 4,4 GB, `gomod` 1,8 GB, `fleet-ui` 916 MB, `fleet-noee` 653 MB, `fleet-src` 632 MB, binários 0,9 GB, pacotes 150 MB. O uso passou do teto de 5 GB por causa do cache de compilação e dos módulos Go, que o coordenador mandou reaproveitar. Livre no fim: 30 GB.

## 13. Fontes

- https://github.com/fleetdm/fleet (pkg/fleethttp/fleethttp.go, server/config/config.go, orbit/pkg/update/flag_runner.go, orbit/pkg/packaging/packaging.go, server/api_endpoints/api_endpoints.go, server/bindata/placeholder.go, Makefile; LICENSE, ee/LICENSE, cmd/fleet/serve.go, server/service/scripts.go, server/service/software_installers.go, server/sso/, server/service/osquery_utils/queries.go, cmd/osquery-perf, handbook/company/pricing-features-table.yml), release fleet-v5.0.0 de 2026-12-08.
- https://apt.openuem.eu/pool/main/ (openuem-agent_0.11.0_arm64.deb); openuem-docs `docs/02-Installation/02-Agent/02-linux.md`.
- https://github.com/open-uem (openuem-docker commit 666f016f, openuem-docs, openuem-agent/go.mod, contribuidores, issues #238, #416, #436).
- https://github.com/Ylianst/MeshCentral, https://github.com/Ylianst/MeshAgent (readme.md), https://github.com/rustdesk/rustdesk-server (README).

## 14. Segunda retomada: Valkey, agente e painel sem `ee/`

### 14.1 Valkey no lugar do Redis (provado)

`fleet/compose.yml` troca `redis:7-alpine` (7.4.12, RSALv2/SSPL) por `valkey/valkey:8.1.13-alpine3.25` (BSD-3-Clause; o `COPYING` da tag 8.1.13 e a API do GitHub dizem `BSD-3-Clause`). O serviço passou a se chamar `valkey` e o servidor usa `FLEET_REDIS_ADDRESS=valkey:6379`. Com o servidor sem `ee/` no ar sobre o Valkey, as estações voltaram `online` em 40 s e a consulta ao vivo respondeu em 2 de 2 hosts, com 9 chaves no Valkey (`resultados/valkey-fleet.txt`). O contêiner antigo `beta-control-fleet-redis` foi removido (nome com o prefixo da frente).

### 14.2 fleetd/orbit sem `ee/` (provado)

**O que o `ee/` faz no agente.** `orbit/cmd/orbit/orbit.go` importa `ee/orbit/pkg/{hostidentity,httpsigproxy,securehw}`, e o `go list -deps` do orbit mostra ainda `ee/orbit/pkg/scep` e `ee/pkg/hostidentity/types`, trazidos por esses três. O uso fica num único bloco, atrás da flag `--fleet-managed-host-identity-certificate` (linhas 1291 a 1380): pede um certificado SCEP ao servidor com chave guardada no TPM 2.0, e depois assina cada requisição HTTP (RFC 9421) por um proxy local. Fora dessa flag, nenhum desses pacotes roda.

**Como foi feito.** O mesmo método do servidor (§11): `fleet/semee/orbit/pkg/` tem 3 substitutos curtos. `securehw` mantém só os tipos que o orbit referencia. `hostidentity.Setup` devolve `ErrSecureHWUnavailable`. `httpsigproxy.NewProxy` devolve erro. `orbit/cmd/fetch_cert` (que só emite o certificado SCEP) sai da árvore. O `build-semee.sh` agora também confere `go list -deps ./orbit/cmd/orbit` e compila linux/arm64 e linux/amd64 (`segredos/orbit-noee-linux-*`).

| Verificação | Resultado |
|---|---|
| `go list -deps ./orbit/cmd/orbit` na árvore sem `ee/` | 0 pacotes `.../v4/ee/`; 4 pacotes `.../v4/semee/` |
| `strings` no binário linux/arm64 | 0 ocorrências de `fleet/v4/ee/` |
| `go build` linux/arm64 e amd64, `CGO_ENABLED=0`, `-trimpath` | ok; arm64 26,8 MB (sha256 `72190642…5f0`) |
| Pacote Debian arm64 (`agentes/empacotar-orbit-semee.sh`) | `fleetctl package --disable-updates --enable-scripts`, depois troca o binário do orbit pelo build da Beta e fixa `ORBIT_UPDATE_URL=https://atualizacoes.beta.invalid` |
| Estação `beta-control-est-semee-1` (Debian 13 arm64, systemd) | orbit ativo, `orbit --version` = 1.65.0, sha256 do binário instalado igual ao do build, osqueryd 5.24.1, host `online` no Fleet |
| Consulta ao vivo e script síncrono no host | `os_version` devolve Debian 13; script `echo ola-beta` devolve exit 0 |
| Flag de identidade de host ligada à mão | o orbit encerra com `identidade de host por certificado e TPM desligada nesta compilação da Beta (sem ee/)`: falha fechada |

**O que se perde.** (1) Identidade de host por certificado com chave no TPM: o servidor não tem como saber que a requisição veio daquele equipamento, e a defesa contra clone de `node_key` some. (2) Assinatura HTTP das requisições do agente. As duas só existem com a flag ligada, e o Fleet as vende no Premium. A compensação é o que já havia: o `enroll_secret` por tenant, TLS e o servidor em rede interna. Não é possível ligar a flag mesmo com o servidor sem `ee/`: o servidor também a recusa (o osquery-perf mostrou: 10% dos agentes simulados pedem certificado ao SCEP e recebem 404).

**Três pontos que mudam a operação:**
- **O canal de atualização.** O pacote oficial atualiza o orbit pelo TUF de `updates.fleetdm.com`, que entrega o binário oficial (com `ee/`). Por isso o pacote da Beta usa `--disable-updates`, e a atualização do agente passa a ser um pacote novo da cadeia da Beta. Essa é a manutenção que o ADR registra.
- **O `fleetctl updates` é código `ee/`.** O próprio comando diz: "licensed under the Fleet EE License". Então a Beta não monta um repositório TUF com ele. O osqueryd embutido no pacote ainda vem do TUF oficial na hora de empacotar (é o binário do osquery, Apache-2.0/GPL-2.0, e não código do Fleet).
- **O `fleetctl` do administrador** (oficial, baixado de `releases/`) contém o `ee/` e usou-se aqui para `package` e `setup`. Ele não vai à estação nem ao servidor. Um `fleetctl` próprio sem `ee/` não foi tentado.

### 14.3 Painel web no build sem `ee/` (provado)

`fleet/build-painel.sh` confere que `frontend/` não referencia `ee/`, copia o necessário para `segredos/fleet-ui` (`package.json`, `yarn.lock`, `frontend/`, `assets/`, `schema/`, `pkg/file/scripts/`), roda `yarn install --frozen-lockfile --ignore-scripts`, gera o parser SQL do osquery e o `webpack` de produção (node 24.18, webpack 5.105: 30 s, assets de 28 MB), embute `assets/` e os templates com `go-bindata` (`-tags full`) e compila com `fts5,netgo,full`. O `go list -deps` com a tag `full` continua com 0 pacotes `ee/`. O binário sem `ee/` com painel tem 170,8 MB (sha256 `1bc6aad7…007a`).

- `GET /login` devolve 200 e o `bundle-*.js` de 2,8 MB também; o `panic` de "Assets may not be used when running Fleet as a library" sumiu.
- **Login SAML no painel, num navegador.** `fleet/testar-painel.mjs` (puppeteer-core com o Google Chrome sem interface) abre `/login`, clica "Sign in with SSO", entra no Keycloak 26.4 como `auditor`, volta ao Fleet em `/dashboard` e abre a lista de hosts com as 3 estações online. O menu do `observer` mostra Hosts, Software, Reports e Policies. Sem erro de JavaScript (`resultados/painel-semee.txt` e as capturas `painel-1-login.png`, `painel-3-hosts-sso.png`). O `testar-saml.py` (sem navegador) também passou no build com painel.
- **Achado: o painel só funciona em https.** Em http o login SSO volta para `/login`. O servidor grava o token no cookie `__Host-token` (exige `Secure`), e o frontend, sob http, procura um cookie chamado `token`. O teste usou um proxy TLS de laboratório (`fleet/proxy-tls`, autoassinado) e `server_url` em https durante o teste. Em produção, o TLS vem do próprio Fleet (`FLEET_SERVER_TLS=true`) ou do proxy do catálogo Dokploy. O agente não depende disso: o orbit fala http ou https conforme o pacote.
- O Keycloak precisou aceitar `https://localhost:8443/*` como URL de retorno. O `keycloak-saml.sh` ainda configura só o http (laboratório).
- Os `.png` de pré-visualização de funções Premium dentro de `assets/` são imagens, não código.

## 15. T3: carga com o servidor sem `ee/`

**Método.** `ferramentas/medir-carga.py N` sobe o `osquery-perf` (build do próprio fonte sem `ee/`, MIT, 0 pacotes `ee/` no grafo, nativo no Mac) com N agentes (modelos `ubuntu_22.04` e `rhel_9`, `--seed 42`, intervalos padrão: configuração a cada 1 min, consulta distribuída a cada 10 s, log a cada 10 s). A cada cerca de 5 s amostra o `docker stats` do servidor e do MySQL e mede 3 chamadas à API (`/hosts?per_page=50`, `/hosts/count`, `/me`). A partida espalha a inscrição por 120 s a 600 s, e o regime são os últimos 180 s depois de 90 s de folga. Disco livre antes de cada rodada: 21 GB ou mais (limite da tarefa: 12 GB). O MySQL passou a usar buffer pool de 1 GiB (`BETA_MYSQL_BUFFER=1G` no compose). Máquina: Mac arm64, VM do Docker com 10 CPUs e 7,7 GiB, onde também rodam o Keycloak e 3 estações.

**Resultados** (regime = últimos 180 s; CPU do `docker stats` em % de um núcleo; "hosts no banco" inclui os hosts velhos das rodadas anteriores, que ficam `offline`). Dados em `resultados/carga-N.txt`.

| Agentes pedidos | Online no fim (com as 3 estações reais) | Hosts no banco | Servidor: CPU, RAM | MySQL: CPU, RAM | `/hosts?per_page=50`: mediana, p95 | `/hosts/count` mediana | Erros do osquery-perf |
|---|---|---|---|---|---|---|---|
| 200 | 189 (*) | 189 | 3%, 119 MiB | 3%, 575 MiB | 14 ms, 21 ms | 5 ms | 0 |
| 500 | 463 (*) | 649 | 2%, 135 MiB | 2%, 666 MiB | 14 ms, 30 ms | 4 ms | 0 |
| 1.000 | 1.003 | 2.548 | 5%, 151 MiB | 3%, 788 MiB | 33 ms, 40 ms | 9 ms | 0 |
| 2.000 (extra) | 2.003 | 4.548 | 9%, 177 MiB | 7%, 902 MiB | 51 ms, 56 ms | 13 ms | 0 |

(*) Nas rodadas de 200 e 500 faltaram de 7% a 8% dos agentes simulados (186 e 460 online). O `osquery-perf` faz 10% dos agentes pedirem um certificado de identidade de host ao SCEP (`--http_message_signature_prob 0.1`, o padrão). O servidor sem `ee/` responde 404, e esses agentes não entram em operação, como esperado (§14.2). A rodada de 1.000 foi feita duas vezes: com o padrão ficaram 902 online (`resultados/carga-1000-com-10pct-assinatura-http.txt`), e com `--http_message_signature_prob 0` ficaram 1.003. As rodadas de 1.000 (segunda) e 2.000 usam o valor 0. Por isso 200 e 500 representam um pouco menos agentes que o pedido.

Outros números do mesmo teste:
- **Picos na partida (inscrição espalhada):** servidor sem `ee/` em até 15% de um núcleo (1.000) e 14% (2.000); MySQL em até 13%. Uma amostra isolada do MySQL chegou a 100% de um núcleo no regime de 2.000 e voltou a 3% na amostra seguinte (não identifiquei a causa; pode ser uma tarefa agendada do Fleet).
- **Pior latência da API de leitura medida:** 1,26 s para `/hosts?per_page=50` durante a partida da segunda rodada de 1.000 agentes (`máx` das 78 amostras); no regime, no máximo 217 ms.
- **Inventário com 4.548 hosts no banco** (2.003 online): `/hosts?per_page=100` em 47 ms, `per_page=500` em 52 ms, `per_page=5000` em 120 ms (4.548 hosts), `/hosts/report?format=csv` em 110 ms (2,7 MB), `/software/titles?per_page=100` em 20 ms. A consulta `/hosts?per_page=5000&populate_software=true&populate_policies=true` levou 13,2 s e devolveu 471 MB: não é um uso razoável e fica proibida no painel.
- **Requisições do agente simulado no teste de 500 agentes** (450 s): 16.744 leituras de consulta distribuída, 2.983 de configuração, 0 erros. O servidor não registra essas rotas no log, então a latência por rota do servidor não foi medida; só a da API de leitura, vista pelo operador. O gerador usou 10% de um núcleo do Mac com 2.000 agentes, sem limitar o teste.
- **Tamanho do banco:** cerca de 74 MB com 4.548 hosts (soma de dados e índices da `information_schema`, aproximada; cerca de 16 KB por host).

**Projeção para 7.000 agentes, com ressalvas.** Extrapolação linear dos quatro pontos (200 a 2.000 agentes), em regime:
- **Servidor Fleet:** a CPU cresce cerca de 0,45% de um núcleo por 100 agentes, então 7.000 ficam em torno de 30% de um núcleo. A RAM cresce cerca de 0,03 MiB por agente: de 340 a 400 MiB.
- **MySQL:** o conjunto de dados cabe no buffer pool (115 MB estimados para 7.000 hosts). A RAM medida (902 MiB com 2.000 online) é o buffer pool enchendo até o limite de 1 GiB mais a sobrecarga, não crescimento proporcional. Um buffer pool de 2 GiB dá folga. A CPU ficou em 7% de um núcleo com 2.000 agentes.
- **Latência de leitura da API:** cresce com o número de hosts no banco, cerca de 0,01 ms por host. Com 7.000 hosts fica em 80 ms para 50 por página e abaixo de 1 s para a lista inteira. O critério proposto de 5 s para a consulta de inventário **é atendido com folga nos números medidos**.
- **Dimensionamento sugerido por instância de 7.000 estações:** 2 vCPU e 4 GiB para o servidor e o MySQL juntos. Cada prefeitura menor cabe em máquina bem menor. Isso é uma estimativa, não uma medição em x86.

**O que a projeção não cobre (limites materiais):**
1. O `osquery-perf` não manda resultados de consultas agendadas (`result log requests: 0`), não avalia políticas nem varre vulnerabilidades, e o regime de 180 s não inclui a atualização horária dos detalhes do host. A carga real do servidor é maior que a medida. Quanto maior, não medi.
2. **Reinício coletivo.** Se o servidor ficar fora e os 7.000 agentes voltarem juntos, a taxa de inscrição e de detalhes é muito maior que os 3 por segundo da partida testada (2.000 agentes em 600 s). Não foi testado. É o cenário mais perigoso e precisa de teste próprio (partida de 7.000 em 120 s) antes de se afirmar o dimensionamento.
3. O servidor rodou arm64 nativo no Docker Desktop do Mac, junto com o gerador, o Keycloak e 3 estações. Em x86 de servidor o resultado muda, a princípio para melhor, mas não foi medido.
4. Os hosts simulados reportam um inventário pequeno (`ubuntu_22.04`, `rhel_9`, 10 pacotes comuns). Estações reais têm centenas de pacotes, e isso pesa no MySQL.
5. Não identifiquei a causa do pico isolado de 100% de CPU do MySQL (uma amostra).
