# Políticas da estação

Arquivos de política do navegador e do sistema da Estação Beta, por edição (Lite, Comum e Escolar). Cada arquivo vira configuração nativa do Linux, sem agente próprio.

Specs donas: `estacao/navegador-gerenciado`, `estacao/politicas-da-estacao` e `estacao/travas-shadow-ti`. Decisões: `estacao/navegador-personalizado-sem-fork`, `estacao/chromium-navegador-padrao`, `estacao/nenhuma-instalacao-sem-ti` e `estacao/edicoes-lite-comum-escolar`.

Todos os caminhos abaixo são relativos a este diretório.

## Como instalar por edição

```sh
# Edição Lite, Comum ou Escolar, numa raiz de teste (padrão do destino: /)
./instalar.sh --edicao lite    --destino /tmp/raiz --vars chromium/exemplo.env
./instalar.sh --edicao comum   --destino /tmp/raiz --vars chromium/exemplo.env
./instalar.sh --edicao escolar --destino /tmp/raiz --vars chromium/exemplo.env
```

Opções: `--desktop xfce|kde|ambos` (padrão `ambos`) e `--sem-chromium`. Na construção da imagem, o repositório do tenant fornece o arquivo `--vars`. O `chromium/exemplo.env` é só um exemplo.

Depois de instalar numa máquina real, rode `dconf update` e reinicie o `polkit`. O `instalar.sh` não ativa serviços.

## Como a camada comum se combina

- **Navegador.** `chromium/render.py` junta `chromium/camada-comum/*.json` com `chromium/edicoes/<edicao>/10-edicao.json`, troca as variáveis `{{VAR}}` do tenant e grava arquivos JSON disjuntos em `/etc/chromium/policies/managed/`. Uma chave que aparece em dois arquivos de entrada é erro. A edição não repete chave da camada comum, ela só acrescenta as suas (modo anônimo, gerenciador de senhas, allowlist de extensões, listas de URL). A saída é determinística (mesma entrada, mesmos bytes). O `render.py` também grava `navegador.origem.json` com a camada de cada chave.
- **Polkit.** `desktop/polkit/camada-comum/` vale nas três edições. A Escolar acrescenta `desktop/polkit/edicoes/escolar/50-beta-escolar.rules` com ações novas, sem repetir as da camada comum.
- **USBGuard.** `desktop/usbguard/camada-comum/` (rejeita compostos com armazenamento, aceita teclado, mouse e hub) mais `desktop/usbguard/edicoes/<edicao>/50-perfil.conf`. Os arquivos são aplicados em ordem de nome, e todo `reject` vem antes do primeiro `allow`.
- **Demais mecanismos** (dconf, Xfce, KDE, fapolicyd, montagem `noexec`, sudoers) não variam por edição hoje.

## O que o tenant sobrescreve

O contrato (esquema, camadas e precedência) é de `gestao/configuracao-como-codigo`. Aqui só se usam estes pontos:

- Variáveis `BETA_*` do `--vars` (ou do ambiente, que vence o arquivo): órgão, páginas inicial, nova aba, suporte e transparência, proxy (`BETA_PROXY_MODO`, `BETA_PROXY_PAC_URL`), tema, extensões permitidas (`BETA_EXT_PERMITIDAS`, `BETA_EXT_ESCOLAR`), sites da Escolar (`BETA_SITES_ESCOLAR`), web apps do catálogo (`BETA_WEBAPPS`) e Kerberos (`BETA_KERBEROS_AUTH_SERVERS`). Ver `chromium/exemplo.env`.
- Exceção de USB: modelo em `desktop/usbguard/excecao-exemplo.conf.exemplo`. Exceção tem responsável, motivo e prazo, e vem do tenant.
- O tenant não afrouxa trava do núcleo (`locks` do dconf, regras de polkit e de fapolicyd, `noexec`).

## Mapa: política, requisito, teste

Legenda dos testes: **E** = `testes/validar_estatico.py` (sem Docker, roda no `testar.sh`). **C** = `testes/test_chromium.py` (Docker, Chromium real). **S** = `testes/test_sistema.sh` (Docker privilegiado, Debian 13).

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
| USB bloqueado por padrão, exceção por grupo | `desktop/usbguard/` | travas R9, CA6 | E e S (parser, `reject` antes de `allow`, nenhum `allow` de armazenamento, daemon carrega). Exceção real de mesa digitalizadora: só o modelo |
| Elevação polkit (pacote, Flatpak de sistema, rede, AC interna, pkexec) | `desktop/polkit/` | politicas R2 (prova 4); travas R4, R7, CA5 | S (usuário comum negado, TI pede autenticação, `pkexec` negado, nas 3 edições) |
| Evento de negação e de elevação | `polkit.service.d/10-beta-log.conf` | travas R12 | S (mensagem `beta-trava` na saída do `polkitd`). Coleta pelo Wazuh: não testada |
| Escolar: sem rede própria, disco e desligamento | `polkit/edicoes/escolar/` | travas R16, CA12 (parcial) | S |
| Sem `sudo` para o usuário comum | `desktop/sudoers.d/10-beta-ti` | travas R4 | S (`visudo`, comum sem sudo, TI com sudo) |
| `noexec` em `/home`, `/tmp`, `/var/tmp`, `/dev/shm` | `desktop/montagem/` | travas R5, CA2 | S (binário e script negados em montagem real; controle positivo; Flatpak de usuário negado; `systemd-analyze verify`) |
| Allowlist de execução | `desktop/fapolicyd/` | travas R6, CA4 | S (regras compilam, daemon carrega, backend `debdb` registrado, ordem das regras, regra quebrada detectada) |
| Instalação por edição | `instalar.sh` | todas | E (3 edições numa raiz temporária) |

## Testes

```sh
sh testar.sh                    # estático e render.py: sem rede, sem Docker (cerca de 1 s)
BETA_COM_DOCKER=1 sh testar.sh  # inclui Chromium real e travas de sistema (cerca de 5 min)
```

`make test-estacao` roda o `testar.sh` (por `ci/testar.sh`). O teste em contêiner usa a imagem `pol-estacao-beta:debian13` (variável `BETA_IMAGEM_TESTE`); se faltar, constrói de `testes/Dockerfile.debian13` (cerca de 1,6 GB).

## O que não se prova em contêiner `[humano]`

- Boot real, Secure Boot, LUKS e boot por pendrive (travas R10, CA11).
- `fapolicyd` efetivo: negar de fato um binário solto e liberar um do `dpkg` exige o daemon em modo ativo no kernel com `fanotify` completo. O teste só prova que as regras compilam e o backend `debdb` registra.
- Polkit com sessão gráfica real (`Active=yes`, agente de autenticação), USBGuard com dispositivo físico, tela bloqueada de verdade.
- Coleta dos eventos pelo Wazuh e conteúdo dos eventos (R12, CA8, CA10).
- AC interna e ICP-Brasil, token PKCS#11 e Kerberos em VM (R8, CA7).
- Medição de RAM em máquina de 2 GB (CA14).
