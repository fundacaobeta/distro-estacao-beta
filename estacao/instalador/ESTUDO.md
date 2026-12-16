# Estudo: motor do instalador da Estação Beta

Escopo: qual motor de instalação combina com imagem bootc (Fedora, Alma) e com Debian, como funciona o modo sem interação e o primeiro boot OEM, e como o instalador descobre o órgão. Specs: `estacao/instalador-e-provisionamento`, `estacao/base-e-build`. ADRs: `estacao/instalador-pergunta-o-uso`, `estacao/imutavel-preferido`. Issues #22, #10, #53.

Marcação: **(verificado)** = li a fonte primária ou rodei nesta rodada. **(não verificado)** = vem de memória, de fonte secundária ou de outra spec do repositório.

## 1. Resumo e recomendação

| Base | Motor recomendado | Por quê |
|---|---|---|
| Fedora bootc, AlmaLinux 10 Atomic (imutáveis) | **`bootc install to-disk`** (ou `to-filesystem` quando houver LVM/LUKS), chamado pelo nosso `motor/instalar.sh` e embalado numa ISO por `bootc-image-builder` ou numa live ISO com um serviço systemd | Zero código de instalador nosso: o bootc particiona, instala o carregador (bootupd) e implanta a imagem. A decisão (manifesto) fica fora e troca de motor sem retrabalho. |
| Mesma base, se a TI quiser tela pronta | Anaconda com kickstart `ostreecontainer` ou `bootc`, **gerado** a partir do manifesto | Reaproveita a interface e o suporte a PXE da Anaconda. Mais peças que o bootc puro. |
| Debian 13 (rootfs OCI, não bootc) | **debian-installer com preseed gerado do manifesto** (`late_command` chama o `beta-firstboot`) | É o motor nativo da base ("desenvolver o mínimo"). Calamares só se o preseed não bastar. |

A recomendação mantém a linha do `plan.md` (motor nativo da base, manifesto como contrato) e acrescenta um fato que muda o desenho: o `bootc` **não tem `--dry-run`**. A simulação do protótipo é, por isso, de dois tipos: (a) `--dry-run` do nosso script, que monta e imprime tudo e não roda o bootc; (b) `--loopback`, que roda o bootc de verdade num arquivo de imagem dentro de um contêiner.

## 2. Evidências por componente

### bootc (Apache-2.0 ou MIT)
- Licença: o repositório traz `LICENSE-APACHE` e `LICENSE-MIT` **(verificado, `gh api repos/bootc-dev/bootc/contents`)**.
- Subcomandos de `bootc install` (1.17.1, rodado no contêiner `quay.io/fedora/fedora-bootc:43`): `to-disk`, `to-filesystem`, `to-existing-root`, `mount`, `finalize`, `ensure-completion`, `print-configuration` **(verificado)**.
- **Não existe `--dry-run`** em `to-filesystem` nem em `to-disk`: conferido na página de manual (https://bootc.dev/bootc/man/bootc-install-to-filesystem.8.html) e no `--help` do 1.17.1 **(verificado)**. O `testar.sh` com `BETA_COM_DOCKER=1` reconfere isso e falha se uma versão futura ganhar a opção.
- Opções úteis ao motor: `--source-imgref`, `--target-imgref`, `--bootloader`, `--karg`, `--root-ssh-authorized-keys`, `--generic-image`, `--stateroot`, `--composefs-backend`, `--replace` (`wipe` ou `alongside`), `--skip-finalize` **(verificado na página de manual)**. `to-filesystem` espera uma raiz **vazia, preparada por outra ferramenta** (a página diz "externally created filesystem structure").
- `to-disk --via-loopback` existe **(verificado no `--help`)**.
- **Execução real:** `bootc install to-disk --via-loopback --filesystem xfs` dentro de um contêiner Docker privilegiado (arm64), com a origem em arquivo (`docker save`), terminou com "Installation complete" em cerca de 3 minutos, num arquivo de 8 GiB: tabela GPT, partição ESP de 512 MiB, raiz xfs e GRUB instalado via bootupd **(verificado, via `motor/instalar.sh --loopback`)**. O que isso **não** prova: boot da imagem resultante (não arranquei em VM), x86-64, Secure Boot, UEFI real, AlmaLinux.
- Dois erros úteis do primeiro teste: com origem inexistente o bootc já tinha particionado o arquivo antes de falhar ("Fetching manifest: ... no such file"). Ou seja, valide a origem **antes** de chamar o bootc. O motor valida o manifesto antes de tudo, mas a existência da imagem fica para a mídia (`--origem-arquivo` ou registro).
- O Fedora documenta duas vias em metal: Anaconda com kickstart e `bootc install` rodando numa live ISO (o exemplo usa a ISO live do Fedora CoreOS e uma unidade systemd injetada por Ignition) (https://docs.fedoraproject.org/en-US/bootc/bare-metal/) **(verificado)**. A mesma página descreve `bootc-image-builder` para gerar uma ISO com a imagem embutida, que instala sem rede **(verificado)**. `bootc-image-builder` é Apache-2.0 **(verificado, GitHub)**.

### Anaconda, WebUI e kickstart (GPL-2.0; WebUI LGPL-2.1)
- Kickstart tem `ostreecontainer` (Fedora 38+, marcado "experimental" na documentação) e o comando `bootc` (Fedora 43+, com `--source-imgref`, `--target-imgref`, `--bootloader`); os dois são mutuamente exclusivos entre si e com `ostreesetup` (https://pykickstart.readthedocs.io/en/latest/kickstart-docs.html) **(verificado)**.
- `%pre` roda scripts no ambiente do instalador antes de buscar a imagem; a página do Fedora usa isso para pôr credencial de registro e autoridade certificadora **(verificado)**. É o ponto onde o manifesto pode ser lido e o resto do kickstart gerado (`%include` de um arquivo escrito pelo `%pre`; a diretiva `%include` consta no índice do pykickstart **(verificado)**, o padrão "gerar no `%pre`" é prática comum **(não verificado nesta rodada)**).
- Licenças: Anaconda GPL-2.0, anaconda-webui LGPL-2.1 **(verificado, GitHub)**. A WebUI existe como projeto ativo (https://github.com/rhinstaller/anaconda-webui). Como se automatiza a WebUI, e se ela serve ao fluxo "TI escolhe o perfil", **(não verificado)**: a documentação oficial que tentei abrir devolveu 404.
- Opção de boot `inst.ks=` para apontar o kickstart por rede: **(não verificado nesta rodada)**.

### Calamares (GPL-3.0-or-later)
- Módulos são "view" (página) ou "job" (tarefa sem tela). Jobs podem ser C++ (qtplugin), Python ou processo externo (não recomendado); o descritor é `module.desc` (https://codeberg.org/Calamares/calamares/raw/branch/calamares/src/modules/README.md) **(verificado)**. Licença do README de módulos: GPL-3.0-or-later **(verificado)**.
- `shellprocess` executa comandos no sistema vivo (`dontChroot: true`) ou no alvo, com expansão de variáveis do armazenamento global (https://codeberg.org/Calamares/calamares/raw/branch/calamares/src/modules/shellprocess/shellprocess.conf) **(verificado)**. Daria para chamar `bootc` por aí.
- `unpackfs` copia imagens `squashfs`, `ext4` ou arquivos para o alvo com rsync **(verificado)**. Não vi suporte a imagem OCI ou bootc **(não verificado que inexista módulo de terceiros)**.
- O repositório do GitHub está arquivado; o desenvolvimento migrou para o Codeberg **(verificado, `gh api` e README)**.
- Conclusão: Calamares encaixa em Debian (desempacota um squashfs ou rootfs, instala GRUB). Para bootc ele disputa o trabalho com o bootupd (o módulo de carregador do Calamares não deve rodar) e exige mais código nosso. Instalação sem interação com o Calamares: **(não verificado)** (a #22 também deixou como "verificar").

### Agama (GPL-2.0)
- Instalador por serviços, vindo do time do YaST; lê perfil JSON ou Jsonnet com particionamento, rede, software e usuário; aceita converter perfis AutoYaST (https://agama-project.github.io/, documentação SUSE em https://documentation.suse.com/sles-sap/16.1/html/SAP-x86-64-agama-autoyast-profiles/index.html) **(verificado por trecho de busca; as páginas do projeto que tentei abrir devolveram 404)**.
- Suporte a imagem bootc: **(não verificado)**. O foco é openSUSE/SLES, que não está entre as bases finalistas. Descartado como motor.

### Subiquity e autoinstall (AGPL-3 no diretório `subiquity/`)
- Autoinstall em YAML; vale para Ubuntu Server 20.04+ e Ubuntu Desktop 23.04+; perguntas sem resposta usam o padrão; seções podem ser marcadas "interativas" (https://canonical-subiquity.readthedocs-hosted.com/en/latest/intro-to-autoinstall.html) **(verificado)**.
- Só instala Ubuntu. Ubuntu saiu das candidatas (`plan.md`). Serve de **modelo de contrato** (respostas completas, campos interativos pontuais), não de motor.

### debian-installer com preseed
- O apêndice B do guia de instalação do Debian trixie cobre preseed: carregar o arquivo (B.2.1), parâmetros de boot (B.2.2), modo `auto` (B.2.3), **servidor DHCP indicando o arquivo de pré-configuração (B.2.6)**, comandos personalizados durante a instalação (B.5.1, `late_command`) e encadeamento de arquivos (B.5.3) (https://www.debian.org/releases/stable/amd64/apb.en.html) **(verificado, índice)**. Detalhes das chaves (`preseed/url`, `late_command`) vêm do guia; não reabri o texto completo **(não verificado nesta rodada)**.
- Debian 13 não tem imagem bootc oficial nesta base; a spec `estacao/base-e-build` trata bootc em Debian como experimental e fora de escopo, e o `Containerfile` do Debian é um rootfs, não uma imagem bootável **(verificado nos arquivos do repositório)**.

### systemd-repart e mkosi (LGPL-2.1-or-later)
- `systemd-repart` cria e cresce partições a partir de `repart.d/*.conf`, deriva UUIDs de uma semente (`--seed`, por padrão o machine-id), suporta LUKS2 com chave em TPM2 (`Encrypt=tpm2`) e factory reset (https://www.freedesktop.org/software/systemd/man/latest/systemd-repart.html) **(verificado)**. Não é instalador nem tem interface.
- Papel previsto: preparar a raiz do `bootc install to-filesystem` quando um perfil exigir disco cifrado com TPM (`dados-sensiveis`, `dados-sigilosos`). **Não testado.** O `to-disk` do bootc já particiona sozinho (vimos a tabela GPT criada), então o repart não entra no caminho padrão.
- `mkosi` monta imagens de disco de várias distribuições e roda `systemd-firstboot` na construção (https://github.com/systemd/mkosi, página de manual) **(verificado)**; licença em `LICENSES/LGPL-2.1-or-later.txt` **(verificado)**. Papel previsto: gerar a imagem de fábrica do Debian (que não é bootc). Não faz parte do caminho bootc, que é gerado por Containerfile no CI.

## 3. Modo sem interação (zero-touch)

| Via | Como o manifesto entra | Estado |
|---|---|---|
| Pendrive com live ISO + `bootc` | Serviço systemd da ISO lê `manifesto.json` da mídia, chama `decisao` (pré-cadastro) e `instalar.sh`. A página do Fedora mostra o mesmo padrão com Ignition **(verificado)** | Fluxo coberto pelo protótipo até o comando; ISO **[humano]** |
| PXE ou HTTP boot | A live ISO sobe por rede e busca pré-cadastro e manifesto no servidor de implantação do órgão | Desenho; não montado |
| Anaconda + kickstart | `%pre` busca o manifesto e gera o kickstart | Desenho; não testado |
| Debian | preseed por DHCP (B.2.6) ou por parâmetro de boot, gerado do manifesto | Desenho; `instalar.sh` sai com código 6 para `motor: preseed` |
| Máquina OEM | Imagem de fábrica sem usuário nem órgão; o primeiro boot roda o assistente | Desenho; `[humano]` |

**Primeiro boot OEM.** `ConditionFirstBoot=` condiciona unidades ao primeiro boot do sistema (e o systemd recomenda ordená-las antes de `first-boot-complete.target`, para repetir se o boot for abortado) (https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html) **(verificado)**. Isso serve ao `beta-firstboot`: ele roda uma vez, gera identidade e segredos na máquina (nunca clonados), pede credencial temporária e aplica o pacote do tenant. O protótipo não inclui o `beta-firstboot` (T5 da spec).

**O que o bootc não resolve sozinho.** Não achei opção do `bootc install` para gravar arquivos no `/etc` da implantação (só `--root-ssh-authorized-keys` e `--karg`). O manifesto e a política preparados em `$DESTINO` precisam chegar ao sistema por outro caminho: `bootc install mount`, que existe no `--help` **(verificado que existe; uso não testado)**, ou entrega no primeiro boot pelo servidor do órgão. É a **principal lacuna do motor** e entra na lista de pendências.

## 4. Como o instalador descobre o órgão (R8)

Ordem do desenho, e o que o protótipo faz:

1. **Número de série consultado no pré-cadastro (principal).** Implementado: `precadastro.py` lê CSV ou JSON (série para perfil), recusa série duplicada, série vazia ou genérica ("To Be Filled By O.E.M.") e arquivo com sha256 diferente do informado. Série ausente ou inutilizável cai na pergunta.
2. **Token ou QR de uso único** para máquina sem registro. Não implementado: precisa do contrato de emissão e revogação de `identidade/servidor-de-identidade` (T13). O manifesto já registra `origem.descoberta = token`.
3. **DHCP ou DNS localiza o servidor de implantação.** O RFC 2132 reserva as opções 128 a 254 para uso local (https://www.rfc-editor.org/rfc/rfc2132.txt) **(verificado)**; o `plan.md` fala em 224 a 254, faixa que vem de um RFC posterior **(não verificado)**. DNS SRV (RFC 2782) como alternativa: **(não verificado nesta rodada)**. O protótipo só **valida** o resultado: o endpoint tem de ser `https` e estar dentro do domínio do tenant (`endpoint_fora_do_dominio` é bloqueio). Isso cobre o DHCP falso que aponta para fora, mas **não** um DHCP falso que aponte para um host legítimo do domínio com certificado válido; contra isso valem a assinatura do manifesto e o token.
4. **Escolha manual** da TI (`descoberta = manual`).
5. **Grupo LDAP** só confirma o perfil depois do ingresso (R8). Fora do instalador.

**Quem responde.** A TI (pergunta, com PIN) ou o pré-cadastro. O PIN nunca fica no repositório: o código guarda só o derivado PBKDF2-HMAC-SHA256 com sal, lido de `BETA_TI_PIN_HASH` ou `BETA_TI_PIN_ARQ`. O servidor do órgão fornece o endereço e os pacotes; nenhum campo do tenant altera perfil, módulos ou edição (teste `test_tenant_nao_injeta_perfil`).

## 5. O que mudou no desenho

1. **Simulação em dois níveis** (por causa do bootc sem `--dry-run`): `--dry-run` imprime, `--loopback` executa num arquivo.
2. **O hash do manifesto cobre só `configuracao`.** Quem respondeu e quando (`origem`) fica fora, senão pergunta e pré-cadastro nunca teriam o mesmo hash (R5). O número de série **não** entra no manifesto; entra o pseudônimo `id_maquina` do inventário, só em `origem`.
3. **Bloqueios no manifesto.** Itens de aviso com gravidade `bloqueio` impedem o motor (CPU v1 em base que exige v2, RAM abaixo do mínimo, disco pequeno, endpoint fora do domínio). Assim o motor continua sem lógica de decisão.
4. **Escolar guarda o desktop.** `edicao: escolar` mais `edicao_desktop: lite|comum`, para o motor escolher a imagem sem inventar uma quarta.
5. **Entrada de hardware = `beta.sonda/v1`** (inventário `beta.inventario/v1` mais OpenGL por hardware, USB e monitores), porque o inventário atual não coleta esses três.
6. **Perfil gravado no inventário** como registro `beta.inventario.perfil/v1`, sem série, com o hash de configuração.
7. **CPU v1 só passa no Debian, por regra configurável.** O manifesto bloqueia CPU abaixo de v2 nas bases `fedora-bootc` e `alma-atomic` (`regras.json`, `bases.*.cpu_nivel_min`). Para a Alma o motivo está no repositório: a imagem oficial é publicada como `amd64/v2` (`estacao/imagens/alma-atomic/Containerfile`). Para o Fedora é a proposta da #53 (`decisao_base.nivel_cpu_minimo: 2`); que o Fedora bootc **exija** v2 **(não verificado)**. Isso pesa no ADR `imutavel-preferido` (ver ajustes sugeridos no README).

## 6. Não verificado, em resumo

- Boot da imagem instalada pelo `--loopback`; x86-64; UEFI e Secure Boot reais; AlmaLinux 10.
- `bootc install mount` e a entrega do manifesto/política ao sistema instalado.
- Anaconda WebUI: automação e suporte a `inst.ks=`; `%pre` gerando kickstart com a edição e o disco do manifesto.
- Calamares: instalação sem interação; existência de módulo de terceiros para bootc.
- Agama com imagem bootc.
- Preseed do Debian 13: chaves exatas e `late_command`; ISO remasterizada; DHCP com o arquivo de preseed.
- DNS SRV e opções DHCP privadas na faixa 224 a 254.
- Gerar ISO com `bootc-image-builder` e o conteúdo do kickstart embutido.
- Acessibilidade (leitor de tela) em qualquer instalador gráfico. A TUI do protótipo usa só linhas de texto numeradas, sem `curses`, o que favorece leitor de tela, mas **nenhum leitor foi testado** `[humano]`.
