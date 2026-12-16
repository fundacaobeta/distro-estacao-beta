# Estudo: eventos de segurança da estação até o Wazuh

Data: 2026-12-16. Specs: `estacao/travas-shadow-ti` (R12, R17, CA2, CA8, CA10), `seguranca/deteccao-e-resposta`, `servidores/dns-e-filtragem` (R11). Wazuh de teste: manager 4.14.11 (pacote oficial arm64 do repositório apt da Wazuh, GPL-2.0).

## Formato real de cada fonte

| Fonte | Como chega | Formato | Como foi obtido |
|---|---|---|---|
| sudo | syslog `authpriv`, identificador `sudo` | `sudo:    comum : user NOT in sudoers ; PWD=/ ; USER=root ; COMMAND=/usr/bin/id` e, para quem tem sudo, `sudo:       ti : PWD=/ ; USER=root ; COMMAND=/usr/bin/id` | **Gerado** no Debian 13 com o `10-beta-ti` real. **Achado:** `sudo -n` negado não grava nada; só grava quando o usuário tenta a senha. |
| pkexec | syslog, identificador `pkexec` | `pkexec[62]: comum: Error executing command as another user: Not authorized [USER=root] [TTY=unknown] [CWD=/] [COMMAND=/bin/true]` | **Gerado** (negado). O caso permitido (`Executing command [USER=...]`) vem do código do polkit e **não foi gerado** (não verificado). |
| polkit (`polkit.log`) | **saída padrão** do `polkitd`, não o syslog | `beta-trava negada acao=org.freedesktop.policykit.exec usuario=comum` | **Gerado** (`polkitd` com as regras reais). No systemd a saída padrão vai ao journal com identificador `polkitd`; a linha com prefixo de data e máquina foi montada no formato do journald. **Confirmar no journal real** `[humano]`. |
| fapolicyd | `deny_audit`: só registro de auditoria. `deny_syslog` e `deny_log`: syslog. | Syslog: `rule=1 dec=deny_log perm=execute auid=2001 pid=4311 exe=/usr/bin/bash : path=/home/... ftype=application/x-executable trust=0` (campos de `syslog_format`). Auditoria: `type=FANOTIFY msg=audit(...): resp=2 fan_type=1 fan_info=9 subj_trust=2 obj_trust=0` (sem o caminho). | Formato lido em `fapolicyd.rules(5)`, `fapolicyd.conf(5)` e `src/library/policy.c` (`format_value`). **Não gerado**: o fapolicyd não sobe no Docker Desktop (`Error adding fanotify mark for /dev`). O formato FANOTIFY é de documentação, não verificado em máquina. |
| USBGuard | `AuditBackend=LinuxAudit`: registro `USER_DEVICE` no `audit.log` | `type=USER_DEVICE msg=audit(...): pid=.. uid=0 auid=.. ses=.. msg='op=inserted-device device=/sys/devices/.../1-2 target=block device_rule=<HEX> exe="/usr/sbin/usbguard-daemon" ... res=success'` | Lido em `LinuxAuditBackend.cpp`: `op=` vira `inserted-device`, `discovered-device`, `updated-device`, `removed-device`, `changed-authorization-state-for` ou `*-policy-rule`; `device_rule` vai em hexadecimal quando tem espaço ou aspas (`audit_encode_nv_string`). **Não gerado**: não há dispositivo USB nem auditd no contêiner. |
| Arquivos de política | auditd, `-w ... -p wa -k beta-politica` | Registro `SYSCALL` com `key="beta-politica"` e `PATH`; o Wazuh junta as linhas do evento | Formato do exemplo do decoder do Wazuh. **Não gerado**: o contêiner não carrega regra de auditoria (`auditctl` dá `Operation not permitted`). |
| nftables | log do kernel no journal | `kernel: beta-nft:dns-externo IN= OUT=enp1s0 SRC=.. DST=.. ... PROTO=UDP SPT=.. DPT=53` | Formato do netfilter; **escrito à mão**. O contêiner não mostra o log do kernel. |

Fontes: https://raw.githubusercontent.com/linux-application-whitelisting/fapolicyd/main/doc/fapolicyd.rules.5, `.../doc/fapolicyd.conf.5`, `.../src/library/policy.c`; https://raw.githubusercontent.com/USBGuard/usbguard/main/src/Daemon/LinuxAuditBackend.cpp; https://documentation.wazuh.com/current/user-manual/reference/ossec-conf/localfile.html.

## Achados que mudaram o desenho

1. **`deny_audit` não escreve no syslog.** Por `fapolicyd.rules(5)`, `deny_audit` só gera o registro `FANOTIFY` (sem o caminho) e exige "pelo menos uma regra de auditoria carregada". A linha de syslog com o caminho só existe para `deny_syslog` e `deny_log` (`policy.c`: a mensagem sai com prioridade INFO apenas quando a decisão tem o bit SYSLOG). O comentário de `desktop/fapolicyd/rules.d/05-beta-areas-gravaveis.rules` diz que a negação "vai ao journal e ao Wazuh", o que só vale com `deny_log`. Como esse arquivo é de outro diretório, **não foi alterado**. As regras 100510 (syslog) e 100512 (auditoria) cobrem os dois casos; e `auditd/beta-seguranca.rules` carrega regras, o que cumpre o pré-requisito.
2. **`polkit.log()` vai à saída padrão**, não ao syslog. O drop-in `10-beta-log.conf` (já existente) resolve no systemd; o decoder lê o identificador `polkitd`.
3. **Decoders nativos vêm primeiro.** O decoder `auditd` do Wazuh já casa qualquer `type=...` e o decoder `kernel` já lê o log do netfilter. Decoders filhos nossos para `USER_DEVICE`, `FANOTIFY` e `beta-nft` nunca eram usados. Esses casos viraram regras por `match` e `regex`. Os decoders próprios ficaram só para fapolicyd (syslog), pkexec e polkit.
4. **`sudo -n` negado não deixa rastro** no Debian 13 (sudo 1.9). Quem tenta com senha deixa `user NOT in sudoers`. Cobertura da tentativa sem senha: só a trilha do auditd (`beta-elevacao`, execução de `/usr/bin/sudo`).
5. **O log do USBGuard em hexadecimal** não permite regra por modelo de dispositivo no Wazuh sem decodificar. A regra alerta por destino (`block`/`reject`); o analista decodifica o `device_rule`.
6. O `journald` como `log_format` do Wazuh existe na documentação atual. A versão mínima do agente **não foi verificada**; há alternativa por `rsyslog` (`rsyslog/10-beta-eventos.conf`, testada com `logger`).

## Privacidade (R14, CA10)

Os decoders não extraem URL, título de página, nome de documento nem tela. O campo de comando (`sudo`, `pkexec`) pode conter argumentos; é o mesmo conteúdo que o sudo já grava no syslog. `validar_estatico.py` varre as amostras por URL, e-mail e nome de documento.
