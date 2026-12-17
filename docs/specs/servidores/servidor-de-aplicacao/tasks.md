# Tarefas — servidores/servidor-de-aplicacao

`[humano]` marca o que um agente de IA não faz sozinho.

## Fase 1 — Prova de conceito e medição

- [x] T1 Obter o código e a imagem oficial do Dokploy e varrer por `proprietary/`. Resultado: relatório dizendo se a imagem oficial contém a pasta e se o núcleo a carrega em execução. Provado em 17/12/2026 com a v0.31.12: a imagem oficial **distribui** o código `/proprietary` (compilado e nos source maps com `sourcesContent`) e o carrega em execução, com checagem de licença. O núcleo importa o código pago em 39 linhas de 20 arquivos, então só apagar a pasta quebra o build; o patch em `alicerce/servidor/poc/nucleo/` constrói a imagem sem ele (varredura: 0 caminhos e 0 símbolos pagos). Ver `alicerce/servidor/poc/ESTUDO.md` §3.
- [x] T2 Listar as funções do Dokploy usadas no piloto e cruzar com os roteadores de `/proprietary` (`sso`, `audit-log`, `custom-role`, `scim`, `forward-auth`). Resultado: tabela função × origem, sem dependência. Tabela em `alicerce/servidor/poc/ESTUDO.md` §4: deploy, redeploy, rollback (com registry), Postgres e Valkey gerenciados, backup S3 e restauração rodaram na imagem sem `/proprietary`. Remoção de app não foi provada.
- [x] T3 Subir Dokploy em máquina de laboratório com Traefik, oauth2-proxy e um Keycloak de teste. Resultado: painel só abre depois do login (CA2). Provado em 17/12/2026: oauth2-proxy v7.15.6 com Keycloak 26.4 (PKCE S256, `--allowed-group=beta-ti`). Sem sessão, 302 ao Keycloak e 401 na API; `maria` (grupo) abre o painel; `joao` (fora do grupo) recebe 403; o log do proxy traz usuário, host e hora. Repetido no Dokploy subido pelo módulo `aplicacao`. RAM do proxy: 6 a 9 MiB. Ligação com o usuário do Dokploy: conta local da TI, sem vínculo técnico (`poc/ESTUDO.md` §5.1 a §5.3). Limite: só em http e sem navegador real.
- [ ] T4 Prova de conceito de saída: subir o mesmo app de exemplo em Coolify e em k3s com Argo CD. Resultado: tempo e passos para trocar, registrados (CA8).
- [ ] T5 Medir memória e CPU de identidade mais aplicação na mesma máquina, com e sem Incus, no hardware mínimo do porte P. Resultado: relatório (CA10). Hardware vem de `[humano]` T21.
- [ ] T6 Confirmar a licença de cada componente da tabela do plano (restic, pgBackRest, Traefik, oauth2-proxy, Grafana, Loki, Prometheus, Elasticsearch, OpenSearch, Zabbix, Incus). Resultado: lista de licenças sem "não verificado". Parcial: lidas na fonte via `gh` Traefik MIT, oauth2-proxy MIT, restic BSD-2, Valkey BSD-3, Keycloak Apache-2.0, registry:2 Apache-2.0, Gitea MIT e Garage AGPL-3.0; MinIO está arquivado (fora). Faltam pgBackRest, Grafana, Loki, Prometheus, Elasticsearch, OpenSearch, Zabbix e Incus.
- [ ] T7 Testar Cloudflare Access na frente do painel sem Tunnel e sem DNS proxied. Resultado: sim ou não, com evidência, para fechar a pergunta 3. `[humano]` para criar a conta Cloudflare.
- [ ] T8 Comparar no laboratório (a) Prometheus, Grafana e Loki, (b) Elasticsearch e Kibana na opção AGPL-3.0, (c) OpenSearch e (d) Zabbix: licença lida na fonte, RAM e disco no porte P, esforço de manter e alerta chegando. Resultado: quadro e recomendação para a pergunta 1 (CA11).

Achados da prova de conceito que geram trabalho (17/12/2026):

- [ ] T27 Publicar a imagem Beta do Dokploy (`beta-dokploy-nucleo`) com digest, SBOM e assinatura, e rodar `poc/nucleo/construir-nucleo.sh` a cada versão adotada na matriz de compatibilidade (R9). Liga T10 e T24. Parcial: o módulo já aceita a imagem por digest (`exigir_digest`), provado com um registry de laboratório (`sha256:769025ed...`, ESTUDO §12). Falta publicar, o SBOM e a assinatura.
- [x] T28 Corrigir o módulo `alicerce/infra/modulos/aplicacao`: sem Redis, `POSTGRES_PASSWORD_FILE` por secret, `/etc/dokploy` do host, serviços Swarm, imagem Beta por digest (a oficial continua recusada) e oauth2-proxy. Feito em 17/12/2026: `tofu test` com 12 casos e `BETA_COM_DOCKER=1 sh alicerce/infra/testar.sh` passam; `tofu apply` num dind com Swarm criou 20 recursos, e o segundo `plan` deu "No changes" (ESTUDO §12). O módulo não faz `swarm init` (pré-requisito) e o painel não publica porta.
- [x] T29 Incluir um registry local (`registry:2`, Apache-2.0) no papel Aplicação, porque o rollback do Dokploy só existe com `rollbackRegistryId`. Feito no módulo (`127.0.0.1:<porta_registry_host>`); `push` de teste ok. O rollback do Dokploy com o registry do módulo (`127.0.0.1:5001`) foi repetido na T31: três deploys empurraram `v1`, `v2` e `v3`, e `rollback.rollback` na `v1` trocou a imagem do serviço para `localhost:5001/lab/<app>:v1` e a resposta voltou de `versao=3` para `versao=1`. O registry sem autenticação só serve para nó único.
- [ ] T30 Provar a remoção de app e de banco pelo Dokploy sem erro de licença (parte final do CA1), depois de lista de exclusão aprovada.
- [x] T31 Impedir que o painel troque a imagem pela oficial (`docker service update --image dokploy/dokploy:<tag>`, `packages/server/src/services/settings.ts`). Feito em `poc/nucleo/neutralizar-saidas.sh` (ESTUDO §14): `settings.updateServer` recusa com a mensagem "atualize pelo pipeline da Beta (imagem compilada)"; "reiniciar servidor" (`reloadServer`), que também trocava a imagem, só reinicia; a checagem de versão no Docker Hub não consulta; o monitoramento só roda com `BETA_IMAGEM_MONITORAMENTO` fixada por digest; as URLs de licença e PostHog viram `.invalid`. `construir-nucleo.sh` reprova se `dokploy/dokploy:` ou serviço da Dokploy Inc. voltar a ser executável. Provado na imagem reconstruída em `beta-dokploy-dind-tofu`. Falta: aplicar o digest novo pelo `tofu apply` do módulo (hoje o plano também troca, por deriva, o oauth2-proxy e o `docker_image`, o que apaga recursos e exige lista aprovada); o serviço foi atualizado com `docker service update --image <digest>`.

## Fase 2 — Núcleo do servidor de aplicação

- [ ] T9 Escrever o esquema do catálogo (`app.yaml`) e o validador de CI. Resultado: catálogo inválido reprova o CI.
- [ ] T10 Empacotar o app de exemplo no catálogo, com digest fixo, SBOM e assinatura pelo fluxo de `seguranca/cadeia-de-software-segura`. Resultado: CA4.
- [ ] T11 Criar o módulo OpenTofu e o playbook do papel Aplicação, lendo domínios e apps do tenant (contrato de `gestao/configuracao-como-codigo`). Resultado: servidor sobe do zero a partir do repositório do tenant (R12).
- [ ] T12 Registrar o oauth2-proxy como cliente OIDC conforme o contrato de `identidade/servidor-de-identidade`. Resultado: login com papel correto. Parcial: o cliente `painel-apps` e o grupo `beta-ti` funcionam no Keycloak de laboratório (`poc/proxy-subir.sh`); falta o cliente nascer do realm do tenant (`keycloak-realm`) e a TI usar a URL https do painel.
- [ ] T13 Configurar logs de acesso do proxy e do host, com retenção e exportação (R4). Resultado: CA2, parte do log.
- [ ] T14 Criar a conta de emergência local e o procedimento de uso (a conta local do Dokploy da TI, ESTUDO §5.3, já é a conta de emergência; o painel não publica porta, então o procedimento precisa de acesso à máquina). Resultado: acesso ao painel com Keycloak parado. `[humano]` guarda a senha no cofre do órgão.
- [ ] T15 Criar o teste de licença e de ausência de Cloudflare proibida no CI (CA1, CA3).
- [ ] T16 Criar o detector de deriva do painel (CA9).

## Fase 3 — Backup, atualização e monitoramento

- [ ] T17 Implementar backup com restic para banco e `/etc/dokploy`, volumes, bancos das apps, estado do OpenTofu e chaves. Resultado: backup local e remoto cifrado rodando por agenda.
- [ ] T18 Escrever o teste automatizado de restauração completa de um tenant de laboratório e medir RPO e RTO (CA5).
- [ ] T19 Implementar a atualização com janela, snapshot e retorno, e a matriz de compatibilidade da release. Resultado: CA6.
- [ ] T20 Implementar a observabilidade mínima e os alertas ao consórcio (CA7), com a pilha escolhida pelo dono depois de T8.

## Fase 4 — Aprovações e operação

- [ ] T21 `[humano]` Comprar ou ceder hardware mínimo do porte P e uma segunda máquina para o porte M de laboratório.
- [ ] T22 `[humano]` Ratificar as metas de RPO e RTO por porte e decidir quem paga o armazenamento remoto.
- [ ] T23 `[humano]` Aprovar o destino do backup remoto e a guarda da chave de cifragem fora do órgão.
- [ ] T24 `[humano]` Decidir entre imagem oficial e build próprio do Dokploy, ou troca por Coolify, com base em T1 a T4.
- [ ] T25 Documentar o runbook de perda do servidor, perda do prédio e ransomware para o papel Aplicação, apontando para `seguranca/deteccao-e-resposta`.
- [ ] T26 Registrar o resultado da prova de conceito no repositório e atualizar a spec com as perguntas fechadas.
