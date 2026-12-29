# Spec gestao/agente-beta — BETA Agente em Rust e contrato `beta.telemetria/v1`

## Contexto

O dono decidiu que a Estação terá um agente próprio em Rust para Windows, Linux e macOS, com telemetria de todo o parque e uma extensão de navegador que fala com ele (#61, ADR `gestao/agente-beta-em-rust`, ADR `gestao/telemetria-de-todo-o-parque`, regras de dados em `gestao/telemetria-regras-de-dados`). A decisão abre uma exceção a `produto/desenvolver-o-minimo`, justificada pelo orçamento de RAM de máquinas de 2 GB (#55). A medição própria da #55/#60 (Debian 13 arm64, 5 minutos) deu 20 MB de PSS para o osquery 5.24.1 e 26 MB para o Wazuh. Esta spec é dona do contrato `beta.telemetria/v1` e do protocolo de mensagens nativas `br.beta.agente`. A extensão (`gestao/extensao-navegador`) e o backend (`gestao/beta-control-uem`) só consomem.

## Objetivo

Entregar um binário único por sistema, pequeno e seguro, que coleta inventário, saúde e conformidade, hospeda as mensagens nativas da extensão, guarda eventos em fila local durável e os envia ao BETA Control da prefeitura por mTLS, sem coletar dado pessoal e sem executar comando remoto arbitrário.

## Requisitos

- **R1. Contrato único.** Todo evento segue o envelope `beta.telemetria/v1` (uma linha JSON). O esquema JSON versionado em `alicerce/agente/contrato/beta.telemetria.v1.schema.json` é a fonte, e o agente rejeita evento que não o cumpra.
- **R2. Categorias.** O agente produz `inventario.hardware`, `inventario.software`, `saude.recursos`, `conformidade.politica`, `agente.estado` e `evento_trava`. O `evento_trava` é acréscimo aditivo ao `beta.telemetria/v1` (tipo da trava, máquina e horário, sem conteúdo de arquivo nem usuário em claro), lido do journal e do `audit.log` para R12 e CA8 de `estacao/travas-shadow-ti`. Os tipos `saas.uso` e `saas.login` só chegam pela extensão.
- **R3. Privacidade por esquema.** Nenhum campo de `dados` aceita nome de pessoa, e-mail, usuário, URL completa, título de página, conteúdo ou texto digitado. O esquema usa `additionalProperties: false` em todos os níveis, e um teste de privacidade falha se um campo proibido for aceito.
- **R4. Identificação.** O dispositivo é identificado por um ID estável gerado no registro, que não é serial nem hostname. O evento não carrega usuário (`gestao/inventario-auditoria-lgpd` R8).
- **R5. Mensagens nativas.** O agente é o host `br.beta.agente` (formato do Chromium: 4 bytes de tamanho + UTF-8) para Chromium, Chrome e Edge. Aceita as operações `eventos` (máximo 256 por mensagem) e `config`, e completa `id`, `ts`, `tenant`, `dispositivo` e `origem`.
- **R6. Envio.** HTTPS com mTLS, `POST /v1/eventos`, corpo NDJSON em gzip. O certificado de cliente é por dispositivo e tem prazo curto com renovação automática.
- **R7. Fila local.** A fila é durável (sobrevive a reinício e a queda de energia), limitada em tamanho (padrão 50 MB, configurável por tenant) e reenvia com backoff exponencial com jitter. Ao encher, descarta primeiro os eventos de `saude.recursos` mais antigos, depois os de `saas.*` e por último os de `inventario.*`. Descartes são contados em `agente.estado`.
- **Meta vigente (memória).** O valor é o de R8 abaixo (PSS de repouso). Medido: cerca de 2,5 MB de PSS em repouso, em contêiner arm64, sem x86 real nem pico de inventário (`alicerce/agente/RESULTADOS.md`). Esta é a única linha de meta; as demais seções apontam para ela.
- **R8. Recursos.** Em máquina de 2 GB, o agente em repouso respeita as metas do `plan.md` (proposta: PSS de repouso até 15 MB e CPU média até 0,5%), e a soma dos agentes residentes fica abaixo de 100 MB (`gestao/beta-control-uem` R4). As metas só valem depois de medidas (T2 e T3).
- **R9. Plataformas.** Suporte completo: Windows 10 e 11, as edições Linux (Debian 13, Fedora bootc, AlmaLinux 10; x86-64-v2 e arm64) e macOS (Intel e Apple Silicon, versões com suporte da Apple). Windows 7 e XP ficam sem o BETA Agente, só com inventário passivo e isolamento de rede (`estacao/windows-7-e-xp-sem-agente`).
- **R10. Atualização do agente.** O agente se atualiza com artefato assinado, em canais (estável, teste, piloto), verifica a assinatura antes de instalar, mantém a versão anterior e faz rollback automático se o novo binário não reportar `agente.estado` em até 10 minutos.
- **R11. Empacotamento.** Entrega MSI (Windows), deb, rpm e pkg (macOS), todos assinados. Windows e macOS usam assinatura de código, e o macOS usa notarização.
- **R12. Segurança do agente.** O agente não tem canal de execução remota arbitrária. Só executa comandos de uma lista fechada, assinada pela chave do tenant, com parâmetros validados. Roda com o mínimo de privilégio (usuário de serviço no Linux, sandbox do systemd, entitlements mínimos no macOS), e o host de mensagens nativas não aceita conexão de outro processo que não seja o navegador registrado.
- **R13. Convivência com outros agentes.** O osquery continua como coletor de inventário até a medição T3 de RAM em máquina real (`gestao/osquery-ate-a-medicao-t3`); a fonte de inventário é decidida pela medição. Até a T3, a Lite e a Comum têm o BETA Agente e o osquery (o fleetd/orbit conta como parte do osquery). O Wazuh só entra na Comum, como segundo residente, se a T3 retirar o osquery (`gestao/limite-de-dois-agentes-residentes`). Nunca passa de 2 agentes residentes por estação Linux.
- **R14. Configuração como código.** Tenant, endpoint, catálogo aprovado, intervalos e limites vêm do repositório do tenant (`gestao/configuracao-como-codigo`), e o agente relata `conformidade.politica` sobre o que aplicou.
- **R15. Transparência.** O agente publica, por documento versionado, a lista exata de campos que coleta. Essa lista é ligada à política de `gestao/inventario-auditoria-lgpd` (R2).

## Critérios de aceite

- **CA1 (R1, R3).** O teste de contrato valida 100% dos eventos de exemplo contra o esquema, e um conjunto de eventos inválidos (com `url`, `titulo`, `email`, `usuario`, campo extra) é rejeitado.
- **CA2 (R2, R4).** Uma coleta completa em Linux, Windows e macOS produz os cinco tipos do agente, e nenhum evento contém hostname, serial ou usuário.
- **CA3 (R5).** Um teste de integração com navegador real (Chromium) ou host falso troca `config` e `eventos`. Uma mensagem com 257 eventos é rejeitada com `resposta_erro`.
- **CA4 (R6).** O receptor de teste aceita o dispositivo com certificado válido e recusa certificado de outro tenant, expirado ou ausente.
- **CA5 (R7).** Com o receptor fora do ar, 10.000 eventos ficam na fila, sobrevivem a `kill -9` e chegam todos, sem duplicata (o `id` UUID v7 permite deduplicar), quando o receptor volta. Com limite de 1 MB, os primeiros descartados são de `saude.recursos`.
- **CA6 (R8).** Medição em máquina de 2 GB, 30 minutos em repouso e com um ciclo de inventário: PSS de repouso e de pico e CPU média, publicados em `lab/resultados/`. O limite é o da meta do `plan.md`, e o resultado entra na spec como número medido.
- **CA7 (R9).** O CI constrói e roda os testes de unidade nos três sistemas. Cada sistema gera um evento `inventario.hardware` válido.
- **CA8 (R10).** Um artefato com assinatura inválida é recusado. Um artefato válido que não inicia volta à versão anterior em até 10 minutos.
- **CA9 (R11).** Os pacotes têm assinatura verificável (`signtool verify`, `dpkg-sig` ou assinatura do repositório, `rpm -K`, `spctl` e `stapler validate`). Este critério fica `[humano]` até haver certificado.
- **CA10 (R12).** Um comando fora da lista, ou com assinatura inválida, é recusado e registrado. Não existe no código caminho que passe texto livre a um shell. Uma revisão de segurança independente `[humano]` confirma.
- **CA11 (R13).** Em estação de 2 GB com agente e Wazuh, a soma de PSS fica abaixo de 100 MB (`MemoryMax` do systemd aplicado).
- **CA12 (R14, R15).** Alterar o catálogo no repositório do tenant chega ao agente sem reinstalar, e a lista de campos publicada coincide com o esquema (teste automatizado).

## Fora de escopo

- Suporte remoto de tela (MeshCentral ou RustDesk, em `gestao/beta-control-uem`).
- Aplicação de política por pull e instalação de aplicativos (agente de configuração, `gestao/configuracao-como-codigo`). O BETA Agente só relata a conformidade.
- Detecção de intrusão e integridade de arquivos (Wazuh).
- Agente para Android e iOS (UEM próprio de `gestao/beta-control-uem`).
- BETA Agente em Windows XP, e suporte garantido em Windows 7.
- O backend de ingestão e o painel (`gestao/beta-control-uem`).

## Dependências

- `gestao/beta-control-uem`: recebe `POST /v1/eventos` e define o limite de agentes (R3, R4).
- `gestao/inventario-auditoria-lgpd`: lista aprovada, retenção e vedações de coleta.
- `gestao/configuracao-como-codigo`: repositório do tenant, assinatura e canais.
- `estacao/kit-windows`: instalação no Windows e níveis por versão.
- `estacao/base-e-build`: canais e pacotes das edições Linux.
- ADRs `gestao/agente-beta-em-rust`, `gestao/telemetria-de-todo-o-parque`, `gestao/telemetria-regras-de-dados`, `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`.

## Perguntas em aberto

- **#61 pergunta 1:** a coleta mínima (eTLD+1, logins por método e contadores) atende, ou o dono quer URL completa e tempo de uso? Esta spec assume a coleta mínima. URL completa exigiria mudar o contrato (`v2`) e o RIPD.
- **#61 pergunta 2:** onde os dados ficam? Esta spec assume o BETA Control da prefeitura, com a Fundação vendo só contagens agregadas por tenant (`gestao/telemetria-agregada-para-a-fundacao`).
- **#61 pergunta 3:** o agente substitui o osquery ou convive com ele? Decidido em 17/12/2026 (D30, delegada): o osquery continua até a medição T3, que decide a substituição (R13).
- **#62 pergunta 1:** níveis do Windows 7 e do XP (R9). Decidido em 17/12/2026 (D22, delegada): sem agente no 7 nem no XP.
- **#55:** teto de 5% da RAM para agentes residentes ainda é estimativa Beta.
- Custo e fornecedor da assinatura de código do Windows (ADR `gestao/agente-beta-em-rust`: "a confirmar").
