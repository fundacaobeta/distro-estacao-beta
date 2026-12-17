# O que foi provado no Mac (arm64) e em contêiner, e o que falta

Data: 2026-12-17. Desenho: boot direto, sem live (D8). As provas do desenho antigo (live Debian + imagens qcow2) estão em [obsoleto/RESULTADOS-DO-MAC.live.md](obsoleto/RESULTADOS-DO-MAC.live.md); as do gravador, do GPT e das travas continuam valendo e foram refeitas abaixo.

Convenção: **provado** = comando rodado nesta sessão e resultado visto; **só escrito** = código sem execução; `[humano]` = exige pessoa ou máquina x86 real.

## Provado
| O quê | Como | Resultado |
|---|---|---|
| Testes curtos da área | `sh lab/pendrive/testar.sh` (Mac) | `pendrive: ok` (sintaxe, esquema v2, camada, regra udev quando há `udevadm`, módulo 11 pulando fora de candidata, JSONL válido, workflow só `workflow_dispatch`, gravação em disco virtual com `hdiutil`) |
| Gravador, 43 verificações | `testes/gravador.sh` (Mac) e `testes/gravador-conteiner.sh` (Debian 13 arm64, 48 verificações, com minisign) | todas ok: recusas (disco interno, do sistema, virtual, protegido, setor 4K, pequeno, enorme), identificador digitado, hash errado, parte adulterada, arquivo ausente, manifesto no esquema `v1`, manifesto sem os argumentos de isolamento, assinatura inválida, gravação e releitura |
| Gravação real em disco virtual | macOS: `hdiutil` + `newfs_msdos`; Linux: `losetup` + `mkfs.vfat` | GPT com `BETA-BOOT` (ESP, FAT32) e `BETA-RES` (FAT32), 9 arquivos de 3 candidatas conferidos por sha256 depois de remontar, menu igual ao gerado |
| ESP com pacotes reais | `testes/boot-conteiner.sh`, parte A | `shim-signed 1.51~1+deb13u1`, `grub-efi-amd64-signed 1+2.12+9+deb13u4`: `BOOTX64.EFI` e `grubx64.efi` são executáveis EFI PE32+ x86-64 |
| Layout no disco virtual | parte B | rótulos FAT, tipo GPT de ESP (`c12a7328-...`), `fsck.vfat` limpo, `fdisk` vê "EFI System", `EFI/`, `beta/<id>/` e `bancada/` presentes |
| Menu GRUB | parte C: `grub-script-check` 2.12 | passa no menu gravado e nos menus das 6 candidatas, com e sem `--padrao`/`--extra`; `--extra "x; reboot"` é recusado |
| Regra udev | parte D: `udevadm verify` (systemd 257) | sucesso |
| Isolamento no kernel | parte E: loops com `blockdev --setro` | disco interno de mentira somente leitura, `dd` recusado, hash igual; pendrive gravável; disco "plugado depois" marcado por `--um` |
| Raiz em overlay na RAM | parte F: squashfs em FAT32 só leitura + overlay em tmpfs | escrita e remoção na raiz, camada de baixo intacta, hash do pendrive igual antes e depois |
| Receita do initramfs | `testes/initramfs-conteiner.sh` (Fedora 43, Alma 10, Debian 13, kernel e ferramentas reais, arm64) | `dmsquash-live` ou `live-boot` presentes, sem LVM/RAID/LUKS/multipath/ostree, drivers `vfat`, `squashfs`, `overlay`, `loop`, `usb-storage`; os parâmetros `rd.live.*` e `live-media` são tratados |
| Módulo 11 | contêiner Debian 13 com id de candidata de mentira | JSONL válido; reprova o que não está isolado (como deve) |
| Workflow | `python3-yaml` em contêiner | 4 jobs (`preparar`, `esp`, `candidatas`, `montar`), só `workflow_dispatch` |

## Achados que mudaram o desenho
- Alma 10: `squashfs.ko` e `exfat.ko` estão em `kernel-modules`, não em `kernel-core`. A camada RPM instala `kernel-modules(-core)` da versão do kernel da imagem e reprova se faltar o driver.
- `dracut --omit crypt` sozinho dá erro por causa de `systemd-cryptsetup`; a lista de `--omit` inclui os módulos `systemd-*setup`.
- Os pacotes `shim-signed` e `grub-efi-amd64-signed` não trazem `mmx64`/`fbx64`: eles vêm de `shim-helpers-amd64-signed`. Só o `mmx64` entra no ESP; o `fbx64` causou laço de reinício no QEMU do CI (17/12/2026) e foi retirado.
- Um teste que falha no meio pode deixar um loop preso no kernel do Docker Desktop, que é compartilhado. O teste agora só desanexa os loops que ele mesmo criou.

## Não provado
| O quê | Por quê | Quem |
|---|---|---|
| Construção das 6 candidatas (`podman build`, camada, `mksquashfs`) e tamanhos reais | precisa de x86-64; o Mac só emula | CI (repositório público) ou `construir-local.sh` em x86 |
| Boot UEFI de cada candidata e Secure Boot do Debian | precisa de QEMU+OVMF x86 ou máquina real | `boot/teste-boot.sh` no CI; CA6 `[humano]` |
| `live-boot` e `dracut` no kernel x86 de verdade (inclusive `selinux=0` nas bootc) | idem | CI e `[humano]` |
| CA2 em x86: hash de um disco interno simulado antes e depois do boot | idem | CI (QEMU com um segundo disco) e máquina real |
| Hardware do Danilo (drivers, Wi-Fi, GPU), BitLocker | desconhecido | `[humano]` |
| Gravar em USB real no macOS (`dd` em `/dev/rdiskN` com `sudo`) | pede senha de administrador | `[humano]` |
| Assinatura minisign no CI | não há chave | `[humano]` (cerimônia) |

## Contêineres e imagens Docker
Todos os contêineres rodaram com `--rm` e nomes `beta-pendrive-*`; nenhum volume foi criado. Nenhum `prune`, `rmi` ou `rm` foi executado. Imagens baixadas por este trabalho e **ainda presentes**: `fedora:43` e `almalinux:10`. `debian:13` é compartilhada e não é minha.
