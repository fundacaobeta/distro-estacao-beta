# Políticas da estação

Arquivos de política do navegador e do sistema da Estação Beta, por edição (Lite, Comum, Escolar e Workstation). Cada arquivo vira configuração nativa do Linux, sem agente próprio.

Specs donas: `estacao/navegador-gerenciado`, `estacao/politicas-da-estacao` e `estacao/travas-shadow-ti`. Decisões: `estacao/navegador-personalizado-sem-fork`, `estacao/chromium-navegador-padrao`, `estacao/nenhuma-instalacao-sem-ti` e `estacao/edicoes-lite-comum-escolar`.

Todos os caminhos abaixo são relativos a este diretório.

## Como instalar por edição

```sh
# Edição Lite, Comum ou Escolar, numa raiz de teste (padrão do destino: /)
./instalar.sh --edicao lite    --destino /tmp/raiz --vars chromium/exemplo.env
./instalar.sh --edicao comum   --destino /tmp/raiz --vars chromium/exemplo.env
./instalar.sh --edicao escolar --destino /tmp/raiz --vars chromium/exemplo.env
./instalar.sh --edicao escolar --perfil escola-professor --destino /tmp/raiz --vars chromium/exemplo.env
```

Opções: `--desktop xfce|kde|ambos` (padrão `ambos`), `--sem-chromium` e `--perfil` (só muda algo na Escolar). Na construção da imagem, o repositório do tenant fornece o arquivo `--vars`. O `chromium/exemplo.env` é só um exemplo.

Depois de instalar numa máquina real, rode `dconf update` e reinicie o `polkit`. O `instalar.sh` não ativa serviços.

## Como a camada comum se combina

- **Navegador.** `chromium/render.py` junta `chromium/camada-comum/*.json` com `chromium/edicoes/<edicao>/10-edicao.json`, troca as variáveis `{{VAR}}` do tenant e grava arquivos JSON disjuntos em `/etc/chromium/policies/managed/`. Uma chave que aparece em dois arquivos de entrada é erro. A edição não repete chave da camada comum, ela só acrescenta as suas (modo anônimo, gerenciador de senhas, allowlist de extensões, listas de URL). A saída é determinística (mesma entrada, mesmos bytes). O `render.py` também grava `navegador.origem.json` com a camada de cada chave.
- **Polkit.** `desktop/polkit/camada-comum/` vale em todas as edições. A Escolar acrescenta `desktop/polkit/edicoes/escolar/50-beta-escolar.rules` com ações novas, sem repetir as da camada comum.
- **USBGuard.** `desktop/usbguard/camada-comum/` (rejeita compostos com armazenamento, aceita teclado, mouse e hub) mais `desktop/usbguard/edicoes/<edicao>/50-perfil.conf`. Os arquivos são aplicados em ordem de nome, e todo `reject` vem antes do primeiro `allow`.
- **Escolar por perfil (D24, D33).** A Escolar não tem imagem própria: é rótulo de política mais perfil. Com `--perfil escola` (aluno), ou sem `--perfil` (falha fechada), entram as travas de aluno: navegador com lista de sites, polkit da Escolar, USBGuard (armazenamento só leitura, D23) e a sessão descartável (`desktop/sessao-descartavel/`). Com `escola-professor` ou `escola-secretaria`, a instalação sai igual à da Comum, byte a byte, como o filtro de DNS e a saída de rede (`rede/renderizar.sh --perfil`).
- **Demais mecanismos** (dconf, Xfce, KDE, fapolicyd, montagem `noexec`, sudoers) não variam por edição hoje.

## Edição Workstation (por perfil)

```sh
./instalar.sh --edicao workstation --perfil desenvolvimento --destino /tmp/raiz   # --perfil é obrigatório
```

Spec `estacao/edicao-workstation`, ADR `estacao/workstation-excecoes-as-travas` (Proposto). Os arquivos estão em `desktop/workstation/`. A edição parte da Comum: navegador igual (`chromium/edicoes/workstation/`, cópia da Comum) e USBGuard igual (`desktop/usbguard/edicoes/workstation/`).

| Exceção | Quem recebe | Arquivos | Teste (`testes/test_workstation.py`) |
|---|---|---|---|
| Namespaces de usuário abertos, com auditoria `beta-userns` | só `desenvolvimento`. `--userns permitir` com outro perfil é erro | `sysctl/50-beta-userns-desenvolvimento.*.conf`, `audit/50-beta-userns.rules` | I1: por perfil e base, o sysctl só abre no `desenvolvimento` |
| Execução em `/srv/dev` (`nosuid,nodev`, auditada) | só `desenvolvimento` | `fapolicyd/rules.d/30-beta-workstation-dev.rules`, `montagem/systemd/srv-dev.mount`, `tmpfiles/beta-dev.conf`, `profile.d/beta-dev.sh` | I2 e I3: `/home`, `/tmp`, `/var/tmp`, `/dev/shm` e `/run/user` seguem negados; a regra só fala de `dir=/srv/dev/` |
| Toolchains fora do gerenciador de pacotes | TI, por arquivo de confiança com sha256 | `fapolicyd/trust.d/beta-toolchains.trust.exemplo` (exemplo, não é lido) | só inspeção |
| Teto de prazo da escrita em USB | os quatro perfis (30, 30, 90 e 7 dias; padrão 30) | `usb/prazo-max-por-perfil.conf`, `/etc/beta/usb-escrita-prazo-max`, `armazenamento/libexec/usb-escrita-permitida` | I4: a exceção no teto vale e um dia acima é ignorada. Sem o arquivo, a D23 não muda |

Limites: o fapolicyd e o auditd reais não rodaram (a simulação é a do teste estático). `tmpfs` dentro de namespace de usuário aberto não foi testado.

## O que o tenant sobrescreve

O contrato (esquema, camadas e precedência) é de `gestao/configuracao-como-codigo`. Aqui só se usam estes pontos:

- Variáveis `BETA_*` do `--vars` (ou do ambiente, que vence o arquivo): órgão, páginas inicial, nova aba, suporte e transparência, proxy (`BETA_PROXY_MODO`, `BETA_PROXY_PAC_URL`), tema, extensões permitidas (`BETA_EXT_PERMITIDAS`, `BETA_EXT_ESCOLAR`), sites da Escolar (`BETA_SITES_ESCOLAR`), web apps do catálogo (`BETA_WEBAPPS`) e Kerberos (`BETA_KERBEROS_AUTH_SERVERS`). Ver `chromium/exemplo.env`.
- Exceção de USB: modelo em `desktop/usbguard/excecao-exemplo.conf.exemplo`. Exceção tem responsável, motivo e prazo, e vem do tenant.
- O tenant não afrouxa trava do núcleo (`locks` do dconf, regras de polkit e de fapolicyd, `noexec`).

## Mapa: política, requisito, teste

Legenda dos testes: **E** = `testes/validar_estatico.py` (sem Docker, roda no `testar.sh`). **C** = `testes/test_chromium.py` (Docker, Chromium real). **S** = `testes/test_sistema.sh` (Docker privilegiado, Debian 13). **D** = `testes/test_sessao_descartavel.sh` (Docker, systemd como PID 1).

### Navegador (`estacao/navegador-gerenciado`)

| Política | Arquivo | Requisito e CA | Teste |
|---|---|---|---|
| Pacote upstream, personalização só por arquivo | `chromium/` inteiro, sem patch | R1, CA1 | Só por inspeção (não há teste de hash do binário) |
| Políticas em `/etc/chromium/policies/managed`, sem repetição, saída determinística | `chromium/render.py` | R3, R4, CA3 | E (bytes iguais e chaves únicas, nas 3 edições); C (duplicata plantada reprova) |
| `chrome://policy` sem erro, valores iguais ao arquivo | todas as camadas | R3, CA4 | C (cada chave, por edição) |
| DoH `off` e travado | `camada-comum/20-rede-e-privacidade.json` | R9, CA4 | E (valor `off`); C (lido em `chrome://policy`) |
| Telemetria, sincronização e login desligados | mesmo arquivo | R3 | C |
| Proxy (PAC ou sistema) | mesmo arquivo, `BETA_PROXY_*` | R10 | C (valor lido) |
| Kerberos (`AuthServerAllowlist`) | mesmo arquivo, `BETA_KERBEROS_AUTH_SERVERS` | R8 | C (valor lido). Acesso real a site Kerberos: não testado |
| Página inicial, favoritos, `initial_preferences` | `camada-comum/10-identidade.json`, `initial_preferences.json` | R5, CA5 | C (página inicial aplicada na primeira execução) |
| Tema forçado por extensão | `tema/`, `empacotar-tema.sh`, `30-extensoes-e-apps.json` | R5, R6, CA5 | C (instalado com origem de política, `location=7`) |
| Extensões bloqueadas por padrão, só o catálogo | `30-extensoes-e-apps.json`, `10-edicao.json` | R6, CA6 | C (extensão externa instala sem política e é bloqueada com ela) |
| Web apps por catálogo | `catalogo-webapps.json`, `WebAppInstallForceList` | R7 | E (JSON do catálogo); C só com `BETA_WEBAPPS` vazio |
| Páginas restritas (`chrome://flags`, `inspect` etc.) | `edicoes/*/10-edicao.json` | R3, CA12(a) | C |
| Downloads de executável | `40-downloads-e-instalacao.json` | R3 | C (`.rpm`, `.jar` bloqueados; `.exe` e AppImage baixam e ficam para `noexec` e fapolicyd) |
| Escolar: anônimo bloqueado, lista de sites | `edicoes/escolar/10-edicao.json` | R11, CA8 | C (site fora da lista falha, página da prefeitura abre; Comum abre o mesmo site) |
| Rastreabilidade | `navegador.origem.json` | R15, CA11 | E (lista todas as chaves) |
| Permissões 0644 | `instalar.sh` | R16, CA11 | E (modos numa raiz temporária). Usuário comum gravando: não testado |

### Sistema e desktop (`estacao/politicas-da-estacao` e `estacao/travas-shadow-ti`)

| Política | Arquivo | Requisito e CA | Teste |
|---|---|---|---|
| Papel de parede travado | `desktop/dconf/`, `desktop/xfce/xfconf/xfce4-desktop.xml` | politicas R2 (prova 1), CA2 | S (dconf: chave `non-writable`; Xfce: usuário comum não muda) |
| Bloqueio de tela por inatividade | `dconf` (`idle-delay`, `lock-enabled`), `xfce4-screensaver.xml`, `kde/kscreenlockerrc` | politicas R2 (prova 2) | S (dconf, xfconf, KDE `[$i]`; TI consegue mudar no Xfce) |
| Classe `impedir` (trava na origem) | `locks/00-travas`, canais Xfce travados, `[$i]` do KDE, kiosk | politicas R3 | S (3 mecanismos). Classes `reverter` e `alertar`: sem política |
| USB bloqueado por padrão (exceção por grupo); armazenamento só leitura (D23) na Lite, na Comum e na Escolar | `desktop/usbguard/` | travas R9, CA6 | E e S (parser, `reject` antes de `allow`, `allow` de armazenamento só como classe 08 pura e na Lite, na Comum e na Escolar, daemon carrega). Exceção real de mesa digitalizadora: só o modelo |
| Armazenamento USB só leitura, escrita por exceção com prazo (D23) | `desktop/armazenamento/` (regra udev, auxiliar `usb-escrita-permitida`, timer de vencimento), `desktop/usbguard/edicoes/{lite,comum,escolar}/`, `desktop/polkit/camada-comum/` | decisão D23; travas R9 | E (simulador da regra udev com o auxiliar real: só leitura, exceção válida, vencida, sem prazo, serial, campo malformado; `allow` da classe 08; udisks do disco interno negado) e S (`udevadm verify`; `blockdev --setro` no bloco: `mount -o rw` falha, `ro` lê, `--setrw` libera) no Debian 13 e no Fedora 42 |
| Sem namespace de usuário para o comum (D25) | `desktop/sysctl/50-beta-userns.{debian,fedora}.conf` (`instalar.sh` escolhe pela base) | decisão D25; travas CA14 | E (valor por base, instalação por base). S: `user.max_user_namespaces=0` num namespace descartável (`unshare -U` e `unshare -rm` + tmpfs falham; controle antes do limite); Chromium abre com o helper setuid sob seccomp que nega `CLONE_NEWUSER` e **não** abre sem ele. O interruptor do Debian só em máquina real |
| `noexec` em `/run/user/UID` (D25) | `desktop/run-user/10-beta-noexec.conf` (drop-in de `user-runtime-dir@.service`) | decisão D25; travas R5 | E e S (comando do drop-in remonta uma `/run/user/UID` real: binário negado, gravação e leitura seguem) |
| Lista ampla de DoH vinda do pacote do tenant, sem rede (D25) | `rede/systemd/beta-doh-atualizar.{service,timer}`, `rede/atualizar-doh.sh --pacote` | decisão D25 | E (`rede/testar.sh`: sem `AF_INET`, hash, lista curta e manifesto ausente mantêm o arquivo anterior) |
| Filtro e saída restritos só para aluno (D24) | `rede/renderizar.sh --perfil` | decisão D24 | E (`escola` restrito; `escola-professor` e `escola-secretaria` saem como a Comum; DNS e DoH bloqueados em todos) |
| Elevação polkit (pacote, Flatpak de sistema, rede, AC interna, pkexec) | `desktop/polkit/` | politicas R2 (prova 4); travas R4, R7, CA5 | S (usuário comum negado, TI pede autenticação, `pkexec` negado, nas 3 edições) |
| Evento de negação e de elevação | `polkit.service.d/10-beta-log.conf` | travas R12 | S (mensagem `beta-trava` na saída do `polkitd`). Coleta pelo Wazuh: não testada |
| Escolar: sem rede própria, disco e desligamento | `polkit/edicoes/escolar/` | travas R16, CA12 (parcial) | S |
| Escolar: sessão descartável do aluno (home em tmpfs, some no logout e no boot; professor persiste) | `desktop/sessao-descartavel/` | perfil-escola R2, R5, CA4 (login duplo) | E (`testes/validar_escolar.py`: instalação por perfil, script com comandos simulados) e D (`testes/test_sessao_descartavel.sh`: systemd como PID 1, logout, duas sessões, reinício). LightDM e SDDM gráficos: não testado |
| Escolar: professor e secretaria como a Comum (D24) | `instalar.sh --perfil` | D24; perfil-escola R5 | E (árvore instalada igual à da Comum) |
| Sem `sudo` para o usuário comum | `desktop/sudoers.d/10-beta-ti` | travas R4 | S (`visudo`, comum sem sudo, TI com sudo) |
| `noexec` em `/home`, `/tmp`, `/var/tmp`, `/dev/shm` | `desktop/montagem/` | travas R5, CA2 | S (binário e script negados em montagem real; controle positivo; Flatpak de usuário negado; `systemd-analyze verify`) |
| Allowlist de execução | `desktop/fapolicyd/` | travas R6, CA4 | S (regras compilam, daemon carrega, backend `debdb` registrado, ordem das regras, regra quebrada detectada) |
| Instalação por edição | `instalar.sh` | todas | E (3 edições numa raiz temporária) |

## Testes

```sh
sh testar.sh                    # estático e render.py: sem rede, sem Docker (cerca de 1 s)
BETA_COM_DOCKER=1 sh testar.sh  # inclui Chromium real, travas de sistema, USB só leitura, userns e Fedora (cerca de 8 min)
BETA_SEM_FEDORA=1 BETA_COM_DOCKER=1 sh testar.sh  # sem a parte Fedora (ela baixa pacotes com dnf)
```

`make test-estacao` roda o `testar.sh` (por `ci/testar.sh`). O teste em contêiner usa a imagem `pol-estacao-beta:debian13` (variável `BETA_IMAGEM_TESTE`); se faltar, constrói de `testes/Dockerfile.debian13` (cerca de 1,6 GB).

## O que não se prova em contêiner `[humano]`

- Boot real, Secure Boot, LUKS e boot por pendrive (travas R10, CA11).
- `fapolicyd` efetivo: negar de fato um binário solto e liberar um do `dpkg` exige o daemon em modo ativo no kernel com `fanotify` completo. O teste só prova que as regras compilam e o backend `debdb` registra.
- Polkit com sessão gráfica real (`Active=yes`, agente de autenticação), USBGuard com dispositivo físico, tela bloqueada de verdade.
- Coleta dos eventos pelo Wazuh e conteúdo dos eventos (R12, CA8, CA10).
- AC interna e ICP-Brasil, token PKCS#11 e Kerberos em VM (R8, CA7).
- Medição de RAM em máquina de 2 GB (CA14).
- USB só leitura com pendrive físico (D23): o udev real aplica `70-beta-usb-somente-leitura.rules` no `add` do dispositivo; o teste usa um simulador da regra e um bloco `loop`. O udisks lendo `UDISKS_MOUNT_OPTIONS_DEFAULTS` e o gerenciador de arquivos gravando num pendrive real não foram vistos. Disco já montado em escrita quando a exceção vence fica em erro de E/S até ser desmontado.
- Namespace de usuário (D25): o interruptor `kernel.unprivileged_userns_clone` do Debian só existe em kernel de máquina real (o do Docker Desktop não o alterna sem afetar a VM inteira). Flatpak de sistema, que usa `bwrap` e depende de namespace de usuário, não foi medido em sessão real: ver a seção D25 abaixo.
- `/run/user` com `noexec` em sessão gráfica real (Xfce, KDE, Flatpak, Wine, Electron): só o remount foi medido.

## D23, D24 e D25 em uma página

- **USB (D23).** Lite, Comum e Escolar: o USBGuard deixa passar armazenamento de classe 08 pura (dispositivo composto segue rejeitado) e a regra udev marca o bloco como `ro` e monta com `ro,nodev,nosuid,noexec`. Na Escolar o polkit não nega mais o udisks inteiro: o pendrive removível monta só leitura, e disco interno e formatação seguem negados pela camada comum. HID e token PKCS#11 não mudam. Exceção de escrita: o pacote do tenant gera `/etc/beta/usb-escrita.d/<id>.conf` (modelo em `desktop/armazenamento/excecao-escrita-exemplo.conf.exemplo`), com `vendor`, `product`, `serial` opcional e `ate` obrigatório (sem `ate`, a exceção é ignorada). Vale até o fim do dia `ate`; o timer `beta-usb-escrita-expirar` reavalia a cada hora.
- **Namespace de usuário (D25).** Debian: `kernel.unprivileged_userns_clone=0`. Fedora e RHEL: `user.max_user_namespaces=0`. **Achado:** o Chromium 156 do Debian 13 só abre sem `--no-sandbox` se houver o helper setuid `chrome-sandbox` (pacote `chromium-sandbox`, que a imagem precisa instalar junto). Medido: com `CLONE_NEWUSER` negado, o Chromium abre com o helper e dá "No usable sandbox!" sem ele. A exceção da ADR (perfil AppArmor) não é necessária para o Chromium; o helper setuid basta. `bwrap` do Flatpak: ver `test_userns_chromium.sh` (linhas INFO). Quem monta a imagem tem de instalar `chromium-sandbox` (Debian) e conferir `chrome-sandbox` setuid (Fedora).
- **Filtro do aluno (D24).** `renderizar.sh --perfil <id>`: a saída restrita (lista de permissão) vale na edição Escolar para perfil de aluno (`escola` ou perfil não informado, falha fechada). `escola-professor` e `escola-secretaria` saem como a Comum. O filtro de DNS por grupo e por VLAN é do servidor (`servidores/dns-e-filtragem`); aqui só o firewall local muda.
