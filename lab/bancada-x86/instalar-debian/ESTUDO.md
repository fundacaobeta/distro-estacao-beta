# ESTUDO: prova do aplicar-beta.sh numa VM Debian 13 x86-64 emulada

## Ambiente da prova
- Host: Mac arm64 com Docker Desktop (8 GB para o Docker). QEMU 100% emulado (`qemu-system-x86_64 -machine q35 -cpu max -accel tcg`), 4 vCPU, 2 a 3 GB de RAM, num contêiner `debian:13-slim`.
- Imagem: `debian-13-genericcloud-amd64-20261209-2687.qcow2` (cloud image oficial). O sha512 calculado é igual ao de `https://cloud.debian.org/images/cloud/trixie/20261209-2687/SHA512SUMS` (`5edd7292735159fc…`). A pasta `latest/` já apontava para outra compilação (`20261217-2695`), por isso a conferência usa a pasta datada.
- A cloud image não tem Xfce. Na VM 1 (`beta-instdeb-vm`) o Xfce foi instalado à mão (`xorg lightdm xfce4-session xfwm4 xfce4-panel xfdesktop4 xfce4-settings thunar xfce4-terminal`) para o verificador achar a pasta `desktop-xfce`. Na VM 2 (`beta-instdeb-vm2`) não foi instalado, e a única falha esperada do verificador é `desktop`.
- Artefatos em `/tmp/beta-instdeb/` (fora do repositório): imagem base, discos de sobreposição, chave SSH de laboratório, logs.

## O que foi provado (comando e resultado)
Todas as provas vêm de `vm/provas.sh` (VM 1, edição `lite`, `--assumir-sim`) e de `vm/estado.sh` (VM 2).

| Pedido | Resultado |
|---|---|
| Pacotes instalam | `chromium chromium-sandbox fapolicyd usbguard sssd-dbus pcscd libccid opensc fonts-*` instalados pelo `apt` (log em `registro.log`: "pacotes novos"). |
| Políticas aplicam | Arquivos de Chromium, polkit, USBGuard, fapolicyd, sysctl, sudoers e perfil dconf gravados; `visudo -cf` válido; fapolicyd com `permissive = 1` e `trust = debdb`. |
| Verificador passa | Com Xfce: todas as linhas `ok`, saída 0. Sem Xfce: só `FALHA desktop`. |
| Sandbox setuid, sem user namespace | `/usr/lib/chromium/chrome-sandbox` com `-rwsr-xr-x root`. O Chromium sobe como usuário comum **sem** `--no-sandbox`, responde no DevTools e abre página. Os processos filhos ficam em pid namespace próprio e no user namespace do init (sandbox setuid, não userns). |
| userns bloqueado | `unshare -U true` como usuário comum: `Operation not permitted`. Como root funciona. |
| Binário de `/home` e `/tmp` | Usuário comum copia `/usr/bin/true` e recebe `Permission denied` ao executar em `/home`, `/tmp` e `/var/tmp`. |
| Sem sudo para o usuário comum | `sudo -n true` falha; `sudo -l -U ti-beta` lista `ALL` (grupo `beta-ti`). |
| `--desfazer` | Ver abaixo. |

### `--desfazer` (VM 2)
Foto `estado-antes` (839 linhas: hash de todos os arquivos de `/etc`, pastas, pacotes, usuários, grupos, unidades habilitadas, montagens, sysctl) → `aplicar-beta.sh` → `--desfazer` → foto `estado-depois`.
- Voltaram: o usuário `ti-beta`, o grupo `beta-ti`, o sudoers da Beta, todas as regras de polkit, USBGuard, fapolicyd e Chromium, as unidades habilitadas, o sysctl, o `fapolicyd.conf` e o `usbguard-daemon.conf` originais (do backup) e as opções de montagem de `/tmp` (`nodev,nosuid,rw`), `/home` e `/var/tmp`.
- Ficaram, por serem de pacotes que o apt trouxe como dependência: X11, fontes, sssd (usuário e grupo `sssd`), vulkan. `sudo apt autoremove --purge` remove a maioria, mas também removeu duas pastas de `/etc/apparmor.d` que existiam antes (efeito do autoremove, não do script).
- Restos de pacotes purgados: `/etc/fapolicyd/compiled.rules`, `/etc/usbguard/IPCAccessControl.d/:plugdev` e pastas vazias. Eles não afetam o sistema.
- A segunda rodada completa (aplicar e `--desfazer` com o script já corrigido, VM 2): sem diferença nas pastas e arquivos da Beta; montagens iguais. Diferenças restantes apenas de dependências.
- O primeiro `aplicar` na VM 2 falhou no meio por um erro do meu envio (arquivos `._*` do macOS dentro do tar). Rodar de novo funcionou, o que também prova que a aplicação retoma depois de falha.

## Defeitos achados pela prova e corrigidos
1. `--desfazer` remontava `/tmp` com `exec,suid,dev`, deixando `/tmp` sem `nosuid,nodev`. Agora remonta só com `exec`.
2. `/home` ainda ficava montado (umount falhava com sessão aberta). Agora tenta `umount -l` se o `umount` comum falhar.
3. `/etc/beta/usb-escrita.d` era criado sem registro e sobrava depois do `--desfazer`. Agora entra em `criados.lst`.
4. SC2337 (linhas 56 e 316 do gate): já não existia na versão deixada pela sessão anterior; `shellcheck -S warning` limpo em `*.sh` e `vm/*.sh`.
5. `vm/provas.sh`: o script do Chromium vinha de `/tmp` (noexec) e não rodava. Agora roda por `sh /tmp/chr-prova.sh`.

## RAM
- VM 2 (2 GB), camada Beta aplicada, sem desktop, em repouso: 288 a 335 MB usados. VM 1 (3 GB) depois do reboot: 298 MB usados com cache limpo (`drop_caches`), 405 MB com cache.
- **Não medida**: sessão Xfce completa e Chromium aberto. Em TCG, o número de um navegador não representa o hardware real. Medir no Acer, com `free -m` (guia, 5.6).

## O que não foi verificado
- USBGuard: a VM não tem barramento USB. O daemon não sobe (`/sys/bus/usb/devices: No such file or directory`) e o verificador acusa `usbguard-ativo` após o reboot na VM. A regra de teclado e mouse (classe 03/09) e o desligamento automático dependem de hardware `[humano]`.
- Edições `comum` e `escolar`: provado só `lite`.
- fapolicyd em modo que nega (`--endurecer-fapolicyd`): não rodado; em modo permissivo ele só registra.
- Instalador do Debian (Calamares), particionamento, GRUB, RAID/AHCI e dual boot com Windows: não testados (a VM parte de cloud image). Seção 5 do guia é texto, **sem execução em máquina real** `[humano]`.
- Wi-Fi, som, webcam, touchpad e brilho do Acer: só em máquina real.
- A flag `--remover-sudo` não foi exercitada em VM.
- `--no-sandbox` nunca foi usado; o Chromium em TCG não conclui `--dump-dom` (renderer instável na emulação), por isso a prova do sandbox usa DevTools.

## Limpeza proposta (nada foi apagado)
Veja o relatório final da frente.
