# Spec estacao/travas-shadow-ti — Travas contra shadow TI sem quebrar o trabalho

## 1. Contexto

A #7 define como garantir que só software, dispositivos e serviços aprovados sejam usados na estação sem inviabilizar o trabalho. O dono decidiu que nenhuma instalação acontece sem a TI: nem Flatpak, nem AppImage, nem binário em `/home`. Imutabilidade protege `/usr`, não `$HOME`. Um usuário sem `sudo` ainda pode, em tese, instalar um Flatpak por usuário (`flatpak --user`) ou baixar um AppImage e executá-lo. As travas que fecham isso (`noexec`, allowlist de execução, MAC) valem em qualquer base. Comentários da #7 acrescentaram que as travas são prevenção e que a detecção do contorno vem de Wazuh, auditd e osquery, e que o DNS é barreira leve, não parede.

## 2. Objetivo

Impedir instalação e execução de software não aprovado, dispositivo não aprovado e elevação de privilégio não auditada, gerando evento de cada tentativa, com exceções por perfil e com prazo, medindo o custo de usabilidade de cada trava.

## 3. Requisitos

- **R1. Definição de shadow TI.** Software não aprovado, nuvem pessoal, mensageria pessoal, IA generativa não aprovada, dispositivo USB não aprovado, VPN ou proxy próprio e root local.
- **R2. Threat model.** Resumido, com pelo menos três ameaças e a detecção de cada uma: (1) insider que instala software, (2) pendrive com malware, (3) estação comprometida que tenta movimento lateral.
- **R3. Lista priorizada de travas.** Cada trava tem o custo de usabilidade preenchido.
- **R4. Sem `sudo` local.** O usuário comum não tem `sudo`. Elevação pontual é por ação (polkit) com registro, ou por regra de sudo vinda do diretório.
- **R5. `noexec`.** `/home`, `/tmp` e `/var/tmp` são montados com `noexec`, com exceção pela TI. `/run/user` também é montado com `noexec` (`estacao/travas-userns-noexec-run-user-e-doh`, D25). O efeito colateral em Wine (prefixo em `/home`), ambientes Python e Electron é medido.
- **R6. Allowlist de execução.** `fapolicyd` (empacotado no Debian 13 como 1.3.4-1) ou SELinux/AppArmor fecham o que o `noexec` não fecha. A base de confiança vem do gerenciador de pacotes. O backend dpkg do `fapolicyd` no Debian é validado.
- **R7. Flatpak.** O Flatpak de sistema só instala a partir do remote fixo da Beta, com instalação por usuário comum bloqueada via polkit (`org.freedesktop.Flatpak.app-install` e correlatas). O Flatpak de usuário (`~/.local/share/flatpak`) fica fechado por `noexec`, `fapolicyd` ou SELinux. Validar se o runtime bwrap em `noexec` falha como esperado.
- **R8. Loja interna.** O repositório de pacotes e de Flatpak aprovado só contém artefatos assinados pela Beta, com SBOM, conforme `seguranca/cadeia-de-software-segura`.
- **R9. USB.** USBGuard bloqueia por padrão. Exceção por classe e grupo, com data de validade. Armazenamento USB fica **só leitura por padrão em todas as edições, inclusive a Escolar**; a escrita é liberada por pedido à TI, com prazo e registro. HID e token são sempre permitidos (`estacao/usb-armazenamento-somente-leitura`, D23). Bluetooth segue a regra de exceção por classe e grupo.
- **R10. Boot e integridade.** Secure Boot onde houver UEFI com Secure Boot. Em máquina sem UEFI ou sem Secure Boot, o controle fica em LUKS, senha de firmware e imagem gerenciada. Boot por pendrive é bloqueado por firmware ou detectado. Com imagem imutável, a verificação é "o sistema bate com o digest da imagem assinada".
- **R11. Rede na estação.** Firewall local nftables. Saída 53 e 853 só dos resolvedores do órgão. DoH conhecido é bloqueado, e um timer atualiza a lista ampla de DoH com fonte e hash registrados; falha de atualização mantém a lista anterior (D25). O navegador tem DoH desligado e travado (`estacao/navegador-gerenciado`). Servidor de DNS, categorias e modo auditoria de 30 dias são de `servidores/dns-e-filtragem`.
- **R12. Eventos viram sinal.** Negações do `fapolicyd`, bloqueios do USBGuard, uso de `sudo` e polkit, mudança em arquivos de política e tentativa de boot por pendrive vão a um coletor neutro: na Comum, o BETA Agente (lê o journal e o `audit.log`, `gestao/limite-de-dois-agentes-residentes`); no servidor, o Wazuh; e o agente Wazuh na estação só onde o perfil de risco pedir, sem passar de 2 agentes residentes. Sem evento, a trava bloqueia sem ninguém saber. O `fapolicyd` só chega ao journal e ao coletor com a decisão `deny_log` (a `deny_audit` grava apenas no `audit.log`), e o `polkit.log()` exige o drop-in do `polkitd` sem `--no-debug`. Os IDs 100500 a 100599 do Wazuh são da Beta.
- **R13. Exceções.** Cada exceção é política com responsável, motivo e prazo, gera evento próprio e é pedida por pull request no repositório do tenant. Exceção sem validade é rejeitada pela CI.
- **R14. Privacidade.** Coleta-se evento de segurança e inventário, não URL navegada, conteúdo de arquivo nem tela. O que é coletado e por quanto tempo está em `gestao/inventario-auditoria-lgpd`.
- **R15. Inventário de software aprovado.** Há uma única fonte (osquery/Fleet ou syscollector do Wazuh), para não haver duas listas divergentes.
- **R16. Edições.** A edição Escolar herda as travas e acrescenta o filtro de DNS mais restrito e o perfil de laboratório. As travas valem nas quatro edições (na Workstation, com as exceções por perfil de `estacao/workstation-excecoes-as-travas`).
- **R17. Bateria de contornos.** Uma bateria automatizada executa os contornos e confere o bloqueio e o evento.

## 4. Critérios de aceite

- **CA1 (R2, R3).** Documento com threat model (3 ameaças e detecção de cada uma) e lista priorizada de travas com a coluna "custo de usabilidade" preenchida para todas. Documento: [modelo-de-ameacas.md](modelo-de-ameacas.md).
- **CA2 (R4, R5, R6, R7, R17).** A bateria executa: Flatpak de usuário, AppImage, binário em `/home` e em `/tmp`, script, `pip` e `npm`, troca de resolvedor, boot por pendrive, USB não aprovado e elevação de privilégio. Os contornos que a bateria da rodada de 16/12/2026 mostrou **fora do alcance das travas** ficam listados e têm detecção prevista (Wazuh e auditoria), em vez de bloqueio: `python3 -c` e script por pipe, `sh x.sh` e `python3 x.py` em `/home` (só o `fapolicyd` fecharia, ainda não provado), binário em `/run/user`, `memfd_create` com `fexecve`, `unshare -rm` com `tmpfs` próprio e a instalação por `pip` e `npm` (o bloqueio é só na execução). Todo contorno que passa gera pelo menos um alerta ou fica registrado como risco aceito pelo dono.
- **CA3 (R5).** O efeito de `noexec` em Wine, ambientes Python e Electron está medido, e cada caso de quebra tem solução registrada (exceção por prazo, prefixo em outro caminho ou outra forma de entrega).
- **CA4 (R6).** O `fapolicyd` no Debian 13 reconhece binário instalado por `dpkg` como confiável e nega binário solto. Se o backend dpkg não funcionar, a alternativa é registrada.
- **CA5 (R7).** Usuário comum não instala Flatpak de sistema. O Flatpak de usuário não executa.
- **CA6 (R9).** USB de armazenamento monta só leitura, e a escrita só funciona com exceção da TI com prazo e registro. Teclado, mouse e token continuam permitidos. USB de mesa digitalizadora, em perfil de arte, é permitido por exceção com prazo.
- **CA7 (R11).** Troca de resolvedor, DoH no Chromium, DoT na porta 853 e VPN por porta falham ou geram alerta (firewall nftables em `estacao/politicas/rede`, provado com `nft` real em contêiner). VPN por nome é papel do filtro de DNS. IP literal e 4G ficam documentados como fora do alcance.
- **CA8 (R12).** Cada evento do CA2 chega ao coletor de teste com tipo, máquina e horário. Na Comum o coletor lê o journal e o `audit.log` pelo BETA Agente; o Wazuh recebe os mesmos eventos no servidor e onde o perfil de risco pedir.
- **CA9 (R13).** Exceção sem data de validade reprova a CI. Exceção com validade vencida é removida pela reconciliação.
- **CA10 (R14).** Uma amostra de eventos coletados não contém URL navegada, conteúdo de arquivo nem tela.
- **CA11 (R10).** Em máquina com Secure Boot, um pendrive não assinado não inicia. Em máquina sem UEFI, o disco é cifrado com LUKS e o firmware tem senha, e o teste de boot por pendrive gera evento ou é bloqueado.
- **CA12 (R16).** A edição Escolar bloqueia domínio da categoria de shadow TI que a Comum só audita.
- **CA14 (R5, R11).** `unshare` de namespace de usuário falha para o usuário comum e o Chromium continua abrindo. Binário executado em `/run/user` falha. A lista de DoH é atualizada pelo timer e uma atualização com hash errado é recusada (D25).
- **CA13 (R1, R8).** Instalação de pacote fora do repositório aprovado falha.

## 5. Fora de escopo

- Servidor de DNS, listas, categorias e modo auditoria: `servidores/dns-e-filtragem`.
- Sensores, regras e quem lê o alerta: `seguranca/deteccao-e-resposta`.
- Pipeline de assinatura, SBOM e varredura: `seguranca/cadeia-de-software-segura`.
- Mecanismo de entrega das políticas e reação a alteração local: `estacao/politicas-da-estacao`.
- Esquema do pedido de exceção e CI do repositório do tenant: `gestao/configuracao-como-codigo`.
- Atestação por TPM e IMA (porte G).
- IDS de rede no desktop. Vigilância de URL, conteúdo ou tela.
- Bloqueio de IP literal, 4G e dispositivo pessoal fora da rede.
- 802.1X e controle de acesso à rede (NAC): ficam numa onda posterior à 1.0, depois do inventário de rede (`seguranca/nac-802-1x-apos-a-versao-1`, D14).

## 6. Dependências

- Specs: `estacao/politicas-da-estacao`, `estacao/navegador-gerenciado`, `estacao/base-e-build` (MAC, `fapolicyd`, `noexec` na base), `servidores/dns-e-filtragem`, `seguranca/cadeia-de-software-segura`, `seguranca/deteccao-e-resposta`, `gestao/beta-control-uem`, `gestao/configuracao-como-codigo`, `gestao/inventario-auditoria-lgpd`, `aplicativos/compatibilidade-windows` (Wine com `noexec`), `identidade/identidade-na-estacao` (sudo por diretório).
- ADRs: `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)), `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/gestao/tudo-como-codigo.md`, `docs/adr/estacao/base-da-distro.md` (proposto).

## 7. Perguntas em aberto

- O Wine em prefixo no `/home` precisa funcionar com `noexec`? Se sim, qual a solução (#53, pergunta 6)?
- Camadas de execução: `noexec` mais allowlist (sugestão da #2, rodada 3, P6) ou só uma das duas? O dono não respondeu.
- Categorias de shadow TI por padrão, e alerta de tentativa para quem em órgão sem TI (#7, comentário de DNS)?
- IA generativa não aprovada: auditoria por padrão com bloqueio por decisão do órgão, e bloqueio padrão em escola e áreas de dado sensível? A sugestão é essa; o dono não respondeu.
- Como diferenciar serviço aprovado e pessoal do mesmo fornecedor, onde o DNS não separa? Fora do alcance do DNS.
- Secure Boot: cadeia própria nas máquinas vendidas pela Beta e MOK nas demais (#2, rodada 1, P8, sugestão)? Sem resposta.
