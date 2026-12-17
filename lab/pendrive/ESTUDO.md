# Estudo: pendrive universal da bancada x86, com boot direto

Data: 2026-12-17. Escopo: spec `laboratorio/pendrives-de-teste`, ADR `laboratorio/pendrives-de-teste-bootaveis` e a decisão D8 do dono ("pendrive não tem live"). O estudo anterior (live Debian + imagens qcow2 em VM) está em [obsoleto/ESTUDO.live.md](obsoleto/ESTUDO.live.md).

Marcação: **(medido aqui)** foi executado nesta sessão, em contêiner arm64 ou no Mac; **(fonte)** foi lido em fonte primária ou no código do pacote; **(não verificado)** não foi confirmado. **Nada abaixo foi executado em x86-64 nem em firmware UEFI real:** esta máquina é arm64.

## 1. O que a D8 pede
Cada candidata (Debian 13, Fedora bootc, AlmaLinux 10 Atomic x86-64-v2, em Lite e Comum) dá boot **direto** do pendrive por um menu UEFI único. Nada monta nem grava em disco interno: a raiz fica na RAM (overlay) ou no próprio pendrive. A bancada roda dentro de cada candidata e grava em `BETA-RES`. Firmware não livre entra só nas imagens de laboratório.

## 2. Desenho escolhido

```
pendrive (GPT)
 1  BETA-BOOT  FAT32, tipo ESP   EFI/BOOT/BOOTX64.EFI (shim assinado), grubx64.efi (GRUB assinado), EFI/debian/grub.cfg (menu)
                                 beta/<id>/vmlinuz, initrd.img, raiz.squashfs   (6 candidatas)   beta/manifesto.json(.minisig)
 2  BETA-RES   FAT32             bancada/<candidata>/<execucao>/*.jsonl (beta.bancada/v1), ETIQUETA.txt
```
Um ESP, um GRUB, um `grub.cfg` gerado a partir do manifesto, uma entrada por candidata. Cada entrada carrega kernel e initramfs do FAT32; o initramfs monta o `raiz.squashfs` somente leitura e põe um overlay em tmpfs (RAM) por cima.

### 2.1 Alternativas comparadas

| Opção | Resultado | Motivo |
|---|---|---|
| **A. ESP único, GRUB do Debian, kernel + initramfs + squashfs por candidata (escolhida)** | Um menu, um mecanismo de gravação (copiar arquivos), uma lógica de teste. Secure Boot só na base Debian. | Mais simples de gravar, de verificar (sha256 de cada arquivo) e de testar (`grub-script-check`, loop, overlay). O menu é texto gerado: dá para testá-lo sem x86. |
| B. Encadear o shim e o GRUB de cada base (`chainloader`) | Secure Boot nas três bases, com a cadeia da própria distro. | Exige extrair `shim` e `grub` de cada imagem (em `bootupd` nas bootc: **(não verificado)**), um `grub.cfg` por base e confiar que o GRUB do Debian encadeia shims da Microsoft sob Secure Boot. Mais peças sem como testar aqui. Fica como passo posterior se o Secure Boot das bases RPM virar critério da decisão da base. |
| C. ISO live de cada base (`bootc-image-builder`/`image-builder` com `rd.live`) | Um arquivo por candidata. | `bootc-image-builder --type iso` gera um **instalador** (Anaconda) que grava em disco, o oposto da D8. Um ISO live de bootc **(não verificado)** e iria pesar uma ferramenta nova. Construir o initramfs nós mesmos com o `dracut` da própria imagem é um comando e foi provado (seção 4). |
| D. Disco raw/qcow2 gravado inteiro por candidata | Boot nativo "de verdade" com a imagem de produção. | Um pendrive por candidata, ou reparticionar a cada troca. Nas bootc, o boot do raw usa ostree/composefs e `/etc` persistente em disco, o contrário de "só RAM". |
| E. Squashfs vs. EROFS | Squashfs. | O `dmsquash-live` e o `live-boot` tratam squashfs há anos; EROFS depende da versão do dracut e do kernel **(não verificado)**. Compressão `xz` (kernel Alma 10 e Fedora 43 têm `SQUASHFS_XZ`, medido). Troca possível depois, sem mudar o desenho. |
| F. Raiz no próprio pendrive (ext4/overlay em partição) | Mais RAM livre. | Escreve no pendrive a cada boot e desgasta a mídia. A RAM de 4 GB mínimo da máquina de teste comporta o overlay; resultados vão só a `BETA-RES`. |

### 2.2 Por que FAT32 nas duas partições
O ESP **tem** de ser FAT. Para `BETA-RES`, FAT32 é lido por todo kernel (sem módulo extra no initramfs), por Windows e macOS. O exFAT existe no Alma 10, mas só no pacote `kernel-modules` **(medido aqui: `exfat.ko` está em `kernel-modules`, não em `kernel-core`)**, e a imagem bootc pode não trazê-lo. O limite de 4 GiB por arquivo vale para um squashfs de 2 a 3 GB; o validador e `gerar-candidata.sh` recusam o que passar. `BETA-RES` guarda JSONL de KB, então o limite não pesa.

### 2.3 Como a raiz sobe, por base
- **Debian:** `live-boot` só como mecanismo de raiz (`boot=live live-media=/dev/disk/by-label/BETA-BOOT live-media-path=/beta/<id> nopersistence`). Instalado antes do kernel, para o initramfs já nascer com ele. **(medido aqui, arm64)**: o `initrd` gerado leva `scripts/live`, `lib/live/boot`, os módulos `vfat`, `squashfs`, `overlay`, `loop`, `usb-storage`, e trata `live-media` e `nopersistence`.
- **Fedora bootc e Alma Atomic:** `dracut --add dmsquash-live` com `--no-hostonly`, sobre o kernel da própria imagem, e `root=live:LABEL=BETA-BOOT rd.live.dir=beta/<id> rd.live.squashimg=raiz.squashfs rd.live.overlay.overlayfs=1`. **(medido aqui, arm64)**: Fedora 43 e Alma 10 geraram o initramfs, com `dmsquash-live`, sem `lvm`, `mdraid`, `crypt`, `multipath`, `dmraid`, `nfs`, `ostree` nem `bootc`, e o script do `dmsquash-live` trata `rd.live.image`, `rd.live.overlay.overlayfs`, `rd.live.dir` e `rd.live.squashimg`. O `overlayfs=1` deixa o squashfs conter a árvore da raiz direto (sem `rootfs.img` dentro).
- **Achado que mudou o Containerfile:** no Alma 10 o `squashfs.ko` está em `kernel-modules`, não em `kernel-core` **(medido aqui)**. A imagem bootc pode trazer só o core. A camada instala `kernel-modules-core` e `kernel-modules` da **mesma versão** do kernel da imagem e reprova a construção se `squashfs`, `overlay`, `vfat` ou `loop` faltar no initramfs e no kernel.
- **bootc como raiz live:** a imagem sai do contêiner (`podman export`), não do disco. Perde-se `bootc status`, `upgrade` e `rollback` (R10 fica com o módulo `05-imagens-bootc`). Os serviços de atualização bootc (`bootc-fetch-apply-updates`, `bootloader-update`, `ostree-remount`) ficam mascarados. SELinux vai em `selinux=0` porque o `podman export` não preserva os rótulos **(não verificado o efeito em x86; o CI mostra)**.

### 2.4 Não tocar nos discos internos: camadas
1. **GPT e initramfs:** `systemd.gpt_auto=0` e `rd.systemd.gpt_auto=0` (nada de montagem automática por tipo de partição), `fstab=no` e `/etc/fstab` vazio, `noresume` (sem retomada de hibernação em swap de disco), `systemd.mask=swap.target`, e nas bases RPM `rd.lvm=0 rd.md=0 rd.luks=0 rd.multipath=0 rd.dm=0`. O initramfs nem inclui LVM, RAID, LUKS, multipath nem ostree.
2. **Kernel:** `beta-isolar` (no boot e por regra udev) executa `blockdev --setro` em tudo que não é o disco do pendrive (o que tem a partição `BETA-BOOT`). **(medido aqui, contêiner)** num "disco interno" de mentira (loop com ext4): `dd` recusado, montagem rw sem efeito, hash do arquivo-disco igual antes e depois; o loop do pendrive continuou gravável e `BETA-RES` aceitou escrita; um loop criado depois foi marcado pelo caminho `--um` usado pela regra udev.
3. **Usuário e serviços:** a regra `60-beta-isolamento.rules` põe `UDISKS_IGNORE=1`, `UDISKS_AUTO=0` nos blocos que não são `BETA-*`. `udevadm verify` a aceitou **(medido aqui)**. `udisks2`, `lvm2-monitor`, `lvm2-lvmpolld`, `mdmonitor`, `multipathd` e `dm-event` ficam mascarados na imagem.
4. **Conferência no boot:** o módulo `11-candidata-nativa` verifica cada item acima e marca `falha` se qualquer disco interno estiver gravável, montado ou com swap. **(medido aqui)** numa VM sem o isolamento ele reprovou os discos e passou no resto.

Limites: a regra udev não protege o instante entre o disco aparecer e o `RUN` rodar (corrida curta); o disco inteiro de um disco plugado depois depende do `--um`; nada disso foi exercitado com um kernel x86 real. **A prova de CA2 em x86 (hash de um disco interno simulado antes e depois, em QEMU) é do CI, no passo de boot** `[humano]` **para a máquina física.**

## 3. O que mudou em relação ao desenho anterior
- Saíram: o live Debian (`live-build`), as imagens qcow2, o `bootc-image-builder`, o `mkosi`, o módulo que subia VMs (`11-pendrive-candidatas`), a chave SSH efêmera e o KVM. Foram **movidos** para `obsoleto/` (lista no relatório).
- Entraram: `boot/gerar-esp.sh`, `imagens/gerar-candidata.sh`, `imagens/pendrive/` (camada + isolamento), `modulos/11-candidata-nativa.sh`, manifesto `beta.pendrive/v2`, gerador do menu.
- A medida de "RAM ociosa em 2 e 4 GB" agora é a RAM ociosa **real** da candidata na máquina de teste. Para comparar 2 GB e 4 GB, use máquinas com essa RAM (ou `mem=2G` no kernel, via `--arg-extra`, só em teste) `[humano]`.

## 4. O que foi provado e o que não foi

| Prova | Onde | Resultado |
|---|---|---|
| ESP: shim e GRUB assinados do Debian 13 extraídos dos pacotes amd64, executáveis PE EFI x86-64 | contêiner arm64 | **(medido)** `testes/boot-conteiner.sh` A |
| Layout GPT + BETA-BOOT (FAT32, tipo ESP) + BETA-RES (FAT32) em disco virtual; `fsck.vfat`; rótulos; arquivos; hash de cada arquivo | contêiner Linux (losetup) e macOS (hdiutil) | **(medido)** B; `testes/gravador.sh` |
| `grub-script-check` no menu gravado e nos menus das 6 candidatas, com e sem opções de teste | contêiner | **(medido)** C |
| `udevadm verify` da regra de isolamento | contêiner | **(medido)** D |
| Disco interno simulado: somente leitura no kernel, hash igual | contêiner privilegiado | **(medido)** E |
| Overlay: squashfs no FAT32 só leitura + tmpfs; a camada de baixo e o pendrive não mudam | contêiner privilegiado | **(medido)** F |
| Receita do initramfs (Fedora 43, Alma 10, Debian 13) | contêiner arm64, kernel real da família | **(medido)** `testes/initramfs-conteiner.sh` |
| Módulo 11 gera JSONL `beta.bancada/v1` válido | contêiner | **(medido)** |
| Boot UEFI real, Secure Boot, `dracut`/`live-boot` no kernel x86, drivers, GPU, Wi-Fi | x86 | **não feito.** CI (`boot/teste-boot.sh`, QEMU+OVMF) depois que o repositório for público; máquina física `[humano]` (CA6) |
| Construir as 6 candidatas (`podman build`, `mksquashfs`) e os tamanhos reais | x86 | **não feito** (nenhuma imagem x86 foi construída aqui) |

## 5. Custos e limites do CI (fontes)
Iguais aos do estudo anterior, com um ajuste: não há mais `bootc-image-builder` nem `mkosi`, só `podman build`, `podman export` e `mksquashfs`, o que reduz um passo pesado por candidata.
- `ubuntu-latest` em repositório **público**: 4 vCPU, 16 GB, 14 GB de SSD, gratuito e sem limite de minutos. Privado: 2 vCPU, 8 GB (fonte: https://docs.github.com/en/actions/reference/runners/github-hosted-runners).
- Plano Free (privado): 500 MB de artefatos e US$ 12 por mês de uso incluído (2.000 min de Linux de 2 núcleos) (fonte: https://docs.github.com/en/billing/concepts/product-billing/github-actions).
- Release: até 1.000 ativos, menos de 2 GiB cada, sem limite de total (fonte: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases). O workflow divide em partes de 1.900 MiB; cada arquivo remontado tem de ter menos de 4 GiB (FAT32).
- Os 14 GB do runner não bastam para construir e exportar: o workflow libera ~25 GB e trabalha em `/mnt` **(não verificado: o espaço real livre em `/mnt`)**.
- **Estimativa de tempo (sem medição):** 20 a 40 min por candidata (construção da imagem 10 a 20, camada e initramfs 5, `mksquashfs xz` 5 a 10, teste de boot em QEMU 3 a 15 com KVM). Seis em paralelo: ~60 a 90 min de relógio.
- O teste de boot em QEMU usa KVM se o runner o oferecer; sem ele, TCG, bem mais lento (limite de 25 min por padrão **(não verificado)**).

## 6. Riscos e lacunas
1. **Nada x86 foi construído nem bootado.** Os scripts de construção e de teste de boot foram verificados em sintaxe e nas peças (seção 4), não ponta a ponta.
2. **GRUB assinado do Debian lê `EFI/debian/grub.cfg`** (prefixo embutido `/EFI/debian`, visto nas strings do binário **(medido aqui)**). O ESP grava o mesmo menu também em `EFI/BOOT/grub.cfg`. Se o firmware real procurar em outro lugar, o CI de boot (QEMU) é quem pega.
3. **Secure Boot:** só o Debian. Fedora e Alma precisam do Secure Boot desligado (o menu avisa). O kernel do Debian sob Secure Boot entra em *lockdown*; `blockdev --setro` funciona nele, mas o efeito sobre as ferramentas da bancada (`dmidecode`, `msr`) **(não verificado)**.
4. **Alma em `linux/amd64/v2`** no `podman build`: o Containerfile da Lite diz que funciona; não confirmado com o podman do runner **(não verificado)**.
5. **Pacotes opcionais** (`stress-ng`, `memtester`, `cpuid`, `dnsdist`) podem não existir no Alma sem EPEL; a camada RPM os instala em laço e só avisa se faltarem. Os módulos da bancada que dependem deles marcam `pulado`.
6. **Módulos 02 e 03** pedem "máquina descartável". A confirmação `SIM-DESCARTAVEL-FISICA` só é dada depois de a pessoa digitar `SIM` no aviso do menu. Eles alteram `/etc` do overlay em RAM, nunca de disco.
7. **RAM:** a raiz e o overlay ficam na RAM. A máquina precisa de pelo menos 4 GB (a medida de "RAM ociosa" mostra o quanto a candidata ocupa) **(não medido)**.
8. **Firmware não livre:** vale só para estas imagens. A camada Debian ativa `non-free-firmware` e instala `firmware-linux-nonfree` e microcódigo; o manifesto registra `firmware_nao_livre: true`. Confirmar a licença de redistribuição dos blobs caso o release seja público `[humano]`.
9. **Pacote `shim-signed`/`grub-efi-amd64-signed` fixados por versão?** Não: o `gerar-esp.sh` pega a versão corrente do Debian 13 e a registra em `esp.origem` no manifesto.

## Imagem de disco para pendrive de 8 GB (17/12/2026)
- **Por quê:** o testador usa Windows, e o gravador só roda em Linux e macOS e recusa manifesto sem assinatura. A saída é uma imagem pronta, feita pelo próprio gravador em modo laboratório (`--alvo-arquivo --sem-assinatura`), para o Rufus (modo DD) ou o balenaEtcher.
- **Formato:** `.xz`. Fonte: `src/rufus.c` do Rufus (branch `master`, lido em 17/12/2026) lista `*.xz` e `*.zst` entre as extensões abertas, e `src/bled/bled.h` traz `BLED_COMPRESSION_XZ` e `BLED_COMPRESSION_ZSTD`. O balenaEtcher: `.xz` aceito segundo o conhecimento do autor, **não verificado** na fonte. Escolhido `.xz` por ser o formato mais antigo nos dois. Compressão com `xz -6 -T1` (um bloco, o formato mais simples para descompressores embutidos).
- **Tamanho:** 7168 MiB (7,0 GiB). Pendrives de "8 GB" rendem de 7,2 a 7,5 GiB (afirmação do coordenador; **não medida** aqui). Se o Rufus achar a imagem maior que o pendrive, o guia manda usar a opção B.
- **Medido no Mac (lote real do 8º build):** `BETA-BOOT` 1761 MiB, `BETA-RES` 5405 MiB, `.xz` de 1.556.021.880 bytes (menor que 2 GiB, cabe como ativo de release), sha256 do `.xz` `a9ea7d22af5c36a8df21f201e5c57c064ed70789d867367b9cb9985462f7b2c4` e da imagem `a7d479a5774d4fdc7394a0ea64f22e3a2bbb1fce0a84dec47c5d05b8074cbc7a`. O `.xz` descomprimido tem o mesmo sha256 da imagem gravada. Tempo total no Mac: 6 min (gravação via `hdiutil` e `xz` sem paralelismo).
- **Não verificado:** o Rufus e o balenaEtcher lendo este `.xz` em Windows (`[humano]`); o boot da imagem em QEMU (só roda no job `imagem-8gb`, em x86); o boot da entrada `debian-comum` a partir da imagem final; o Windows listando `BETA-RES` num pendrive real.
- **Release rascunho:** só quem tem acesso de escrita ao repositório enxerga um rascunho. O testador recebe o arquivo por link entregue pelo coordenador.
