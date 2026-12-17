# Estudo: sessão descartável do aluno

## Pergunta
Qual é o jeito mais simples de a conta de aluno (ou de convidado de laboratório) voltar ao estado limpo a cada logout e a cada boot, com LightDM ou SDDM e PAM, sem afetar o professor?

## Opções
| Opção | Como funciona | Custo | Escolha |
|---|---|---|---|
| Home em tmpfs, montado pelo `user-runtime-dir@` | O logind sobe `user-runtime-dir@UID` antes da primeira sessão e o derruba depois da última. Um drop-in monta e desmonta. | Um script de cerca de 50 linhas e três arquivos de configuração. Nada de PAM. | **Escolhida** |
| `pam_mount` com tmpfs | Monta o home na abertura da sessão PAM. | Uma linha em cada arquivo PAM (`lightdm`, `sddm`, `login`, `sshd`), que varia por base e por gerenciador de login. A contagem de sessões fica a cargo do `pam_mount`. | Não |
| Overlay com reset (base em disco e camada de cima apagada no logout) | Cada aluno tem uma base pronta, e o logout apaga a camada de cima. | Base por aluno para manter e limpeza que precisa rodar mesmo depois de queda de energia. | Não |
| Conta convidada do LightDM (`guest-account-script`) | Cria e apaga uma conta temporária. | Só existe no LightDM, e o SDDM não tem. | Não |
| `systemd-homed` com home efêmero | — | Não há modo efêmero pronto, e a área de identidade (SSSD/Keycloak) não usa homed. | Não |

## Provado (comando e resultado)
Debian 13 (`debian:13@sha256:3cda3ca4…`), systemd 257.13-1~deb13u1, util-linux 2.41.5, com systemd como PID 1 num contêiner privilegiado em Docker Desktop (macOS arm64). As sessões são de login real, abertas com `su -l` (PAM com `pam_systemd`, sessões contadas pelo logind).

`bash estacao/politicas/testes/test_sessao_descartavel.sh` deu 31 OK e 0 falha, nas fases 1 e 2:
- durante a sessão, `/home/aluno` é tmpfs com `noexec,nosuid,nodev`, modo 0700 e dono `aluno`, e o home nasce de `/etc/skel`;
- duas sessões do mesmo aluno dividem o home, que só some quando a última termina;
- depois do logout, o tmpfs foi desmontado, nenhum arquivo da sessão ficou em `/home/aluno` no disco e os arquivos do aluno em `/tmp` e `/var/tmp` foram removidos;
- login duplo (CA4): o segundo login não vê o arquivo do primeiro;
- a conta de convidado se comporta igual;
- o professor fica sem tmpfs, o arquivo dele persiste depois de logout e novo login, e o logout do aluno não apaga arquivo do professor em `/tmp`;
- **reinício com a sessão do aluno aberta** (`docker restart`, que simula queda de energia): depois do boot, não há tmpfs montado, nenhum arquivo do aluno voltou e o arquivo do professor continua lá;
- falha fechada: aluno com home fora de `/home` não abre sessão; professor, root e UID sem conta não são tocados; UID inválido é recusado.

## Achados durante a prova
- **Sem `RequiresMountsFor=/home`, o tmpfs ficava escondido.** O `home.mount` da Beta (bind de `/home` com `noexec`) subiu depois do tmpfs e o cobriu. O aluno passou a gravar no disco, e o `umount` respondia "not mounted". A correção foi pôr a dependência no drop-in. A mutação `escolar-dropin-sem-requires-home` vigia isso.
- **O `cp -a /etc/skel/.` copiava o modo 0755 do skel** para a raiz do home. Agora há um `chmod 0700` depois da cópia, vigiado pela mutação `escolar-home-modo-aberto`.

## Não verificado
- **Com LightDM e SDDM de verdade, em sessão gráfica.** O mecanismo não depende do gerenciador de login, mas o teste usou `su -l`. Falta abrir sessão Xfce pelo LightDM e Plasma pelo SDDM em VM ou máquina [humano].
- **Fedora e AlmaLinux.** O drop-in e o `sysusers` são do systemd e valem nas duas, mas não rodaram lá.
- **Consumo de RAM numa máquina de 2 GB.** O tmpfs tem limite de 512 MiB e só ocupa o que se grava. O cache do Chromium fica no home e conta nesse limite. Falta medir uma aula real.
- **Conta de rede (SSSD com Keycloak).** O grupo `beta-aluno` precisa vir do servidor de identidade e o home precisa estar em `/home`. Não testado.
- **Fila de impressão e arquivos fora de `/home`, `/tmp` e `/var/tmp`** (por exemplo, `/var/spool/cups`). Não são apagados.
- O teste estático de `estacao/politicas/testar.sh` falha nesta máquina por um motivo alheio a esta mudança: existe um diretório `/tmp/x` (criado às 14:28 de 17/12/2026 por outra frente), e a checagem D23 de "valor malformado não vira comando" testa justamente a ausência de `/tmp/x`. No contêiner Linux, o mesmo `validar_estatico.py` dá 0 falha.

## Licenças (conferidas no `/usr/share/doc/*/copyright` do Debian 13)
systemd e libpam-systemd: LGPL-2.1+. util-linux, mount e login: GPL-2+. passwd: BSD-3-Clause e GPL. O tmpfs é do kernel Linux (GPL-2.0, não conferido nesta rodada). Nenhum componente novo foi instalado na imagem.
