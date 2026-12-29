# Plano — gestao/agente-beta

## 1. Arquitetura

Um processo residente por estação, escrito em Rust, dividido em crates que já existem em `alicerce/agente/crates/`:

| Crate | Função |
|---|---|
| `contrato` | Tipos e validação de `beta.telemetria/v1` e das mensagens nativas |
| `coletores` | Hardware, software e saúde de recursos, por sistema |
| `fila` | Fila durável em disco, em segmentos, com limite de bytes |
| `envio` | Cliente HTTPS com mTLS (rustls), backoff e receptor de teste |
| `nativo` | Host de mensagens nativas `br.beta.agente` |
| `agente` | Serviço, configuração e laço principal |

Fluxo: coletores e a extensão (via `nativo`) produzem eventos. O núcleo valida contra o contrato, completa o envelope, grava na fila e o `envio` drena a fila para o BETA Control. A extensão é iniciada pelo navegador e conversa com um processo curto do mesmo binário (modo host), que repassa ao serviço residente por canal local (socket Unix, named pipe no Windows) com permissão restrita. Assim, o navegador não mantém um segundo processo residente.

```mermaid
flowchart LR
  COL["coletores: hardware, software, saúde"] --> NUC["agente: valida e completa o envelope"]
  EXT["Extensão do navegador"] -->|"mensagem nativa"| NAT["nativo: br.beta.agente"]
  NAT --> NUC
  NUC --> FIL["fila durável em disco"]
  FIL --> ENV["envio: HTTPS com mTLS"]
  ENV -->|"beta.telemetria/v1"| CTL["BETA Control"]
```

## 2. Componentes escolhidos e licenças

| Componente | Uso | Licença |
|---|---|---|
| Rust estável e `std` | Linguagem | MIT/Apache-2.0 |
| `serde`, `serde_json` | JSON | MIT/Apache-2.0 |
| `rustls` | TLS e mTLS, sem OpenSSL | Apache-2.0/MIT/ISC |
| `flate2` | gzip | MIT/Apache-2.0 |
| `uuid` (v7) | IDs de evento | MIT/Apache-2.0 |
| `sysinfo` ou leitura direta de `/proc`, registro e `sysctl` | Coleta | MIT |
| `ed25519-dalek` ou `minisign-verify` | Assinatura de atualização e de comandos | BSD-3/MIT |
| WiX Toolset (MSI) | Pacote Windows | MS-RL |
| `cargo-deb`, `cargo-generate-rpm` | deb e rpm | MIT |
| `pkgbuild`, `productsign`, `notarytool` | pkg macOS | ferramentas da Apple (taxa do Apple Developer Program aceita) |

A conferência final de cada licença na fonte primária é a tarefa T1. O `cargo deny` no CI barra licença fora da lista (`produto/custo-zero-de-licenca`). Assinatura de código no Windows: custo a confirmar (pergunta em aberto da spec).

## 3. Contratos

### 3.1 Envelope `beta.telemetria/v1`

Uma linha JSON por evento (NDJSON). Esquema em `alicerce/agente/contrato/beta.telemetria.v1.schema.json`.

```json
{"schema":"beta.telemetria/v1","id":"<uuid v7>","ts":"<RFC3339 UTC>","tenant":"<id do tenant>",
 "dispositivo":"<id estável, não é serial nem hostname>","origem":"agente|extensao",
 "tipo":"<categoria.evento>","dados":{}}
```

- `id`: UUID v7, usado para deduplicar no backend (o envio é "pelo menos uma vez").
- `tenant` e `dispositivo`: máximo 128 caracteres. O `dispositivo` é gerado no registro, é aleatório e não deriva de hardware.
- Evolução: campo novo opcional é compatível dentro de `v1`. Mudança que remove ou muda o sentido de campo exige `v2` e convivência dos dois por pelo menos um ciclo de release.

### 3.2 Categorias e campos de `dados`

| `tipo` | Origem | Quando | Campos de `dados` |
|---|---|---|---|
| `inventario.hardware` | agente | partida e mudança | `cpu{modelo,nucleos_fisicos,nucleos_logicos,arquitetura,nivel_x86_64}`, `ram_total_mb`, `discos[{tipo,total_mb}]`, `so{familia,nome,versao,kernel}` |
| `inventario.software` | agente | partida e mudança | `itens[{nome,versao,origem}]`, com `origem` em `dpkg`, `rpm`, `registro`, `aplicativos` |
| `saude.recursos` | agente | janela de 5 minutos | `janela_inicio`, `janela_fim`, `amostras`, `cpu_pct_media`, `cpu_pct_max`, `ram_pct_media`, `ram_pct_max`, `disco_pct_max` |
| `conformidade.politica` | agente | a cada avaliação | `politica`, `estado` (`aplicada` ou `divergente`), `codigo` opcional |
| `saas.uso` | extensão | janela de 15 minutos | `dominio` (eTLD+1), `contagem`, `janela_inicio`, `janela_fim` |
| `saas.login` | extensão | janela de 15 minutos | os de `saas.uso` mais `metodo`: `senha`, `oauth`, `sso`, `desconhecido` |
| `agente.estado` | agente | a cada hora e em erro | `versao`, `fila_eventos`, `fila_bytes`, `erros_envio`, `descartados`, `uptime_s` |
| `evento_trava` | agente | a cada evento lido, agrupado por trava | `trava` (`fapolicyd`, `usbguard`, `sudo`, `polkit`, `politica`, `boot_usb`), `fonte` (`journal`, `audit_log`), `codigo` e `ocorrencias` opcionais. A máquina é o `dispositivo` e o horário é o `ts` do envelope. Aditivo: campo novo no enum de `tipo`, sem alterar os tipos existentes |

Categoria nova entra por alteração desta spec e do esquema, no mesmo PR dos consumidores.

### 3.3 Campos proibidos (privacidade)

Nunca aparecem em nenhum `dados`, de nenhuma origem:

- nome de pessoa, e-mail, usuário, login, CPF, matrícula;
- URL completa, caminho, parâmetro de consulta, título de página, conteúdo de página, texto digitado, dado de formulário, senha, token, cookie;
- hostname, número de série, endereço MAC e endereço IP do usuário;
- nomes de arquivo e conteúdo de arquivo do usuário.

Como o contrato impõe isso: (a) `additionalProperties: false` em todos os níveis; (b) o `dominio` aceita só o padrão `^[a-z0-9-]+(\.[a-z0-9-]+)+$`, o que impede `/`, `?`, `@` e `:`; (c) o núcleo do agente valida de novo toda entrada da extensão, pois a extensão não é confiável; (d) um teste de privacidade com lista de campos proibidos roda no CI de agente e de extensão. Em `inventario.software`, nomes de pacote do sistema são aceitos, e o nome de arquivo de usuário não.

### 3.4 Mensagens nativas (extensão → agente)

- **Host:** `br.beta.agente`, registrado por manifesto de mensagens nativas do Chromium, Chrome e Edge. O manifesto lista só os IDs da extensão da Beta em `allowed_origins`. O Firefox não é alvo.
- **Formato:** 4 bytes de tamanho (ordem nativa) + JSON UTF-8. Tamanho máximo de mensagem: 1 MiB para a extensão enviar ao host e 1 MiB do host para a extensão (limites do navegador).
- **Mensagens:**
  - `{"v":1,"op":"eventos","eventos":[{"tipo":"saas.uso","dados":{...}}]}`, com no máximo 256 eventos. Resposta: `{"v":1,"ok":true,"aceitos":N,"rejeitados":M}`. A extensão só retira o lote da fila dela ao receber `ok: true` (ajuste vindo do protótipo da extensão).
  - `{"v":1,"op":"config"}`. Resposta: `{"v":1,"catalogo_aprovado":["dominio",...],"coleta":{"saas":true}}`. A configuração vem do tenant.
  - Erro: `{"v":1,"erro":"<texto sem dado do usuário>"}`.
- **Campo `aprovado`:** em `saas.uso` e `saas.login`, `dados` aceita o booleano opcional `aprovado`, que a extensão calcula a partir do catálogo aprovado. O backend recalcula e prevalece em caso de divergência.
- **Deduplicação:** a extensão reenvia se a resposta se perder. Por isso, o agente descarta o repetido pela chave `dominio`+`janela_inicio`+`metodo` em `saas.login` e `dominio`+`janela_inicio` em `saas.uso`, dentro de cada dispositivo.
- **Regras do agente:** aceita só `tipo` com prefixo `saas.`; completa `id`, `ts`, `tenant`, `dispositivo` e `origem: "extensao"`; ignora qualquer campo de envelope que a extensão envie; rejeita `v` desconhecido, `op` desconhecido e `eventos` em `op: config`. Se `coleta.saas` for `false`, descarta e responde `aceitos: 0`.
- A extensão agrega por janela de 15 minutos antes de enviar.

### 3.5 Envio ao backend

- `POST /v1/eventos`, `Content-Encoding: gzip`, `Content-Type: application/x-ndjson`. Lote de até 1.000 eventos ou 1 MiB (o que vier primeiro).
- **mTLS:** o certificado de cliente do dispositivo vem de uma AC do tenant (`identidade/servidor-de-identidade`), com validade curta (proposta: 30 dias) e renovação automática a partir de 2/3 do prazo. O agente fixa a AC do servidor. TLS 1.3, sem fallback.
- **Resposta:** `2xx` confirma o lote e libera a fila. `4xx` de validação descarta o lote e conta em `agente.estado`. `5xx`, timeout e falha de rede mantêm o lote e aplicam backoff (1 s, dobrando até 15 min, com jitter).
- O backend identifica o tenant pelo certificado e recusa o evento cujo `tenant` não coincida.

### 3.6 Fila local

- Arquivos em segmentos de 256 KiB em diretório próprio, permissão só do usuário do serviço. Escrita com `fsync` por lote e remoção do segmento só após confirmação do envio.
- Limite padrão de 50 MB. Ao estourar: descarta os segmentos de `saude.recursos` mais antigos, depois `saas.*`, e por último `inventario.*`. `conformidade.politica` e `agente.estado` são mantidos. Cada descarte soma em `descartados`.
- Sem rede: acumula e reenvia com backoff. Sem relógio confiável: o `ts` é do relógio local e o backend marca desvio grande.

### 3.7 Comandos de lista fechada

O agente não executa texto livre. A lista inicial é: `reenviar_inventario`, `coletar_agora`, `renovar_certificado`, `atualizar_para <versão>` (só dos canais assinados) e `reiniciar_agente`. Cada comando chega assinado (ed25519, chave do tenant) com `id`, validade e dispositivo-alvo, e o agente recusa repetição por `id`. A inclusão de um comando novo exige alteração desta spec e revisão de segurança.

### 3.8 Atualização do próprio agente

- **Artefato:** binário ou pacote com manifesto assinado (versão, hash SHA-256, canal, versão mínima para o rollback). Chave de assinatura de release fora do CI comum, e a pública embutida no agente, com suporte a rotação por duas chaves.
- **Canais:** estável, teste e piloto, os mesmos de `estacao/base-e-build`. O tenant define o canal por grupo de dispositivos.
- **Fluxo:** baixa, confere hash e assinatura, grava ao lado, troca de forma atômica, reinicia, e o novo processo envia `agente.estado`. Sem esse evento em 10 minutos, o supervisor (systemd, serviço do Windows, launchd) restaura a versão anterior e marca a versão como ruim.
- **Linux imutável:** nas edições com imagem imutável, o agente vem na imagem e se atualiza pelo canal da imagem (`estacao/base-e-build`). A auto-atualização fica desligada nessas edições.
- **Anti-rebaixamento:** recusa versão menor que a mínima do manifesto.

### 3.9 Empacotamento e assinatura

| Sistema | Pacote | Assinatura |
|---|---|---|
| Windows 10/11 | MSI (WiX), instalável por GPO | Assinatura de código (Authenticode). Custo a confirmar |
| Debian | deb | Repositório APT assinado |
| Fedora, AlmaLinux | rpm | Pacote e repositório assinados |
| macOS | pkg | Developer ID, notarização e `stapler`. Taxa do Apple Developer Program, custo obrigatório aceito |

Builds reprodutíveis quando possível, com SBOM publicado por release.

## 4. Decisões

- ADR `gestao/agente-beta-em-rust`: agente próprio em Rust, três sistemas, binário único.
- ADR `gestao/telemetria-de-todo-o-parque`: escopo da telemetria (Aceito). ADR `gestao/telemetria-regras-de-dados`: dados da prefeitura, retenção e acesso por papel (Proposto). Fundação vê só agregado (`gestao/telemetria-agregada-para-a-fundacao`).
- ADR `gestao/extensao-navegador-descoberta-saas`: extensão envia pelo agente. Escopo de coleta: `gestao/extensao-navegador-escopo-de-coleta`.
- ADR `estacao/kit-windows`: níveis por versão do Windows.
- **Escolha local 1, metas de recursos (proposta, a medir):**
  - PSS de repouso do agente: valor em R8 de `gestao/agente-beta` (ver "Meta vigente" na spec).
  - PSS de pico em ciclo de inventário: até 40 MB.
  - CPU média: até 0,5% de um núcleo. Pico de 10% por até 60 s.
  - Binário: até 8 MB comprimido.
  - Soma dos residentes (agente + osquery até a T3; agente + Wazuh se o osquery sair) em 2 GB: abaixo de 100 MB (`gestao/beta-control-uem` R4), imposta por `MemoryMax` e `CPUQuota`.
  - Referência de partida: osquery 20 MB e Wazuh 26 MB, que somam 46 MB <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].osquery_pss_kib)/1024+media([*].wazuh_pss_kib)/1024=46~1 --> (#55). Se o agente medir mais que o osquery, a substituição perde a justificativa e volta à discussão.
- **Escolha local 2, plataformas:**
  - Tier 1: Windows 10/11, Linux das edições (x86-64-v2 e arm64), macOS.
  - Tier 3 (sem garantia): Windows 7, que depende de target tier 3 do Rust. Entra só se o custo de manter for pequeno, e sem BETA Agente em máquina do nível isolado sem internet (`estacao/kit-windows-niveis-por-versao`).
  - Fora: Windows XP.
- **Escolha local 3, osquery e Wazuh:** o agente substitui o osquery como residente (proposta, #61 pergunta 3). O inventário que a lista aprovada de `gestao/inventario-auditoria-lgpd` cobre migra para os coletores do agente, e o osquery pode ficar como ferramenta sob demanda para investigação, sem processo residente. Se o osquery sair, o Wazuh volta como segundo agente, para segurança e integridade de arquivos, e não é fonte de inventário. Até lá o limite de 2 fica com o agente e o osquery (`gestao/limite-de-dois-agentes-residentes`). Se a substituição não for aprovada, o agente roda com um conjunto menor de coletores e consome o osquery por socket, o que mantém o contrato.
- **Escolha local 4, o agente é alvo:** sem execução remota arbitrária, sem shell, sem eval de script, comandos só da lista assinada, canal de atualização separado do canal de comando, privilégio mínimo e host de mensagens nativas restrito ao navegador.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Meta de RAM não atingida | Medir cedo (T2, T3), coletores desligáveis por tenant, regressão de memória no CI |
| Chave de assinatura vazada | Chave offline, rotação por duas chaves, revogação por manifesto, comando para reinstalar |
| Atualização ruim derruba o parque | Canais, ondas, rollback automático e anti-rebaixamento |
| Agente vira vetor de ataque (execução remota) | Lista fechada assinada, revisão de segurança `[humano]`, fuzz do parser de mensagens |
| Extensão enviando dado proibido | Validação dupla (esquema e núcleo) e teste de privacidade |
| Custo de assinatura no Windows | Confirmar fornecedor antes da primeira onda. Alternativa: distribuição por GPO com certificado da AC da prefeitura, só para o parque gerenciado |
| Windows 7 (tier 3) quebrar a cada versão do Rust | Fixar toolchain, ou manter fora do suporte |
| Equipe mínima não sustenta o agente | Escopo pequeno: só coleta, envio e host. Política e acesso remoto ficam em projetos existentes |
| Dado pessoal chegar por nome de pacote ou de política | Lista aprovada de campos e revisão do RIPD `[humano]` |

## 6. Estratégia de teste

- **Unidade:** validação de contrato (válidos e inválidos), fila (corte de energia simulado, limite, ordem de descarte), backoff, parser de mensagens nativas (fuzz), verificação de assinatura.
- **Integração:** `envio` contra o receptor de teste com PKI de teste (aceita, recusa expirado, outro tenant e sem certificado). Teste ponta a ponta de `alicerce/agente/crates/agente/tests/ponta_a_ponta.rs`. Teste com host falso e, depois, com Chromium real (contêiner), compartilhado com `gestao/extensao-navegador`.
- **Privacidade:** conjunto de eventos com campos proibidos que o contrato deve rejeitar.
- **Recursos:** `lab/` mede PSS e CPU por 30 minutos em contêiner e em VM de 2 GB, em Linux, e em VM Windows e macOS quando houver máquina `[humano]`.
- **Multiplataforma:** CI com matriz Linux, Windows e macOS (unidade e geração de `inventario.hardware`).
- **Atualização:** artefato adulterado, artefato bom que não inicia (rollback) e rebaixamento.
- **Comando:** assinatura inválida, repetição, comando fora da lista.
- `make test-alicerce` (ou a área correspondente) roda tudo o que não precisa de rede nem de hardware específico.
