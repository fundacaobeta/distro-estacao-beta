# Plano — gestao/extensao-navegador

## 1. Arquitetura

```
 página web ──► content script (sinais de login, sem valores)
                    │
 webNavigation ─────┤──► service worker ──► agregador (eTLD+1, janela de 15 min)
                    │                            │
 política gerenciada (storage.managed) ──────────┤
                                                 ▼
                              mensagens nativas (br.beta.agente)
                                                 ▼
                                BETA Agente ──► fila ──► mTLS ──► BETA Control
```

Código existente em `alicerce/extensao-navegador/`: `src/sw.js` (service worker), `src/conteudo.js` (content script), `src/nucleo.js` (regras), `src/agregador.js`, `src/login.js`, `src/psl.js` e `src/psl-data.js` (Public Suffix List), `popup/` (transparência) e `politica.schema.json` (política gerenciada).

1. O content script detecta sinais estruturais de login (campo de senha presente, formulário, redirecionamento) e envia ao service worker apenas o sinal, sem valor e sem URL.
2. O service worker reduz o host da aba ao eTLD+1 com a PSL local, classifica o método de login, soma na janela corrente e descarta a URL.
3. A cada 15 minutos (alarme), envia `op: eventos` ao agente. Na partida e a cada hora, pede `op: config`.
4. O popup mostra o aviso de transparência e o estado.

## 2. Componentes escolhidos e licenças

| Componente | Uso | Licença |
|---|---|---|
| JavaScript (ES modules), sem framework e sem dependência de runtime | Extensão | Código da Beta |
| Public Suffix List (Mozilla) | eTLD+1 | MPL-2.0 (texto em `licencas/PSL-MPL-2.0.txt`) |
| `node:test` | Testes de unidade | MIT (Node.js) |
| `web-ext` (Mozilla) | Empacotar e assinar para o Firefox | MPL-2.0 |
| Chromium e Firefox em contêiner | Teste de integração | BSD / MPL-2.0 |

A conferência da licença na fonte primária é a tarefa T1. Sem dependência de terceiros em tempo de execução além da PSL.

## 3. Contratos

O contrato `beta.telemetria/v1` e o protocolo `br.beta.agente` são definidos em `gestao/agente-beta` (plan, seção 3). Esta spec só os consome. A extensão produz `saas.uso` e `saas.login` e envia `{"v":1,"op":"eventos","eventos":[{"tipo":"saas.uso","dados":{...}}]}`.

### 3.1 Política gerenciada (`politica.schema.json`)

| Chave | Tipo | Padrão | Efeito |
|---|---|---|---|
| `CatalogoAprovado` | lista de eTLD+1 | vazio | Prevalece sobre o catálogo do agente |
| `ColetaSaas` | booleano | verdadeiro (só vale após RIPD aprovado no tenant) | Falso: não registra nem envia |
| `AvisoNaoAprovado` | booleano | falso | Aviso não bloqueante |

### 3.2 Instalação forçada por navegador

| Navegador | Mecanismo | Observação |
|---|---|---|
| Chromium (Linux) | `ExtensionInstallForcelist` em `/etc/chromium/policies/managed/*.json`, com ID e URL de atualização | Gerado pelo gerador de `estacao/navegador-gerenciado` (sem política repetida) |
| Chrome e Edge (Windows) | GPO com `ExtensionInstallForcelist` | Fora da loja, o Chrome no Windows costuma exigir máquina em domínio. A confirmação é a tarefa T10 |
| Firefox ESR | `policies.json` com `ExtensionSettings` (`installation_mode: force_installed`, `install_url`) | XPI assinado pela Mozilla |
| Política da extensão | `3rdparty/extensions/<id>/policy` (Chromium) ou `3rdparty` em `policies.json` (Firefox) | Alimenta `storage.managed` |

O ID da extensão é fixo pela chave pública do manifesto (`key`), e o mesmo ID vale nos ambientes de teste e de produção do Chromium. O host de mensagens nativas autoriza só esse ID (`allowed_origins`) e o ID do Firefox (`allowed_extensions`).

### 3.3 Permissões e justificativa

| Permissão | Justificativa |
|---|---|
| `storage` | Guardar a janela de agregação e ler a política gerenciada |
| `alarms` | Fechar a janela a cada 15 minutos |
| `webNavigation` | Saber o host da aba ao navegar, sem ler a página |
| `webRequest` | Observar (sem bloquear) redirecionamentos de login. Só leitura, sem `webRequestBlocking` |
| `nativeMessaging` | Falar com `br.beta.agente` |
| `host_permissions` `http(s)://*/*` e content script em todas as páginas | Necessário para detectar sinais de login em qualquer serviço. O script não lê valores nem envia conteúdo. Revisar para reduzir |

Nenhuma permissão `history`, `tabs` com URL persistida, `cookies`, `clipboard`, `scripting` com código remoto ou `debugger`. Qualquer permissão nova exige linha nesta tabela (CA12 da spec).

### 3.4 Texto de transparência

Arquivo único por tenant, versionado no repositório do tenant e exibido no popup. Conteúdo mínimo: finalidade, o que é e o que não é coletado, quem acessa, retenção, base legal, direitos do titular e contato do encarregado. O texto base fica em `gestao/inventario-auditoria-lgpd`.

## 4. Decisões

- ADR `gestao/extensao-navegador-descoberta-saas`: MV3, instalação forçada, coleta mínima, visível ao usuário.
- ADR `gestao/telemetria-de-todo-o-parque`: dados da prefeitura, acesso por papel e auditoria.
- `estacao/navegador-gerenciado`: extensões bloqueadas por padrão, só catálogo aprovado, Firefox como exceção.
- **Escolha local 1:** a extensão não tem rede própria. Todo envio passa pelo agente, para que mTLS, fila e retenção fiquem em um só lugar.
- **Escolha local 2:** o catálogo da política gerenciada prevalece sobre o do agente, pois a política é aplicada por GPO ou por arquivo e é auditável.
- **Escolha local 3:** o aviso é desligado por padrão e nunca bloqueia, para a extensão não virar filtro de conteúdo.
- **Escolha local 4:** a PSL é embarcada e regenerada por `ferramentas/gerar-psl.mjs` a cada release. A extensão não baixa a PSL em execução.
- **Escolha local 5:** o ativador do tenant (`ColetaSaas`) só fica verdadeiro quando o RIPD está referenciado (CA10).

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Percepção de vigilância pelos servidores | Coleta mínima, popup visível, texto claro, consulta aos representantes e RIPD `[humano]` |
| Vazamento de URL por erro de código | Teste de privacidade com entradas hostis, validação dupla (extensão e agente), esquema com `additionalProperties: false` |
| Permissões amplas (todas as páginas) | Justificativa escrita, revisão, sem permissão de leitura de conteúdo, sem código remoto |
| Chrome no Windows não aceitar instalação fora da loja | Testar em máquina real (T10). Alternativa: publicar na loja como não listada, com custo único da conta de desenvolvedor, ou usar só Edge e Chromium |
| Firefox exige assinatura da Mozilla | Assinatura não listada, gratuita. Preparar o fluxo antes da primeira onda |
| Mudança de regra do MV3 pelo Chrome | Acompanhar notas de versão, manter a extensão sem dependência de API instável |
| Falsos positivos na detecção de login | Valor padrão `desconhecido`, ajuste por catálogo de IdPs conhecidos, sem coletar usuário |
| Service worker do MV3 dormir e perder a janela | Persistir a janela em `storage.session` ou `storage.local` e fechar por alarme |
| Domínios internos e IP | Descartar ou rotular conforme o contrato, nunca enviar caminho |

## 6. Estratégia de teste

- **Unidade (`node:test`, `testar.sh`):** PSL (casos de `publicsuffix`, IDN, IP, `localhost`), agregador (janelas, limite de 256), detecção de login, política (catálogo, interruptores).
- **Privacidade (`test/privacidade.test.js`):** entradas hostis (credenciais na URL, porta, fragmento, `data:`, `blob:`, IP) e verificação de que o evento final passa no esquema `beta.telemetria/v1` do agente (arquivo compartilhado, sem cópia).
- **Integração (`teste-integracao/`):** Chromium e Firefox em contêiner com host falso, e depois com o agente real. Páginas de teste para senha, OAuth e SSO. Verifica instalação por política, janela privada e zero tráfego próprio da extensão.
- **Interface:** o popup mostra estado e texto com a política ligada e desligada.
- **CI:** rejeita `eval`, `new Function`, `import()` remoto e permissão sem justificativa.
- **Campo:** teste manual `[humano]` em Windows 10/11 com Edge e Chrome, e em estação Linux com Chromium.
