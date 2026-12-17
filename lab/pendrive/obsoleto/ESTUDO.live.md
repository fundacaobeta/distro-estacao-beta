# Estudo: pendrive universal da bancada x86

Data: 2026-12-16. Escopo: spec `laboratorio/pendrives-de-teste`, ADR `laboratorio/pendrives-de-teste-bootaveis` (superada em parte: o pendrive agora é **universal**, um só, com live e as seis candidatas) e a issue #67 (leitura).

Marcação: **(medido aqui)** foi executado nesta sessão; **(fonte)** foi lido em fonte primária; **(não verificado)** não foi confirmado. Nada abaixo foi executado em x86-64: esta máquina é arm64.

## 1. Decisões do dono (16/12/2026) que moldam o desenho
Um pendrive universal (o dono tem de 32 e de 64 GB), Lite e Comum no primeiro lote, hardware do Danilo desconhecido. A conta GitHub da Fundação é do plano Free. Tornar o repositório público está pendente.

## 2. O que a pesquisa mudou no desenho proposto

| # | Proposta do brief | Resultado do estudo | Motivo |
|---|---|---|---|
| 1 | Imagens "comprimidas em zstd" | **qcow2 com clusters comprimidos em zstd** (`qemu-img convert -c -o compression_type=zstd`), um arquivo por candidata | O qcow2 comprimido é legível direto como imagem base do QEMU. O live cria um disco de escrita (`-b`) sobre ele sem descomprimir 20 GiB para lugar nenhum. Um `.raw.zst` exigiria descompressão completa antes do primeiro boot. O tamanho é parecido com o do `.raw.zst`. O formato aceita zstd por campo `compression_type` (fonte: especificação qcow2, https://www.qemu.org/docs/master/interop/qcow2.html). |
| 2 | Live via `live-build` ou `mkosi`, "escolha pelo estudo" | **live-build para o live; mkosi para a candidata Debian** | O live-build trata `--uefi-secure-boot enable` instalando `shim-signed` e `grub-efi-amd64-signed` e copiando o shim como `bootx64.efi` **(medido aqui: li `lb_binary_grub-efi` da versão 1:20250505+deb13u1 e `lb config` aceitou as opções)**. O mkosi 25.3 do Debian 13 instala o systemd-boot sem shim assinado por padrão, então não dá cadeia de Secure Boot do Debian sem trabalho extra **(não verificado)**. Para a candidata Debian o mkosi é a ferramenta certa porque a lista de pacotes vem do `Containerfile` por script, sem divergir. |
| 3 | Gravar a imagem do live no pendrive | **O live é uma partição FAT32 (arquivo), sem tabela de partições** | O live-build gera a árvore `binary/`. O `montar-fat.sh` a copia para uma imagem FAT32 com `mkfs.vfat` e `mcopy`, sem root e sem montar nada **(medido aqui, com `fsck.vfat`)**. A tabela GPT é escrita pelo gravador, por isso o tamanho das três partições varia com a capacidade do pendrive. |
| 4 | Particionar com as ferramentas do sistema | **Escritor GPT próprio em Python** (`lib/gpt.py`, 130 linhas) | O `gpt` do macOS exige root para criar e não permite testar em disco virtual sem senha **(medido aqui: "operation not permitted")**. O `sfdisk` não existe no macOS. O mesmo código roda em macOS e Linux, e o macOS e o `fdisk` leem o resultado **(medido aqui: `hdiutil attach` reconheceu as 3 partições)**. |
| 5 | Partição `BETA-RESULTADOS` com esse rótulo em exFAT | **Nome da partição GPT = `BETA-IMAGENS` e `BETA-RESULTADOS`; rótulo do exFAT = `BETA-IMG` e `BETA-RES`** | O exFAT limita o rótulo a 11 caracteres. O `newfs_exfat` do macOS recusou `BETA-IMAGENS` ("bad volume name") e aceitou `BETA-IMG` **(medido aqui)**. O live localiza as partições pelo nome GPT (`blkid PARTLABEL`). |
| 6 | Perfil 32 GB só com 3 imagens Lite | **Pela estimativa, as seis cabem em 32 GB** | Ver a tabela de capacidade. A conta usa tamanhos **estimados** (nenhuma imagem x86 foi construída). O gravador escolhe pelo tamanho real do manifesto, Lite primeiro, e grava só o que couber com a reserva de 4 GiB para resultados. |
| 7 | Artefatos entre jobs | **Cada job envia as partes direto ao release (rascunho); só os `.meta` (pequenos) viram artefato** | O plano Free tem 500 MB de armazenamento de artefatos, compartilhado com o GitHub Packages (fonte: https://docs.github.com/en/billing/concepts/product-billing/github-actions). Seis imagens de ~2 GB estourariam. Os ativos de release têm limite de **2 GiB por arquivo e nenhum limite de total** (fonte: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases). Se os ativos de um release **privado** contam na cota é **(não verificado)**. |
| 8 | Módulo 05 da bancada para as candidatas | **Módulo próprio `11-pendrive-candidatas.sh` para as imagens prontas** | O `05-imagens-bootc.sh` (outro agente) constrói as imagens, o disco e um registro local, e pede 20 GB e 60 a 120 min. No pendrive as imagens já vêm prontas e não há onde construir. O 11 faz boot, RAM ociosa, camada comum e `bootc status`. `bootc upgrade` e `rollback` ficam com o 05 (ver lacunas). |
| 9 | Credenciais descartáveis geradas no primeiro boot | **Chave SSH efêmera por boot, injetada por credencial do systemd via SMBIOS** | A imagem não leva chave nem senha. O live gera um par ed25519 a cada VM e passa a chave pública em `-smbios type=11,value=io.systemd.credential.binary:ssh.authorized_keys.root=...`. A credencial `ssh.authorized_keys.root` existe (fonte: https://systemd.io/CREDENTIALS/). A forma exata da opção `-smbios` **(não verificado nesta sessão)**. |
| 10 | Firmware | **Só o componente `main` do Debian (software livre) por padrão** | A regra 5 do brief exige componentes livres. Firmware de Wi-Fi e de várias placas de rede Realtek é não livre (`non-free-firmware`). Há `--firmware` em `live/construir.sh` para incluir. É pergunta ao dono. |

## 3. Como o pendrive funciona

```
pendrive (GPT)
 1  BETA-LIVE        FAT32, tipo ESP   shim assinado + grub assinado + kernel Debian 13 + squashfs xz com a bancada
 2  BETA-IMAGENS     exFAT, somente leitura no live   manifesto.json, .minisig, imagens/<id>.qcow2 (zstd), chave publica
 3  BETA-RESULTADOS  exFAT, leitura e escrita         bancada/<execucao>/*.jsonl (beta.bancada/v1), ETIQUETA.txt, .trabalho/
```
- **Boot:** UEFI x86-64, com Secure Boot ligado quando o firmware aceita as chaves da Microsoft (o shim do Debian é assinado por elas). Sem BIOS antiga (a spec exige UEFI).
- **Sem escrever nos discos internos:** todo dispositivo de bloco é marcado somente leitura no boot (`blockdev --setro`, exceto `BETA-RESULTADOS` e o disco do pendrive), partições que aparecem depois recebem a mesma marca por regra udev, não existe `fstab` de disco interno e o swap fica desligado. Limite: o nó do disco **inteiro** de um disco plugado depois do boot não é travado, só as partições. Prova que falta (CA2): hash de um disco simulado antes e depois, em QEMU x86 `[humano]`/CI.
- **Candidatas:** o módulo 11 cria, para cada imagem e cada tamanho de RAM, um disco qcow2 de escrita apoiado na imagem do pendrive, sobe `qemu-system-x86_64 -enable-kvm -m 2048|4096` com OVMF e rede `user` (NAT, sem ponte com a rede da máquina), e fala com a VM por SSH em `127.0.0.1`. O disco de escrita fica em `BETA-RESULTADOS/.trabalho` e é apagado no fim.
- **Rede:** desligada por padrão no live. A opção 5 do menu liga o DHCP por cabo depois de a pessoa digitar `LABORATORIO`, e fecha as conexões de entrada com `nftables`.

## 4. O que a VM com KVM prova e o que não prova
Prova (kernel x86 real, CPU real, com VT-x ou AMD-V): boot da imagem, systemd, RAM ociosa em 2 e 4 GB, `fapolicyd` e a camada comum rodando, `bootc status`, e, com `BETA_PENDRIVE_SECUREBOOT=1`, a cadeia assinada **da candidata** sob o OVMF com as chaves da Microsoft.
**Não prova:** o Secure Boot do firmware da máquina do Danilo (a VM usa o OVMF); drivers e GPU nativos (a VM usa dispositivos virtio); o boot nativo da candidata (carregador e `initramfs` com o hardware real); desempenho de disco do hardware; suspensão e retomada; Wi-Fi.
**Boot nativo da candidata (passo posterior, opção separada):** converter a imagem para raw e gravá-la em **um segundo pendrive** ou disco externo, nunca no disco interno: `qemu-img convert -O raw imagens/<id>.qcow2 /dev/<segundo-pendrive>` (como root, com o alvo conferido pelo mesmo gravador). Pede 20 GiB de capacidade por imagem. **Não está automatizado** nem foi testado; a ordem recomendada é Danilo rodar primeiro o módulo 11 e só então decidir quais candidatas merecem boot nativo.

## 5. Custos e limites do CI (fontes)
- `ubuntu-latest` em repositório **público**: 4 vCPU, 16 GB de RAM, 14 GB de SSD, gratuito e sem limite de minutos. Em repositório **privado**: 2 vCPU, 8 GB, 14 GB (fonte: https://docs.github.com/en/actions/reference/runners/github-hosted-runners).
- Plano Free (privado): 500 MB de armazenamento de artefatos e **US$ 12 por mês** de uso incluído. Linux de 2 núcleos custa US$ 0,006 por minuto, o que dá **2.000 minutos por mês** (conta feita sobre a fonte: https://docs.github.com/en/billing/concepts/product-billing/github-actions).
- Release: até 1.000 ativos, **menos de 2 GiB cada**, sem limite de total e de banda (fonte: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases). O workflow divide em partes de 1.900 MiB.
- Os 14 GB do runner não bastam: o workflow libera ~25 GB removendo ferramentas que não usa e trabalha em `/mnt` **(não verificado: o espaço real livre em `/mnt` do runner)**.
- **Estimativa de tempo (sem medição):** imagem bootc ~40 a 60 min cada (construção do contêiner 10 a 20, `bootc-image-builder` 10 a 20, conversão 5, envio 5); Debian via mkosi ~25 a 40 min; live ~30 a 45 min. Quatro imagens bootc + duas Debian + live em paralelo: **~300 a 400 minutos de runner por lote, ~60 a 90 min de relógio**. Num repositório privado isso consome 15 a 20% da cota mensal por lote em runner de 2 núcleos (que é mais lento: o relógio sobe).
- **Estimativa de armazenamento por lote:** ~13 GB de ativos de release (ver tabela de capacidade). Artefatos: ~10 KB.
- **Pacote GHCR (alternativa):** público é gratuito; privado conta nos mesmos 500 MB. Não implementado: exigiria `oras` e um segundo caminho de verificação. Só vale se o release se mostrar ruim.

## 6. Alternativas descartadas
- **ISO híbrida do live-build + gravar com `dd`:** a ISO é só leitura e não deixa espaço para as partições de dados no mesmo pendrive sem reparticionar depois.
- **Ventoy:** é GPL-3.0 e resolve "várias imagens num pendrive", mas as candidatas bootc raw não são ISOs, o Secure Boot do Ventoy exige inscrever uma chave (MOK) na máquina de teste, e acrescenta um componente de terceiros sem mantenedor da Beta.
- **Uma imagem raw por pendrive:** é o desenho antigo da spec; exige 6 pendrives e o Danilo não os tem.
- **Subir as candidatas com `kexec` ou boot nativo a partir do live:** ficam fora (fere a regra de nunca tocar o disco interno e não é reversível sem reiniciar).
- **UKI assinada própria:** exigiria chave própria no Secure Boot, que a spec exclui.

## 7. Riscos e lacunas
1. **Nada x86 foi construído.** O live, as seis imagens, o `bootc-image-builder` e o teste de boot só rodam no CI ou em máquina x86. Os scripts foram verificados em sintaxe, lógica e componentes (ver `RESULTADOS-DO-MAC.md`).
2. **Alma em `linux/amd64/v2` no `podman build`:** o Containerfile da Lite diz que funciona; não foi confirmado com o podman 4.x do runner **(não verificado)**. Alternativa: `linux/amd64`.
3. **`bootc-image-builder` com a camada de teste:** o `--rootfs xfs`, o `minsize` de 20 GiB e o `--local` seguem o uso conhecido, mas a documentação mudou de lugar (o código agora está em `osbuild/image-builder`, `bootc-image-builder/`). A imagem está fixada por digest (`sha256:02251daf...`, de 16/12/2026).
4. **A cadeia do Secure Boot do pendrive** (shim + grub assinados do Debian lendo `/boot/grub/grub.cfg` da FAT) segue o que o live-build faz na ISO. O teste do CI (`live/teste-boot.sh`) exige `secureboot=1` no console e cobre isso sob o OVMF; a máquina real do Danilo é `[humano]`.
5. **Debian candidata sem Secure Boot:** o mkosi usa systemd-boot sem shim. A VM da candidata Debian não prova Secure Boot.
6. **Módulos 02 e 03 no live:** pedem "máquina descartável". O menu usa a confirmação `SIM-DESCARTAVEL-FISICA` só depois de a pessoa digitar `SIM` no aviso. O live vive na RAM, mas o módulo 02 altera `/etc` do live (não do disco).
7. **RAM do live:** o live sem `toram` ocupa ~1,5 GB de RAM de cache e a VM de 4 GB pede 4 GB livres; a máquina de teste precisa de pelo menos 8 GB para as duas rodadas de RAM, e de 4 GB só para o inventário e a candidata de 2 GB.
