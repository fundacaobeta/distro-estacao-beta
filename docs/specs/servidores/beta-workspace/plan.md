# Plano — servidores/beta-workspace

## 1. Arquitetura

```
Estação (ArtCraft local, Chromium, clientes padrão)
     │ IMAP/SMTP/JMAP   │ WebDAV/HTTPS    │ HTTPS
     ▼                  ▼                 ▼
 [E-mail]          [Nextcloud]       [Jitsi Meet + Nextcloud Talk]
 1 por órgão       arquivos, agenda  vídeo e chat
     │                  │                 │
     └──── OIDC ────────┴────── OIDC ─────┘
                      Keycloak (BETA Identity)
Backup (restic) ─► local + remoto cifrado       Hospedagem: contêineres no servidor do órgão
```

- Cada serviço é um módulo independente do catálogo do servidor de aplicação. Ligar um e desligar outro não afeta o resto (R1, R12).
- Um servidor de e-mail por órgão evita a licença paga de multi-tenancy e combina com a operação gerenciada em que a nuvem é do órgão.
- Sem Kubernetes. O openDesk serve de referência de empacotamento (catálogo, login único, configuração como código), sem copiar o que exige Kubernetes.
- O escritório fica na estação: o Nextcloud entra sem aplicativo de edição online. Arquivos em formato aberto abrem no ArtCraft pelo sistema de arquivos ou por WebDAV.
- DNS e entrega de e-mail não passam por Cloudflare.
- Em qualquer ponto de integração com Microsoft 365 ou Google, o Workspace é cliente: IMAP e CalDAV, nunca API proprietária.

## 2. Componentes escolhidos e licenças

| Componente | Papel | Licença | Parte paga ou risco | Plano de saída |
|---|---|---|---|---|
| Stalwart Mail Server (edição aberta) | E-mail, JMAP, CalDAV, CardDAV | AGPL-3.0 (há SELv3 proprietária à parte) | Multi-tenancy, SCIM, painel e spam com IA são Enterprise e não entram. CLA para contribuir | mailcow (GPL-3.0) ou Mailu (MIT) |
| Nextcloud Hub (comunitário) | Arquivos, agenda, contatos, Talk | AGPL-3.0 | Assinatura Enterprise existe; escopo exato não verificado | OpenCloud (Apache-2.0) |
| Jitsi Meet e Videobridge | Videoconferência | Apache-2.0 | Videobridge exige banda; 1 por 200 simultâneos é a referência do openDesk | BigBlueButton (LGPL-3.0), útil em escola |
| Jitsi OIDC Adapter (`jitsi-contrib/jitsi-oidc-adapter`) | Leva o navegador ao Keycloak e assina o JWT da sala | Apache-2.0 (dependências JSR não verificadas) | Projeto jovem (14/03/2026), 4 contribuidores | `nordeck/jitsi-keycloak-adapter-v2` (Apache-2.0) |
| Nextcloud Talk | Chat e chamadas pequenas | AGPL-3.0 | Servidor de alta capacidade só para grupos grandes | Matrix só sob exigência |
| restic | Backup | BSD-2 | | |
| Keycloak | Login único | Apache-2.0 | Dono: servidor-de-identidade | |
| imapsync | Migração por IMAP | licença não verificada | Confirmar na prova de conceito | Script próprio sobre IMAP |

Excluídos: Collabora, LibreOffice online, OnlyOffice e Euro-Office (decisão de escritório e disputa de licença), Mattermost (open core com limites), Graylog e Zimbra (licença ou estado incertos), Seafile (edição Professional paga).

## 3. Contratos

| Contrato | Dono | Situação |
|---|---|---|
| Identidade (clientes OIDC, claims, papéis) | `identidade/servidor-de-identidade` | Apenas referenciado |
| Tenant: quais serviços do Workspace o órgão ligou, domínio de e-mail, política de retenção | `gestao/configuracao-como-codigo` | Apenas referenciado; o Workspace usa a seção de serviços do tenant |
| Módulos do catálogo de apps | `servidores/servidor-de-aplicacao` | Usa o formato do catálogo daquela spec |
| Registros de DNS de e-mail (MX, SPF, DKIM, DMARC, MTA-STS, TLS-RPT, PTR) | Este plano | Gerados por código a partir do tenant; o texto vai a quem opera a zona do órgão |
| Imagens e SBOM | `seguranca/cadeia-de-software-segura` | Apenas referenciado |

## 4. Decisões

ADRs referenciadas: `aplicativos/escritorio-somente-artcraft` (sem LibreOffice, sem Collabora, sem plano B), `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `produto/modelo-comercial-aberto-20-por-cento`, `servidores/cloudflare-somente-workers-e-access`, `servidores/edicoes-servidor-keycloak-dokploy`, `identidade/identidade-multiprovedor-keycloak`.

Escolhas locais (premissas de #57; sem decisão do dono, revogáveis):

- **L1.** Entra no 1.0 por decisão do dono, modular por serviço. Como a equipe é mínima, o 1.0 inclui só os serviços da tabela e um de cada tipo. Serviço que não passar nos testes sai como experimental (R14).
- **L2.** Um servidor de e-mail por órgão, edição aberta.
- **L3.** Nextcloud para arquivos e agenda; Jitsi mais Nextcloud Talk para vídeo e chat; sem Matrix por padrão.
- **L4.** Sem editor online, inclusive o app `text` do Nextcloud. *Aceito (delegado), 17/12/2026.*
- **L5.** Envio por retransmissor autenticado, para não depender da reputação de um IP novo. Custo a decidir (pergunta 3).
- **L6.** Hospedagem em contêineres no servidor do órgão. Para equipe mínima, prefere-se poucos componentes: nada de segundo cliente web de e-mail, nada de SIEM próprio para o Workspace.
- **L8.** Força bruta atrás de NAT: proteção do Nextcloud ligada, faixa de NAT ou de gestão do tenant na exceção (`bruteForce whitelist`), bloqueio por conta no Keycloak (`bruteForceProtected`, `failureFactor=5`). O tenant precisa de um campo para essa faixa (contrato de `gestao/configuracao-como-codigo`). *Aceito (delegado), 17/12/2026.*
- **L9.** Login do Jitsi: adaptador OIDC assina um JWT HS256 por sala (`room` vem do pedido, nunca `*`). O Keycloak só emite o token a quem tem o papel `beta-gestor` (fluxo próprio do cliente `app-jitsi`), e `ENABLE_GUESTS=0`. Sala aberta a partir do Talk fica descartada: não exige login. *Aceito (delegado), 17/12/2026.*
- **L7.** ADR de e-mail e ADR de ferramentas do Workspace só depois da prova de conceito. Esta spec não as cria.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Reputação e entregabilidade do e-mail (IP novo, porta 25 bloqueada) | Retransmissor, PTR, DMARC gradual, checklist do R8, teste em 3 provedores |
| Operação 24/7 não coberta | Fora do escopo, só como serviço à parte; órgão aceita a janela de queda ou MX secundário |
| Mudança de licença de componente (precedentes: Synapse, OnlyOffice, Elastic) | R11: última versão aberta guardada, alternativa testada |
| CLA e núcleo dual do Stalwart | Plano de saída para mailcow e Mailu. Contribuir só com decisão registrada |
| Falta de editor online frustra o órgão | Pergunta 1. O ArtCraft local é o caminho aprovado; o resto vai ao dono |
| Dado sensível (saúde, assistência) em lugar errado | R13, servidor no órgão ou consórcio; backup cifrado com chave fora |
| LGPD: o servidor passa a tratar conteúdo de e-mail | Contrato de operador, trilha de auditoria do acesso de suporte (`gestao/inventario-auditoria-lgpd`) e `[humano]` jurídico |
| Peso de operar vários serviços com equipe mínima, agora dentro do 1.0 | Módulos independentes, um componente por função, testes automatizados feitos pela IA, serviço reprovado sai como experimental (R14), nunca obrigatório ao órgão |
| Migração perde calendário ou contatos | CA6 com amostras e contagens; coexistência com split delivery só depois de ler a documentação (não lida) |

## 6. Estratégia de teste

- **Licença e conteúdo:** varredura que falha se achar LibreOffice, Collabora, OnlyOffice, `text`, `office` ou componente pago (CA2). Para o Stalwart, `verificar-sem-enterprise.sh` falha se houver `Tenant`, domínio de tenant ou chave Enterprise (R2).
- **Login único:** teste ponta a ponta nos quatro serviços com usuário do Samba AD e do AD Microsoft (CA3).
- **Entregabilidade:** envios de teste e relatórios DMARC por 2 semanas (CA5).
- **Migração:** 20 caixas, ida e volta, com contagem e amostra (CA6).
- **Backup:** restauração de caixa e de pasta (CA7).
- **Fatiamento:** instalações com só um serviço (CA1).
- **Dimensionamento:** carga de 500 caixas em laboratório (CA10).
- **Saída:** subir o alternativo de cada componente com dados migrados (CA8).

## 7. Achados da prova de conceito (17/12/2026)

Detalhe, medidas e fontes em [`alicerce/workspace/poc/ESTUDO.md`](../../../../alicerce/workspace/poc/ESTUDO.md). Valem como premissas até a decisão do dono; nada aqui fecha uma pergunta em aberto.

- **Stalwart 1.x** guarda só o repositório de dados em arquivo. O restante entra por plano NDJSON idempotente do `stalwart-cli apply`, o que pede um renderizador do tenant. A edição aberta atende o caso de um domínio. O binário aceita objetos Enterprise (por exemplo `Tenant`) sem chave, então R2 depende de verificação nossa.
- **Login do e-mail no Keycloak** é por token (OAUTHBEARER, XOAUTH2, Bearer). Senha de IMAP e Basic não valem com diretório OIDC. Sem SCIM, as contas têm de existir antes do primeiro e-mail.
- **Antivírus (R15):** `clamav-milter` com o `clamd` rejeita o EICAR no SMTP (`550 5.7.1`). A "quarentena" do milter só marca o cabeçalho e entrega, então vale a rejeição. O mesmo `clamd` atende o `files_antivirus` do Nextcloud. A imagem oficial do ClamAV não tem arm64.
- **Nextcloud 35** exige HTTPS para o `user_oidc`. Traz de fábrica o app `office` (visão geral, não editor) e o `text` (Markdown): os dois ficam desabilitados (L4). O Talk aponta por padrão para um STUN externo. O cache de JWKS (1 h) quebra o login se o Keycloak trocar de chaves. O bloqueio por força bruta por IP trava todas as estações atrás de um NAT: resolvido em L8 e provado (`resultados/nat.txt`). O redirect do cliente `app-nextcloud` no realm renderizado passou a ser `/apps/user_oidc/code`.
- **Jitsi** (L9): o adaptador OIDC leva o navegador ao Keycloak e devolve à sala um JWT só daquela sala. Provados quatro casos: sem login não entra, com login entra, quem não é do grupo não cria sala, o token de uma sala não abre outra (`resultados/jitsi.txt`). O JavaScript do Jitsi num navegador real e a mídia são `[humano]`.
- **RAM em repouso:** Stalwart 126 a 165 MiB, ClamAV cerca de 1 GiB, Nextcloud 135 MiB parado e 410 MiB com 20 clientes, Jitsi cerca de 450 MiB, soma do Workspace cerca de 1,8 GiB, mais 460 MiB do Keycloak.
