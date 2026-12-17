# Eventos de segurança da estação: auditd, journal e Wazuh

Cada trava de `estacao/travas-shadow-ti` gera um evento que o agente Wazuh lê. Esta pasta traz a configuração do `auditd`, o trecho do `ossec.conf` do agente, os decoders e as regras do manager, as amostras e os testes. Fontes e achados: [ESTUDO.md](ESTUDO.md).

## Arquivos

| Arquivo | Função |
|---|---|
| `auditd/beta-seguranca.rules` | Observa (não bloqueia) mudança em arquivo de política, execução de `sudo`, `pkexec` e `su`, adulteração do auditd e `mount` por usuário. Instalar em `/etc/audit/rules.d/`. |
| `journald/10-beta-eventos.conf` | Evita que o journald descarte o evento em pico. |
| `rsyslog/10-beta-eventos.conf` | Alternativa sem o formato `journald` do Wazuh: grava os eventos em `/var/log/beta-eventos.log`. |
| `wazuh/ossec-localfile.conf` | Trecho do agente: journal (sudo, pkexec, polkitd, fapolicyd, usbguard, nftables) e `audit.log`. |
| `wazuh/ossec-syscheck.conf` | Trecho do agente: integridade em tempo real das pastas de política. |
| `wazuh/local_decoder.xml`, `wazuh/local_rules.xml` | Para o manager. Regras 100500 a 100599. |
| `amostras/` | Logs de exemplo e `esperado.tsv` (regra e nível esperados por linha). |
| `bateria/contornos.sh`, `bateria/resultados/contornos.tsv` | Bateria de contornos e o último resultado. |
| `testes/` | `validar_estatico.py`, `rodar_logtest.py`, `rodar-docker.sh`, `gerar-amostras.sh`, Dockerfiles. |
| `wazuh5/` | Mesmo conteúdo no formato do Wazuh 5.x: decoders YAML, regras Sigma, `manifesto.json`, `publicar.sh` (Content Manager: draft, test, custom e detectores) e `testar5.sh` (logtest no espaço test). Provado em `lab/deteccao/wazuh5`. As regras de frequência (100511, 100575, 100585) ainda não têm porte: a agregação falhou na 5.0. |
| `testes/validar_wazuh5.py` | Validação estática do `wazuh5/` (manifesto, nomes, campos obrigatórios das regras, amostras). |
| `testar.sh` | Estático por padrão; `BETA_COM_DOCKER=1` roda o Wazuh logtest, a bateria e o `auditctl`; `BETA_COM_WAZUH5=1` roda o logtest da 5.x. |

## Catálogo de eventos: requisito, fonte, regra, nível

Nível: 3 informativo, 4 a 6 atenção, 8 a 10 contorno bloqueado ou detectado, 12 insistência ou adulteração. "Origem da amostra": **real** = gerada nesta máquina com as políticas da Beta; **fonte** = formato lido no código ou na documentação da ferramenta e escrito à mão; **sintética** = montada a partir do exemplo do Wazuh.

| Evento | Requisito | Coleta | Regra (nível) | Amostra |
|---|---|---|---|---|
| fapolicyd negou execução ou abertura (com caminho) | travas R6, R12, CA2 (binário solto, AppImage, script, `.so`) | journal `fapolicyd` (exige `deny_log` nas regras) | 100510 (10); 100511 (12, 5 em 2 min do mesmo usuário) | `fapolicyd-syslog.log`: fonte |
| fapolicyd negou (registro do kernel, sem caminho) | idem | `audit.log` | 100512 (9) | `fapolicyd-audit.log`: fonte |
| USBGuard bloqueou dispositivo | travas R9, R12, CA2 (USB não aprovado) | `audit.log` (`USER_DEVICE`) | 100521 (8) | `usbguard-audit.log` linha 1: fonte |
| USBGuard permitiu dispositivo | travas R9, R12 | idem | 100520 (3) | linha 2: fonte |
| Mudança na política do USBGuard | travas R12, R13 | idem | 100522 (10) | linha 3: fonte |
| `sudo` usado | travas R4, R12 | journal `sudo` | 100530 (6) | `sudo.log` linha 3: real |
| `sudo` negado (com senha errada) | travas R4, R12, CA2 | journal `sudo` | 100531 (10) | `sudo.log` linhas 1 e 2: real |
| `pkexec` negado | travas R4, R12, CA2 | journal `pkexec` | 100541 (10) | `pkexec.log`: real |
| `pkexec` executado | travas R4, R12 | journal `pkexec` | 100540 (8) | `pkexec-ok.log`: fonte |
| polkit negou ação (`beta-trava negada`) | travas R4, R7, R12 | journal `polkitd` | 100545 (9) | `polkit.log` linhas 1 e 2: real (prefixo de data montado) |
| TI elevou pelo polkit | travas R4, R12 | idem | 100546 (6) | linha 3: real (idem) |
| Arquivo de política alterado (quem) | travas R12, CA2 | `audit.log`, chave `beta-politica` | 100560 (10) | `audit-politica.log` linha 1: sintética |
| Arquivo de política alterado (quando e hash) | idem | syscheck | 100565 (10) | **sem amostra** (o evento nasce no agente) |
| Binário de elevação executado | travas R4, R12 | `audit.log`, chave `beta-elevacao` | 100561 (5) | linha 3: sintética |
| Adulteração da trilha do auditd | seg. D&R | `audit.log`, chave `beta-auditoria` | 100562 (12) | linha 2: sintética |
| `mount` por usuário | travas R5 (contorno do `noexec`) | `audit.log`, chave `beta-montagem` | 100563 (8) | linha 4: sintética |
| DNS ou DoT para fora do resolvedor do órgão | travas R11, CA7; dns R11 (regra 4 do SIEM) | journal do kernel, prefixo `beta-nft:dns-externo` | 100571 (8) | `kernel-nft.log` linha 1: fonte |
| DoH, DoT ou DoQ público conhecido | travas R11, CA7; dns R7, R11 | prefixo `beta-nft:doh` | 100572 (10) | linha 2: fonte |
| VPN por porta ou protocolo | travas R11, CA7 | prefixo `beta-nft:vpn` | 100573 (8) | linha 3: fonte |
| Entrada negada; varredura | travas R11 | prefixo `beta-nft:entrada-negada` | 100574 (4); 100575 (9, 10 em 1 min do mesmo IP) | linha 4: fonte |
| Saída negada na Escolar | travas R16 | prefixo `beta-nft:saida-escolar-negada` | 100576 (4) | linha 5: fonte |
| Antivírus pôs arquivo na quarentena | seg. D&R (antivírus, `lab/antivirus`) | journal `beta-av` ou `/var/log/beta-av.jsonl` | 100582 (10) | `beta-av.log` linha 1: fonte; `beta-av.jsonl` linha 1: real (saída do `beta-av-evento`, caminho trocado) |
| Antivírus detectou e só registrou (Samba move) | idem | idem | 100583 (10) | `beta-av.log` linha 2: fonte |
| Antivírus detectou e não conseguiu mover | idem | idem | 100584 (12) | `beta-av.log` linha 3: fonte; `beta-av.jsonl` linha 2: fonte |
| Três detecções em 10 min na mesma estação | idem | idem | 100585 (12) | frequência (`rodar_logtest.py`) |

Regra 100570 (nível 0) é só a regra-pai do firewall. As regras 100580 (journal ou syslog) e 100581 (JSONL) são as regras-pai do antivírus, também de nível 0.

**Boot por pendrive** (travas R12, CA11) fica de fora: o evento nasce no firmware ou na imagem, não no sistema ligado. `[humano]`.

## Mapa: requisito, arquivo, teste

| Requisito | Arquivo | Teste |
|---|---|---|
| travas R12: eventos viram sinal | tudo em `wazuh/`, `auditd/` | `testar.sh` estático: XML, IDs, cobertura de amostras, formato do auditd |
| travas CA8: tipo, máquina e horário no coletor | `local_decoder.xml`, `local_rules.xml` | `rodar_logtest.py`: 24 amostras pelo `wazuh-logtest-legacy`; para as de syslog confere regra, nível, **máquina** (`estacao-01`) e **horário**. Linhas do `audit.log` não trazem a máquina (o manager a acrescenta pelo nome do agente) |
| travas CA8: regras de frequência | 100511, 100575 | `rodar_logtest.py`: cinco negações e dez entradas na mesma sessão disparam |
| travas CA10, R14: sem URL, conteúdo nem tela | decoders e amostras | `validar_estatico.py`: varre URL, e-mail e nome de documento |
| travas R17, CA2: bateria de contornos | `bateria/contornos.sh` | `bateria/resultados/contornos.tsv` (abaixo) |
| travas R12 e polkit existente | `polkit.service.d/10-beta-log.conf` (outro diretório) | `validar_estatico.py` confere o `--log-level`; a bateria confere a linha `beta-trava negada` real |
| Coerência com fapolicyd e USBGuard | `syslog_format` e `AuditBackend` dos outros diretórios | `validar_estatico.py` falha se mudarem |
| Sintaxe do auditd | `auditd/beta-seguranca.rules` | estático (formato) e `auditctl -R` no contêiner (o kernel responde "Operation not permitted" quando a sintaxe é aceita). **Carga real das regras: não testada** `[humano]` |
| Alternativa rsyslog | `rsyslog/10-beta-eventos.conf` | `rsyslogd -N1` e `logger`: só `sudo` e `fapolicyd` entram, `outro` não |

## Bateria de contornos (resultado de 2026-12-16)

Executada em contêiner privilegiado de Debian 13 com `/home`, `/tmp`, `/var/tmp` e `/dev/shm` em `noexec`, o `sudoers` e as regras do polkit da Beta. Cada linha tem esperado e observado, e a bateria falha se divergirem. **O fapolicyd e o auditd não rodam nesse ambiente**: a coluna "fapolicyd" é a leitura das regras, não um teste.

| Contorno | Resultado medido | Quem fecha |
|---|---|---|
| Binário solto em `/home`, `/tmp`, `/var/tmp`, `/dev/shm` | **bloqueado** (`Permission denied`) | `noexec` |
| AppImage executado de `/home` (ELF) | **bloqueado** | `noexec` |
| AppImage pelo carregador `ld.so` | **bloqueado** (o `noexec` nega o `mmap` executável) | `noexec` |
| `./x.sh` com bit de execução em `/home` | **bloqueado** | `noexec` |
| `pip install --user` de wheel com binário: instalar | **passa** (o pip grava em `~/.local`) | nada impede; ver nota |
| `pip --user`: executar o binário / importar `.so` | **bloqueado** | `noexec` |
| `npm install -g`: instalar | **passa** | nada impede |
| `npm`: executar o binário / `postinstall` com binário | **bloqueado** (o `postinstall` falha com código 126) | `noexec` |
| `sudo` do usuário comum | **bloqueado** e **evento visto** no syslog | sudoers |
| `pkexec` do usuário comum | **bloqueado** e **eventos vistos** (syslog e polkit) | polkit |
| `mount -o remount,exec /home` pelo comum | **bloqueado** (só root) | permissão |
| **`sh x.sh` em `/home`** | **passa** só com `noexec` | fapolicyd (regra para `bash` e `dash` em `/home`), **não testado** |
| **`python3 x.py` em `/home`** | **passa** só com `noexec` | fapolicyd (`70-trusted-lang`), **não testado** |
| **`python3 -c`, `cat x.sh \| sh`** | **passa** | **nada**: não há arquivo para avaliar |
| **Binário em `/run/user/UID`** | **passa** (o logind monta sem `noexec`) | fapolicyd (`deny_audit dir=/run/user/`), **não testado** |
| **`memfd_create` + `fexecve`** | **passa** (o `noexec` não vale para `memfd`) | incerto; ver abaixo |
| **`unshare -rm` + `tmpfs` próprio, executando binário** | **passa** neste kernel (namespace de usuário sem restrição) | **nada** no `noexec`; o fapolicyd talvez não veja a montagem privada (não verificado) |

### O que passa, e o que fazer

- **Interpretadores** (`python3`, `sh` por pipe, `node`): o `noexec` não cobre. O fapolicyd cobre arquivo de script em área gravável, mas nenhuma trava cobre código passado por `-c` ou pelo stdin. Só detecção (EDR) ou tirar o interpretador do perfil Escolar e Lite.
- **`/run/user/UID`**: sugerir `noexec` nessa montagem (a spec `estacao/politicas-da-estacao` decide; medir custo em Flatpak e Chromium).
- **`unshare -rm`**: `user.max_user_namespaces=0` fecha, mas o sandbox do Chromium e o Flatpak usam namespace de usuário. Decidido em D25 (ADR `estacao/travas-userns-noexec-run-user-e-doh`): `desktop/sysctl/` fecha o namespace de usuário; o Chromium segue abrindo pelo helper setuid `chrome-sandbox`, e o Flatpak de sistema (`bwrap`) deixa de rodar (medido em `testes/test_userns_chromium.sh`, ver README das políticas). Esta bateria roda sem o sysctl aplicado, por isso a linha continua "passa". Restrição por LSM (AppArmor ou SELinux) no Debian 13: **não verificada**.
- **`memfd`**: `vm.memfd_noexec` (kernel 6.3 ou mais) pode fechar. **Não verificado**.
- **`pip` e `npm` instalam**: o bloqueio é na execução. Instalar em si não é impedido.

## Lacunas e o que exige pessoa

- fapolicyd real (negação de verdade, `deny_log`, `trust`): `[humano]` numa máquina ou VM com kernel completo.
- auditd real: carregar `beta-seguranca.rules`, editar um arquivo de política e ver o registro `beta-politica`. `[humano]`.
- USBGuard com dispositivo real: bloqueio de pendrive e permissão de mesa digitalizadora geram o `USER_DEVICE` do formato esperado. `[humano]`.
- Agente Wazuh real lendo o journal (`log_format journald`) e entregando ao manager de teste (CA8 ponta a ponta). `[humano]`.
- Rodar `wazuh-logtest` (não o legado) com o manager completo: não foi feito; usei o `wazuh-logtest-legacy`, que executa o mesmo motor de decoders e regras, sem os serviços.
- Flatpak de usuário e boot por pendrive: Flatpak já é medido em `estacao/politicas/testes/test_sistema.sh`; boot por pendrive é firmware.

## Ajustes sugeridos às specs e a outros diretórios (não aplicados)

1. `estacao/politicas/desktop/fapolicyd/rules.d/05-beta-areas-gravaveis.rules`: trocar `deny_audit` por `deny_log` (ou acrescentar `deny_syslog`) e corrigir o comentário. Com `deny_audit` o evento só chega pelo `audit.log`, sem o caminho do arquivo.
2. `estacao/travas-shadow-ti` CA2: "cada contorno é bloqueado e gera evento" não vale para `python3 -c`, script por pipe, `unshare` e `memfd`. A spec deve listar esses contornos como fora do alcance das travas, com a detecção prevista.
3. `estacao/travas-shadow-ti` CA7: tirar o Firefox (não é usado) e dizer que "VPN por nome" é do filtro de DNS, e o nftables bloqueia VPN por porta.
4. `estacao/travas-shadow-ti` R12: registrar que `sudo -n` negado não deixa log no sudo 1.9 do Debian 13.
5. `seguranca/deteccao-e-resposta`: reservar as IDs 100500 a 100599 do Wazuh para a Beta e citar o pacote de eventos.
