# Spec servidores/beta-workspace — BETA Workspace (e-mail, arquivos, vídeo e chat opcionais)

## 1. Contexto

O dono quer e-mail próprio opcional e "demais serviços", todos modulares: a prefeitura pode manter Microsoft 365 ou Google, ou adotar a versão da Beta (#57). O BETA Workspace é esse conjunto de colaboração. **Decisão do dono (notificação posterior às issues): o Workspace entra na versão 1.0**, junto com a edição servidor e os módulos OpenTofu. Ele continua modular: o órgão liga só os serviços que quer, e a Estação, o BETA Control e o BETA Identity não dependem dele. A #15 deixou as suítes de colaboração (openDesk, La Suite numérique) fora do MVP. A #35 trata da convivência com Microsoft 365, Google e AD no legado de documentos. Pela decisão do dono, o escritório é só ArtCraft, sem LibreOffice nem Collabora (`aplicativos/escritorio-somente-artcraft`).

## 2. Objetivo

Oferecer, dentro da versão 1.0, um pacote fatiável por serviço (e-mail, arquivos e agenda, vídeo, chat) que um órgão pode adotar em parte, com login único pelo BETA Identity, custo zero de licença, um servidor por órgão e saída garantida para Microsoft 365 ou Google.

## 3. Requisitos

- **R1.** O Workspace é publicado na release 1.0, com os módulos OpenTofu e as imagens de servidor. Ele é modular: Estação, Control e Identity funcionam sem ele, e cada serviço pode ser ligado ou desligado sozinho.
- **R14.** O 1.0 só é liberado com o Workspace passando nos critérios CA1 a CA10 no laboratório; um serviço que não passar sai da release e não a bloqueia (o módulo fica marcado como experimental).
- **R2.** E-mail: um servidor por órgão, sem multi-tenancy paga. Só entra edição aberta (premissa: Stalwart AGPL-3.0). Funções da edição Enterprise não são usadas. O binário não recusa `Tenant` por configuração, então uma checagem do Workspace falha se houver `Tenant`, domínio de tenant ou chave Enterprise.
- **R3.** Arquivos e agenda: Nextcloud na edição comunitária (AGPL-3.0), sem aplicativo Enterprise.
- **R4.** Vídeo: Jitsi Meet. Chat: Nextcloud Talk. Matrix e Mattermost só se o órgão exigir chat federado, e aí por decisão registrada.
- **R5.** Nenhum componente do Workspace instala ou depende de LibreOffice, Collabora ou OnlyOffice. O Nextcloud também fica sem o app `text`. A edição de documentos é feita no ArtCraft da estação, sobre arquivos em formato aberto.
- **R6.** Login único: e-mail, arquivos, vídeo e chat autenticam por OIDC no Keycloak conforme o contrato de identidade, com os provedores já federados. No vídeo, o navegador passa pelo Keycloak antes da sala, o token vale só para a sala pedida (nunca `room=*`) e só o grupo `beta-gestor` cria sala. Atrás de NAT, o bloqueio por força bruta é por conta no Keycloak e o Nextcloud mantém a proteção por IP fora da faixa de exceção do tenant.
- **R7.** Nem DNS, nem e-mail, nem a entrega do Workspace dependem de produtos da Cloudflare (`servidores/cloudflare-somente-workers-e-access`).
- **R8.** Entregabilidade: SPF, DKIM, DMARC (começando em `p=none`), PTR, MTA-STS e TLS-RPT configurados por código, e envio por retransmissor autenticado ou IP com PTR liberado.
- **R9.** Migração e saída: importação de caixas por IMAP e de agenda e contatos por ICS, vCard, CalDAV e CardDAV, de Microsoft 365 e Google, e o caminho inverso, para provar que o órgão pode sair.
- **R10.** Backup de caixas e arquivos com teste de restauração de uma caixa por trimestre.
- **R11.** Cada componente tem plano de saída: última versão aberta guardada e alternativa mapeada (e-mail: mailcow ou Mailu; arquivos: OpenCloud).
- **R12.** Convivência: o órgão pode manter só Exchange e usar só arquivos e vídeo da Beta, ou o contrário.
- **R15. Antivírus no e-mail.** Quando o órgão adota o e-mail da Beta, os anexos passam pelo ClamAV por milter do Stalwart ou por rspamd. Mensagem infectada é rejeitada no SMTP ou vai para a quarentena. O servidor de arquivos do Workspace usa o `vfs_virusfilter` do Samba. Decisão D36, ver `seguranca/defesa-contra-malware` (R4 e R5).
- **R13.** Dados de saúde e assistência social podem exigir servidor dentro do órgão ou do consórcio. O Workspace roda em servidor do órgão por padrão, não em nuvem pública.

## 4. Critérios de aceite

- **CA1 (R1, R12).** Instalação do Workspace com só o serviço de arquivos funciona sem e-mail; desligar um serviço não derruba os outros.
- **CA2 (R2, R3, R4, R5).** A lista de componentes e licenças não contém item pago nem LibreOffice, Collabora ou OnlyOffice, e a lista de apps habilitados do Nextcloud não tem editor no navegador (nem `text`, nem `office`). Uma varredura da imagem e dos contêineres confirma.
- **CA3 (R6).** Um usuário de teste entra em e-mail, arquivos, vídeo e chat com um único login Keycloak, federado a Samba AD e a AD Microsoft.
- **CA4 (R7).** Nenhum registro MX, DNS ou proxy do Workspace aponta para Cloudflare.
- **CA5 (R8).** Mensagens de teste a 3 destinos (Gmail, Outlook e um provedor brasileiro) passam em SPF, DKIM e DMARC.
- **CA6 (R9).** Migração de 20 caixas de teste do Microsoft 365 e do Google, com e-mail, agenda e contatos, e de volta, sem perda verificada por contagem e amostra.
- **CA7 (R10).** Uma caixa e uma pasta de arquivos são restauradas de backup em laboratório.
- **CA8 (R11).** Cada componente tem registro da última versão aberta guardada e da alternativa testada em uma instalação mínima.
- **CA9 (R2).** Matriz componente × licença × parte paga × mantenedor × estado sem "não verificado".
- **CA12 (R15).** E-mail com anexo EICAR, enviado a uma caixa de teste, é rejeitado ou vai para a quarentena no Stalwart de laboratório (CA8 de `seguranca/defesa-contra-malware`).
- **CA11 (R1, R14).** A release 1.0 de teste contém os módulos do Workspace, e a matriz de compatibilidade os lista com versões fixadas.
- **CA10 (R1).** Arquitetura de referência de 500 caixas, sem Kubernetes, com CPU, RAM e disco medidos em laboratório.

## 5. Fora de escopo

- Editor de documentos online de qualquer origem (ver pergunta 1).
- Edição colaboração com Kubernetes (openDesk, La Suite numérique) para estados e consórcios.
- Multi-tenancy de e-mail em servidor único (exigiria licença Enterprise).
- Operação 24/7 do e-mail, que é serviço à parte (`produto/operacao-gerenciada`).
- Contrato de operador (LGPD) e parecer sobre arquivo público.
- Contrato de identidade (`identidade/servidor-de-identidade`) e tenant (`gestao/configuracao-como-codigo`).
- Interoperabilidade de documentos .doc e macros VBA (`aplicativos/compatibilidade-windows`).

## 6. Dependências

- Specs: `identidade/servidor-de-identidade` (dono do contrato de identidade), `seguranca/defesa-contra-malware` (antivírus no e-mail), `gestao/configuracao-como-codigo` (dono do contrato do tenant), `aplicativos/compatibilidade-windows` (#35), `aplicativos/beta-apps-artcraft`, `servidores/servidor-de-aplicacao` (hospedagem em contêiner e backup), `servidores/dns-e-filtragem`, `seguranca/cadeia-de-software-segura`, `produto/operacao-gerenciada`, `produto/governanca-e-licencas` (plano de saída e espelho da última versão aberta), `gestao/inventario-auditoria-lgpd`.
- ADRs: `aplicativos/escritorio-somente-artcraft`, `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `produto/modelo-comercial-aberto-20-por-cento`, `servidores/cloudflare-somente-workers-e-access`, `servidores/edicoes-servidor-keycloak-dokploy`, `identidade/identidade-multiprovedor-keycloak`.

## 7. Perguntas em aberto

Sem decisão do dono registrada em #57 ou #35:

1. **Escritório online.** *Decidido por delegação (17/12/2026): sem editor online no MVP, e isso inclui o app `text` (Markdown) do Nextcloud, desabilitado e reprovado pela varredura de CA2. Revisável pelo dono.* Pergunta original: se o órgão precisar de edição de documentos no navegador, qual é o caminho? A decisão do dono exclui LibreOffice e Collabora. O OnlyOffice também não é ArtCraft, então o plano **não o inclui**. Pergunta: o ArtCraft terá modo servidor ou web? Sem ele, o Workspace fica sem editor online. **Sugestão: sem editor online no MVP**, com arquivos abertos no ArtCraft da estação. O dono responde em #57.
2. **Retransmissor de saída (#57, pergunta 3).** Qual provedor, com que contrato LGPD, e como manter o custo zero se for pago?
3. **Servidor de e-mail: Stalwart com um servidor por órgão (sugestão) ou mailcow.** Stalwart tem CLA e núcleo dual AGPL e licença proprietária; mailcow é GPL-3.0. A prova de conceito de saída fecha a pergunta.
4. **Quem mantém o e-mail 24/7 (#57, pergunta 8).** Reputação do IP e listas de bloqueio exigem acompanhamento diário, com custo fora da licença.
5. **Dados em nuvem pública (#57, pergunta 7).** Quais podem sair do servidor do órgão.

Decididos pelo coordenador por delegação do dono (17/12/2026, *Aceito (delegado)*, revisáveis; provas em `alicerce/workspace/poc/ESTUDO.md`): (1) Nextcloud sem nenhum editor no navegador, `text` incluído; (2) força bruta atrás de NAT: a proteção do Nextcloud fica ligada, a faixa de NAT ou de gestão do tenant entra na exceção e o bloqueio por conta é do Keycloak; (3) login do Jitsi por adaptador OIDC que assina um JWT por sala, e só o grupo `beta-gestor` cria sala (sem convidados).

Decidido pelo dono: Workspace na 1.0 (posição no roadmap fechada: Onda 3 do ROADMAP). Premissas adotadas pelas sugestões de #57 (sem decisão registrada): arquivos em Nextcloud, vídeo com Jitsi e chat com Nextcloud Talk (P3 e P5), referência de empacotamento do openDesk sem Kubernetes obrigatório (P6).
