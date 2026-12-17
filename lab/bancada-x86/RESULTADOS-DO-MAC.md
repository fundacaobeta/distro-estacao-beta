# O que foi executado no Mac do dono e o que ficou só escrito

Ambiente desta entrega: macOS arm64, Docker Desktop (kernel linuxkit 7.0.14, contêineres `aarch64`), contêiner `debian:trixie-slim` (Debian 13) com os pacotes de cada teste. **Nada aqui foi executado em x86-64, em máquina física, em VM com KVM, com systemd como init nem com Secure Boot.** Os números de RAM e CPU abaixo são de contêiner arm64 e não valem como medida do produto; eles só provam que o script mede e grava.

Legenda: **executado** = rodou e o resultado está citado; **parcial** = rodou com limites explicados; **só escrito** = passou apenas em `bash -n`/`py_compile`.

## Resumo por item

| Item | Situação | Onde rodou | Resultado |
|---|---|---|---|
| `validar_bancada.py` + esquema | executado | macOS (host) | 18 testes `unittest` passam: exemplo válido, 11 exemplos inválidos recusados pela razão certa, privacidade, constantes iguais ao JSON Schema |
| bibliotecas `lib/*.sh` | executado | macOS e contêiner | saída JSONL válida e sanitizada (e-mail, MAC e `/home/<nome>` trocados), `pulado` por requisito ausente, confirmação recusada sem terminal e em máquina física com a frase de VM |
| `preparar.sh` | executado | macOS e contêiner | lista os 10 módulos; no contêiner marca 02 e 03 como indisponíveis por ser contêiner e mostra a linha `apt install`; grava `preparar.jsonl` válido |
| detecção do nível x86-64 | executado | macOS e contêiner | com os cpuinfo de referência do inventário: v1, v2, v3 e 32 bits (nível 0) corretos; `coletar.sh` e `lib/ambiente.sh` concordam |
| `01-inventario` | executado | contêiner arm64 | 11 ok, 0 falha (`coletar.sh`, `validar.py`, `consolidar.py`, comparação de RAM e do nível, três fixtures de CPU). No arm64 o nível x86 é 0 nos dois. O `coletar.ps1` não foi executado |
| `03-rede` | executado | contêiner privilegiado (kernel do Docker Desktop) | **104 ok, 0 falha**: o `cliente.sh` e o `par.sh` do dono rodaram em dois namespaces de rede, para lite, comum e escolar, com os mesmos esperados dele; a tabela nft do hospedeiro ficou igual (conferido por hash). Não é kernel x86 nem de máquina real |
| `10-windows` (lado do host) | executado | contêiner | 14 ok: testes do kit, 4 respostas renderizadas (XML bem formado), imagens FAT de resposta, kit e troca, 4 scripts `qemu-*.sh` com `sh -n` ok. Os 10 passos de VM são `[humano]` e não foram feitos; os scripts `qemu-*.sh` nunca foram executados |
| `07-agente` | parcial | contêiner arm64 com Rust 1.100.1 (rustup) | build release 51 s; `cargo test --workspace` 37 passam, incluindo os quatro cenários do dono; medição de 45 s: PSS máx 2375 KiB, CPU 0,000% (**arm64, 45 s, não é a meta da spec**); mTLS próprio: sem certificado de cliente 0 eventos, com certificado mais de 0; fila: guardou em disco com o receptor fora e entregou 19 eventos ao voltar. Com o `cargo` 1.85.1 do Debian 13 o build **falha** (versão do Rust antiga para o `Cargo.lock`) |
| `08-navegador` | parcial | contêiner arm64 com Chromium 156 (Debian 13) | `test_chromium.py` do dono: 299 OK, nenhuma falha e saída 0. A instalação **forçada** da extensão por política (`ExtensionSettings`, CRX com chave de teste, `update_url` local): service worker apareceu e `chrome://policy` mostrou status OK. O `teste.py` da extensão falhou na primeira rodada do módulo (restos de política do passo anterior bloqueavam a extensão); o módulo agora limpa antes. Rodado sozinho, com o estado limpo: 35 verificações ok, 0 falha. O módulo inteiro não foi repetido depois dessa correção |
| `02-politicas-sistema` | parcial | contêiner privilegiado, `systemctl` e `journalctl` trocados por pedaços de teste, polkitd subido à mão | rodou até o fim sem travar e gravou JSONL válido (48 ok, 12 falha, 23 pulado, 5 info, 3 humano, para lite e escolar). **Os 12 `falha` vêm do ambiente de teste** (sem systemd não há daemon do fapolicyd, journal nem auditd no kernel) e não dizem nada sobre o produto. O que vale: a bateria de contornos só com `noexec` (binário solto em home, tmp, var/tmp e dev/shm; AppImage; ld.so; script direto; `sh x.sh` e `python x.py` passam, como o dono documentou; `python -c`, pipe e `/run/user` passam; `sudo`, `pkexec` e `remount` negados) deu os esperados da bateria do dono; sudoers, USBGuard (parser) e polkit (ações que existem no contêiner) também. Ver "o que ainda não rodou" |
| `coletar-relatorio.sh` | executado | macOS | pacote com `manifest.json` e sha256 conferidos, o backup de `/etc` fica de fora, recusa e-mail e rótulo inválido; um teste confere que o script não tem comando de envio |
| `baixar_artcraft.py`, `resumo_office.py` | executado | macOS (com rede) | baixou de verdade os quatro `.deb` x86_64 nightly e conferiu o sha256 contra o `SHA256SUMS.txt`; `resumo_office.py` comparado com a própria rodada 1 (0 divergentes) |
| `04-wazuh` | **só escrito** | — | nunca rodou. O manager do Wazuh nunca foi subido por inteiro em contêiner (o dono só usou o `logtest`); o agente nunca foi instalado |
| `05-imagens-bootc` | **só escrito** | — | exige x86, KVM e podman. Nenhuma imagem construída, nenhum disco gerado, nenhuma VM iniciada |
| `06-wine` | **só escrito** | — | o Wine não roda em arm64 emulado (como o próprio dono registrou) |
| `09-artcraft` (módulo inteiro) | **só escrito** | — | só os dois auxiliares acima foram executados; a imagem com os `.deb` x86_64, o benchmark e o `bench_gui.sh` não |
| `fapolicyd` com daemon, `auditd` carregando regras, USBGuard com dispositivo, polkit com sessão gráfica, `sudo` com senha | **só escrito** | — | os trechos do módulo 02 que dependem disso (daemon, journal, auditd, `dummy_hcd`) nunca rodaram com o serviço de verdade |

## Comandos executados

```sh
sh lab/bancada-x86/testar.sh                       # macOS: bash -n, py_compile, 18 unittest -> OK
BETA_COM_DOCKER=1 sh lab/bancada-x86/testar.sh     # preparar, 01, 03, 10, validação e coletar-relatorio --lista num contêiner
                                                   # -> 133 ok, 0 falha, 5 pulado; "validar_bancada: 4 arquivo(s), 160 linha(s), 0 erro(s)"
```

Execuções avulsas em contêiner (imagem `beta-bancada-teste`, definida em `testes/docker/Dockerfile`): módulo 07 com `rustup`; módulo 08 com `chromium python3-websocket python3-jsonschema`; módulo 02 com `sudo polkitd pkexec fapolicyd usbguard auditd dbus python3-pip` e os `systemctl` e `journalctl` de teste. Foram feitas à mão (pacotes instalados na hora, contêiner descartado), sem script no repositório, porque dependem de download grande; as variáveis usadas foram `BETA_BANCADA_IGNORAR` (trata `nao-conteiner` e `systemd` como atendidos), `BETA_BANCADA_CONFIRMO=SIM-DESCARTAVEL` e `BANCADA_SAIDA_BASE=/tmp/saida`.

## Achados desta rodada (viraram ajuste no pacote ou aviso)

1. O `cargo` do Debian 13 (1.85.1) não compila o agente; o módulo 07 e o `ESTUDO.md` mandam usar o rustup.
2. O gerador de disco bootc mudou de nome e de linha de comando (ver `ESTUDO.md`); o módulo 05 usa o `image-builder-cli`, que **não foi executado**.
3. Para o módulo 02 registrar as ações polkit de Flatpak, NetworkManager, udisks2 e PackageKit, esses pacotes precisam estar instalados; sem eles o `pkcheck` sai com 127 e o módulo registra `pulado`.
4. O polkitd leva alguns segundos para recarregar regras; o módulo espera a regra da Beta valer antes da matriz (a primeira edição do contêiner falhou por isso antes do ajuste).
5. `test_chromium.py` deixa `ExtensionInstallBlocklist=*` em `/etc/chromium/policies`; qualquer teste de extensão feito depois precisa limpar a pasta antes.

## O que o Danilo ainda precisa provar (nada disto foi visto)

`fapolicyd` negando com o daemon e o evento `dec=deny` no journal; `auditd` com `augenrules` e os eventos `beta-politica`, `beta-elevacao` e `beta-montagem`; USBGuard com pendrive e com o gadget `dummy_hcd`; polkit com sessão gráfica; o agente Wazuh lendo o journald e o manager de teste gerando os alertas 1005xx; imagens bootc (disco, boot, RAM em 2 e 4 GB, `bootc upgrade` e `rollback`, Secure Boot); Wine em x86; `coletar.ps1`; as VMs Windows; o agente Rust em x86 por 30 minutos em 2 GB; o Chromium e a extensão forçada em x86 com janela de verdade; o ArtCraft em x86 e a GPU.
