# estacao/instalador/

Protótipo do instalador inteligente da Estação Beta. Spec dona: [estacao/instalador-e-provisionamento](../../docs/specs/estacao/instalador-e-provisionamento/spec.md). ADRs: [estacao/instalador-pergunta-o-uso](../../docs/adr/estacao/instalador-pergunta-o-uso.md), [estacao/edicoes-lite-comum-escolar](../../docs/adr/estacao/edicoes-lite-comum-escolar.md), [estacao/imutavel-preferido](../../docs/adr/estacao/imutavel-preferido.md). Estudo e fontes: [ESTUDO.md](ESTUDO.md).

O instalador tem duas partes que só se falam por um arquivo, o **manifesto `beta.instalacao/v1`**:

```
hardware (beta.sonda/v1)  ─┐
pré-cadastro (serial→perfil) ou pergunta da TI (PIN) ─┼─►  decisao/   ──►  manifesto.json  ──►  motor/instalar.sh  ──►  bootc install
catálogo config/nucleo/perfis.yaml (só leitura) ─────┘   (Python)         (hash, sem segredo)    (sh)
```

- **`decisao/`** lê o hardware, a resposta e o tenant, e escreve o manifesto. Não instala nada.
- **`motor/instalar.sh`** lê o manifesto e executa. Não decide nada. Trocar de motor (bootc, Anaconda, preseed) não muda a decisão.
- **`firstboot/`** roda no primeiro boot do sistema instalado: valida de novo o manifesto que o instalador deixou em `/etc/estacao-beta/instalacao.json`, aplica a política da edição e grava o perfil no inventário. Ver [firstboot/README.md](firstboot/README.md).

## Uso

Da raiz do repositório (PyYAML e jsonschema, como em `config/`: `python3 -m venv .venv && .venv/bin/pip install -r config/ferramentas/requirements.txt`):

```sh
PLAN=".venv/bin/python estacao/instalador/decisao/beta_plan.py"
E=estacao/instalador/decisao/exemplos

# 1. Pré-cadastro (sem interação): serial → perfil
$PLAN plan --sonda $E/sonda-escola-2gb.json --via precadastro --precadastro $E/precadastro.csv \
  --tenant config/tenants/exemplo-betim --endpoint https://implantacao.betim-exemplo.mg.gov.br --saida /tmp/m.json

# 2. Pergunta da TI (texto, com PIN). O derivado do PIN vem de fora do repositório:
export BETA_TI_PIN_HASH="$($PLAN gerar-pin-hash)"        # pede o PIN duas vezes e imprime só o derivado
$PLAN plan --sonda $E/sonda-escola-2gb.json --via pergunta --tenant config/tenants/exemplo-betim --saida /tmp/m.json

# 3. Validar, e instalar em simulação
$PLAN validar /tmp/m.json
sh estacao/instalador/motor/instalar.sh --manifesto /tmp/m.json --aceitar-sem-assinatura \
  --tenant config/tenants/exemplo-betim --maquina-id bt-edu-0001          # --dry-run é o padrão
```

Na máquina real, `--sonda` some e a decisão sonda o próprio hardware (`beta_plan.py sondar`, só Linux; usa `ferramentas/inventario/coletar.sh`, `glxinfo` e `/sys/bus/usb`). `--via auto` usa o pré-cadastro se o arquivo for dado e a pergunta se não.

Códigos de saída do `plan`: 0 ok; 3 manifesto gerado com **bloqueio** (o arquivo é gravado, o motor o recusa); 4 erro (PIN, série ausente ou duplicada, perfil desconhecido, cancelamento).

## Quem responde (R4)

A TI ou o pré-cadastro. O servidor público nunca escolhe.

- `decidir()` só aceita `via` igual a `pergunta` ou `precadastro`; qualquer outra origem dá `via_nao_permitida`. A CLI nem oferece outra.
- Nenhum campo do tenant ou do endpoint altera perfil, módulos ou edição. O endpoint só diz onde está o servidor do órgão e é bloqueado se não for `https` dentro do domínio do tenant.
- A pergunta exige o PIN da TI. O repositório não guarda PIN: só o derivado PBKDF2-HMAC-SHA256 com sal (`pbkdf2-sha256$<iter>$<sal>$<hash>`, 600 000 iterações por padrão), lido de `BETA_TI_PIN_HASH` ou `BETA_TI_PIN_ARQ`. Sem configuração, a pergunta não abre. Três erros encerram.
- Forçar uma edição diferente da sugerida exige justificativa, que fica em `origem.edicao_forcada`.
- O pré-cadastro é um arquivo da TI. Integridade: `--precadastro-sha256` (a TI anota o hash) ou, em produção, assinatura do arquivo (só descrita, ver abaixo).

## Regra de edição (parametrizável em `decisao/regras.json`)

| Condição | Resultado |
|---|---|
| Perfil com `edicao_preferida: escolar` (hoje `escola`, `escola-professor`) | `edicao: escolar`; `edicao_desktop` = o que o hardware pedir (lite ou comum) |
| RAM nominal < 4 GB, **ou** CPU abaixo de v2, **ou** sem OpenGL por hardware | lite |
| Perfil prefere lite (ex.: `portaria`) | lite, mesmo em hardware bom (`respeitar_preferencia_lite`) |
| Demais | comum |

RAM nominal e tolerância 0,85 vêm de `ferramentas/inventario/beta_inv.py` (4 GB nominal vale a partir de 3 482 MB medidos). Sem GPU e sem teste de OpenGL conta como "sem GL". Limiares com **PROPOSTA** (CPU v2 como corte da Comum, mínimo de disco de 32 GB) dependem do laboratório (T23) e do dono `[humano]`.

GPU dedicada ou integrada (`hardware.gpu_tipo`) sai do modelo, não do fabricante: placa Radeon RX/Pro/R9 e NVIDIA contam como dedicada; Vega, `NNNM`, "Radeon Graphics" (APU) e Intel HD/UHD/Iris contam como integrada; o que não dá para afirmar (modelo `pci 1002:xxxx`, Intel Arc) fica `desconhecida` e o perfil que pede GPU dedicada recebe o aviso `gpu_dedicada_a_confirmar` (a TI confirma). Se o coletor passar `tipo` na GPU, esse valor vale primeiro. `gpu_classe` continua sendo só o fabricante.

Avisos (`configuracao.avisos`, gravidade `bloqueio`, `aviso` ou `info`): RAM abaixo do mínimo do perfil, GPU ausente, integrada ou a confirmar quando o perfil pede dedicada, CPU abaixo de v2, sem GL por hardware, disco rotacional, BIOS legado, TPM ausente em perfil de dados sensíveis, edição abaixo da preferida, perfil fora da esfera do tenant, endpoint fora do domínio. **Bloqueios**: RAM abaixo de 2 GB, CPU sem 64 bits, CPU abaixo do exigido pela base, disco abaixo do mínimo, perfil fora da esfera, endpoint fora do domínio.

Periféricos (USB) só geram **módulos sugeridos**; a TI confirma (na pergunta ou na coluna `modulos_extra` do pré-cadastro). Regras iniciais em `regras.json`: leitor de cartão (classe USB `0b`) → `token-icp`; mesas Wacom, Huion e XP-Pen → `mesa-digitalizadora`; Zebra → `impressora-etiqueta`; dois monitores ou mais → `multimonitor`. Os IDs de fabricante **não foram reconferidos** em `usb.ids`.

## Contrato do manifesto `beta.instalacao/v1`

Esquema: [`decisao/esquema/beta.instalacao.v1.schema.json`](decisao/esquema/beta.instalacao.v1.schema.json). Exemplo: [`decisao/exemplos/manifesto-exemplo.json`](decisao/exemplos/manifesto-exemplo.json) (escola, 2 GB, Fedora bootc).

| Campo | Conteúdo |
|---|---|
| `configuracao` | Tudo que se instala e que entra no hash: `edicao`, `edicao_desktop`, `base`, `motor`, `imagem.ref`, `perfil` (cópia do catálogo), `modulos` (perfil + extras), `modulos_sugeridos`, `disco`, `tenant` (órgão, IBGE, endpoint, canal, versão do núcleo), `politica`, `catalogo_sha256`, `hardware` (resumo), `avisos` |
| `hash_configuracao` | sha256 do JSON canônico de `configuracao` (chaves ordenadas, separadores `,` e `:`, UTF-8) |
| `origem` | Auditoria, **fora do hash**: `via`, `descoberta` (serie, token, dhcp, manual), `operador`, `id_maquina` (pseudônimo do inventário, não o serial), `gerado_em`, `edicao_forcada`, e `dhcp_opcao` (opcional, só com `descoberta=dhcp`: o número da opção DHCP de uso local que trouxe o endpoint, de 128 a 254 pelo RFC 2132; `--dhcp-opcao N`, fora da faixa o `plan` recusa) |
| `assinatura` | `estado` (`nao-assinado` ou `assinado`), `prevista` (descrição) e `valor` |

Por que `origem` fica fora do hash: assim a mesma máquina, instalada pela pergunta ou pelo pré-cadastro, gera o **mesmo `hash_configuracao`** (R5, CA3). O hash também não inclui `id_maquina`: duas máquinas com o mesmo hardware resumido e o mesmo perfil têm o mesmo hash.

**Assinatura prevista (só descrita, não implementada).** Algoritmo minisign (Ed25519), a mesma ferramenta que `config/ferramentas/gerar_pacote.py` indica. Escopo: os bytes canônicos de `configuracao` e o `hash_configuracao`. Chave pública do tenant (ou da Beta), fixada no `nucleo.lock` do tenant e nunca na mídia. O motor verifica antes de tocar no disco e recusa assinatura inválida. Hoje o `instalar.sh` já falha fechado: recusa manifesto `nao-assinado` (a menos que se use `--aceitar-sem-assinatura`, só em laboratório) e recusa manifesto `assinado` se `BETA_VERIFICADOR_ASSINATURA` (comando que recebe o caminho do manifesto) não existir.

**Sem segredo no manifesto.** Sem senha, token, chave, série ou dado pessoal. A credencial de ingresso é temporária e entra no primeiro boot (R9), fora deste contrato.

## Motor (`motor/instalar.sh`)

Valida o manifesto (esquema, hash, catálogo, bloqueios, assinatura) e só então: renderiza a política da edição com `estacao/politicas/instalar.sh` na raiz de preparo (conferência; quem a aplica no sistema é o `beta-firstboot`); gera o pacote do tenant com `config/ferramentas/gerar_pacote.py` e a configuração da máquina com `compor.py`; grava o manifesto (`etc/estacao-beta/instalacao.json`, 0644), o selo sha256 (`instalacao.sha256`, 0644), a configuração composta (0600) e o perfil provisório (`var/lib/estacao-beta/inventario/perfil.json`); e monta o comando `bootc install to-disk`. Nenhuma dessas interfaces foi reescrita.

| Modo | O que faz | Toca em disco? |
|---|---|---|
| `--dry-run` (padrão) | Faz tudo acima numa raiz de preparo (`--destino` ou uma pasta temporária removida ao sair) e **imprime** o comando bootc e a lista do que será entregue ao sistema instalado | Não |
| `--loopback ARQ.img` | Roda `bootc install to-disk --via-loopback` e em seguida `motor/entregar.sh`, dentro de um contêiner privilegiado (`--executor docker\|podman`), num arquivo | Só o arquivo. O contêiner recebe `-v /dev:/dev` e `--privileged`: use em máquina de laboratório |
| `--executar --disco X --confirmo-apagar X` | Instala no disco, que é apagado por inteiro, e entrega do mesmo modo | Sim. **Não testado** `[humano]` |

**Como o manifesto e a política chegam ao sistema instalado** (issue #66; estudo e provas em [ESTUDO.md](ESTUDO.md) §7):

1. `bootc install to-disk` grava a imagem.
2. `entregar.sh` monta a partição `root`, abre a implantação com `bootc install mount --sysroot X --latest Y` (`/usr` somente leitura, `/etc` e `/var` graváveis) e copia só `etc/estacao-beta` e `var/lib/estacao-beta`.
3. A imagem já traz o `beta-firstboot`, a unidade, o esquema, o catálogo e a árvore de políticas ([firstboot/Containerfile.trecho](firstboot/Containerfile.trecho)). No primeiro boot a unidade valida o manifesto (selo, esquema, hash, catálogo) e aplica a política da edição. Manifesto adulterado depois de instalado é recusado e nada é aplicado.

No **Debian** (`motor: preseed`) o `instalar.sh` gera o preseed com [`motor/preseed.py`](motor/preseed.py) e o manifesto vai dentro dele (base64, bytes originais) para o `preseed/late_command` gravá-lo em `/etc/estacao-beta/instalacao.json` com o selo ao lado. Só o `--dry-run` está pronto (gera o arquivo e lista as chaves; `--preseed-saida ARQ` escolhe onde gravar; `--disco /dev/X` entra em `partman-auto/disk`). ISO remasterizada ou PXE e a instalação em si são `[humano]`. Chaves do preseed conferidas contra o exemplo oficial do Debian 13 (`motor/preseed-chaves-debian13.txt`); o que não foi conferido sai marcado `(nao verificado)` no próprio arquivo: nome das tarefas do `tasksel` (`xfce-desktop`, `kde-desktop`), o pacote `estacao-beta-firstboot` (ainda não existe) e o `base64` do `in-target`. Senha e conta da TI não vêm do manifesto: `--ti-usuario` com `--ti-senha-crypt-env VAR` (hash crypt(3) numa variável de ambiente); sem isso o preseed não cria usuário nem root.

O **bootc não tem `--dry-run`** (ver [ESTUDO.md](ESTUDO.md)). Por isso o `--dry-run` é nosso e o `--loopback` é a prova de que o bootc instala.

Saídas do motor: 0 ok, 1 manifesto inválido ou adulterado, 2 uso, 3 bloqueio, 5 assinatura, 6 motor não suportado (Debian fora do `--dry-run`).

## Testes

`sh estacao/instalador/testar.sh` (cerca de 17 s, sem rede e sem Docker) roda 125 testes:

- `decisao/testes` (89): regra de edição com 13 combinações de RAM, CPU, GPU e OpenGL; GPU dedicada, integrada e desconhecida (APU AMD); faixa 128 a 254 da opção DHCP; avisos; 39 perfis do catálogo gerando manifesto válido; escola em 2 GB e 8 GB; perfil CAD em 4 GB; equivalência pergunta × pré-cadastro (6 máquinas, mesmo hash e mesmo manifesto fora de `origem`); PIN; pré-cadastro; manifesto adulterado (com e sem refazer o hash); servidor e tenant sem poder escolher perfil; endpoint falso; varredura de segredos; e o motor em `--dry-run` (política e pacote aplicados, manifesto, selo e modos, perfil gravado, recusas, preseed do Debian).
- `firstboot/testes` (21): ver [firstboot/README.md](firstboot/README.md).
- `motor/testes` (15): o preseed gerado, chave a chave, contra a lista oficial do Debian 13 (chave, dono e tipo), bytes do manifesto no `late_command`, selo, entradas perigosas e ausência de segredo.

`BETA_COM_DOCKER=1` (Docker, imagem local `quay.io/fedora/fedora-bootc:43`): confere que não existe `--dry-run` no bootc e que existem `--via-loopback` e `install mount`; constrói a imagem `beta-instalador-teste:fedora43` (base mais o trecho do firstboot) e roda a `beta-firstboot.service` sob systemd 258 em contêiner (14 verificações: íntegro, adulterado, sem manifesto). `BETA_LOOPBACK_COMPLETO=1` além disso instala num arquivo de imagem de 8 GiB (minutos, cerca de 3 GB de disco em `BETA_SAIDA_LOOPBACK` ou numa pasta nova em `/tmp`) e roda `motor/testes/prova-disco.sh` sobre o disco gravado (29 verificações). O script remove só o que criou (pasta, contêineres e a imagem de teste, se ele a construiu). O catálogo `config/nucleo/perfis.yaml` é lido, nunca editado (o teste confere o sha256 e o mtime).

Para regenerar os exemplos: `.venv/bin/python estacao/instalador/decisao/exemplos/gerar.py`.

## O que exige pessoa `[humano]`

- Hardware real: sondagem (`coletar.sh`, `glxinfo`, USB), tabela de IDs de periféricos e calibração do corte de CPU (T23).
- ISO híbrida UEFI/BIOS, live ISO com o serviço de instalação, PXE/HTTP boot, bootc-image-builder.
- Boot da imagem instalada, Secure Boot, TPM, AlmaLinux e x86-64 (o `--loopback` rodou só em arm64 com Fedora bootc 43).
- Emissão, validade e revogação do token/QR; credencial temporária de ingresso; primeiro boot OEM (o `beta-firstboot` já valida e aplica a política, mas só foi provado em contêiner com systemd e em chroot na imagem instalada; ver ESTUDO.md §7 para o que só o boot real prova).
- Assinatura real do manifesto e do pré-cadastro e a verificação no motor.
- Instalação em disco real (`--executar`) e acessibilidade com leitor de tela.
- Decisão do dono sobre as perguntas em aberto da spec (manifesto como contrato central, forma de entrega da máquina OEM, onde fica o inventário por série).

## Limites conhecidos

- O manifesto, o selo e a política chegam ao sistema instalado (provado em arquivo de imagem), mas o **boot** dessa imagem nunca foi feito (SELinux com política carregada, kernel, initramfs, UEFI). Ver ESTUDO.md §7.
- Selo e hash não impedem quem tem root de refazer os dois. A assinatura do manifesto continua só descrita; o firstboot recusa manifesto `assinado` em vez de fingir que verifica.
- O pacote do tenant ainda não gera `/etc/estacao-beta/politica.env`: sem ele a política do Chromium usa as URLs de exemplo (`exemplo.gov.br`).
- O instalador deixa a conta de ingresso no domínio para depois: nada cria usuário local no bootc.
- Debian: só `--dry-run` do preseed; o pacote `estacao-beta-firstboot` não existe, então o Debian recebe o manifesto mas nada o aplica até esse pacote sair. Anaconda e Calamares: só estudo.
- `gpu_tipo` por modelo cobre as famílias comuns; o coletor ainda não informa a classe PCI nem o `boot_vga`, então GPU de modelo desconhecido cai em `desconhecida` (a TI confirma).
- O catálogo não tem o campo "uso é laboratório" separado de "escola": a Escolar sai de `edicao_preferida: escolar` (`escola`, `escola-professor`). Outros usos de laboratório precisam forçar a edição ou ganhar um perfil.
- `imagem.ref` usa `registro.exemplo.invalid`: o registro real é decisão de `estacao/base-e-build`.
- O DHCP falso apontando para um host legítimo do mesmo domínio não é barrado pela validação do endpoint. Quem cobre isso é a assinatura do manifesto (ainda não implementada).

## Ajustes sugeridos às specs (não editei `docs/`)

1. `estacao/instalador-e-provisionamento` plan §3: trocar os campos do manifesto pelos de `beta.instalacao/v1` (`configuracao` + `hash_configuracao` + `origem` + `assinatura`); registrar que o hash exclui `origem` por causa de R5; acrescentar `edicao_desktop` à Escolar; acrescentar `beta.sonda/v1` ao contrato do `beta-probe` (inventário mais OpenGL, USB e monitores); trocar "opção privada (224–254)" por "128–254 conforme o RFC 2132" (o `plan` já recusa fora dessa faixa e grava `origem.dhcp_opcao`).
2. Mesma spec, T2, T3, T7 e T8: marcar como cobertas por protótipo (esquema, regra, pergunta, pré-cadastro e hash). T4 fica parcial (dry-run e loopback, sem VM). T14 fica aberta.
3. `estacao/base-e-build` e ADR `imutavel-preferido`: registrar que o `bootc install` não tem `--dry-run`, que `to-disk --via-loopback` roda em contêiner e que CPU abaixo de v2 não instala nas bases imutáveis pela regra atual (Alma `amd64/v2`; Fedora é proposta da #53). Máquinas v1 do parque ficam só no Debian, que não é bootc.
4. `gestao/inventario-auditoria-lgpd`: definir o registro `beta.inventario.perfil/v1` (hoje só no protótipo) e o campo de perfil no inventário.
5. `config/nucleo/perfis.yaml` (dono `estacao/instalador-e-provisionamento`): se "laboratório" deve gerar a Escolar, ele precisa de um perfil próprio ou de um campo. Não editei o catálogo.
6. `ci.yml`: o passo `make test-estacao` já instala PyYAML e jsonschema antes; nada a mudar. Python 3.12 do CI cai em `tar.gz` onde o 3.14 usa `zstd` (o teste aceita os dois).

## Estrutura

```
estacao/instalador/
├── ESTUDO.md  README.md  testar.sh
├── decisao/
│   ├── beta_plan.py            ponto de entrada
│   ├── beta_decisao/           catalogo, hardware, decidir, pergunta, precadastro, ti, validar, cli
│   ├── regras.json             limiares e mapas parametrizáveis
│   ├── esquema/                beta.instalacao.v1.schema.json
│   ├── exemplos/               sonda, pré-cadastro (CSV) e manifesto de exemplo; gerar.py
│   └── testes/                 89 testes com hardware sintético
├── motor/
│   ├── instalar.sh             valida, prepara, instala (dry-run, loopback, executar) e usa o preseed no Debian
│   ├── entregar.sh             entrega manifesto e dados da instância à implantação (bootc install mount)
│   ├── preseed.py              preseed do Debian 13 gerado do manifesto
│   ├── preseed-chaves-debian13.txt   chaves do exemplo oficial (fonte e sha256 no cabeçalho)
│   └── testes/                 test_preseed.py e prova-disco.sh (Docker)
└── firstboot/
    ├── beta-firstboot          primeiro boot (Python, stdlib + PyYAML)
    ├── beta-firstboot.service  unidade systemd
    ├── beta.inventario.perfil.v1.schema.json
    ├── Containerfile.trecho    o que a imagem acrescenta
    └── testes/                 test_firstboot.py e prova-systemd.sh (Docker)
```
