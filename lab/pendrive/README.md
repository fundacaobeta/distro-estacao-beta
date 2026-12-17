# Pendrive universal da bancada x86 (boot direto, sem sistema live)

Um pendrive, um menu de boot UEFI, seis candidatas. Cada candidata (Debian 13, Fedora bootc e AlmaLinux 10 Atomic x86-64-v2, nas edições Lite e Comum) dá **boot direto do pendrive**, com o hardware da máquina de teste, sem tocar nos discos dela. Decisão D8: não existe sistema live separado. A bancada (`lab/bancada-x86`) roda **dentro de cada candidata** e grava os resultados na partição `BETA-RES`.

| Partição | Sistema de arquivos | Conteúdo |
|---|---|---|
| `BETA-BOOT` | FAT32 (tipo ESP) | `shim` e GRUB assinados do Debian, o menu (`EFI/debian/grub.cfg`) e, em `beta/<id>/`, o kernel (`vmlinuz`), o `initrd.img` e a raiz `raiz.squashfs` de cada candidata. O manifesto assinado fica em `beta/`. |
| `BETA-RES` | FAT32 | Resultados (`beta.bancada/v1`, JSONL, em `bancada/<candidata>/`), `ETIQUETA.txt` e `LEIA-ME.txt`. Lê-se em Windows, macOS e Linux. |

Estudo e decisões: [ESTUDO.md](ESTUDO.md). Guia de quem testa: [GUIA-DANILO.md](GUIA-DANILO.md). O que foi provado no Mac e em contêiner: [RESULTADOS-DO-MAC.md](RESULTADOS-DO-MAC.md). O desenho antigo (live Debian + imagens qcow2 em VM) está em [obsoleto/](obsoleto/).

## Como cada candidata sobe sem tocar nos discos da máquina
1. O firmware UEFI carrega o `shim` assinado (Microsoft), que carrega o GRUB assinado do Debian. O menu único lista as candidatas.
2. A entrada escolhida carrega `vmlinuz` e `initrd.img` de `BETA-BOOT`. O initramfs (`dmsquash-live` no Fedora e na Alma, `live-boot` no Debian, usado só como mecanismo de raiz) monta `raiz.squashfs` somente leitura e põe um **overlay em tmpfs (RAM)** por cima. Nada é gravado no pendrive durante o uso, só em `BETA-RES`.
3. Argumentos de kernel, no manifesto e conferidos pelo validador: `systemd.gpt_auto=0 rd.systemd.gpt_auto=0 fstab=no noresume systemd.mask=swap.target` (e `rd.lvm=0 rd.md=0 rd.luks=0 rd.multipath=0 rd.dm=0` nas candidatas RPM). Nenhuma partição é montada ou ativada por tipo GPT, o `/etc/fstab` é vazio, não há swap em disco, e o initramfs nem inclui LVM, RAID, LUKS ou ostree.
4. Cinto e suspensório no sistema: `beta-isolar.service` marca **todo disco e partição que não seja o pendrive como somente leitura no kernel** (`blockdev --setro`: uma gravação falha com "Operation not permitted", até para o root). A regra udev `60-beta-isolamento.rules` faz o mesmo com o que for plugado depois e põe `UDISKS_IGNORE=1` (nada monta sozinho). `udisks2`, LVM, mdmonitor e multipath ficam mascarados.
5. O módulo `11-candidata-nativa` confere tudo isso no próprio boot e registra no JSONL.

## Edição Escolar no menu
A Escolar não tem imagem própria (D33). No pendrive ela é uma entrada a mais do menu sobre cada candidata Lite gravada, por exemplo `debian-lite-escolar`, com os **mesmos** `vmlinuz`, `initrd.img` e raiz da `debian-lite` e, no fim da linha, `beta.edicao=escolar beta.perfil=escola`. O tamanho do pendrive não muda. No boot, `beta-edicao` grava `/run/beta/edicao` e `/run/beta/perfil`: perfil ausente ou desconhecido vira `escola` (aluno), e uma edição fora de `lite`, `comum` ou `escolar` é ignorada. O módulo 11 registra a edição no JSONL e nas medidas (`contexto.edicao`). O menu da bancada grava os resultados em `bancada/<id>-escolar`, separados dos da Lite. O gravador põe a entrada por padrão (`--escolar auto`). Use `--escolar nenhuma` para tirá-la ou `--escolar debian-lite` para escolher as candidatas. Teste: `testes/escolar.sh`. Limite: a candidata do pendrive não reaplica as políticas da Escolar no boot (`estacao/politicas/instalar.sh --edicao escolar`). Ela só registra a edição.

## Capacidade (32 e 64 GB)
Tamanhos **estimados** (nenhuma candidata x86 foi construída; o CI grava o `CAPACIDADE.md` com os tamanhos reais em cada release). Cada candidata = kernel + initramfs + raiz squashfs xz, com firmware não livre do laboratório. O planejamento usa 30 GB para o pendrive de "32 GB" e 60 GB para o de "64 GB", porque o tamanho útil é menor que o nominal.

| Candidata | Comprimida, estimada (GB) |
|---|---|
| debian-lite / debian-comum | 1,3 / 1,9 |
| fedora-bootc-lite / fedora-bootc-comum | 2,1 / 2,8 |
| alma-atomic-lite / alma-atomic-comum | 1,8 / 2,4 |

| Perfil | Cabe | BETA-BOOT (GB) | BETA-RES (GB) |
|---|---|---|---|
| 32 GB | as 6 candidatas | 12,6 | 17,4 |
| 64 GB | as 6 candidatas | 12,6 | 47,4 |

A conta continua com as seis em 32 GB mesmo se os tamanhos reais forem 50% maiores (18,9 GB, sobram 10 GB para `BETA-RES`). Se não couberem, o gravador (`--perfil auto`) grava Lite primeiro e depois o que couber, sempre com 1 GiB reservado para resultados. Cada arquivo precisa ter menos de 4 GiB (limite do FAT32); o validador e a construção recusam o contrário. Reproduza a tabela com `python3 lib/manifesto.py capacidade [manifesto.json]`. Um pendrive de 16 GB só leva as três Lite se os tamanhos reais forem os estimados.

## Passo a passo
1. **Obtenha os arquivos do lote**, de uma destas formas:
   - *Release do GitHub* (repositório público): baixe todos os ativos do release para uma pasta (`gh release download <versao> -D lote`). Eles incluem `manifesto.json`, `manifesto.json.minisig` e as partes `*.parte-NNN`. O gravador remonta as partes sozinho.
   - *Construção local em x86-64* (repositório privado ou lote próprio): `sudo lab/pendrive/construir-local.sh saida/ <versao>` e use `saida/lote`. Precisa de podman, squashfs-tools, rsync, 60 GB livres e internet.
2. **Baixe a chave pública minisign da Fundação** de um canal fora do release (ver "Cerimônia da chave").
3. **Simule** (padrão; não grava nada):
   ```sh
   lab/pendrive/preparar-pendrive.sh --pasta lote --chave-publica beta-pendrive.pub --dispositivo /dev/diskN
   ```
   macOS: veja o identificador com `diskutil list external physical`. Linux: `lsblk -o NAME,SIZE,TRAN,RM,MODEL`.
4. **Grave** repetindo o comando com `--executar`. O gravador mostra marca, tamanho e partições, e pede para você **digitar o identificador completo** (ex.: `/dev/disk4`). Pede a senha de administrador no momento da gravação (`sudo`).
5. **Cole a etiqueta** impressa no final (versão, hash curto do manifesto e as candidatas gravadas). Ela também fica em `ETIQUETA.txt` nas partições.
6. Entregue o pendrive com o [GUIA-DANILO.md](GUIA-DANILO.md).

Para baixar por URL em vez de usar uma pasta: `--url https://.../ --cache pasta-grande` (HTTPS obrigatório; cada parte é conferida por sha256 ao baixar). Pede espaço livre igual ao do lote.

### Travas do gravador
Só USB removível ou externo e disco inteiro. Recusa: o disco do sistema (dono de `/`, inclusive o disco físico do contêiner APFS), qualquer disco interno, volume montado em `/`, `/System` ou outro caminho do sistema, disco virtual, protegido contra gravação, de setor diferente de 512 bytes, menor que o necessário ou maior que 128 GiB (`--permitir-disco-grande`). Confere assinatura e sha256 **antes** de gravar e o hash de cada arquivo **depois**, remontando o pendrive e relendo. Grava o menu a partir do manifesto (uma entrada por candidata gravada) e confere que o `grub.cfg` gravado é igual ao gerado. No macOS recusa rodar como `root` sem digitar `ROOT-NO-MAC`. `--sem-assinatura`, `--entrada-padrao` e `--arg-extra` só valem com `--simular` ou `--alvo-arquivo` (arquivo de teste). Códigos de saída: 0 ok, 2 uso, 3 dispositivo recusado, 4 confirmação negada, 5 root no macOS, 6 arquivo ruim (inclui manifesto no esquema antigo `v1` ou sem os argumentos de isolamento), 7 falha na gravação.

Dependências: `python3`, `zstd`, `tar`, `minisign`, `curl` (com `--url`). macOS: `brew install minisign zstd` (instala no seu Mac; peça a quem administra). Linux: `dosfstools`, `parted` (`partprobe`), `util-linux`. Sem Windows (o gravador não roda lá); no Windows, use um Mac ou Linux.

## Construção (CI)
`.github/workflows/pendrive.yml`: **só manual** (`workflow_dispatch`, com a versão). Jobs: `preparar` (testes curtos e release rascunho), `esp` (extrai o shim e o GRUB assinados dos pacotes do Debian), `candidatas` (matriz 3 bases × Lite e Comum, 6 jobs em paralelo: constrói com podman, exporta, gera squashfs e **dá boot no QEMU com UEFI**, com Secure Boot na Debian), `montar` (manifesto, assinatura, publicação) e `imagem-8gb` (imagem de laboratório para pendrive de 8 GB, só no rascunho; ver abaixo). O release fica **rascunho** até alguém revisar (`publicar: true` publica no fim). Ações fixadas por SHA. Estimativas de tempo e custo: [ESTUDO.md](ESTUDO.md), seção 5.


## Imagem de disco para pendrive de 8 GB (LABORATÓRIO, SEM ASSINATURA)
> **Esta imagem não tem assinatura e nunca é produto.** O manifesto dela não passa pela chave da Fundação (a cerimônia ainda não aconteceu). Ela existe só para quem usa Windows e tem um pendrive de 8 GB. O gravador oficial (`preparar-pendrive.sh`) continua recusando manifesto sem assinatura em pendrive real.

- **O que é:** `beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz` (cerca de 1,5 GB) mais `.img.xz.sha256`. Ao descomprimir, são 7,0 GiB: `BETA-BOOT` (menu, `debian-lite` e `debian-comum`; padrão `debian-lite`) e `BETA-RES` (o que sobra, cerca de 5,3 GiB).
- **Como o testador grava:** Rufus em modo DD ou balenaEtcher (os dois leem `.xz`), depois de conferir o SHA-256 com `Get-FileHash`. Passo a passo: [lab/bancada-x86/GUIA-DANILO-8GB.md](../bancada-x86/GUIA-DANILO-8GB.md).
- **Onde sai:** o job `imagem-8gb` do `pendrive.yml` envia os dois arquivos ao release **rascunho** e acrescenta o aviso às notas. Com `publicar: true` o job não roda.
- **Gerar sem rodar o pipeline inteiro** (a partir de um release já criado; precisa de `gh`, `python3`, `zstd`, `xz`; no Linux, root; no macOS, `sudo` onde o gravador pedir):
  ```sh
  GH_REPO=fundacaobeta/distro-estacao-beta lab/pendrive/imagem-8gb.sh --versao pendrive-2026.12.17-8 --saida ./saida-imagem-8gb
  lab/pendrive/imagem-8gb.sh --pasta PASTA_COM_OS_ATIVOS --saida ./saida-imagem-8gb --simular   # so mostra o plano
  ```
  O script grava só em arquivo, nunca em dispositivo, e não apaga nada (se a imagem já existir, recusa).
- **Teste de boot:** `boot/teste-boot-imagem.sh IMAGEM.img debian-lite secureboot` (QEMU com OVMF, só em x86-64 com `qemu-system-x86` e `ovmf`).

**Repositório público ou privado** (decisão do dono pendente):
- *Público:* runners gratuitos, ativos no release. É o caminho previsto; o teste de boot em QEMU roda aqui.
- *Privado, plano Free:* 500 MB de artefatos e 2.000 min/mês. O workflow não passa ativos entre jobs; se ainda assim a cota apertar, use `construir-local.sh` numa máquina x86-64 e distribua a pasta `lote` por outro meio (pendrive, rede do laboratório).

### Cerimônia da chave minisign `[humano]`
O workflow assina **só quando** a variável `PENDRIVE_ASSINAR=true` e os segredos `MINISIGN_CHAVE_B64` e `MINISIGN_SENHA` existirem. Sem eles o manifesto sai sem assinatura (`SEM-ASSINATURA.txt`) e o gravador o recusa. Passos (ADR `gestao/assinatura-minisign-e-segredos-age`, ainda *Proposto*):
1. Duas pessoas, máquina offline: `minisign -G -p beta-pendrive.pub -s beta-pendrive.key` com senha forte. Se a versão gerar SLH-DSA por padrão, force Ed25519 como diz a ADR.
2. Guardar a chave privada em dois lugares (ADR) e **nunca** no repositório.
3. Publicar a chave pública em `lab/pendrive/chave-publica/beta-pendrive.pub` (commit assinado) e por um segundo canal, para quem grava conferir.
4. Criar os segredos: `base64 < beta-pendrive.key | gh secret set MINISIGN_CHAVE_B64` e `gh secret set MINISIGN_SENHA`; depois `gh variable set PENDRIVE_ASSINAR --body true`.
5. Rodar o workflow e conferir: `minisign -Vm manifesto.json -p beta-pendrive.pub`.

## O que roda dentro da candidata
- Menu no tty1 (`beta-bancada.service`): tudo, só o inventário e as medidas da candidata, políticas e rede, shell, ligar a rede de laboratório. Cancelar com Ctrl-C. Modo automático por parâmetro de boot (`beta.auto=inventario|tudo`), usado pelo CI.
- Módulos da bancada no kernel e no hardware **reais** da máquina: `01-inventario`, `02-politicas-sistema` e `03-rede`, mais o `modulos/11-candidata-nativa.sh` deste diretório. O 11 confere o isolamento (cada disco interno somente leitura e desmontado, sem swap), a raiz em RAM, os argumentos de kernel, `systemd`, `fapolicyd`, a camada comum, e mede tempo de boot, RAM ociosa, firmware faltando e Secure Boot. Substitui o antigo módulo que subia as candidatas em VM.
- Firmware não livre (Debian `non-free-firmware`, `linux-firmware` no Fedora e na Alma) e microcódigo entram **só nestas imagens de laboratório**; o manifesto marca `firmware_nao_livre: true`. A imagem de produto não os leva.
- Não incluídos: módulos 04 (Wazuh), 06 (Wine), 07 (agente em Rust), 08 (Chromium) e 09 (ArtCraft), que pedem rede, Docker ou compilador, e o 05, que constrói imagens. O 08 pode ser tentado pelo shell, depois de ligar a rede.
- Uma candidata bootc roda aqui como **raiz live**: `bootc upgrade` e `rollback` (R10) ficam com o módulo `05-imagens-bootc`, numa máquina com disco.
- **Secure Boot:** só o Debian passa pelo shim assinado do Debian. Fedora e Alma têm kernel assinado pela chave deles; o menu avisa "desligue o Secure Boot" nessas entradas. Encadear o shim de cada base (`chainloader`) é um passo posterior, descrito em `ESTUDO.md`.

## Arquivos
| Caminho | Para quê |
|---|---|
| `preparar-pendrive.sh` | gravador seguro (macOS e Linux) |
| `lib/dispositivo.py`, `lib/gpt.py`, `lib/manifesto.py` | travas de dispositivo, tabela GPT, manifesto `beta.pendrive/v2` (inclui o gerador do menu GRUB e os argumentos de kernel) |
| `esquema/beta.pendrive.v2.schema.json` | esquema do manifesto |
| `boot/gerar-esp.sh`, `boot/teste-boot.sh` | ESP (shim e GRUB assinados) e teste de boot de uma candidata em QEMU/UEFI (CI) |
| `imagens/gerar-candidata.sh` | constrói kernel, initramfs e raiz de uma candidata |
| `imagens/pendrive/` | camada do pendrive sobre as imagens da Beta: `Containerfile.debian`, `Containerfile.rpm` e `rootfs/` (isolamento, regra udev, serviços, menu) |
| `imagens/dividir.sh`, `montar-release.sh` | partes de menos de 2 GiB, manifesto e arquivos de apoio |
| `modulos/11-candidata-nativa.sh` | módulo da bancada (formato `beta.bancada/v1`) |
| `construir-local.sh` | alternativa ao CI |
| `testar.sh`, `testes/` | testes (`make test-lab` roda o `testar.sh`; `BETA_COM_DOCKER=1` inclui os contêineres: gravador, `boot-conteiner.sh`, `initramfs-conteiner.sh`) |
| `obsoleto/` | desenho antigo (live Debian, imagens qcow2 em VM, esquema `v1`), movido e não apagado |
| `ESTUDO.md`, `GUIA-DANILO.md`, `RESULTADOS-DO-MAC.md` | estudo, guia de quem testa, prova e lacunas |

Edição Comum das três bases: `estacao/imagens/<base>/Containerfile.comum` (Plasma + SDDM, mesma camada comum). `EDICAO=comum estacao/imagens/construir.sh <base>` constrói localmente. No pendrive a candidata sobe em modo texto (`multi-user.target`); a tela gráfica é conferida por uma pessoa (passo `[humano]` do módulo 11).
