# Bancada x86 da Estação Beta

Pacote de testes para rodar numa máquina x86-64 de verdade (ou numa VM com KVM). O Mac do dono é arm64 e não consegue provar várias coisas da Estação Beta. Este pacote roda o que dá para automatizar, grava o resultado num formato único (`beta.bancada/v1`) e lista, passo a passo, o que só uma pessoa consegue fazer.

Você não precisa ter participado do projeto. Precisa de uma máquina Linux, de um terminal e de paciência para esperar algumas execuções longas.

## O que este pacote prova (e o que não prova)

Prova, em máquina real ou VM: `fapolicyd` negando de verdade, `auditd` com as regras da Beta, USBGuard, polkit, `sudo`, `noexec`, o firewall nftables no kernel real, o agente Wazuh lendo o journald, boot e atualização de imagens bootc, Secure Boot, a matriz de Wine, RAM ociosa em 2 e 4 GB, o inventário de hardware, o BETA Agente (RAM, CPU, fila, mTLS), o Chromium real com política e extensão forçadas, o ArtCraft em x86 e as VMs Windows do kit.

Não prova: nada que dependa de usuários reais usando por semanas, de AD/UCS de produção, de impressoras e leitores de cartão específicos, nem benefício operacional. Teste verde é só teste verde. Cada módulo diz no fim o que ficou para uma pessoa (`[HUMANO]`).

## Primeiros 10 minutos

```sh
git clone https://github.com/fundacaobeta/distro-estacao-beta.git
cd distro-estacao-beta
sh lab/bancada-x86/testar.sh          # confere o próprio pacote (sem rede, sem alterar nada)
lab/bancada-x86/preparar.sh           # detecta a máquina e diz quais módulos são possíveis
```

O `preparar.sh` não instala nem altera nada. Ele mostra, para cada módulo, se é possível aqui, o que falta (com a linha `apt install` ou `dnf install` pronta para você copiar) e o risco. Salva o relatório em `lab/bancada-x86/saida/<execução>/preparar.txt`.

Precisa de: bash, Python 3.8 ou mais novo, `git`. O resto depende do módulo e o `preparar.sh` diz.

## Ordem recomendada e tempo estimado

Os tempos são estimativas (não medidos em x86 real) e incluem downloads numa rede comum.

| Ordem | Módulo | O que faz | Tempo | Risco | Onde rodar |
|---|---|---|---|---|---|
| 1 | `01-inventario` | `coletar.sh`, validação e consolidação; confere o nível x86-64 | 1-2 min | leitura | qualquer máquina |
| 2 | `07-agente` | BETA Agente: build, testes, RAM e CPU ociosas, fila sem rede, mTLS | 10-25 min | leitura | qualquer máquina; **a de 2 GB é a que importa** |
| 3 | `09-artcraft` | ArtCraft nightly contra o corpus por manifesto | 30-60 min | leitura | qualquer máquina com Docker ou Podman |
| 4 | `06-wine` | Matriz Wine (aplicativos da Receita etc.) em contêiner | 20-60 min | leitura | x86 real, com Docker |
| 5 | `03-rede` | Firewall nftables em dois namespaces de rede | 5-10 min | rede | VM ou máquina descartável |
| 6 | `02-politicas-sistema` | Instala `estacao/politicas` e roda a bateria de contornos | 20-40 min | **altera /etc** | **só VM ou máquina descartável** |
| 7 | `04-wazuh` | Agente Wazuh lendo o journald, manager de teste em contêiner | 15-25 min | **altera /etc** | **só VM ou máquina descartável**; rode depois do 02 |
| 8 | `08-navegador` | Chromium real, `chrome://policy`, extensão forçada | 15-30 min | **altera /etc** | **só VM ou máquina descartável** |
| 9 | `05-imagens-bootc` | Constrói as imagens, gera disco, boot em QEMU+KVM, RAM em 2 e 4 GB, upgrade e rollback | 60-120 min por base | pesado | máquina com KVM, 8 GB e 20 GB livres |
| 10 | `10-windows` | Prepara as VMs Windows e guia 10 passos manuais | 20 min + horas | leitura | host com QEMU; as VMs são o teste |

Para cada módulo: `lab/bancada-x86/modulos/NN-nome.sh`. Os que usam `sudo`: `sudo lab/bancada-x86/modulos/02-politicas-sistema.sh`.

**Máquina física ou VM?** USB de verdade, GPU, Secure Boot de fábrica, TPM real e RAM de 2 GB só valem em máquina física. O restante vale em VM com KVM. Se a máquina que você tem é só uma e é a do dia a dia, rode apenas 01, 07, 09 e 06, e leia a seção de riscos antes de qualquer outro.

## Riscos

Os módulos `02`, `03`, `04` e `08` mexem em `/etc`, em serviços ou em rede. **Rodem só numa VM ou numa máquina descartável, sem dados seus.** Cada um:

1. imprime um aviso em destaque com o que vai alterar;
2. pede que você digite uma frase (`VM DESCARTAVEL`, ou `MAQUINA FISICA DESCARTAVEL` se não detectar hipervisor); qualquer outra resposta cancela e nada é alterado;
3. recusa rodar sem terminal, a menos que a variável `BETA_BANCADA_CONFIRMO=SIM-DESCARTAVEL` esteja definida (só valida em VM);
4. guarda uma cópia do que vai mudar e diz como desfazer.

O que cada um deixa na máquina e como desfazer:

| Módulo | Altera | Desfazer |
|---|---|---|
| `02` | arquivos de política em `/etc` (polkit, sudoers.d, usbguard, fapolicyd, audit, xdg, dconf), usuários `betacomum` e `betati`, montagens `tmpfs` temporárias, serviços fapolicyd e usbguard (ligados e desligados). Um relógio de 15 min para os dois serviços, caso a máquina trave. | `sudo modulos/02-politicas-sistema.sh --desfazer` (mostra a lista, pede confirmação, restaura o backup). Os usuários ficam; remova com `userdel -r`. |
| `03` | só namespaces de rede `beta-cli` e `beta-par` e processos dentro deles. A tabela nft e a rede da máquina não mudam (o módulo confere por hash). | Os namespaces são removidos no fim. Nada a desfazer. |
| `04` | instala o pacote `wazuh-agent` e o repositório da Wazuh, liga o serviço, usuário `betawazuh`, contêiner do manager nas portas 1514 e 1515. | `sudo modulos/04-wazuh.sh --desfazer` |
| `08` | **apaga e recria** `/etc/chromium/policies` e `initial_preferences` (os testes do dono fazem isso). | `sudo modulos/08-navegador.sh --desfazer` |

Dois cuidados:

- No `02`, o USBGuard bloqueia por padrão qualquer USB fora das regras. Em máquina física, teclado e mouse USB podem parar. O relógio de 15 min desliga o serviço; se precisar antes: `sudo systemctl stop usbguard fapolicyd`.
- O `05` e o `09` baixam imagens grandes (alguns GB). O `09` constrói a imagem `beta-bancada-artcraft` e o `05` guarda imagens `localhost/beta-bancada/*` no podman do root. Nenhum módulo as apaga; no fim eles imprimem a lista para você remover.

Nenhum módulo envia dados para fora. Os downloads são só de pacotes e arquivos públicos (repositórios das distribuições, Wazuh, GitHub do ArtCraft, corpus por URL e sha256).

## Como interpretar o resultado

Cada módulo grava `lab/bancada-x86/saida/<execução>/NN-nome.jsonl`. Cada linha é um objeto JSON. Contrato completo: [esquema/beta.bancada.v1.md](esquema/beta.bancada.v1.md).

| `resultado` | Significa | O que fazer |
|---|---|---|
| `ok` | O obtido é o esperado. | Nada. |
| `falha` | O obtido difere do esperado. **É o resultado útil**: algo do projeto não se comportou como o desenho promete. | Reportar (veja abaixo). Não corrija o teste. |
| `pulado` | Não rodou, e `motivo` diz por quê (falta pacote, CPU sem nível, sem KVM, você não confirmou). | Instalar o que falta e repetir, ou deixar como está. |
| `info` | Medida ou observação sem esperado fixo (por exemplo, brechas que o dono já documentou como conhecidas). | Ler `obtido`. Não é falha. |
| `humano` | Passo manual numerado, com `criterio` de sucesso. | Fazer o passo, anotar se o critério foi atendido e mandar junto do relatório. |

Linhas `medida` trazem número, unidade e contexto (por exemplo `ram-ociosa-usada`, 412 MB, base `fedora-bootc`, convidado de 2048 MB).

Exemplo de linha de falha:

```json
{"esquema":"beta.bancada/v1","tipo":"teste","execucao":"20261217T101500Z","modulo":"02-politicas-sistema","data_utc":"2026-12-17T10:31:02Z","teste":"fapolicyd.bin.home","descricao":"[fapolicyd] binario solto em home","resultado":"falha","esperado":"BLOQUEOU","obtido":"PASSOU"}
```

Para conferir um arquivo: `python3 lab/bancada-x86/validar_bancada.py --resumo lab/bancada-x86/saida/<execução>/`.

O código de saída de um módulo é 1 se houve alguma `falha`, e 0 caso contrário (inclusive quando tudo foi `pulado`).

## Entregar o resultado

```sh
lab/bancada-x86/coletar-relatorio.sh --rotulo E2-notebook-01 --lista   # mostra o que entraria e checa dados pessoais
lab/bancada-x86/coletar-relatorio.sh --rotulo E2-notebook-01           # cria o .tar.gz e o .sha256
```

O relatório reúne os `.jsonl`, a saída do `preparar.sh`, resumos fixos (inventário sem serial, MAC nem impressoras; matriz do Wine; RAM do agente) e um `manifest.json` com o sha256 de cada arquivo. **Nada é enviado automaticamente.** Antes de criar o pacote o script recusa e-mail, endereço MAC, `/home/<nome>` e IPv4 público. Backups de `/etc`, discos e imagens nunca entram.

O `--rotulo` é uma etiqueta sua para a máquina, sem dado pessoal (por exemplo `E2-notebook-01`). Mande o `.tar.gz` e o `.sha256` ao dono pelo canal que ele combinou com você (e-mail, pasta compartilhada ou anexo da issue de discussão do laboratório). Diga se a máquina era física ou VM e a faixa do laboratório (E1 a E5, ver `docs/specs/laboratorio/laboratorio-e-benchmarks`).

## Reportar um problema

1. Rode `lab/bancada-x86/preparar.sh` de novo e guarde o `preparar.txt`.
2. Anexe o `.jsonl` do módulo e, se existir, o log em `saida/<execução>/NN-nome/` (os logs brutos podem trazer caminhos da sua máquina; leia antes de mandar).
3. Abra uma issue em `fundacaobeta/distro-estacao-beta` (ou mande ao dono) com: o módulo, o comando exato, o que esperava, o que aconteceu, o sistema e a CPU (`preparar.txt` traz).
4. Se o problema é do **pacote** (script quebrou, pediu algo que não existe), diga isso. Se é do **produto** (uma trava não travou), é uma `falha` real: mande o `.jsonl`.

## Variáveis úteis

| Variável | Para quê |
|---|---|
| `BANCADA_EXECUCAO` | Identificador da rodada (padrão: data e hora; todos os módulos da mesma rodada usam o mesmo). `preparar.sh --nova-execucao` começa outra. |
| `BANCADA_SAIDA_BASE` | Onde gravar (padrão: `lab/bancada-x86/saida`, ignorado pelo git). |
| `BETA_BANCADA_CONFIRMO` | `SIM-DESCARTAVEL` (VM) ou `SIM-DESCARTAVEL-FISICA`: confirma sem terminal. Use só em máquina descartável. |
| `EDICOES` | Edições testadas nos módulos 02 e 03 (padrão `lite comum escolar`). |
| `BETA_BANCADA_RAMS`, `BETA_BANCADA_CPUS`, `BETA_BANCADA_ETAPAS` | Módulo 05: memória do convidado (padrão `2048 4096`), modelos de CPU do QEMU (acrescente `Nehalem` para provar x86-64-v2) e etapas. |
| `BETA_BANCADA_AGENTE_DUR` | Módulo 07: segundos da medição de RAM (padrão 180; a spec pede 1800). |
| `BETA_BANCADA_IGNORAR` | **Só para testar a lógica num contêiner** (por exemplo `nao-conteiner`). Não use numa rodada de verdade. |

## O que tem aqui

```
preparar.sh            detecta o ambiente e lista os módulos possíveis
modulos/NN-nome.sh     um script bash independente por área (cabeçalho "# bancada-*" com requisitos)
lib/                   funções comuns (JSONL, confirmação, detecção) e auxiliares em Python
validar_bancada.py     validador do esquema, com checagem de dados pessoais
coletar-relatorio.sh   monta o .tar.gz (não envia)
esquema/               contrato beta.bancada/v1 (JSON Schema e texto)
testar.sh, testes/     teste do pacote; roda sem Docker e sem alterar nada (make test-lab)
ESTUDO.md              fontes consultadas e o que mudou no desenho
RESULTADOS-DO-MAC.md   o que foi executado no Mac do dono e o que ficou só escrito
```

## Limites conhecidos

- Os tempos acima são estimativas. Nenhum módulo foi executado em x86 real antes desta entrega (ver `RESULTADOS-DO-MAC.md`).
- Só existe a edição Lite nas imagens do protótipo; a RAM "por edição" só poderá ser medida nas outras quando houver Containerfile delas em `estacao/imagens/` (o módulo 05 lê de lá).
- O Debian 13 ainda não tem imagem bootc; a RAM dele é um passo `[humano]`.
- O módulo 09 confere o sha256 dos `.deb` do ArtCraft contra o `SHA256SUMS.txt` da mesma release, mas não verifica a assinatura `.asc`.
- Os módulos 02, 04 e 08 foram escritos para Debian 13 (base principal); em Fedora ou Alma os nomes de unidade e de pacote podem divergir.
