# Resultados do PoC do BETA Agente

Medido em 2026-12-15. Ambiente: Mac arm64 (Apple M4) com Docker Desktop, contêiner `rust:latest` (Debian, arm64 nativo, Rust 1.100.1), VM com 10 CPUs e cerca de 8 GB de RAM. Código em `alicerce/agente/`. Nenhuma medição foi feita em x86-64 real, em Windows real nem em máquina de 2 GB.

## Testes

| Verificação | Resultado |
|---|---|
| `cargo test --workspace` no contêiner `rust:latest` (Linux arm64) | 37 testes, 0 falhas |
| `cargo test --workspace` nativo no macOS arm64 (`sh testar.sh`, offline) | 37 testes, 0 falhas |
| `cargo build --release` Linux arm64 | ok (44 s, recompilando os crates do workspace com as dependências já em cache) |
| `cargo check --workspace --target x86_64-pc-windows-gnu` | ok (com `gcc-mingw-w64` instalado, que o `ring` exige) |
| `cargo check -p contrato -p coletores -p fila -p nativo --target x86_64-apple-darwin` e `aarch64-apple-darwin` (do Linux) | ok |
| `cargo check --workspace` para os dois alvos Apple, do Linux | **falha**: o `ring` compila C e precisa dos cabeçalhos do SDK da Apple (`bits/libc-header-start.h` ausente com clang). Não há link de macOS sem SDK. O workspace inteiro foi verificado compilando de verdade no macOS arm64 (acima). `x86_64-apple-darwin` completo não foi verificado. |

Os 37 testes cobrem: esquema e tipos do contrato (exemplos válidos, rejeição de `url`, `titulo`, `email` e `usuario` no topo e aninhados, URL no lugar de domínio, envelope inválido, `aprovado` opcional); fila (rotação, reabertura, linha truncada, descarte por prioridade); coletores (níveis x86-64, acumulador, parsers dpkg/rpm, hardware e inventário reais); mensagens nativas; backoff; cliente e receptor (HTTP, 422 para campo proibido, servidor fora do ar, mTLS aceito, mTLS recusado sem certificado e com certificado de outra CA, CA desconhecida); ponta a ponta com o binário real.

**Ponta a ponta.** `beta-agente --uma-vez` entrega ao receptor em HTTP local e em mTLS, com certificados gerados em memória (`rcgen`) e gravados em diretório temporário, nunca versionados. Também testados: sem rede acumula e reenvia depois pela mesma fila; evento da extensão via `beta-agente-host` chega ao receptor sem duplicar, inclusive quando a mensagem é reenviada depois da entrega. No smoke em macOS, o ciclo gerou 4 eventos (hardware, 38 aplicativos de `/Applications`, saúde, estado) e todos foram entregues.

Limite: o nível x86-64 só tem teste da lógica (função pura). A leitura real de `cpuid` nunca rodou em x86, porque este ambiente é arm64; só compilou (alvo Windows x86_64). O inventário de Windows (registro) e o Windows Service nunca rodaram.

## Tamanho (Linux arm64, perfil release: `opt-level="s"`, LTO, `panic="abort"`, strip)

| Binário | Bytes |
|---|---|
| `beta-agente` | 1 971 088 (1,9 MiB; 1,0 MiB com gzip) |
| `beta-agente-host` | 594 712 |
| `receptor-teste` (só teste) | 1 250 152 |

Linkagem dinâmica com a glibc. Em x86-64 e nos outros sistemas o tamanho não foi medido.

## RAM ociosa (`medicao/medir-ram.sh`)

Daemon com intervalos de 60 s (amostra e envio), 300 s (janela de saúde), 3600 s (inventário e estado), falando com o `receptor-teste` local, por 120 s, `/proc/<pid>/smaps_rollup`. Contêiner Debian com 453 pacotes dpkg. Duas execuções:

| Execução | RSS | PSS | Threads | CPU consumida em 120 s |
|---|---|---|---|---|
| 1 (após 15 s) | 3 844 kB | 2 541 a 2 787 kB | 1 | 1 tick de 10 ms |
| 2 (após 15 s) | 3 852 kB | 2 558 a 2 574 kB | 1 | 1 tick de 10 ms |

Nos dois casos o RSS ficou estável em torno de 3,8 MB do segundo 15 até o 120. No segundo 0, o RSS era 2,4 a 3,3 MB. Em cada execução, 3 eventos foram entregues na partida (hardware, software, estado). A janela de saúde de 300 s não fechou dentro dos 120 s.

**Limites:** a medição não inclui o pico durante o inventário (leitura do `dpkg/status` inteiro) nem o envio de um evento de software grande, só o estado ocioso depois deles. Para comparar: osquery 20 MB e Wazuh 26 MB (issue #60). A conclusão de que o agente cabe no orçamento de 2 GB de RAM vale como ordem de grandeza (4 MB); falta medir em uma máquina de teste de verdade, em x86-64, com um parque de software maior e durante horas.

## Limites conhecidos do PoC

- Sem tratamento de SIGTERM: o processo encerra e a fila já está em disco, mas um envio em andamento é refeito (entrega "pelo menos uma vez", e o backend precisa deduplicar por `id`).
- A fila usa `flush` por evento e `fsync` só ao selar o segmento: uma queda de energia pode perder os últimos eventos do segmento ativo. Uma linha truncada é ignorada na leitura.
- Sem atualização automática, sem assinatura de binário e sem verificação da identidade do backend além do mTLS.
- `conformidade.politica` só tem teste com raiz de mentira (`coletores/src/conformidade.rs`) e, no `--uma-vez`, com a raiz real da máquina de teste (sem manifesto: `divergente`, `manifesto-ausente`). Não foi exercitado numa estação com o `beta-firstboot` rodado.
- Os manifestos, as unidades de serviço e o script PowerShell não foram executados em máquina real. O `.plist` passou em `plutil -lint`; os JSON passaram em `json.load`. A sintaxe do PowerShell não foi verificada (a imagem do PowerShell só roda por emulação amd64 e travou).
