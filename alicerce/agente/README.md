# BETA Agente (PoC em Rust)

Agente residente da Estação Beta para Windows, Linux e macOS: coleta inventário e saúde, guarda os eventos em uma fila local durável, envia por HTTPS com mTLS opcional e serve de host para as mensagens nativas da extensão de navegador. Decisão: [gestao/agente-beta-em-rust](../../docs/adr/gestao/agente-beta-em-rust.md). Números e limites medidos: [RESULTADOS.md](RESULTADOS.md).

**Estado:** protótipo. Os testes automáticos rodam em Linux (arm64, contêiner) e em macOS (arm64). O código de Windows compila (`cargo check`), mas nunca rodou em um Windows.

## Arquitetura

Workspace Cargo com seis crates, todos com licença livre (dependências MIT/Apache-2.0, mais os dados de raízes públicas do `webpki-roots`, CDLA-Permissive-2.0):

| Crate | Papel |
|---|---|
| `contrato` | Tipos serde de `beta.telemetria/v1` e das mensagens nativas. Valida o evento e recusa campos de privacidade (`url`, `titulo`, `email`, `usuario` e outros). Esquema em [`contrato/beta.telemetria.v1.schema.json`](contrato/beta.telemetria.v1.schema.json), que é a fonte para a extensão e o backend. |
| `coletores` | Hardware (CPU, nível x86-64, RAM, discos, SO) e saúde (CPU/RAM/disco) com `sysinfo` (MIT). Inventário de software atrás da trait `InventarioSoftware`: Linux (`/var/lib/dpkg/status` ou `rpm -qa`), Windows (registro `Uninstall`, via `winreg`) e macOS (`/Applications`, via `plist`). |
| `fila` | Fila em segmentos NDJSON, sem dependências. Limite de tamanho (padrão 50 MB) e descarte por prioridade: saúde, depois estado do agente, depois SaaS, e só por último inventário e conformidade. Entrega "pelo menos uma vez". |
| `envio` | Cliente HTTPS (`ureq` + `rustls` com `ring`), corpo NDJSON em gzip, mTLS configurável, backoff exponencial com jitter. Contém o `receptor-teste`. |
| `nativo` | Protocolo de mensagens nativas (4 bytes de tamanho + JSON). |
| `agente` | Binários `beta-agente` (daemon) e `beta-agente-host` (ponte de mensagens nativas). |

```
 navegador ── stdin/stdout ──> beta-agente-host ──> <dir_dados>/entrada/*.ndj  (spool)
                                                          │ recolhe, valida, deduplica
 coletores ─> beta-agente (daemon) ─> fila (NDJSON) ─> envio ── HTTPS/mTLS ──> POST /v1/eventos
```

- **Por que há dois binários.** O navegador inicia um processo novo do host a cada conexão. O host deixa cada evento validado como um arquivo no spool, e só o daemon abre a fila. A fila nunca tem dois escritores.
- **Ciclo do daemon** (`[intervalos]` no TOML): amostra CPU/RAM/disco a cada 60 s e fecha uma janela de `saude.recursos` a cada 300 s; reverifica o inventário a cada 3600 s e emite só se mudou (e sempre na partida); emite `agente.estado` a cada 3600 s; recolhe o spool e envia a fila a cada 60 s. Sem rede, o intervalo de envio passa a seguir o backoff (5 s dobrando até 900 s).
- **Erro permanente (HTTP 4xx).** O lote recusado é descartado e contado em `erros_envio`, para não travar a fila. Erro de rede, 408, 429 e 5xx são temporários.
- **Deduplicação.** A extensão reenvia se perder a resposta. O daemon descarta o repetido com a chave `dominio + janela_inicio` (`saas.uso`) ou `dominio + janela_inicio + metodo` (`saas.login`). As últimas 10 mil chaves ficam em `dir_dados/dedup.txt` e sobrevivem a reinício.
- **Resposta a `op: eventos`:** `{"v":1,"ok":true}`. Evento que viola o contrato é descartado e também recebe `ok:true` (reenviar não adianta). Se o host não consegue gravar no spool, responde `{"v":1,"erro":"..."}`, e a extensão mantém o evento.
- **Privacidade.** Os structs recusam campo desconhecido, há uma varredura por nomes proibidos em qualquer nível de `dados`, e `dominio` só aceita eTLD+1 em minúsculas. O inventário não leva hostname, serial, MAC nem nome de usuário. O `receptor-teste` revalida cada linha.

## Configuração

Veja [`empacotamento/agente.toml.exemplo`](empacotamento/agente.toml.exemplo). Campos obrigatórios: `tenant` e `[envio] endpoint`. `dispositivo` é opcional: sem ele, o agente gera um UUID v4 e o guarda em `dir_dados/dispositivo-id`. Campo desconhecido no TOML é erro.

## Compilar e testar

```sh
cargo build --release                  # binários em target/release: beta-agente, beta-agente-host, receptor-teste
sh testar.sh                           # cargo test --workspace --locked; só loopback, sem rede externa
beta-agente --config agente.toml --uma-vez   # um ciclo completo; imprime um resumo JSON; sai com 1 se o envio falhou
```

Para um teste manual: `receptor-teste --saida eventos.ndjson` imprime `escutando 127.0.0.1:PORTA`. Aponte o `endpoint` para `http://127.0.0.1:PORTA`. Para mTLS, passe `--cert`, `--chave` e `--ca-cliente` ao receptor.

| Sistema | Como compilar | Observação |
|---|---|---|
| Linux | `cargo build --release` | Testado. Para um binário estático, use o alvo `*-unknown-linux-musl` (não testado aqui). |
| Windows | no Windows: `cargo build --release` (MSVC); no Linux/macOS: `cargo check --target x86_64-pc-windows-gnu` | Só `cargo check` foi feito (com `gcc-mingw-w64` para o `ring`). Nunca executado em Windows. |
| macOS | no macOS: `cargo build --release`, e `--target x86_64-apple-darwin` para Intel | Testado em arm64 nativo. De Linux não dá para compilar o workspace inteiro: o `ring` precisa dos cabeçalhos C do SDK da Apple. Binário distribuível exige assinatura e notarização ([ADR](../../docs/adr/gestao/agente-beta-em-rust.md)). |

## Serviço e mensagens nativas

Os arquivos de exemplo estão em [`empacotamento/`](empacotamento). Nenhum foi executado em máquina real, exceto a validação de sintaxe do `.plist` (`plutil -lint`) e dos JSON.

| Sistema | Arquivos | Binários (caminho padrão) | Config padrão |
|---|---|---|---|
| Linux (systemd) | `linux/beta-agente.service`, `.sysusers`, `.tmpfiles` | `/usr/libexec/beta-agente/{beta-agente,beta-agente-host}` | `/etc/beta-agente/agente.toml` |
| Windows (Service) | `windows/instalar-servico.ps1`; o binário trata `--servico` com o crate `windows-service` | `C:\Program Files\BetaAgente\{beta-agente,beta-agente-host}.exe` | `C:\ProgramData\BetaAgente\agente.toml` |
| macOS (launchd) | `macos/br.beta.agente.plist` | `/Library/Application Support/BetaAgente/bin/{beta-agente,beta-agente-host}` | `/Library/Application Support/BetaAgente/agente.toml` |

Os manifestos do host `br.beta.agente` para Chromium e Firefox, e os locais de instalação por sistema, estão em [`empacotamento/manifestos-nativos/`](empacotamento/manifestos-nativos/LEIAME.md). A config do host vem de `BETA_AGENTE_CONFIG` ou do caminho padrão acima, porque Chromium não aceita argumentos no `path`.

**Spool da extensão.** O host roda com o usuário do navegador e precisa criar arquivos em `dir_dados/entrada/`. O exemplo usa modo `1777` (sticky) no Linux e uma ACL para o grupo Usuários no Windows. O risco é que qualquer usuário local pode depositar eventos. O daemon limita isso: só aceita `origem: extensao`, tipo `saas.*`, o tenant e o dispositivo certos, arquivo de até 64 KB e 2000 arquivos por ciclo. Decidir se isso basta, ou se o host deve falar com o daemon por socket local, é uma tarefa `[humano]`.

## Windows 7 e XP (para o kit Windows, #62)

- **Windows XP: não há suporte.** Nenhum alvo atual do Rust roda em XP, e o `std` exige APIs posteriores ao XP. Não há caminho oficial; o agente não roda em XP.
- **Windows 7: tier 3.** Desde o Rust 1.78, os alvos `x86_64-pc-windows-msvc` e `i686-pc-windows-msvc` exigem Windows 10. Windows 7 só tem os alvos tier 3 `x86_64-win7-windows-msvc`, `i686-win7-windows-msvc` e os equivalentes `-gnu`. Não vêm pré-compilados: é preciso `-Zbuild-std` (nightly) ou compilar o próprio Rust, sem garantia de funcionamento ([documentação do rustc](https://doc.rust-lang.org/rustc/platform-support/win7-windows-msvc.html), consultada em 2026-12-15).
- **Não testado:** compilar este agente para Windows 7. Dependências como `ring`, `winreg` e `windows-service` não foram avaliadas nesse alvo, e TLS 1.2 em 7 sem atualizações é outro risco.
- **Consequência para o kit:** em máquinas com Windows 7 ou XP, a convivência deve contar com o agente de plataforma (osquery, Wazuh) ou com inventário sem agente. O BETA Agente cobre Windows 10 ou superior.
