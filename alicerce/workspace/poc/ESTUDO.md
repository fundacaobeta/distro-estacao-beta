# Estudo: prova de conceito do BETA Workspace (arm64, contêiner)

Data da execução: 17/12/2026. Máquina: macOS arm64, Docker Desktop com 7,7 GiB de RAM para a VM, compartilhada com outras três frentes. Specs: [servidores/beta-workspace](../../../docs/specs/servidores/beta-workspace/spec.md). Como rodar: [README.md](README.md). Saída bruta das provas: `resultados/`.

## 1. Resultado

| Item | Situação | Evidência |
|---|---|---|
| Licenças de Stalwart, Nextcloud, Jitsi e dos apps usados | Conferidas na fonte (seção 2). Edição aberta do Stalwart basta para um órgão com um domínio | Páginas e arquivos citados na seção 2 |
| Stalwart sobe com domínio de teste e autentica no Keycloak 26.4 por OIDC | **Provado** | `resultados/stalwart.txt`, 19 verificações OK |
| SMTP entre duas contas, IMAP, JMAP, CalDAV, CardDAV | **Provado** (com token OIDC; login por senha não funciona com diretório OIDC, seção 3) | idem |
| Antivírus no e-mail: EICAR recusado | **Provado**: `550 5.7.1` nas portas 465 (envio) e 25 (entrada externa), anexo limpo aceito | idem |
| Nextcloud com Postgres, Valkey e login OIDC | **Provado** | `resultados/nextcloud.txt`, 18 verificações OK |
| WebDAV (arquivo enviado e lido), CalDAV, CardDAV | **Provado** | idem |
| Sem app de edição online | **Provado** (lista de apps habilitados e licença de cada um) | `resultados/nextcloud-apps.txt` |
| Antivírus de arquivos: EICAR recusado no upload | **Provado**: HTTP 415 `Virus Eicar-Test-Signature is detected` | `resultados/nextcloud.txt` |
| Talk: conversa, mensagem e leitura | **Provado** (chat). Chamada com áudio e vídeo: `[humano]` | idem |
| Jitsi: sala abre com JWT assinado pelo Keycloak | **Provado só no lado do servidor** (Prosody valida o token, Jicofo aceita a sala, JVB registrado). O redirecionamento do navegador ao Keycloak não existe e não foi provado (seção 5) | `resultados/jitsi.txt`, 10 verificações OK |
| Chamada com áudio e vídeo de verdade no Jitsi | `[humano]` | não feita |
| RAM de cada serviço e soma | **Medida** (seção 6). Projeção por porte é hipótese | `resultados/ram-*.txt`, `resultados/carga-nextcloud.txt` |
| 500 caixas (CA10), entregabilidade (CA5), migração (CA6), restauração (CA7), mailcow lado a lado (T1) | **Não feitos** | seção 8 |

## 2. Licenças, conferidas na fonte

Fonte de cada linha entre parênteses. Todas lidas em 17/12/2026.

| Componente | Licença | O que fica de fora ou o risco | Fonte |
|---|---|---|---|
| Stalwart 1.3.1 (edição aberta) | AGPL-3.0, com a SELv3 proprietária à parte | Ver tabela abaixo. CLA fiduciário para contribuir | `LICENSES/` do repositório (AGPL-3.0-only, LicenseRef-SEL, Apache-2.0, MIT, Unlicense), README, CONTRIBUTING, `stalw.art/compare`, `stalw.art/legal/license` |
| Nextcloud server 35.0.4 | AGPL-3.0 | Assinatura Enterprise vende suporte, LTS de 5 a 10 anos, correções antecipadas, tema e marca, integrações Microsoft e complementos de parceiros (Collabora, ONLYOFFICE). Nada disso entra | `COPYING` do `nextcloud/server`, `nextcloud.com/enterprise` |
| Apps do Nextcloud habilitados | 37 declaram `agpl`, 13 `AGPL-3.0-or-later`, 1 `AGPL-3.0-only` (51 apps). Nenhum pago | `info.xml` de cada app no contêiner (`resultados/nextcloud-apps.txt`) |
| `user_oidc`, `files_antivirus`, `calendar`, `contacts`, `spreed` (Talk) | AGPL-3.0 | Instalados da loja oficial de apps | GitHub `nextcloud/*` e `info.xml` |
| Jitsi Meet, Videobridge, Jicofo, docker-jitsi-meet, lib-jitsi-meet | Apache-2.0 | O nome Jitsi é marca de terceiro (não verificado o uso de marca) | GitHub `jitsi/*` |
| Prosody (usado pelo Jitsi) | MIT | | `/usr/share/doc/prosody/copyright` na imagem e `hg.prosody.im` |
| ClamAV 1.4.6 | GPL-2.0 | | Citada em `seguranca/antivirus-nos-pontos-de-passagem`. Não reconferida na fonte nesta execução |
| Caddy, Valkey, Postgres, Keycloak | Apache-2.0, BSD-3-Clause, PostgreSQL License, Apache-2.0 | | GitHub `caddyserver/caddy`, `valkey-io/valkey`, `keycloak/keycloak`, `COPYRIGHT` do Postgres |

### Stalwart: o que é Enterprise

Lido na tabela de comparação (`stalw.art/compare`, atualizada em dezembro de 2026). A edição aberta traz os protocolos e as funções que a prefeitura usa: JMAP (mail, contatos, calendário, arquivos, sharing, quotas), IMAP4rev1 e rev2, POP3, ManageSieve, SMTP programável, milter e MTA hooks, relay e smart host, SPF, DKIM, DKIM2, DMARC, ARC, DANE, MTA-STS, TLS-RPT, rotação automática de DKIM, ACME, filtro de spam por regras, DNSBL, classificador estatístico, greylisting, CalDAV com agendamento, CardDAV, WebDAV, autoconfiguração e Autodiscover, MAPI/EWS/ActiveSync (AGPL nas duas edições, seção 5.8 da SELv3), cotas por usuário, OIDC, LDAP e SQL como diretório, OpenPGP e S/MIME, RocksDB, PostgreSQL, MySQL, SQLite e S3.

Só na Enterprise:

- multi-tenancy com cota e isolamento por tenant;
- um diretório por domínio, SCIM 2.0, failover de LDAP;
- painel com estatísticas, telemetria em tempo real, histórico de entrega, alertas de métrica;
- réplicas de leitura, blob e memória em shards;
- retenção, legal hold, eDiscovery, journaling, arquivamento e recuperação de contas e e-mails apagados;
- classificador de spam com IA, scripts Sieve com LLM, páginas de reserva e e-mails com marca;
- branding por domínio, métricas OpenTelemetry e Prometheus completas (a aberta tem "Limited");
- pacotes de incidente e SLA, interceptação legal.

**A edição aberta basta para uma prefeitura com um único domínio?** Sim para as funções do plano (e-mail, JMAP, CalDAV, CardDAV, antivírus por milter, OIDC no Keycloak). Quatro lacunas, nenhuma bloqueia:

1. Sem SCIM, as contas precisam existir antes do primeiro e-mail recebido (seção 3). Resolve-se gerando as contas por plano a partir do tenant.
2. Sem retenção, legal hold e eDiscovery, a obrigação de guarda e de acesso a e-mail de agente público tem de ser atendida por backup e por política fora do Stalwart. O jurídico precisa confirmar (T17, `[humano]`).
3. Sem recuperação de e-mail apagado pelo administrador, a restauração depende do backup (CA7).
4. Métricas "Limited": o plano de observabilidade não pode contar com todas as métricas Prometheus. Não medido.

**O binário não impõe o limite.** Em modo de recuperação, o `stalwart-cli apply` aceitou criar um `Tenant` e um domínio ligado a ele sem chave de licença (`Enterprise: License Key: No secret`). Foi criado um tenant de teste, `prefeitura-b`, e um domínio `b.teste.beta.test`, só no volume de laboratório. O servidor não provou que o isolamento funciona nem que a função fica ativa. A conclusão para o plano é que R2 ("funções da edição Enterprise não são usadas") precisa de uma verificação nossa e não pode contar com o produto para recusar. Se usar o objeto sem chave é permitido pela AGPL ou fere a SELv3 é pergunta jurídica `[humano]`. O repositório do GitHub também não tem licença detectada pela API (`license: null`), por ser dual.

## 3. Stalwart

**Versão e modelo de configuração.** Imagem `stalwartlabs/stalwart:latest` = 1.3.1, `sha256:da0483a0…`. Este modelo mudou em relação às versões 0.x e a spec não o descreve. O arquivo `config.json` guarda só o repositório de dados (`{"@type":"RocksDb","path":"/var/lib/stalwart/"}`). O resto fica no repositório e é aplicado pela API com o `stalwart-cli` (v2.0.1, baixado da release oficial, sha256 conferido), a partir de um plano NDJSON idempotente (`stalwart/plano.ndjson.in`). O fluxo que funcionou:

1. subir com `STALWART_RECOVERY_MODE=1` e `STALWART_RECOVERY_ADMIN`: só a API de gestão na 8080, sem serviços de e-mail;
2. `stalwart-cli apply` do plano (domínio, `SystemSettings`, diretório `Oidc`, `Authentication.directoryId`, contas, milter);
3. reiniciar sem as variáveis: o servidor cria os listeners padrão e abre os serviços.

Reaplicar o plano atualizou os mesmos objetos e não duplicou nada (`Done: 7 updated`). Isso encaixa em "toda configuração é código" e pede um renderizador novo, `config/renderizadores/stalwart.py`, que gere o plano a partir do tenant (sugestão, seção 9).

**Login no Keycloak.** Diretório `Oidc` com `claimUsername=preferred_username`, `usernameDomain=teste.beta.test`, `acceptedAudiences={app-stalwart}`. O Keycloak emite JWT de acesso com os escopos `urn:ietf:params:oauth:scope:{mail,calendars,contacts,files}` e a audiência `app-stalwart`. Com esse token, o Stalwart aceitou:

- Bearer em JMAP (`/jmap/session`), CalDAV e CardDAV;
- `AUTH XOAUTH2` no SMTP (porta 465) e no IMAP (993);
- recusou token inválido (401).

Depois de recriar o Keycloak (chaves novas), as verificações de autenticação do Stalwart continuaram passando sem reinício: ele busca o JWKS de novo quando vê um `kid` desconhecido, como a documentação diz.

**O que o diretório OIDC não faz.**

- **Senha não vale.** `IMAP LOGIN` e `Basic` no JMAP com a senha do Keycloak foram recusados (`lib/prova_senha.py`). Cliente que só fala senha (Outlook clássico, clientes antigos de CalDAV) precisa de OAuth ou de senha de aplicativo do Stalwart. Senha de aplicativo e o anúncio de OAuth no PACC (que exige que o Keycloak cumpra o perfil "OAuth Public" da documentação) **não foram provados**.
- **Contas não aparecem sozinhas.** O Stalwart só cria a conta no primeiro login. Até lá, o e-mail para o endereço é rejeitado. Sem SCIM (Enterprise), o plano precisa criar as contas antes (foi o que fiz com `ana` e `bruno`). Login que cria a conta sozinho (JIT) não foi testado.
- **Listeners padrão:** 25, 465, 993, 995, 4190, 8080 e 443. Não há 587 nem 143 (STARTTLS). Cliente que exige 587 pede listener extra no plano.
- **Administração:** com o diretório global em OIDC, a API de gestão só respondeu ao administrador de recuperação. Administrar com usuário do Keycloak não foi provado.
- **Limites padrão de abuso** barram carga em rajada (`452 4.4.5 Maximum number of messages per session` e `Rate limit exceeded`). Um teste de 500 caixas precisa mexer neles no plano.
- **TLS:** o Stalwart usou certificado autoassinado. As provas ignoram a verificação do certificado.

**Antivírus (R15, CA12).** Milter `clamav-milter` (Debian 13, ClamAV 1.4.6) no estágio `data`, `OnInfected Reject`, `tempFailOnError=true`. Resultados:

- EICAR enviado por ana a bruno pela 465: `550 5.7.1 Mensagem rejeitada: malware detectado (Eicar-Test-Signature)`;
- o mesmo EICAR entregue por "outro servidor" na 25: igual;
- anexo limpo: aceito;
- nenhuma mensagem EICAR chegou à caixa de bruno.

A documentação do Stalwart avisa que a ação "quarentena" do milter **não segura** a mensagem: só acrescenta o cabeçalho `X-Quarantine` e entrega. Por isso o desenho usa rejeição no SMTP (a segunda opção que o R15 já prevê). Quarentena de verdade exigiria uma regra Sieve ou uma pasta própria, e não foi tentada. `ClamdSocket` aponta para o mesmo `clamd` que o Nextcloud usa.

**RAM.** Ver seção 6.

## 4. Nextcloud e Talk

**Versão.** `nextcloud:apache` = 35.0.4.3 (PHP 8.5), `sha256:f5c16074…`. Apps instalados da loja: `user_oidc` 8.13.0, `files_antivirus` 6.5.1, `calendar` 6.7.1, `contacts` 8.10.2, `spreed` (Talk) 25.0.9. Postgres 17, Valkey 8.1.13 e Caddy 2 em volta.

**Login OIDC.** O fluxo de navegador foi simulado com `requests`: `/apps/user_oidc/login/1`, formulário do Keycloak, volta ao Nextcloud. A sessão resultante é o usuário `ana` com o e-mail do Keycloak. A prova faz o usuário criar uma senha de aplicativo na sessão e usá-la no WebDAV, que é o caminho do ArtCraft. Também funcionou **Bearer do Keycloak direto no WebDAV**, com provisionamento do usuário no primeiro acesso (`bruno`), usando o cliente `app-artcraft`, que leva `aud=app-nextcloud`.

**Provado** (`resultados/nextcloud.txt`): `PUT`, `GET` e `PROPFIND` de arquivo; `PUT` de arquivo `.odt`; CalDAV (evento) e CardDAV (contato) em `/remote.php/dav`; conversa e mensagem do Talk pela API OCS; arquivo EICAR recusado no `PUT` com HTTP 415 e a mensagem do `files_antivirus`; arquivo limpo aceito.

**Sem editor online.** `occ app:list`: nenhum de `richdocuments`, `richdocumentscode`, `onlyoffice`, `officeonline`, `collabora`, `euro_office`, `libreoffice` (o script `nextcloud/verificar-sem-editor.sh` falha se houver). Dois pontos de atenção:

- o Nextcloud 35 já traz o app **`office`** ("Office overview") habilitado de fábrica. Não edita documento, mas o nome confunde com `aplicativos/escritorio-somente-artcraft`. A configuração o desabilita;
- o app **`text`** vem habilitado e edita Markdown e texto puro no navegador. Não é suíte de escritório. A decisão de mantê-lo é do dono (pergunta 1 da spec).

**Chamadas para fora que o Nextcloud faz por padrão.** O Talk usa `stun.nextcloud.com:443` se nenhum STUN estiver configurado. A configuração troca por um nome interno (`stun.teste.beta.test:3478`) que ainda não tem servidor: chamadas fora da LAN precisam de STUN e TURN próprios (coturn) `[humano]`. Desabilitei `survey_client`, `nextcloud_announcements`, `firstrunwizard` e `weather_status`. `updatenotification` e `lookup_server_connector` continuam ligados (o segundo "can't be disabled"). Falta decidir o que fica.

**Achados que atingem outras specs.**

- `user_oidc` recusa HTTP (`You must access Nextcloud with HTTPS to use OpenID Connect`). Mesmo no laboratório precisou de proxy com TLS (Caddy com CA interna).
- O realm renderizado por `config/renderizadores/keycloak.py` registra, para o `app-nextcloud`, o redirect `https://<host>/oauth2/callback`, próprio do oauth2-proxy. O `user_oidc` espera `https://<host>/apps/user_oidc/code`. Com o renderizador atual o login não completa. A prova usou um realm derivado (`lib/preparar-realm.py`) que troca o redirect. O ajuste pertence ao renderizador (`identidade/servidor-de-identidade`).
- **Cache do JWKS.** O `user_oidc` guarda o JWKS do Keycloak por 1 hora (chaves `provider-1-jwksCache` no `appconfig`) e não recarrega ao ver um `kid` novo. Ao recriar o Keycloak (modo de desenvolvimento, chaves novas), o login do Nextcloud falhou com `No matching key found in JWKS` até apagar a chave de cache. Em produção o Keycloak tem de manter as chaves (banco e volume com backup), senão uma restauração quebra o login do Nextcloud por até 1 hora. O Prosody guarda o JWKS por 6 horas (seção 5). O Stalwart não tem o problema.
- **Bloqueio por força bruta.** Cerca de 3 mil requisições WebDAV com senha inválida, vindas de um único IP, levaram o Nextcloud a responder `429 too many requests` a **todas** as requisições desse IP, inclusive as válidas, por vários minutos. O estado fica no Valkey. Numa prefeitura, todas as estações saem pelo mesmo IP (NAT). Um cliente com senha velha pode travar o órgão inteiro. Ajustar a lista de exceções e o proxy confiável é tarefa do módulo `[humano]`.
- A loja de apps respondeu e instalou os apps na versão do dia. Em produção, as versões dos apps entram na matriz de compatibilidade (CA11).

## 5. Jitsi

**Versão.** Imagens `jitsi/{web,prosody,jicofo,jvb}:stable`: Videobridge 2.3-295, Jicofo 1.0-1183, jitsi-meet-web 1.0.9268. Os digests estão na seção 9.

**Como o login funciona.** O Jitsi do `docker-jitsi-meet` com `AUTH_TYPE=jwt` não fala OIDC. Ele valida um JWT. Para usar o Keycloak sem segredo compartilhado, o Prosody lê a chave pública do JWKS do realm. O `mod_auth_token` aceita a opção `cache_keys_url` (aceita o formato JWKS), mas o modelo de configuração do contêiner não a expõe. O `jitsi/gerar-modelo.sh` acrescenta **uma linha** ao modelo original e a monta por volume. As exigências do Prosody viram mapeadores do cliente `app-jitsi` no Keycloak: `aud=beta-jitsi`, `sub=meet.jitsi`, `room=*` e `context.user`.

**Provado** (`resultados/jitsi.txt`), com XMPP sobre WebSocket como o navegador faz:

- sem token, a autenticação é recusada (`token required`);
- token do cliente `app-stalwart` é recusado (`invalid 'aud' claim`);
- token com a assinatura adulterada é recusado (`Invalid signature`);
- token do `app-jitsi` é aceito;
- o Jicofo responde `conference-request` com `ready=true`;
- `ana` e `bruno` entram na mesma sala (presença própria do MUC);
- a página e o `config.js` respondem por HTTPS e apontam para `xmpp-websocket`;
- o JVB está registrado no Jicofo, saudável e operacional (`jitsi/verificar-jvb.sh`).

**O que NÃO está provado.**

- **Login pelo navegador.** O Jitsi recebe o JWT na URL (`?jwt=`). Nada nesta prova leva o usuário ao Keycloak e devolve o token à sala. Isso exige um componente intermediário, que a spec não prevê: um adaptador OIDC para Jitsi, ou o app de integração do Nextcloud, que gera o link com o token. A escolha e o desenho ficam abertos (sugestão na seção 9). Sem isso, `room=*` deixa qualquer usuário autenticado criar qualquer sala.
- **Mídia.** Negociação Jingle, ICE, áudio e vídeo, reunião com 10 participantes (T3). Como o cliente de teste não envia as capacidades (`caps`) que o navegador envia, o Jicofo esperou 15 s e fechou a conferência por inatividade. `[humano]` com navegador e câmera.
- **Rede do JVB.** `JVB_ADVERTISE_IPS=127.0.0.1` no laboratório. Em produção, UDP 10000 (e TCP 4443 como alternativa) e o IP certo dependem da rede do órgão.
- O Prosody renova o JWKS a cada 6 horas quando o servidor não manda `Cache-Control`. Chave nova no Keycloak pede reinício do Prosody (feito aqui depois de recriar o Keycloak).
- Tag `stable` sem digest. Os digests usados estão na seção 9.

## 6. RAM e dimensionamento

**Método.** `docker stats --no-stream` (uso do cgroup) depois das provas, com os serviços quentes. Uma amostra por medida. A VM compartilha RAM com outras frentes. Os arquivos `resultados/ram-*.txt` listam **todos** os contêineres `beta-workspace-*` em execução no momento, não só os da fase.

| Componente | RAM em repouso depois das provas | Observação |
|---|---|---|
| Stalwart 1.3.1 | 126 a 165 MiB; pico do processo (`VmHWM`) 206 a 226 MiB | 2 contas, cerca de 500 mensagens de 20 KB inseridas por IMAP |
| ClamAV (`clamd` mais `clamav-milter`) | 965 a 1028 MiB | Banco de 108 MiB em disco. Um só `clamd` atende e-mail e arquivos. `ConcurrentDatabaseReload no`: a ADR mediu pico de 1,95 GB ao recarregar o banco com a configuração padrão, e este pico não foi reproduzido aqui |
| Nextcloud (Apache mais PHP) | 135 a 155 MiB parado | **403 a 412 MiB com 20 clientes WebDAV simultâneos** (31 processos `apache2` contra 7 parado: cerca de 11 MiB por processo extra), `resultados/carga-nextcloud.txt`, 38 ciclos PUT+PROPFIND+GET por segundo, 0 erros |
| Postgres 17 | 31 a 55 MiB | `shared_buffers=64MB` |
| Valkey | 4 a 19 MiB | `maxmemory 64mb` |
| Caddy (TLS) | 12 a 39 MiB | |
| Jitsi `web` | 14 MiB | |
| Jitsi `prosody` | 37 a 63 MiB | |
| Jitsi `jicofo` | 164 a 197 MiB | `JICOFO_MAX_MEMORY=256m` |
| Jitsi `jvb` | 154 a 216 MiB | `VIDEOBRIDGE_MAX_MEMORY=512m`. Sem mídia nenhuma. CPU e banda não medidas |
| Keycloak 26.4 (dono: identidade) | 457 a 470 MiB | `start-dev`, heap de 400 MiB. Não faz parte do Workspace |
| **Soma, tudo ligado, mais Keycloak** | **2.226 MiB** (`resultados/ram-tudo.txt`) | Workspace sem o Keycloak: cerca de 1.770 MiB |

**Disco medido.** Imagens do Workspace: Nextcloud 2,16 GB, Jitsi 3,19 GB (web 576 MB, prosody 342 MB, jicofo 1,03 GB, JVB 1,24 GB), Stalwart 613 MB, ClamAV 348 MB (mais 113 MB de banco), Caddy 88 MB. Cerca de 6,5 GB só de imagens próprias, mais 1,8 GB de volumes. O limite combinado de 8 GB desta frente foi ultrapassado por cerca de 0,3 GB. O disco livre do host nunca ficou abaixo de 54 GB.

**Projeção por porte** (P até 100 PCs, M até 2 mil, G Betim e estado, conforme `servidores/servicos-de-base`). São contas de soma sobre as medidas acima. **Não são medições.** A carga real de Stalwart, de Nextcloud e de Jitsi com centenas de usuários não foi feita (CA10 não foi atendido).

| Porte | Hipótese de uso simultâneo | RAM do Workspace (sem Keycloak) | Ressalvas |
|---|---|---|---|
| P, até 100 caixas | 10 clientes WebDAV, 1 sala pequena | cerca de 1,8 GiB: 1,73 GiB fixos (1.769 MiB) mais 10 processos PHP extras (cerca de 110 MiB) | Cabe junto de identidade e aplicação num nó de 8 GiB, mas o ClamAV (cerca de 1 GiB) é o maior item. O pico do ClamAV ao recarregar o banco (1,95 GB na ADR) precisa de folga |
| M, 500 caixas de referência (CA10) | 50 clientes WebDAV, 1 JVB | 2,9 a 4,7 GiB: ClamAV 1 a 2 GiB, Nextcloud 0,67 GiB (135 MiB mais 50 vezes 11 MiB), Postgres e Valkey 0,3 a 0,5 GiB, Jitsi 0,45 a 0,5 GiB, Stalwart 0,5 a 1 GiB | **O consumo do Stalwart por caixa não foi medido** (só 2 contas). A faixa de 0,5 a 1 GiB é suposição. Jitsi é limitado por CPU e banda, não por RAM. A referência do openDesk é 1 JVB por 200 simultâneos |
| M, até 2 mil caixas | Nextcloud e Jitsi em máquinas separadas | Sem projeção | Precisa de medição |
| G | Serviços separados por função | Sem projeção | A edição aberta do Stalwart não tem réplicas de leitura nem blob em shards (Enterprise). Para G o teto do e-mail com um nó por órgão precisa de medição, e só o Nextcloud e o Jitsi escalam por réplicas sem licença |

## 7. Outros achados que mudam o desenho

1. **A imagem oficial do ClamAV é só amd64.** Construí uma imagem própria em Debian 13 (`clamav/Dockerfile`): `clamav-daemon`, `clamav-freshclam` e `clamav-milter`. O `freshclam` baixou o banco da CDN oficial na primeira subida (demorou menos de 1 minuto).
2. **O milter e o Nextcloud usam o mesmo `clamd`** por TCP 3310 (sem autenticação nem TLS: a ADR já exige rede restrita).
3. **Reaplicação do laboratório do zero:** depois de perder todos os contêineres parados (seção 10), refiz Stalwart, ClamAV, Postgres e Nextcloud só com `lib/fase-*.sh`. Cada fase subiu e passou em cerca de 1 minuto. As provas finais (`BETA_COM_DOCKER=1 sh testar.sh`) passaram.
4. A tag `latest` do Stalwart mudou o modelo de configuração entre a 0.x e a 1.x. Fixar por digest e testar antes de atualizar (R11, CA11).

## 8. Não verificado e `[humano]`

Não verificado nesta execução:

- ClamAV GPL-2.0 na fonte; uso da marca "Jitsi"; escopo da assinatura Enterprise do Nextcloud além da página comercial;
- senha de aplicativo do Stalwart; anúncio de OAuth no PACC com o Keycloak; JIT de contas; administrador via Keycloak; quarentena real;
- licença do imapsync (T6 continua aberta) e a conferência das funções "não verificadas" de outros componentes;
- mailcow ao lado do Stalwart (T1, comparação de esforço), entregabilidade (CA5), SPF, DKIM e DMARC em destinos reais;
- migração de 20 caixas (T5, CA6), backup e restauração (CA7), saída para mailcow, Mailu e OpenCloud (CA8), 500 caixas (CA10);
- login federado ao Samba AD e ao AD Microsoft (T4, CA3): o Keycloak do laboratório tem usuários locais;
- verificação de que nenhum DNS ou proxy passa pela Cloudflare (T15, CA4): na rede de laboratório não há DNS público.

`[humano]`:

- chamada com áudio e vídeo no Jitsi e no Talk, com navegador, câmera e 10 participantes (T3);
- STUN e TURN próprios, e abrir UDP 10000 na rede do órgão;
- decisão sobre o componente que leva o usuário do navegador ao Keycloak antes da sala do Jitsi;
- jurídico: retenção de e-mail sem as funções Enterprise, e se criar `Tenant` sem chave é permitido;
- decisão sobre manter o app `text` do Nextcloud (pergunta 1 da spec);
- tenants de teste de Microsoft 365 e Google (T5), porta 25 e retransmissor (T11).

## 9. Ajustes sugeridos às specs

- **`servidores/beta-workspace`, plano, seção 2:** Stalwart "1.x, configuração por plano NDJSON e `stalwart-cli`, não por arquivo". Acrescentar: o binário aceita objetos Enterprise sem chave, a verificação de R2 é nossa. R15: a quarentena do milter não retém a mensagem, vale a rejeição.
- **Plano, seção 6 (teste):** varredura de CA2 inclui a lista de apps habilitados do Nextcloud (com `office` e `text` explícitos), a consulta de `Tenant` e de `Enterprise` no Stalwart em modo de recuperação, e a conferência de imagens por digest.
- **Plano, seção 4:** duas escolhas abertas: o componente de login do navegador para o Jitsi (adaptador OIDC ou app do Nextcloud) e o STUN e TURN do Talk.
- **`gestao/configuracao-como-codigo`:** renderizador `config/renderizadores/stalwart.py` (plano de domínio, diretório, contas e milter) e módulo do Workspace no catálogo, que deve conter as contas. Sem SCIM, a lista de contas do Keycloak tem de virar `upsert` de `Account` no plano.
- **`identidade/servidor-de-identidade`:** o redirect do `app-nextcloud` no realm renderizado é `/oauth2/callback` e o `user_oidc` espera `/apps/user_oidc/code`. Clientes novos: `app-stalwart` (escopos `urn:ietf:params:oauth:scope:*` e audiência), `app-artcraft` (audiência `app-nextcloud`) e `app-jitsi` (claims `sub`, `room`, `aud`). O Keycloak precisa de chaves persistentes (cache de JWKS de 1 h no Nextcloud e de 6 h no Prosody).
- **`seguranca/defesa-contra-malware` (R4) e `seguranca/antivirus-nos-pontos-de-passagem`:** o milter e o `files_antivirus` provados com o mesmo `clamd` por TCP (3310) e `clamav-milter` (7357). A imagem oficial do ClamAV não roda em arm64.
- **`servidores/servidor-de-aplicacao`:** o Workspace completo (sem Keycloak) pede cerca de 1,8 GiB em repouso e 6,5 GB de imagens. O Nextcloud precisa de proxy com TLS.
- **Tasks:** ver `docs/specs/servidores/beta-workspace/tasks.md` (marcadas T2, T25 e parte de T3, T6 e T8).

Digests usados (17/12/2026): `stalwartlabs/stalwart@sha256:da0483a0799aee8ceba5233e85c89ca7aff26ad07c4b14aeab4c56a2e37d402a`, `nextcloud@sha256:f5c16074b7ddf0b82f2a66083470067198480dfdf20eb3026b832cb0b70922f0`, `jitsi/web@sha256:2183593bbbe1b5e27c368e3737efc51915ce7742de93f594e5ca7950c864c233`, `jitsi/prosody@sha256:926c508c0d9198bf9d0b6adb88ce9092461e9a79e2895fb57fe4ef5f44ff3523`, `jitsi/jicofo@sha256:1f78fb0c0548ae5efd83a2b488df6aabbae4a70bc6f64c74395b6937b3aceb98`, `jitsi/jvb@sha256:3460de3541a8f96d007b8f2b4681ea8321cae64c17387338eabf776e73cd0f51`, `caddy@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0`, `quay.io/keycloak/keycloak@sha256:9409c59bdfb65dbffa20b11e6f18b8abb9281d480c7ca402f51ed3d5977e6007`, `postgres@sha256:2c8b5bd9fc09bfde001dd6a6f7cd19294a20be098d555b64c945a1de8a233a49`.

## 10. Ocorrências durante a execução

- **Contêineres parados foram removidos por terceiros.** Parei os contêineres de Stalwart, ClamAV, Nextcloud, Postgres e Valkey para medir o Jitsi sozinho. Minutos depois eles e os volumes sumiram, junto com várias imagens (inclusive de outras frentes: ferramentas de `cadeia` e o volume `beta-infra-plugins`). Não fui eu: não rodei `prune`. É provável que outra frente ou o Docker Desktop tenha rodado um `prune` que apaga contêineres parados e volumes sem uso. **Contêiner parado não está protegido neste Docker compartilhado.** Como o laboratório é todo reproduzível por script, nada se perdeu além do tempo. A exigência de "parar no fim" fica em tensão com isso: parados, os contêineres desta frente podem ser apagados por outro agente. Registrei no relatório.
- **Contêineres recriados por mim.** Um `docker compose down` do perfil `base` (no começo, para reimportar o realm) e vários `docker compose up` recriaram o `beta-workspace-keycloak` (para importar o realm corrigido), o `beta-workspace-nextcloud` (para trocar variáveis de ambiente) e o `beta-workspace-stalwart` (modo de recuperação e modo normal). Dados em volume foram preservados no Nextcloud e no Stalwart. Foi a mesma forma de `compose up` que atualiza o próprio serviço, sobre contêineres criados por esta frente. Tabelas `oc_bruteforce_attempts` e a cache do Valkey foram esvaziadas no laboratório (`TRUNCATE` e `FLUSHALL`) para limpar o bloqueio por força bruta, e a chave `provider-1-jwksCache` do Nextcloud foi apagada pelo `occ`.
- Porta `127.0.0.1:18080` já estava em uso por outra frente. Nada é publicado no host.

## 11. Limpeza proposta (nada foi removido)

Todos os contêineres desta frente ficam **parados** no fim, não removidos. Proposta, para aprovação do dono, na ordem:

| Recurso | Tamanho | Motivo |
|---|---|---|
| Contêineres `beta-workspace-{keycloak,clamav,stalwart,postgres,valkey,nextcloud,proxy,jitsi-prosody,jitsi-jicofo,jitsi-jvb,jitsi-web}` | menos de 10 MB de camada gravável cada | Prova concluída, recriáveis por `testar.sh` |
| Volumes `beta-workspace-{clamav-banco,stalwart-dados,nextcloud-dados,postgres-dados,proxy-dados}` | 113 MB, 4 MB, 1,6 GB, 80 MB, 5 KB | Dados de teste (inclui o `Tenant` de teste do Stalwart). Recriáveis |
| Rede `beta-workspace-rede` | 0 | Só desta frente |
| Imagens `beta-workspace-clamav:1`, `stalwartlabs/stalwart:latest`, `nextcloud:apache`, `jitsi/{web,prosody,jicofo,jvb}:stable`, `caddy:2-alpine` | 348 MB, 613 MB, 2,16 GB, 3,19 GB (Jitsi), 88 MB | Só esta frente usa. `python:3.13-alpine` (75 MB) e `curlimages/curl` (38 MB) também |
| `postgres:17`, `valkey/valkey:8.1.13-alpine3.25`, `quay.io/keycloak/keycloak:26.4` | 742 MB, 62 MB, 718 MB | **Manter.** Outras frentes usam |
| `poc/estado/` (realm, plano gerado, binário do `stalwart-cli` 15 MB, modelo do Prosody) e `poc/.env` | cerca de 20 MB | Derivados e segredos de laboratório, fora do Git. Recriados por `lib/fase-base.sh` |
| `/tmp/beta-workspace-lic/` (cópias das páginas de licença) e `/tmp/beta-workspace-saida/` (realm renderizado) e `/tmp/beta-workspace-*.json|log` | menos de 10 MB | Rascunhos desta frente |
