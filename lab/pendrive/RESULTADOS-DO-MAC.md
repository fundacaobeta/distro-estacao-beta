# O que foi provado no Mac (arm64) e o que só está escrito

Máquina: macOS arm64, `bash` 3.2 do sistema, Docker Desktop arm64. Data: 2026-12-16. Nada foi construído nem executado em x86-64. Nenhum dispositivo real foi gravado.

## Provado (comando e resultado)
| Item | Comando | Resultado |
|---|---|---|
| Gravador: recusas e confirmação | `bash testes/gravador.sh` (macOS) | 45 verificações ok: dispositivo simulado válido; identificador errado ou vazio (rc 4); recusa de disco interno, do sistema (montado em `/`), com volume em `/System/Volumes/Data`, pequeno demais, grande demais, partição em vez de disco, virtual, não removível, protegido, setor de 4096 (rc 3); `--executar` com dispositivo simulado (rc 2); `--sem-assinatura` com `--executar` (rc 2); `--url` sem https (rc 2) |
| Gravador: hash e manifesto | idem | arquivo adulterado, parte adulterada, arquivo ausente e manifesto fora do esquema: rc 6, nada gravado |
| Gravador contra o Mac real, só leitura | idem | `/dev/disk0` (SSD interno) e `/dev/disk3` (dono do `/`) recusados (rc 3) |
| Gravação completa e verificação num **disco virtual** do macOS | `preparar-pendrive.sh --alvo-arquivo ... --executar` (hdiutil, sem sudo) | GPT com 3 partições reconhecida pelo macOS, `newfs_exfat`, montagem, cópia, remontagem e sha256 de cada arquivo ok, inclusive uma imagem remontada de 2 partes |
| Gravador no **Linux** (Debian 13 arm64 em contêiner privilegiado: `losetup`, `mount -t exfat`, `mkfs.exfat`, minisign) | `sh testes/gravador-conteiner.sh` | 46 verificações ok, inclusive assinatura: manifesto alterado depois de assinado, sem assinatura e assinado por outra chave são recusados (rc 6); gravação em disco loop e verificação ok |
| Travas lendo o disco real (`info`/`avaliar`) | `python3 lib/dispositivo.py avaliar /dev/disk0 --minimo 1` | rc 3 com 5 motivos (sistema, interno, não USB, não removível, setor 4096) |
| Escritor GPT | `lib/gpt.py` + `hdiutil attach` | o macOS leu 3 partições (`EFI`, `Microsoft Basic Data` ×2); CRC e cópia de reserva conferidos por `gpt.py mostrar` |
| Manifesto `beta.pendrive/v1`: gerar, validar, partes, tabela de capacidade | `lib/manifesto.py`, `imagens/montar-release.sh`, `imagens/dividir.sh` | manifesto válido, remontagem de partes idêntica (`cmp`), `REMONTAR.txt` e `CAPACIDADE.md` gerados |
| Partição FAT32 do live | `live/montar-fat.sh` em contêiner (mtools, dosfstools) | `fsck.vfat` ok; nomes longos preservados; `filesystem.squashfs` de 20 MB idêntico depois de copiar e ler |
| Opções do live-build | `sh testes/live-conteiner.sh` (parte 1, `lb config`) | aceitou as opções; `LB_UEFI_SECURE_BOOT=enable`, `LB_BOOTLOADERS=grub-efi`, `LB_IMAGE_TYPE=tar` |
| Pacotes do live em Debian 13 **amd64** | idem (parte 2, contêiner `linux/amd64`, `apt-get install -s`) | 264 pacotes resolvem, incluindo `grub-efi-amd64-signed` e `shim-signed`, sem erro |
| Lista de pacotes das imagens Comum | `apt-get install -s` (Debian), `dnf install --assumeno` (Fedora 43 e AlmaLinux 10 com EPEL e CRB) | Debian: 881 pacotes sem erro. Alma: 583 pacotes, 568 MB de download, 1,8 GB instalados, sem erro. Fedora: sem erro. (arm64; os nomes valem para x86-64) |
| Configuração do mkosi do Debian | `mkosi summary` em contêiner (mkosi 25.3) | a configuração gerada para Lite e Comum é aceita; a lista de pacotes sai do `Containerfile` |
| Módulo 11 sem KVM | `bash modulos/11-pendrive-candidatas.sh` | pula com motivo e gera JSONL válido em `beta.bancada/v1` (`validar_bancada.py --privacidade`) |
| Argumentos do QEMU das candidatas | `testar.sh` | contêm `-enable-kvm`, `-m 2048`, Secure Boot só quando pedido, `hostfwd`, disco de escrita virtio e a credencial SSH |
| Workflow | `actionlint`; `testar.sh` | sem erros; todas as ações fixadas por SHA; só `workflow_dispatch` e tag; assinatura desativada até `PENDRIVE_ASSINAR=true`; um teste de mutação confirmou que `testar.sh` falha com ação sem SHA e com `pull_request` |
| `estacao/imagens/testar.sh` | `sh estacao/imagens/testar.sh` | `imagens: ok` depois das mudanças (Containerfile.comum, `construir.sh` com `EDICAO`, `verificar-camada-comum` aceita `plasmashell`) |
| Tudo da área | `BETA_COM_DOCKER=1 sh lab/pendrive/testar.sh` e `sh ci/testar.sh lab` | `pendrive: ok` |

## Só escrito (não executado)
| Item | Por quê | Onde será provado |
|---|---|---|
| Construção do live (`lb build`) e a imagem FAT final | precisa de x86-64 (emulação amd64 levaria mais de 30 min e ~2 GB; fora do orçamento) | CI, job `live` |
| Boot UEFI com Secure Boot do live | idem | CI (`live/teste-boot.sh`, OVMF com chaves da Microsoft) e `[humano]` em 2 máquinas |
| `bootc-image-builder --type raw`, `podman build` das 6 imagens, `mkosi build` do Debian, qcow2 zstd | x86-64 e 10 a 20 GB de disco por imagem; orçamento Docker (4 GB) | CI, job `imagens` |
| Tamanhos reais das imagens | idem | `CAPACIDADE.md` do release |
| Edição Comum **construída** (Plasma) | só a resolução de pacotes foi provada; o build tem 1 a 3 GB e o `bootc container lint` | CI |
| Módulo 11 com KVM, boot das candidatas, RAM ociosa, camada comum na VM | sem KVM e sem as imagens | `[humano]` (máquina com VT-x) |
| Credencial SSH via SMBIOS (`io.systemd.credential.binary`) | depende da versão do systemd da imagem | primeira execução do módulo 11 |
| `beta-ro` (somente leitura) e udev em máquina real | precisa de disco interno real; CA2 pede hash antes e depois | `[humano]` ou CI com disco simulado em QEMU |
| Gravador num pendrive USB físico | proibido sem confirmação humana específica | `[humano]` |
| Gravador no macOS com `sudo` e USB real (`dd` em `/dev/rdiskN`) | precisa de senha de administrador | `[humano]` |
| Assinatura minisign no CI | não há chave | `[humano]` (cerimônia) |

## Contêineres e imagens Docker
Todos os contêineres rodaram com `--rm` e nomes `beta-pendrive-*`. Nenhum volume foi criado. As imagens que este trabalho baixou: `almalinux:10` (293 MB) e `fedora:43` (282 MB), removidas ao final; `debian:13` (396 MB) é compartilhada com outros agentes e foi mantida.
