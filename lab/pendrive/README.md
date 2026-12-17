# Pendrive universal da bancada x86 (para quem vai gravar)

Um pendrive, três áreas, para testar numa máquina x86-64 de hardware desconhecido sem tocar nos discos dela:

| Partição | Sistema de arquivos | Conteúdo |
|---|---|---|
| `BETA-LIVE` | FAT32 (tipo ESP) | Debian 13 ativo na memória, UEFI, Secure Boot pelo shim assinado do Debian. Traz a bancada (`lab/bancada-x86`) e ferramentas de hardware, QEMU e OVMF. |
| `BETA-IMAGENS` | exFAT | Manifesto assinado e as imagens candidatas: Debian 13, Fedora bootc e AlmaLinux 10 Atomic, em Lite e Comum (qcow2 comprimido em zstd). |
| `BETA-RESULTADOS` | exFAT | Resultados (`beta.bancada/v1`, JSONL), logs e a etiqueta do lote. Lê-se em Windows, macOS e Linux. |

Nomes: o nome da **partição** é `BETA-IMAGENS` e `BETA-RESULTADOS`. O **rótulo do volume** é `BETA-IMG` e `BETA-RES`, porque o exFAT aceita só 11 caracteres. Estudo e decisões: [ESTUDO.md](ESTUDO.md). Guia de quem testa: [GUIA-DANILO.md](GUIA-DANILO.md). O que foi provado no Mac: [RESULTADOS-DO-MAC.md](RESULTADOS-DO-MAC.md).

## Capacidade (32 e 64 GB)
Tamanhos **estimados** (nenhuma imagem x86 foi construída ainda; o CI grava o `CAPACIDADE.md` com os tamanhos reais em cada release). O planejamento usa 30 GB para o pendrive de "32 GB" e 60 GB para o de "64 GB", porque o tamanho útil de pendrives é menor que o nominal.

| Imagem | Tamanho comprimido estimado |
|---|---|
| live (partição FAT32) | 3,2 GB |
| debian-lite / debian-comum | 0,9 / 1,4 GB |
| fedora-bootc-lite / fedora-bootc-comum | 1,8 / 2,4 GB |
| alma-atomic-lite / alma-atomic-comum | 1,5 / 2,0 GB |

| Perfil | Cabe | Imagens (GB) | Resultados e discos de escrita (GB) |
|---|---|---|---|
| 32 GB | live + as 6 imagens | 10,0 | ~16,5 |
| 64 GB | live + as 6 imagens | 10,0 | ~46,5 |

A conta continua com as seis imagens em 32 GB mesmo se os tamanhos reais forem o dobro (20 GB de imagens). Se não couberem, o gravador (`--perfil auto`) grava Lite primeiro e depois o que couber, sempre com 4 GiB reservados para resultados. Reproduza a tabela com `python3 lib/manifesto.py capacidade [manifesto.json]`. Um pendrive de 16 GB não serve (live 3,2 + reserva 4,3 + imagens).

## Passo a passo
1. **Obtenha os arquivos do lote**, de uma destas formas:
   - *Release do GitHub* (repositório público): baixe todos os ativos do release para uma pasta (`gh release download <versao> -D lote`). Eles incluem `manifesto.json`, `manifesto.json.minisig` e as partes `*.parte-NNN`. O gravador remonta as partes sozinho.
   - *Construção local em x86-64* (repositório privado ou lote próprio): `sudo lab/pendrive/construir-local.sh saida/ <versao>` e use `saida/lote`. Precisa de podman, qemu-utils, mkosi, 60 GB livres e internet.
2. **Baixe a chave pública minisign da Fundação** de um canal fora do release (ver "Cerimônia da chave").
3. **Simule** (padrão; não grava nada):
   ```sh
   lab/pendrive/preparar-pendrive.sh --pasta lote --chave-publica beta-pendrive.pub --dispositivo /dev/diskN
   ```
   macOS: veja o identificador com `diskutil list external physical`. Linux: `lsblk -o NAME,SIZE,TRAN,RM,MODEL`.
4. **Grave** repetindo o comando com `--executar`. O gravador mostra marca, tamanho e partições, e pede para você **digitar o identificador completo** (ex.: `/dev/disk4`). Pede a senha de administrador no momento da gravação (`sudo`).
5. **Cole a etiqueta** impressa no final (versão, hash curto do manifesto e as imagens gravadas). Ela também fica em `ETIQUETA.txt` nas partições.
6. Entregue o pendrive com o [GUIA-DANILO.md](GUIA-DANILO.md).

Para baixar por URL em vez de usar uma pasta: `--url https://.../ --cache pasta-grande` (HTTPS obrigatório; cada parte é conferida por sha256 ao baixar). Pede espaço livre igual ao do lote.

### Travas do gravador
Só USB removível ou externo e disco inteiro. Recusa: o disco do sistema (dono de `/`, inclusive o disco físico do contêiner APFS), qualquer disco interno, volume montado em `/`, `/System` ou outro caminho do sistema, disco virtual, protegido contra gravação, de setor diferente de 512 bytes, menor que o necessário ou maior que 128 GiB (`--permitir-disco-grande`). Confere assinatura e sha256 **antes** de gravar e o hash do que gravou **depois**, relendo o dispositivo. No macOS recusa rodar como `root` sem digitar `ROOT-NO-MAC`. `--sem-assinatura` só vale com `--simular` ou `--alvo-arquivo` (arquivo de teste). Códigos de saída: 0 ok, 2 uso, 3 dispositivo recusado, 4 confirmação negada, 5 root no macOS, 6 arquivo ruim, 7 falha na gravação.

Dependências: `python3`, `zstd`, `minisign`, `curl` (com `--url`). macOS: `brew install minisign zstd` (instala no seu Mac; peça a quem administra). Linux: `exfatprogs`, `parted` (`partprobe`), `util-linux`. Sem Windows (o gravador não roda lá); no Windows, use um Mac ou Linux.

## Construção (CI)
`.github/workflows/pendrive.yml`: manual (`workflow_dispatch`, com a versão) ou em tag `pendrive-*`. Jobs: `preparar` (testes curtos e release rascunho), `live`, `imagens` (matriz 3 bases × Lite e Comum, 6 jobs em paralelo), `montar` (manifesto, assinatura, publicação). O release fica **rascunho** até alguém revisar (`publicar: true` publica no fim). Ações fixadas por SHA. Estimativas de tempo e custo: [ESTUDO.md](ESTUDO.md), seção 5.

**Repositório público ou privado** (decisão do dono pendente):
- *Público:* runners gratuitos, ativos no release. É o caminho previsto.
- *Privado, plano Free:* 500 MB de artefatos e 2.000 min/mês. O workflow não passa ativos entre jobs; se ainda assim a cota apertar, use `construir-local.sh` numa máquina x86-64 e distribua a pasta `lote` por outro meio (pendrive, rede do laboratório).

### Cerimônia da chave minisign `[humano]`
O workflow assina **só quando** a variável `PENDRIVE_ASSINAR=true` e os segredos `MINISIGN_CHAVE_B64` e `MINISIGN_SENHA` existirem. Sem eles o manifesto sai sem assinatura (`SEM-ASSINATURA.txt`) e o gravador o recusa. Passos (ADR `gestao/assinatura-minisign-e-segredos-age`, ainda *Proposto*):
1. Duas pessoas, máquina offline: `minisign -G -p beta-pendrive.pub -s beta-pendrive.key` com senha forte. Se a versão gerar SLH-DSA por padrão, force Ed25519 como diz a ADR.
2. Guardar a chave privada em dois lugares (ADR) e **nunca** no repositório.
3. Publicar a chave pública em `lab/pendrive/chave-publica/beta-pendrive.pub` (commit assinado) e por um segundo canal, para quem grava conferir.
4. Criar os segredos: `base64 < beta-pendrive.key | gh secret set MINISIGN_CHAVE_B64` e `gh secret set MINISIGN_SENHA`; depois `gh variable set PENDRIVE_ASSINAR --body true`.
5. Rodar o workflow e conferir: `minisign -Vm manifesto.json -p beta-pendrive.pub`.

## O que o pendrive roda
- Menu no tty1 (`beta-bancada.service`, modo pendrive): rodar tudo, só o inventário, só uma candidata, shell, ligar a rede de laboratório. Cancelar com Ctrl-C. Modo automático por parâmetro de boot (`beta.auto=inventario|tudo|candidatas`), usado pelo CI.
- Módulos locais: `01-inventario`, `02-politicas-sistema` e `03-rede` da bancada, no kernel real do live (na memória).
- Módulo `modulos/11-pendrive-candidatas.sh` (deste diretório): sobe cada candidata em VM com KVM (2 GB e 4 GB), mede o tempo até o SSH e a RAM ociosa, confere a camada comum, o `fapolicyd` e o `bootc status`. Não altera a imagem do pendrive: usa um disco de escrita separado.
- A imagem da candidata **difere da de produção só por duas coisas**: `sshd` ligado e console serial (`imagens/teste/Containerfile.bootc`; no Debian, o `mkosi.conf` gerado). A chave de acesso é efêmera, injetada no boot.
- Não incluídos no live: módulos 04 (Wazuh), 06 (Wine), 07 (agente em Rust), 08 (Chromium) e 09 (ArtCraft). Pedem rede, Docker ou compilador. O 05 constrói imagens e fica para uma máquina x86 com disco; veja as sugestões em `ESTUDO.md`.

## Arquivos
| Caminho | Para quê |
|---|---|
| `preparar-pendrive.sh` | gravador seguro (macOS e Linux) |
| `lib/dispositivo.py`, `lib/gpt.py`, `lib/manifesto.py`, `lib/candidata.sh` | travas de dispositivo, tabela GPT, manifesto `beta.pendrive/v1`, argumentos do QEMU |
| `esquema/beta.pendrive.v1.schema.json` | esquema do manifesto |
| `live/` | construção do live (live-build), `montar-fat.sh`, `teste-boot.sh`, serviços e menu |
| `modulos/11-pendrive-candidatas.sh` | módulo das candidatas (formato da bancada) |
| `imagens/` | geração dos discos (`gerar-ativo.sh`), qcow2, partes, manifesto, camada de teste |
| `construir-local.sh` | alternativa ao CI |
| `testar.sh`, `testes/` | testes (`make test-lab` roda o `testar.sh`; `BETA_COM_DOCKER=1` inclui os contêineres) |
| `ESTUDO.md`, `GUIA-DANILO.md`, `RESULTADOS-DO-MAC.md` | estudo, guia de quem testa, prova e lacunas |

Edição Comum das três bases: `estacao/imagens/<base>/Containerfile.comum` (Plasma + SDDM, mesma camada comum). `EDICAO=comum estacao/imagens/construir.sh <base>` constrói localmente.
