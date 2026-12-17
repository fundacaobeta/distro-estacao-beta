# Estudo: PoC do BETA Control, Fleet Free × OpenUEM

Spec `gestao/beta-control-uem`, ADR `gestao/beta-control-uem-multiplataforma`. Data das consultas às fontes: 2026-12-16/17. Máquina: Mac arm64, Docker Desktop 29.9.3, 7,7 GiB para a VM.

Legenda de evidência: **provado** (comando rodado aqui, resultado abaixo), **fonte** (lido no código-fonte, com arquivo e versão), **documentado** (documentação oficial), **não verificado**.

## 0. O que impediu a PoC prática

Durante a montagem das estações, o disco do host caiu de 27 GB para 0,3 GB livres (espaço compartilhado com outros agentes). A VM do Docker ficou somente-leitura (`write /var/lib/desktop-containerd/.../meta.db: read-only file system`). O build da imagem Debian se perdeu, a cópia do pacote fleetd para a estação falhou, e o MySQL do Fleet não volta (`container beta-control-fleet-mysql exited (2)`). Depois o espaço voltou a 12 GB, mas o daemon ficou inconsistente: `docker ps` mostra os contêineres "Up", e `docker exec` responde "is not running". O coordenador proibiu baixar ou construir imagens a partir daí. Por isso:

- **Rodou:** licenças, matriz por fonte, Fleet Free no ar sem licença, `fleetctl setup`, geração dos pacotes fleetd `.deb` e `.rpm` arm64, uma leitura de `docker stats` com o servidor parado, teste T11.
- **Não rodou:** inscrição de estações, OpenUEM, medição de agentes, carga T3, Keycloak T10. Os scripts estão escritos e com sintaxe conferida (`testar.sh`).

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
| MySQL 8.0 (Fleet) | GPL-2.0 da edição Community | não verificado na fonte nesta PoC | não verificado |
| Redis 7 (Fleet) | 7.2 e anteriores BSD-3; 7.4+ RSALv2/SSPL; 8+ inclui AGPL | não verificado na fonte; a imagem `redis:7-alpine` puxa a última 7.x | **risco**: fixar 7.2 ou trocar por Valkey (BSD-3) |
| PostgreSQL 17, NATS (OpenUEM) | PostgreSQL License, Apache-2.0 | não verificado na fonte | não verificado |

**Achado L1 (muda o desenho).** O binário oficial do Fleet compila o código de `ee/`: `cmd/fleet/serve.go` (fleet-v5.0.0, linhas 29 a 38) importa `ee/server/service`, `ee/server/licensing`, `ee/server/scim` e outros. A licença EE diz que o Software "may only be used in production" com assinatura. Fleet trata o uso sem chave como gratuito, mas o texto não separa "código presente" de "função ativada". O CA11 ("nenhum componente `ee/` é carregado em produção") **não é atendido pelo binário oficial**. A Fundação, como operadora das instâncias, também distribuiria um binário com código EE. Saídas: parecer jurídico [humano]; ou build próprio sem `ee/` (exige stubs, vira manutenção de fork); ou OpenUEM.

## 2. O que subiu (Fleet Free)

| Passo | Comando | Resultado |
|---|---|---|
| Banco | `fleet prepare db` em `fleetdm/fleet:v5.0.0` | "Migrations completed." (provado) |
| Saúde | `curl localhost:8412/healthz` | 200 (provado) |
| Setup sem licença | `fleetctl setup --email admin@beta.lab ...` | "Fleet setup successful" (provado) |
| Pacotes | `fleetctl package --type=deb/rpm --arch=arm64 ...` | `fleet-linux-arm64.deb` e `.rpm`, 39 MB cada (provado; ficam em `segredos/pacotes/`) |
| Imagem | `docker image inspect fleetdm/fleet:v5.0.0` | **só amd64** (roda emulada no Mac) |
| `fleetctl package` | flag `--cpu-quota` (padrão 20%) | o pacote fleetd já põe `CPUQuota` no systemd (documentado no `--help`) |

Mínimo de serviços: Fleet = 3 (MySQL 8, Redis, servidor). OpenUEM = 7 no compose oficial (PostgreSQL 17, cert-manager de execução única, OCSP, NATS, 3 workers, console), mais 6 a 7 imagens a baixar.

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
| SSO no painel | sim, **só SAML** | fonte: `server/sso/` só tem `saml_provider.go`; tabela "SSO" Free; "JIT, SCIM" Premium | sim, **OIDC** (Keycloak citado) | documentado (`05-Administration/12-authentication.md`) |
| Papéis | só globais (admin, maintainer, observer); por time é Premium | tabela "Role-based access control" Premium | **não existe** (todos são admin; "OpenUEM will have roles") | documentado (`05-Administration/01-users.md`) |
| Auditoria | log de atividades básico; "Audit logging" Premium | tabela | não verificado | — |
| API | REST, usuário só-API | tabela "REST API", "Grant API-only access" Free | **não verificado**; não achei API REST pública na doc | busca no código do console: só handlers web |
| GitOps (`fleetctl apply`/`gitops`) | sim | tabela "GitOps", "CLI" Free; `fleetctl` 5.0.0 baixado e usado no setup | não existe | — |
| Multi-tenant | Premium | tabela "Multi-tenancy" Premium | organizações e sites, sem papéis | documentado (`04-Console/02-multi-tenancy.md`) |
| Simulador de carga | `cmd/osquery-perf` (MIT, fora de `ee/`), templates `ubuntu_22.04`, `rhel_9` | fonte: flags conferidas em `agent.go` | **não existe** | busca na org |
| Suporte remoto | não | — | VNC, RDP (Gnome Wayland), RustDesk | documentado |

Linhas "provado" em funcionamento: nenhuma, além de setup e pacotes. Tudo acima é fonte ou documentação.

## 4. Medições

| Item | Valor | Estado |
|---|---|---|
| `beta-control-fleet-server` ocioso, 0 hosts, emulado amd64 | 177,2 MiB, 0,06% CPU | provado, uma leitura (`resultados/fleet-ocioso-docker-stats.txt`), já com a VM em pane |
| `beta-control-fleet-redis` ocioso | 11,7 MiB, 0,47% CPU | provado, uma leitura |
| `beta-control-fleet-mysql` | `docker stats` devolveu 0 B (VM em pane) | não medido |
| Estação Fedora 42 com systemd, sem agente | 33,4 MiB | provado, uma leitura; serve só de base |
| fleetd + osquery, parado e em consulta | — | não medido (`ferramentas/medir.sh` escrito) |
| OpenUEM servidor e agente | — | não medido |
| Carga T3 200/500/1.000 | — | não executado (`ferramentas/carga-fleet.sh` escrito) |

Projeção para 7.000: sem dado próprio não há projeção. A medição do servidor Fleet amd64 emulado no Mac também não serviria para a projeção; a carga deve rodar em x86 real.

## 5. T10 (Keycloak) e T11 (tabelas)

- **T10.** O Fleet Free permite SSO, mas só por SAML 2.0. O R7 pede OIDC. O Keycloak fala SAML, então o login funcionaria trocando o protocolo; o papel `beta-auditor` só leitura dependeria do papel global observer, atribuído à mão (JIT é Premium). Não testado. O OpenUEM tem OIDC com Keycloak documentado, mas não tem papéis, então o `beta-auditor` só leitura não existe nele.
- **T11.** `tabelas/conferir-tabelas.sh` lê `.sql` e os valores `query:` de YAML (formato `fleetctl gitops`), extrai os nomes depois de FROM/JOIN, ignora subconsultas, CTE e texto entre aspas, e falha com código 1. Provado em `testar.sh`: casos válidos passam e `shell_history`, `chrome_extensions`, `users` e `processes` são barrados. A lista usada é a proposta da seção 3.1 do plano de `gestao/inventario-auditoria-lgpd`, porque `docs/dados/osquery-tabelas-aprovadas.md` ainda não existe. Limite: o script não confere o filtro de caminho da tabela `file`.

**Achado L2 (LGPD, muda o desenho).** O T11 só cobre consultas que a Beta escreve. O servidor Fleet manda consultas internas ("detail queries") que não passam por GitOps. Em `server/service/osquery_utils/queries.go` (branch main, não a tag), as tabelas incluem `users`, `cached_users`, `chrome_extensions`, `firefox_addons`, `vscode_extensions`, `python_packages`, `npm_packages`, `ai_tools`, `certificates`, `routes` e `google_chrome_profiles`. A última faz `SELECT email FROM google_chrome_profiles` e coleta o e-mail do perfil do navegador. Parte delas se desliga por `features.enable_host_users` e `enable_software_inventory`, mas nem todas. Para cumprir o R11 com o Fleet, é preciso conferir consulta por consulta e bloquear o resto no próprio osquery (flag `--disable_tables` do pacote fleetd), com teste. Não provado em execução.

## 6. Outros achados que mudam o desenho

- **L3.** O agente OpenUEM não usa osquery. No Linux, OpenUEM + osquery + Wazuh dariam 3 residentes e violariam o R3. Com OpenUEM, o próprio agente OpenUEM viraria o agente de observação, e a lista de tabelas (R11, CA10) perde o sentido: a coleta passa a ser fixa no código do agente e só se controla por fork ou PR.
- **L4.** Nenhum dos dois faz bloqueio e apagamento remoto sem pagar. O plano diz que o OpenUEM faz "bloqueio e limpeza", mas a documentação não mostra isso. O CA5 fica só com o caminho "script assinado do pacote do tenant", e no Fleet Free esse caminho também serve (execução de script é Free sem times).
- **L5.** A instalação de aplicativo (R5, CA1) é Premium no Fleet. No Linux isso não pesa, porque o plano (L6) já põe a instalação no agente de pull. No Windows e no macOS, o Fleet Free não instala nada sem script.
- **L6.** OpenUEM: no console, `doncicuto` tem 733 commits e os quatro seguintes somam 10; última versão v0.12.0 em 2026-03-07, nove meses atrás, embora haja push em 2026-11-29. O fator ônibus 1 se confirma.
- **L7.** A imagem `fleetdm/fleet` é só amd64. Os pacotes fleetd e o `fleetctl` existem em arm64.

## 7. Recomendação (Proposta)

**Proposta: Fleet Free como painel padrão, condicionado a um parecer jurídico sobre o L1. Se o parecer for contra, OpenUEM com saída documentada.**

Pelos critérios da spec e do plano (L1: menos manutenção e menos dependência de um mantenedor):

- O Fleet cobre, sem pagar, os itens do R5 que o desenho realmente põe no painel: inventário, telemetria por osquery, conformidade e deriva por políticas, GitOps e API. A instalação no Linux fica com o agente de pull. Mantém o limite de 2 residentes (osquery é o próprio agente do Fleet) e tem simulador de carga para o CA12.
- O OpenUEM ganha em OIDC, Flatpak/Winget/Brew e suporte remoto, mas perde em papéis (nenhum), API (não verificada), consultas e lista de tabelas (não existem), R3 (3º residente) e fator ônibus.
- Os dois falham no CA5 sem script próprio, e o Fleet falha no R7 (SAML em vez de OIDC). O R7 deve aceitar SAML, ou a decisão inverte.

Esta recomendação vem de fonte e documentação, não de medição. O CA1 continua aberto.

## 8. Ajustes sugeridos às specs

- `gestao/beta-control-uem` R7: aceitar "OIDC ou SAML 2.0 no Keycloak".
- CA11: trocar "nenhum `ee/` carregado" por "nenhuma função `ee/` ativada, com parecer jurídico sobre o código EE presente no binário", ou exigir build sem `ee/`.
- plan.md, tabela de componentes: tirar "bloqueio e limpeza" do OpenUEM; registrar Redis 7.4+ como não livre (fixar 7.2 ou usar Valkey).
- R11/CA10: o teste deve cobrir também as consultas internas do painel (L2), além das consultas da Beta.
- `gestao/inventario-auditoria-lgpd`: `flatpak` não é tabela padrão do osquery (não verificado); conferir antes de aprovar a lista.

## 9. Itens [humano]

- Reiniciar o Docker Desktop (o daemon está inconsistente para todos os agentes) e garantir espaço em disco antes de retomar.
- Parecer jurídico sobre a licença EE no binário oficial do Fleet (L1).
- Decidir se o R7 aceita SAML.
- Máquinas x86 para a carga T3 e a medição T1.

## 10. Fontes

- https://github.com/fleetdm/fleet (LICENSE, ee/LICENSE, cmd/fleet/serve.go, server/service/scripts.go, server/service/software_installers.go, server/sso/, server/service/osquery_utils/queries.go, cmd/osquery-perf, handbook/company/pricing-features-table.yml), release fleet-v5.0.0 de 2026-12-08.
- https://github.com/open-uem (openuem-docker commit 666f016f, openuem-docs, openuem-agent/go.mod, contribuidores, issues #238, #416, #436).
- https://github.com/Ylianst/MeshCentral, https://github.com/Ylianst/MeshAgent (readme.md), https://github.com/rustdesk/rustdesk-server (README).
