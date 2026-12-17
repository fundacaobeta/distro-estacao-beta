# Plano — servidores/servidor-de-aplicacao

## 1. Arquitetura

```
Internet / rede do órgão
        │
   [Proxy reverso: Traefik]  ← TLS (ACME), logs de acesso (auditoria, R4)
        │
   [oauth2-proxy]  ── OIDC ──►  Keycloak (servidor de identidade; contrato em identidade/servidor-de-identidade)
        │
   ┌────┴─────────────────────────┐
   │ Dokploy (núcleo Apache-2.0)  │  painel só pela rede interna ou atrás do proxy
   │ Docker (Swarm do Dokploy)    │
   └────┬─────────────────────────┘
        │
   Apps do catálogo (OCI + compose, digest fixo)  +  volumes e bancos
        │
   Backup (restic) ──► disco externo local + objeto remoto cifrado
   Alertas ──► consórcio ou parceiro
```

Pontos centrais:

- O Dokploy só gerencia o ciclo de vida dos contêineres. SSO, auditoria e controle de papéis ficam em peças abertas à parte, porque os roteadores `sso`, `audit-log`, `custom-role`, `scim` e `forward-auth` estão em `/proprietary`. Na prova, o login OIDC existe no núcleo, mas o cadastro do provedor, o botão e as origens confiáveis são pagos; por isso o desenho com oauth2-proxy continua.
- O catálogo é portátil: o que o Dokploy lê é um compose comum, então Coolify ou k3s com Argo CD leem o mesmo conteúdo.
- Porte P: identidade e aplicação na mesma máquina, em portas e redes distintas. Porte M: máquinas separadas.
- A configuração do servidor (domínios, apps, política de backup, destino de alertas) vive no repositório do tenant. Este plano não define o formato; o contrato do tenant é de `gestao/configuracao-como-codigo`.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Observação |
|---|---|---|---|
| Dokploy (núcleo) | Painel de implantação de apps | Apache-2.0 (sem `/proprietary`) | Verificado em 17/12/2026 (v0.31.12): a imagem oficial inclui o código pago, então vale o build Beta com patch (`alicerce/servidor/poc/nucleo/`) |
| Docker Engine / Swarm | Execução de contêineres | Apache-2.0 | Versão fixada na matriz |
| Traefik | Proxy reverso e TLS | MIT | Já usado pelo Dokploy |
| oauth2-proxy | Login OIDC na frente do painel e dos apps | MIT | Substitui `sso` e `forward-auth` pagos |
| Keycloak | Provedor OIDC | Apache-2.0 | Dono: servidor-de-identidade |
| restic | Backup de arquivos e volumes | BSD-2 | Escolha de baixa manutenção, binário único |
| pgBackRest ou `pg_dump` agendado | Backup de PostgreSQL | MIT (pgBackRest) | `pg_dump` basta no porte P |
| Coolify ou k3s + Argo CD | Alternativa de saída | Apache-2.0 | Só prova de conceito |
| Incus (ou libvirt) | Hipervisor de nó único | Apache-2.0 (Incus) | Só prova de conceito no porte P |
| Observabilidade: candidatas a comparar | Métricas, logs, alertas | Prometheus Apache-2.0; Grafana e Loki AGPL-3.0 (não verificado); Elasticsearch com opção AGPL-3.0 desde 2024 (informado pelo dono; as demais licenças do Elastic, SSPL e Elastic License, não são OSI e ficam fora); OpenSearch Apache-2.0; Zabbix AGPL-3.0 (7+, não verificado) | Pergunta em aberto 1. Conferir a licença exata de cada versão na tarefa T6 |
| Cloudflare Workers e Access | Uso opcional | Serviço, plano gratuito | Só se a pergunta 3 liberar o Access; ver riscos |

Todos os componentes foram lidos nas issues; as licenças não marcadas como verificadas ali (restic, pgBackRest, Zabbix, Traefik, oauth2-proxy) devem ser confirmadas na tarefa T6 antes da release.

## 3. Contratos

| Contrato | Dono | Uso aqui |
|---|---|---|
| Identidade (realms, clientes OIDC, papéis, claims) | `identidade/servidor-de-identidade` | Apenas referenciado: o oauth2-proxy é cliente OIDC registrado conforme esse contrato |
| Tenant (`tenant.yaml`, camadas, esquema) | `gestao/configuracao-como-codigo` | Apenas referenciado: o servidor lê dele domínios, apps e política de backup |
| Assinatura, SBOM e proveniência de imagens | `seguranca/cadeia-de-software-segura` | Apenas referenciado |
| Formato do catálogo de apps | Este plano | Diretório `catalogo/<app>/` com `compose.yaml`, `app.yaml` (nome, versão, digest, licença, portas, volumes, backup) e `README.md`. Esquema validado no CI |
| Matriz de compatibilidade | Este plano | `matriz-compatibilidade.yaml` por release: versões de Dokploy, Docker, Keycloak, apps |

## 4. Decisões

ADRs referenciadas:

- `servidores/edicoes-servidor-keycloak-dokploy` (Aceito): edições identidade e aplicação; Dokploy só núcleo Apache.
- `servidores/cloudflare-somente-workers-e-access` (Aceito).
- `produto/custo-zero-de-licenca` (Aceito) e `produto/politica-de-licencas-osi-fsf` (Proposto).
- `produto/equipe-ia-e-comunidade` (Aceito) e `produto/desenvolver-o-minimo` (Aceito): sem código novo para SSO ou auditoria enquanto peça aberta existente servir.
- `gestao/tudo-como-codigo`, `gestao/opentofu-em-vez-de-terraform` e `identidade/identidade-multiprovedor-keycloak`.
- `estacao/base-da-distro` (Proposto): a base do servidor depende dela.

Escolhas locais do plano (premissas das sugestões das issues; revogáveis):

- **L1.** SSO e auditoria por oauth2-proxy e logs do proxy e do host, opção "a" do dono em #17.
- **L2.** Backup: porte P local mais remoto cifrado (opção b); porte M e G acrescentam cópia imutável (opção c). Metas premissa: P RPO 24 h e RTO 2 dias; M RPO 4 h e RTO 8 h; G RPO 15 min e RTO 1 h só para identidade. Valores a ratificar.
- **L3.** Atualização automática só de segurança, com janela, snapshot antes e canal piloto (#20, pergunta 4, opção c). Ordem: réplica de identidade, depois apps. Nunca todos os controladores ao mesmo tempo.
- **L4.** MVP da distro completa neste papel: identidade, implantação e aplicação (#20, pergunta 1, opção b). O e-mail e os demais serviços do Workspace entram no 1.0 por decisão do dono, mas pela spec `servidores/beta-workspace`, hospedados neste papel como módulos do catálogo. A observabilidade completa depende da pergunta em aberto 1.
- **L5.** Para equipe mínima, preferir peça única a conjunto: restic em vez de combinação de borg, PBS e outras; `pg_dump` onde o volume permitir.
- **L6.** O painel do Dokploy nunca é publicado na internet. Acesso por rede interna, VPN do órgão ou oauth2-proxy.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Imagem oficial do Dokploy inclui `/proprietary` ou depende dela em runtime | **Confirmado** (T1, T2): inclui e carrega. O build próprio sem a pasta funciona com um patch de stubs, e o piloto roda sem ele. Custo: reconstruir e reaplicar a cada versão. Decisão entre build próprio e Coolify é `[humano]` T24 |
| Build próprio do Dokploy cria carga de manutenção para equipe mínima | A varredura mostrou que a oficial distribui `/proprietary`, então a imagem oficial está descartada. O build Beta leva poucos minutos e quebra de forma visível se uma versão nova importar mais símbolos pagos. Coolify ou k3s sobem na prioridade da prova de conceito (T4) |
| Mudança futura da licença do Dokploy (precedente: mudanças em Euro-Office, OnlyOffice, Elastic) | Catálogo portátil, última versão aberta guardada (política de saída de `produto/governanca-e-licencas`), alternativa testada (R11) |
| Cloudflare Access exigir Tunnel ou DNS proxied, o que a ADR proíbe | Padrão é oauth2-proxy com Keycloak. Access só se a pergunta 3 mostrar modo compatível |
| Backup sem restauração testada | CA5 e teste agendado no laboratório. Um backup só conta depois de restaurado |
| Atualização quebra o diretório | Janela, snapshot, réplica secundária primeiro, matriz de versões |
| Keycloak fora do ar derruba acesso ao painel | Conta de emergência local fora do SSO, com senha guardada no cofre do órgão, e teste do procedimento |
| Falha de disco no porte P (máquina única) | Cópia fora da máquina e do prédio; hardware mínimo em `hardware/hardware-e-obsolescencia` |
| Dado do órgão em nuvem pública no backup remoto | Cifragem no cliente com chave guardada fora; destino escolhido com `produto/operacao-gerenciada` |

## 6. Estratégia de teste

- **Licença:** varredura automática do artefato e da imagem por caminho `proprietary/` e conferência da lista de licenças (CA1, CA3), a cada release.
- **Autorização:** teste que acessa painel e apps sem sessão, com sessão de papel indevido e com sessão válida (CA2).
- **Restauração:** destruir e recriar um tenant de laboratório, medindo RPO e RTO (CA5). Repetir a cada release e trimestralmente.
- **Atualização e retorno:** falha injetada na atualização e retorno ao snapshot (CA6).
- **Alertas:** parar contêiner, encher disco, vencer certificado de teste (CA7).
- **Saída:** subir o app de exemplo em Coolify ou k3s (CA8).
- **Deriva:** alterar algo no painel e verificar detecção (CA9).
- **Pegada:** medir memória e CPU no hardware mínimo do porte P, com e sem Incus (CA10). Medições no laboratório de `laboratorio/laboratorio-e-benchmarks`.
- **Nota de escopo:** serviços de base da #20 (arquivos, impressão, DHCP, PXE, espelho) são da spec `servidores/servicos-de-base`.

## 7. Resultados da prova de conceito (17/12/2026)

Detalhes, comandos e limites em `alicerce/servidor/poc/ESTUDO.md`. Versão testada: Dokploy v0.31.12, Mac arm64, Docker em Docker com Swarm.

- **Licença.** Três pastas `proprietary` (serviços, rotas e componentes). A imagem oficial leva o código compilado e as fontes nos source maps. O núcleo importa o código pago em 39 linhas de 20 arquivos. O patch `poc/nucleo/` gera uma imagem com 0 caminhos e 0 símbolos pagos.
- **Funciona no núcleo sem `/proprietary`:** deploy de repositório Git (Gitea), redeploy (só reconstrói, não busca o Git), rollback (exige registry; provado também com o registry do módulo, T31), Postgres e Valkey gerenciados, backup para Garage e restauração (formato custom do `pg_dump`, usa `pg_restore`).
- **Registry.** O rollback só existe com registry (`rollbackRegistryId`). Multi-nó também exige registry.
- **Redis.** O Dokploy 0.31 não usa Redis. O módulo `aplicacao` foi corrigido: sem Redis, com serviços Swarm, `/etc/dokploy` do host, registry e oauth2-proxy.
- **S3 local.** Garage (AGPL-3.0) serve. MinIO está arquivado desde 24/04/2026 e fica de fora.
- **OIDC no painel.** O login OIDC nativo só funciona com linhas inseridas no banco. Não é caminho suportado.
- **oauth2-proxy.** Provado com Keycloak 26.4 e PKCE S256: sem sessão, redirecionamento (302) e 401 na API; o grupo `beta-ti` abre o painel; usuário fora do grupo recebe 403; o log traz usuário, host e hora. RAM de 6 a 9 MiB.
- **Usuário do Dokploy.** Sem ligação técnica (o núcleo não aceita cabeçalho de usuário e o SSO é pago). O proxy controla a entrada; o Dokploy usa uma conta local da TI, com senha no cofre, que também é a conta de emergência (T14). A chave de correlação é o e-mail no log do proxy.
- **Painel sem porta publicada.** O Swarm só publica em todas as interfaces, então o módulo não publica a porta do painel (L6). Só o oauth2-proxy publica, em 127.0.0.1.
- **Módulo aplicado.** `tofu apply` criou 20 recursos num dind com Swarm, o segundo plano deu "No changes" e os testes do proxy passaram contra esse Dokploy.
- **Atualização do painel (T31).** O botão "atualizar servidor" trocava a imagem para `dokploy/dokploy`, e "reiniciar servidor" também. No patch `poc/nucleo/`, a rota de atualização falha com "atualize pelo pipeline da Beta (imagem compilada)", o reinício só reinicia, e a checagem de versão, o monitoramento (`dokploy/monitoring`), a licença e o PostHog deixam de sair para a Dokploy Inc. Escolhida a recusa, e não uma imagem configurável: não há caminho de atualização pelo painel para proteger. A atualização é um `tofu apply` do módulo com o digest novo da imagem assinada. A varredura da imagem reprova se a imagem oficial ou um serviço da Dokploy Inc. voltar.
- **Pegada.** Painel de 140 a 225 MiB; núcleo com Postgres, Traefik e dockerd entre 360 e 440 MiB parado. Não vale como hardware mínimo.
- **Painel parado.** Os apps e o Traefik continuam servindo.
