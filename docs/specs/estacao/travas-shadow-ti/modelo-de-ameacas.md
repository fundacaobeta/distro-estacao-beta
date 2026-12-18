# Modelo de ameaças e lista priorizada de travas

Documento de `estacao/travas-shadow-ti` ([spec](spec.md), R2 e R3, CA1; tarefas T1 e T19). Ele junta o que já existe no repositório e não propõe controle novo. O teste `estacao/politicas/testes/test_criterios.py` (marca `CA1 estacao/travas-shadow-ti`) confere a estrutura: toda trava de `config/nucleo/travas.yaml` aparece na lista com custo e edição, e todo vetor tem trava ou está nas lacunas.

**Fontes.** Travas: `config/nucleo/travas.yaml`. Políticas: `estacao/politicas/`. Bateria de contornos: `estacao/politicas/eventos/bateria/resultados/contornos.tsv` (execução e elevação, uma configuração, sem coluna de edição). Rede por edição: `estacao/politicas/rede/testes/resultados/rede.tsv`. Placar: [PLACAR](../../../PLACAR.md). Decisões D23 (USB), D24 (filtro do aluno) e D25 (userns, `/run/user`, DoH): [USB só leitura](../../../adr/estacao/usb-armazenamento-somente-leitura.md) e [userns, noexec e DoH](../../../adr/estacao/travas-userns-noexec-run-user-e-doh.md).

**O que a evidência prova.** A bateria de 16/12/2026 roda em contêiner privilegiado (Debian 13) e mede o `noexec`, o `sudoers` e o polkit reais. Ela não mede o `fapolicyd` (o kernel do contêiner recusa o `fanotify`) nem o `auditd`. Nas linhas de execução e elevação, 14 de 23 contornos foram bloqueados e 9 passaram. Os 9 estão nas lacunas abaixo. As três linhas de evento (`sim`) do mesmo arquivo não entram nessa conta. Os custos de usabilidade abaixo vêm do que cada trava desativa, segundo as políticas e os ADRs. Nenhum foi medido com servidor de prefeitura. A validação com a TI é a tarefa T20 `[humano]`.

## 1. Atores

| Ator | Quem é | O que pode querer ou fazer | Ameaça da spec (R2) |
|---|---|---|---|
| Servidor público comum | Usuário sem privilégio, edição Comum ou Lite | Instalar um programa "que facilita o trabalho", usar pendrive pessoal, abrir VPN ou DoH para sair do filtro. Quase sempre sem má-fé | A1 insider que instala software; A2 pendrive com malware |
| Aluno | Usuário da edição Escolar, no laboratório | Burlar o filtro de rede, abrir janela anônima, montar disco, instalar jogo | A1; A2 |
| TI do órgão | Grupo `beta-ti`, com `sudo` e polkit | Instalar fora da lista, abrir exceção sem prazo, errar uma política. É também quem aprova as exceções | A1, por erro ou abuso de privilégio |
| Prestador | Terceirizado com acesso físico ou remoto limitado, sem conta de TI | Plugar equipamento próprio, inicializar por pendrive, usar notebook com ferramentas próprias | A2; A3 |
| Atacante externo | Quem já comprometeu uma estação (e-mail, site, pendrive) ou está na mesma rede | Executar código, subir um serviço, varrer a rede, escalar para root | A3 estação comprometida com movimento lateral |

### Ameaças e detecção (R2)

| Ameaça | Como acontece | Prevenção | Detecção (regra Wazuh da Beta, `estacao/politicas/eventos/wazuh/local_rules.xml`) |
|---|---|---|---|
| A1 insider que instala software | AppImage, binário em `/home`, `pip` ou `npm`, Flatpak de usuário, extensão do navegador | `noexec`, allowlist `fapolicyd`, polkit, bloqueio de extensão | 100510 (negação do `fapolicyd`), 100511 (cinco negações em 2 min), 100545 (polkit negou) |
| A2 pendrive com malware | Armazenamento USB, dispositivo composto, boot por mídia removível | USBGuard bloqueia por padrão, armazenamento só leitura (D23), `noexec` na montagem | 100521 (USBGuard bloqueou), 100582 e 100585 (antivírus, surto ou pendrive infectado), 100563 (mount por usuário) |
| A3 estação comprometida, movimento lateral | Varredura, serviço aberto pelo usuário, DNS ou VPN para fora, escalar para root | nftables (entrada fechada, saída só para o resolvedor do órgão), sem `sudo`, sem userns | 100574 e 100575 (entrada negada e varredura), 100571 a 100573 (DNS, DoH e VPN para fora), 100531 e 100541 (sudo e pkexec negados), 100560 e 100565 (política alterada) |

## 2. Ativos e vetores

Ativos protegidos: o sistema de arquivos executável da estação (`/usr`, e a área gravável do usuário com `noexec`), as credenciais e dados do órgão na estação, o filtro de DNS e a rota de saída da rede, a política gerenciada do navegador, e o canal de eventos para o Wazuh.

Cada vetor leva um identificador `V<n>`. A coluna Controle usa os identificadores da [lista priorizada](#3-lista-priorizada-de-travas). A coluna Evidência cita arquivo de teste, `bateria:<contorno>` (primeira coluna do `contornos.tsv`) ou `rede:<teste>` (segunda coluna do `rede.tsv`). Cobertura: `coberto`, `parcial` ou `lacuna`.

| ID | Vetor | Atores | Controle | Evidência | Cobertura |
|---|---|---|---|---|---|
| V1 | Instalar software | Servidor, aluno, TI | `travas.instalacao_sem_ti`, `travas.flatpak_usuario`, `polkit-pacotes-flatpak` | `estacao/politicas/testes/test_sistema.sh` (polkit e Flatpak de usuário negados), `estacao/politicas/desktop/polkit/camada-comum/49-beta-travas.rules` | parcial |
| V2 | Executar binário ou script | Servidor, aluno, atacante | `noexec-areas-graviveis`, `allowlist-fapolicyd`, `userns-fechado`, `noexec-run-user` | `bateria:binario em /home/comum`, `bateria:binario em /tmp`, `bateria:AppImage executado de /home`, `bateria:script com bit de execucao (./x.sh) em /home`, `bateria:pip --user: executar o binario instalado`, `bateria:npm: executar o binario instalado` | parcial |
| V3 | Extensão ou PWA no navegador | Servidor, aluno | `chromium-extensoes-catalogo` | `estacao/politicas/chromium/camada-comum/30-extensoes-e-apps.json`, `estacao/politicas/testes/test_chromium.py` (extensão externa instala sem política e é bloqueada com ela; só em Docker) | parcial |
| V4 | VPN e DoH | Servidor, aluno, atacante | `nftables-saida`, `chromium-doh-desligado`, `doh-lista-atualizada` | `rede:dig @8.8.8.8`, `rede:dig @1.1.1.1 +tls (DoT)`, `rede:dig @1.1.1.1 +https (DoH real)`, `rede:VPN OpenVPN tcp 1194`, `rede:VPN WireGuard udp 51820`, `rede:troca do /etc/resolv.conf para 8.8.8.8` | parcial |
| V5 | USB | Servidor, aluno, prestador | `travas.usb`, `usb-somente-leitura`, `escolar-polkit-e-usb` | `estacao/politicas/testes/test_armazenamento_userns.sh`, `estacao/politicas/testes/validar_estatico.py` (D23: só leitura, exceção válida, vencida, sem prazo), `estacao/politicas/desktop/usbguard/edicoes/escolar/50-perfil.conf` | parcial |
| V6 | Elevação de privilégio | Servidor, aluno, atacante | `travas.sudo_local`, `polkit-pacotes-flatpak`, `escolar-polkit-e-usb` | `bateria:sudo do usuario comum`, `bateria:pkexec do usuario comum`, `bateria:mount -o remount,exec /home pelo usuario comum`, `estacao/politicas/desktop/sudoers.d/10-beta-ti` | coberto |
| V7 | Contorno do navegador | Servidor, aluno | `chromium-restricoes`, `chromium-doh-desligado`, `escolar-anonimo-e-filtro` | `estacao/politicas/chromium/edicoes/escolar/10-edicao.json`, `estacao/politicas/testes/test_chromium.py`, `rede:dig @1.1.1.1 +https (DoH real)` | parcial |
| V8 | Boot por pendrive | Prestador, servidor | `travas.boot_por_pendrive` | | lacuna |
| V9 | Estação comprometida: entrada e varredura | Atacante externo | `nftables-entrada` | `rede:entrada tcp 8000 (servico aberto pelo usuario)`, `rede:entrada SSH 22 vinda da rede da TI` | coberto |

## 3. Lista priorizada de travas

Ordem pelo risco que a trava fecha (primeiro o que permite instalar, executar ou elevar, depois rede, USB e navegador) e, em empate, pelo menor custo. Custo de usabilidade: **baixo** quando quase ninguém percebe, **médio** quando um grupo identificável perde uma tarefa e a TI contorna com uma exceção, **alto** quando a trava impede o trabalho de um grupo ou exige mudança de hardware ou processo. Edição: onde a trava vale. "Todas" quer dizer Lite, Comum e Escolar. Linhas marcadas "(proposta)" têm valor numérico que o dono ainda não confirmou (`proposta: true` em `travas.yaml`).

As dezenove primeiras linhas são os controles de execução, elevação, USB, rede e navegador. As demais são travas de `travas.yaml` que não são de shadow TI, mas obedecem à mesma regra (a camada de baixo só reforça).

| # | Trava | O que fecha | Custo de usabilidade | Quem sente o custo | Edição |
|---|---|---|---|---|---|
| 1 | `travas.sudo_local` | Elevação a root pelo usuário comum | médio | Servidor que "sempre rodou como administrador" e o técnico de campo sem `beta-ti`: pedem à TI. A TI usa `sudo` e polkit | Todas |
| 2 | `travas.instalacao_sem_ti` | Instalação de software pelo usuário | médio | Servidor que instalava um leitor de PDF, um programa de planilha ou um driver de impressora por conta própria; passa a pedir à TI | Todas |
| 3 | `noexec-areas-graviveis` | Executar binário, AppImage e script com bit de execução em `/home`, `/tmp`, `/var/tmp`, `/dev/shm` | alto | Quem usa Wine com prefixo em `/home`, ambiente Python com extensões nativas e Electron instalado no usuário. A TI move para outro caminho ou abre exceção por prazo (medição em `estacao/travas-shadow-ti` CA3) | Todas |
| 4 | `allowlist-fapolicyd` | Script em `/home` lido por interpretador, biblioteca `.so` não confiável, `/run/user` | médio | Quem roda scripts próprios (planilha com macro em Python, rotina de importação); só roda o que veio de pacote. Regras compilam, o efeito real é `[humano]` | Todas |
| 5 | `polkit-pacotes-flatpak` | PackageKit, Flatpak de sistema, `pkexec`, rede, AC interna | baixo | Servidor que clicava em "atualizar" no gerenciador de programas; a atualização vem da TI | Todas |
| 6 | `travas.flatpak_usuario` | `flatpak --user` | baixo | Quase ninguém: o `noexec` e o polkit já fecham. Afeta quem testa programa novo por conta própria | Todas |
| 7 | `nftables-saida` | DNS e DoT fora do resolvedor do órgão, DoH conhecido, VPN por porta, SSH de saída, qualquer porta de saída fora da lista | médio | Quem usa VPN de fornecedor ou SSH para servidor externo (prestador de software, contador); o órgão libera por regra do tenant | Todas (Escolar com lista de permissão para o aluno, D24) |
| 8 | `nftables-entrada` | Entrada de rede, serviço aberto pelo usuário, varredura | baixo | Quem abria compartilhamento ou servidor local de teste; a TI entra por SSH da rede da TI | Todas |
| 9 | `chromium-doh-desligado` | DoH do navegador (`DnsOverHttpsMode = off`, travado) | baixo | Quem queria o "DNS seguro" do navegador; o órgão resolve por DoT interno | Todas |
| 10 | `doh-lista-atualizada` | Lista ampla de DoH atualizada por timer a partir do pacote do tenant (D25) | médio | A lista tem IPs de nuvem compartilhados, e um serviço legítimo no mesmo IP pode cair; ativar o timer é decisão do órgão | Todas |
| 11 | `travas.usb` | USB não aprovado: bloqueado por padrão, compostos rejeitados | médio | Servidor que usa pendrive de outro órgão ou celular como disco; mesa digitalizadora, impressora e câmera precisam de exceção com prazo | Todas |
| 12 | `usb-somente-leitura` | Armazenamento USB: monta `ro,nodev,nosuid,noexec` (D23) | médio | Quem grava no pendrive para levar documento para casa ou para a gráfica; a escrita sai por exceção da TI, por grupo e com prazo (`ate`) | Todas (na Escolar também só leitura, e o antivírus varre o pendrive) |
| 13 | `userns-fechado` | `unshare` de namespace de usuário, que burla o `noexec` (D25) | alto | Flatpak de sistema (`bwrap`) deixa de rodar; ferramentas que usam contêiner de usuário também. O Chromium segue abrindo pelo helper setuid, e a imagem precisa instalar `chromium-sandbox` | Todas |
| 14 | `noexec-run-user` | Execução em `/run/user/UID` (D25) | médio | Aplicativo que executa a partir do diretório de runtime; medir em Xfce, KDE, Flatpak, Wine e Electron (`[humano]`) | Todas |
| 15 | `travas.boot_por_pendrive` | Boot por mídia removível | médio | Técnico que reinstala ou recupera máquina por pendrive: precisa entrar no firmware com a senha da TI. Sem implementação ainda (T22 e T23) | Todas |
| 16 | `chromium-extensoes-catalogo` | Extensões fora do catálogo e instalação por fora da política | médio | Quem usava extensão pessoal (gerenciador de senhas, tradutor); entra por pedido ao catálogo | Todas (lista de permissão por edição) |
| 17 | `chromium-restricoes` | `chrome://flags`, `chrome://inspect`, `view-source:`, ferramentas de desenvolvedor, download de `.rpm` e `.jar` | baixo | Desenvolvedor de intranet e quem precisa inspecionar página; a TI usa outro navegador de teste | Todas |
| 18 | `escolar-anonimo-e-filtro` | Janela anônima e saída fora da lista de permissão (aluno, D24) | médio | Aluno e professor de pesquisa livre: `escola-professor` e `escola-secretaria` ficam com a saída da Comum | Escolar |
| 19 | `escolar-polkit-e-usb` | Conexão de rede própria, montagem de disco, desligar a máquina | médio | Aluno que levava trabalho em pendrive: o pendrive abre só leitura (D23, D-E), e a escrita sai por exceção com prazo | Escolar |
| 20 | `travas.ldap_sem_tls` | Autenticação por LDAP sem TLS | médio | TI com diretório legado sem certificado: precisa habilitar TLS antes de integrar | Todas |
| 21 | `identidade.mfa.exigir_para` | Segundo fator para `beta-admin-tenant`, `beta-suporte` e `beta-ti` | médio | Administradores e suporte, que precisam de segundo fator no celular ou token | Todas |
| 22 | `identidade.sessao.maxima_horas` (proposta) | Sessão com mais de 8 horas | médio | Servidor de plantão de turno longo: precisa autenticar de novo | Todas |
| 23 | `identidade.sessao.ociosa_minutos` (proposta) | Sessão ociosa por mais de 30 minutos | médio | Balcão e UBS, onde a pessoa sai da mesa com frequência; digita a senha de novo | Todas |
| 24 | `identidade.cache_offline_dias` (proposta) | Login offline por mais de 30 dias | baixo | Máquina sem rede por mais de um mês, como notebook de campo: precisa voltar à rede para entrar | Todas |
| 25 | `backup.retencao_dias` (proposta) | Retenção do backup abaixo de 7 dias | baixo | A TI do órgão, no desenho do backup; nenhum usuário final | Todas |
| 26 | `navegador.base` | Navegador padrão fixo em Chromium | baixo | Quem prefere outro navegador; as políticas gerenciadas existem só para o Chromium | Todas |
| 27 | `escritorio.suite` | Suíte de escritório fixa em ArtCraft | médio | Servidor com planilha de macro VBA complexa ou documento com fonte sem métrica livre; a fidelidade de layout está no [PLACAR](../../../PLACAR.md) | Todas |
| 28 | `licencas.custo_zero` | Licença paga | baixo | Órgão que já tem licença de outro produto e quer manter; não afeta o servidor final | Todas |
| 29 | `edicoes.requisitos.ram_minima_mb` | Máquina com menos de 2 GB de RAM | alto | Órgão com parque antigo: as máquinas de 1 GB ficam fora de qualquer edição e pedem troca | Todas |
| 30 | `edicoes.requisitos.arquitetura` | Máquina de 32 bits ou sem x86-64-v2 | alto | Órgão com PCs antigos: não instalam; pedem troca ou ficam no Windows em convivência | Todas |

## 4. Lacunas

O que fica descoberto, com o que o repositório registra para cada caso. Os nove contornos que passaram na bateria estão em L1 a L6.

- **L1. `sh x.sh` e `python3 x.py` em `/home`** (V2). O `noexec` não cobre arquivo lido por interpretador. Só o `fapolicyd` fecharia (regras `70-trusted-lang` e `05-beta-areas-gravaveis`), mas o efeito real não foi provado (`[humano]`). Detecção prevista: Wazuh 100510.
- **L2. `python3 -c` e script por pipe (`cat x.sh | sh`)** (V2). Não há arquivo para o `fapolicyd` avaliar. Fora do alcance das travas. Só detecção por EDR ou tirar o interpretador dos perfis Escolar e Lite.
- **L3. `pip install --user` e `npm install -g`** (V1). A instalação grava em `/home` sem impedimento. O bloqueio é só na execução do binário e do `.so` (contornos de execução bloqueados). Em produção, a TI pode tirar `pip` e `npm` do perfil ou apontar para repositório aprovado.
- **L4. Binário em `/run/user/UID`** (V2). A bateria ainda mostra "passou" porque rodou sem o drop-in de D25. A trava `noexec-run-user` está provada no teste S (remontagem real). Falta medir o custo em sessão gráfica, Flatpak, Wine e Electron (`[humano]`). A bateria precisa ser executada de novo com o drop-in aplicado.
- **L5. `memfd_create` com `fexecve`** (V2). Sem arquivo e fora de qualquer diretório. `vm.memfd_noexec=2` (kernel 6.3 ou mais) pode fechar, mas não foi verificado.
- **L6. `unshare -rm` com `tmpfs` próprio** (V2). O sysctl de D25 fecha (`userns-fechado`), mas a bateria rodou sem ele. Provado em namespace descartável. O interruptor `kernel.unprivileged_userns_clone` do Debian só existe em kernel de máquina real (`[humano]`). Restrição por LSM (AppArmor ou SELinux) no Debian 13: não verificada.
- **L7. Consequência do D25 sobre o Flatpak de sistema** (V2). Com o namespace de usuário fechado, o `bwrap` não roda. Não foi medido em sessão real.
- **L8. `fapolicyd` efetivo** (V1, V2). Negar de fato um binário solto e liberar um de pacote exige o daemon ativo em kernel com `fanotify` completo. Hoje só se prova que as regras compilam e que o backend `debdb` registra. A regra `05-beta-areas-gravaveis` já usa `deny_log`, mas o `contornos.tsv` de 16/12/2026 ainda descreve `deny_audit`; a bateria precisa ser refeita para refletir isso.
- **L9. PWA instalada pelo usuário** (V3). A política declara só `WebAppInstallForceList` (catálogo). Não há política nem teste que mostrem se o Chromium bloqueia a instalação de PWA fora do catálogo. Extensão fora do catálogo está coberta por `ExtensionInstallBlocklist: ["*"]`, mas o teste roda só em Docker.
- **L10. DoH em IP fora da lista e IP literal na porta 443** (V4). O `rede.tsv` mostra "passa" para `DoH em IP fora da lista (203.0.113.7:443)` e `IP literal na 443 (VPN/proxy em 443)`. VPN por nome é papel do filtro de DNS (`servidores/dns-e-filtragem`). IP literal, 4G e dispositivo pessoal fora da rede estão fora do escopo (spec, seção 5). Tráfego IPv6, DoH sobre QUIC e DoQ têm regras, sem teste de tráfego.
- **L11. Boot por pendrive** (V8). Não há trava implementada nem teste. Depende de Secure Boot, LUKS e senha de firmware (T22 e T23 `[humano]`). Detecção em máquina sem esse controle: não existe ainda.
- **L12. Coleta dos eventos pelo Wazuh** (V1 a V8). As regras e decoders são conferidos de forma estática. A entrega ponta a ponta ao manager e a leitura do `audit.log` são `[humano]`. Sem isso, a bateria prova o bloqueio e a origem do evento (`sudo`, `pkexec`, `polkitd`), não a chegada ao Wazuh.
- **L13. TI do órgão e prestador com privilégio.** A TI tem `sudo` e polkit; o abuso é detectado por 100530 e 100546, mas ninguém lê o alerta por padrão em órgão sem TI (pergunta aberta da spec, seção 7). O fluxo de exceção por pull request com `ate` obrigatório é a T16, ainda aberta. Notebook do prestador fora da rede e acesso físico à máquina estão fora do alcance.
- **L14. USB com dispositivo físico** (V5). O teste usa simulador da regra udev e um bloco `loop`. O udev real aplicando `70-beta-usb-somente-leitura.rules`, o udisks lendo `UDISKS_MOUNT_OPTIONS_DEFAULTS` e o USBGuard com dispositivo real não foram vistos (`[humano]`). Disco já montado em escrita quando a exceção vence fica em erro de E/S até ser desmontado. Dispositivo composto (armazenamento mais HID) é rejeitado por inteiro.
- **L15. Contorno do navegador por serviço web** (V7). As políticas fecham DoH, extensão, `chrome://flags` e ferramentas de desenvolvedor. Um proxy ou túnel web em domínio não classificado, em HTTPS na porta 443, passa pelo firewall como tráfego comum (ver L10) e só o filtro de DNS o alcança. As edições Lite e Comum deixam a janela anônima disponível (`IncognitoModeAvailability = 0`); ela não muda o filtro de rede, só o histórico local. O teste do Chromium roda só em Docker.
- **L16. Custo de usabilidade não medido.** Os custos da lista acima são estimativas a partir do que cada trava desativa. A validação com a TI da prefeitura é a T20 `[humano]`.
