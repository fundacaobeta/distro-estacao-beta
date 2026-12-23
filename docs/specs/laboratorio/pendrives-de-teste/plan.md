# Plano — laboratorio/pendrives-de-teste

## 1. Arquitetura
Detalhes e provas em `lab/pendrive/ESTUDO.md`. Resumo:
- **Layout do pendrive (GPT):** `BETA-BOOT` (FAT32, tipo ESP) e `BETA-RES` (FAT32). `BETA-BOOT` leva `EFI/BOOT/BOOTX64.EFI` (shim assinado do Debian), `grubx64.efi` (GRUB assinado), `EFI/debian/grub.cfg` (o menu) e `beta/<id>/{vmlinuz,initrd.img,raiz.squashfs}` por candidata. `BETA-RES` leva `bancada/<candidata>/<execucao>/*.jsonl`.
- **Boot direto, sem live:** cada entrada do menu carrega kernel e initramfs do FAT32. O initramfs monta o squashfs somente leitura e põe um overlay em tmpfs (RAM): `dmsquash-live` (`rd.live.overlay.overlayfs=1`) no Fedora e na Alma; `live-boot` só como mecanismo de raiz no Debian.
- **Candidata = imagem da Beta + camada do pendrive** (`lab/pendrive/imagens/pendrive/`): kernel e initramfs com raiz em RAM (a "raiz live" daqui não é o sistema live separado que a D8 exclui), firmware não livre, ferramentas e cópia da bancada, serviços `beta-isolar`, `beta-modo-pendrive`, `beta-bancada` (menu no tty1) e `beta-pronto`, regra udev `60-beta-isolamento.rules`, `fstab` vazio, `multi-user.target`.
- **Isolamento dos discos internos (R3), em camadas:** argumentos de kernel (`systemd.gpt_auto=0 rd.systemd.gpt_auto=0 fstab=no noresume systemd.mask=swap.target`, e `rd.lvm=0 rd.md=0 rd.luks=0 rd.multipath=0 rd.dm=0` nas bases RPM); initramfs sem LVM, RAID, LUKS, multipath e ostree; `blockdev --setro` em tudo que não é o pendrive (no boot e por regra udev); `UDISKS_IGNORE`; serviços de disco mascarados; módulo `11-candidata-nativa` confere.
- **Serviço de teste:** `beta-bancada.service` roda o menu, que chama `lab/bancada-x86/preparar.sh` e os módulos aplicáveis dentro da candidata. Resultado em `BETA-RES`. Modo automático por `beta.auto=` para o CI.
- **Manifesto `beta.pendrive/v2`:** lista o ESP e, por candidata, os três arquivos (nome, tamanho, sha256, partes), os argumentos de kernel e as marcas `secure_boot`, `firmware_nao_livre`, `bootc`, `arquitetura`. Assinado com minisign. Substitui o `v1`.
- **Gravador `preparar-pendrive.sh`:** trava de dispositivo (R7), confere assinatura e hash, gera o menu a partir do manifesto e das candidatas escolhidas, copia, remonta e confere cada hash.
- **Imagem de disco de 8 GB (R12):** `lab/pendrive/imagem-8gb.sh` baixa do release (ou lê de uma pasta) o manifesto, o ESP e as candidatas `debian-lite` e `debian-comum`, e chama o próprio `preparar-pendrive.sh --sem-assinatura --alvo-arquivo --tamanho-alvo-mib 7168 --ids debian-lite,debian-comum --entrada-padrao debian-lite`. Resultado: `BETA-BOOT` de 1761 MiB e `BETA-RES` de 5405 MiB (medido com o 8º build). A imagem é comprimida em `.xz` (um bloco, `-6`): o Rufus aceita `.xz` e `.zst` (extensões lidas no código-fonte do Rufus), e o balenaEtcher aceita `.xz`, então `.xz` é o formato comum mais antigo. O `.sha256` é `<hash>  <nome>`. Sem nenhum `rm`: a imagem bruta fica na pasta de saída.
- **Construção:** CI em runner x86-64 (`workflow_dispatch`): `esp`, `candidatas` (6 em paralelo, cada uma com teste de boot em QEMU/OVMF), `montar`. No Mac arm64 só se provam as peças sem x86.

Em diagrama (construção no CI e uso do pendrive):

```mermaid
flowchart TD
  WD["CI x86-64: workflow_dispatch"] --> ESP["Job esp"]
  WD --> CAN["Job candidatas: 6 em paralelo"]
  CAN --> QEMU["Teste de boot em QEMU com OVMF"]
  ESP --> MON["Job montar"]
  QEMU --> MON
  MON --> MAN["Manifesto beta.pendrive/v2 assinado com minisign"]
  MAN --> GRV["preparar-pendrive.sh: confere assinatura e hash"]
  GRV --> PEN["Pendrive: BETA-BOOT e BETA-RES"]
  PEN --> BOOT["Boot: shim, GRUB, kernel e raiz em RAM"]
  BOOT --> ISO["Isolamento dos discos internos"]
  ISO --> SRV["beta-bancada.service"]
  SRV --> RES["Resultado em BETA-RES: beta.bancada/v1"]
```

## 2. Componentes e licenças
| Peça | Candidato | Licença |
|---|---|---|
| Carregador | `shim-signed` e `grub-efi-amd64-signed` (Debian 13) | BSD-2-Clause / GPL-3.0-or-later |
| Raiz live | `dracut` (`dmsquash-live`), `live-boot` | GPL-2.0-or-later / GPL-3.0-or-later |
| Raiz comprimida | `squashfs-tools` (`xz`) | GPL-2.0-or-later |
| Construção | `podman` | Apache-2.0 |
| Boot de teste | QEMU com OVMF | GPL-2.0 / BSD-2-Clause-Patent |
| Assinatura | minisign | ISC |
| Compressão da imagem de 8 GB | `xz-utils` | 0BSD (liblzma) e GPL-2.0-or-later (ferramentas); **não verificado** na fonte |
| Gravação no Windows (fora do repositório) | Rufus (GPL-3.0, README do projeto); balenaEtcher (Apache-2.0, **não verificado**) | o testador os baixa; a Beta não os redistribui |
| Firmware não livre (só no laboratório) | `linux-firmware`, `firmware-linux-nonfree`, microcódigo | licenças de redistribuição próprias; **não verificado** caso a caso `[humano]` |

## 3. Contratos
- **`beta.bancada/v1`:** definido em `laboratorio/bancada-x86`. O pendrive só o consome.
- **`beta.pendrive/v2`:** definido aqui (manifesto do ESP e das candidatas). Esquema em `lab/pendrive/esquema/beta.pendrive.v2.schema.json`. O `v1` está em `lab/pendrive/obsoleto/esquema/` e nunca foi publicado.

## 4. Decisões
[laboratorio/pendrives-de-teste-bootaveis](../../../adr/laboratorio/pendrives-de-teste-bootaveis.md), [laboratorio/pendrive-manifesto-v2](../../../adr/laboratorio/pendrive-manifesto-v2.md) e [gestao/assinatura-minisign-e-segredos-age](../../../adr/gestao/assinatura-minisign-e-segredos-age.md).

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| O gravador escreve no disco errado | Só USB removível, recusa o disco do sistema, exige digitar o identificador e mostra marca e tamanho |
| O boot altera o disco da máquina de teste | Camadas de isolamento (seção 1), módulo que confere e teste de hash antes e depois (CA2) |
| Imagem adulterada | Manifesto assinado e verificação no gravador |
| Secure Boot só na base Debian | O menu avisa nas entradas Fedora e Alma. Encadear o shim de cada base fica como passo posterior |
| Squashfs maior que 4 GiB (limite do FAT32) | `gerar-candidata.sh` e o validador do manifesto recusam |
| `squashfs.ko` ausente no initramfs da Alma | A camada instala `kernel-modules` da versão do kernel e reprova a construção se faltar driver |
| Corrida do `RUN` da regra udev no hot plug | O `beta-isolar.service` cobre o que já existe no boot; o módulo 11 confere |
| Hardware do Danilo sem UEFI ou sem boot por USB | Descobrir na pergunta 1 antes de gravar |
| Imagens grandes demais para o CI ou o repositório | Partes de menos de 2 GiB em release; `construir-local.sh` como alternativa |
| Firmware não livre fora do laboratório | Só nas camadas do pendrive; o manifesto marca; a imagem de produto não muda |

## 6. Estratégia de teste
- **Mac e contêiner arm64 (feitos):** gravador contra dispositivos simulados e discos virtuais (macOS `hdiutil`, Linux `losetup`); `grub-script-check`; `udevadm verify`; isolamento com `blockdev --setro` em loops; overlay sobre squashfs em FAT32; receita do initramfs em Fedora, Alma e Debian.
- **CI x86 (`boot/teste-boot.sh`):** QEMU com OVMF e um pendrive virtual gravado pelo gravador; Debian com Secure Boot; espera `BETA-PENDRIVE-PRONTO` com a raiz em overlay.
- **CI x86, imagem de 8 GB (`boot/teste-boot-imagem.sh`, job `imagem-8gb`):** gera a imagem pelo `imagem-8gb.sh`, confere o `.sha256`, descomprime o `.xz` final, compara com a imagem gravada e dá boot nela em QEMU com Secure Boot (entrada padrão `debian-lite`). A entrada `debian-comum` do menu final não é iniciada nesse teste (as duas deram boot separadas no 8º build, com os mesmos arquivos).
- **Mac:** `testes/imagem-8gb.sh` (chamado por `testar.sh`): recusas, simulação e, no macOS, a imagem inteira com um lote de mentira (GPT, `.xz`, `.sha256`, volta byte a byte). Em 17/12/2026, também com o lote real do 8º build: 7,0 GiB, `.xz` de 1.556.021.880 bytes.
- **Máquina real `[humano]`:** CA6, e a gravação da imagem com o Rufus e o balenaEtcher em Windows.
