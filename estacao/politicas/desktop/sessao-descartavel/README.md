# Sessão descartável do aluno (edição Escolar)

O home de quem está no grupo `beta-aluno` vive em RAM (tmpfs) e nasce de `/etc/skel` a cada sessão. No logout da última sessão, o tmpfs é desmontado e os arquivos do aluno em `/tmp` e `/var/tmp` são apagados. Num reinício ou queda de energia, a RAM some e o disco nunca recebeu nada. Professor, secretaria e TI ficam fora do grupo e têm home persistente.

Spec dona: `setores/perfil-escola` (R2, R5, CA4). Decisões: D24 (restrição só para aluno) e D33 (Escolar é rótulo de política mais perfil, sem imagem própria).

| Arquivo | Destino | Papel |
|---|---|---|
| `libexec/aluno-home` | `/usr/libexec/beta/aluno-home` (0755) | `abrir UID` monta o tmpfs e copia o skel; `fechar UID` desmonta e limpa `/tmp` e `/var/tmp`. Sai 0 sem tocar em nada para quem não é aluno. |
| `systemd/user-runtime-dir@.service.d/20-beta-aluno-home.conf` | `/etc/systemd/system/user-runtime-dir@.service.d/` | Chama o script antes da primeira sessão e depois da última. `RequiresMountsFor=/home` põe o tmpfs por cima da montagem de `/home`. |
| `systemd/logind.conf.d/50-beta-sessao-aluno.conf` | `/etc/systemd/logind.conf.d/` | `UserStopDelaySec=0`: o home some na hora do logout. |
| `sysusers/beta-aluno.conf` | `/usr/lib/sysusers.d/` | Cria o grupo `beta-aluno`. |

## Como entra
`instalar.sh --edicao escolar` (ou `--perfil escola`) instala estes arquivos com as travas de aluno. Com `--perfil escola-professor` ou `escola-secretaria`, a instalação sai igual à da Comum (D24), sem sessão descartável. Lite e Comum não recebem nada daqui.

A TI põe as contas de aluno e de convidado de laboratório no grupo `beta-aluno`: `usermod -aG beta-aluno CONTA`. Com conta de rede (SSSD/Keycloak), o grupo vem do servidor de identidade.

## Por que assim
- Funciona com LightDM, SDDM, tty e SSH sem mexer em arquivo PAM, porque quem conta as sessões é o logind (`pam_systemd`), que a distro já exige.
- O `pam_mount` também resolveria, mas pede um arquivo PAM por gerenciador de login. O overlay com reset precisa de uma cópia base por aluno e de um passo de limpeza. O tmpfs é a opção mais simples das três.
- O teste prova a falha fechada: se o tmpfs não monta, a sessão do aluno não abre e nada vai para o disco.

## Testes
- `sh testar.sh`: sintaxe e `testes/validar_escolar.py` (instalação por perfil e o script com comandos simulados).
- `BETA_COM_DOCKER=1 sh testar.sh`: `testes/test_sessao_descartavel.sh`, com Debian 13 e systemd como PID 1 no contêiner `beta-escolar-sessao` (imagem `beta-escolar-sessao:debian13`, cerca de 300 MB). O contêiner fica parado no fim.

Medições e limites: [ESTUDO.md](ESTUDO.md).
