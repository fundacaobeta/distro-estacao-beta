# Esquema `beta.bancada/v1`

Formato de saída dos módulos da bancada x86. Um arquivo JSONL por módulo (`saida/<execução>/NN-nome.jsonl`; o `preparar.sh` grava `preparar.jsonl`). Cada linha é um objeto JSON em UTF-8. O contrato legível por máquina é [beta.bancada.v1.schema.json](beta.bancada.v1.schema.json) (JSON Schema 2020-12); o validador é [../validar_bancada.py](../validar_bancada.py) (Python 3.8, só biblioteca padrão). Um teste (`testes/test_bancada.py`) confere que as constantes do validador e o JSON Schema dizem o mesmo.

## Regras gerais

- Campos fora desta lista são rejeitados (`additionalProperties: false`).
- A primeira linha de cada arquivo de módulo é do tipo `ambiente`.
- Nenhum campo leva nome de pessoa, hostname, serial, MAC, e-mail ou caminho `/home/<nome>`. A biblioteca troca esses valores por `<host>`, `<usuario>`, `<email>` e `<mac>` antes de gravar, e o validador (`--privacidade`) recusa o que sobrar.
- Textos são truncados (descrição 400, esperado 400, obtido 600 caracteres) e sem caracteres de controle.

## Campos comuns (todas as linhas)

| Campo | Tipo | Obrigatório | Significado |
|---|---|---|---|
| `esquema` | texto | sim | Sempre `beta.bancada/v1`. |
| `tipo` | texto | sim | `ambiente`, `teste` ou `medida`. |
| `execucao` | texto | sim | Identificador da rodada (`[A-Za-z0-9._-]`, até 64). Igual para todos os módulos da rodada. |
| `modulo` | texto | sim | `NN-nome` do módulo, ou `preparar`. |
| `data_utc` | texto | sim | `AAAA-MM-DDTHH:MM:SSZ`. |

## `tipo: "ambiente"`

Campo `ambiente` (objeto), uma linha por arquivo, a primeira.

| Campo | Tipo | Obrigatório | Valores |
|---|---|---|---|
| `arquitetura` | texto | sim | `uname -m` |
| `kernel` | texto | sim | `uname -r` |
| `cpu_modelo` | texto | sim | modelo do `/proc/cpuinfo` |
| `cpu_nucleos` | inteiro | não | núcleos lógicos |
| `nivel_x86_64` | inteiro 0 a 4 | sim | 0 se não for x86-64; 1 a 4 pela definição do psABI (flags de `/proc/cpuinfo`) |
| `ram_mb` | inteiro | sim | `MemTotal` |
| `disco_livre_gb` | inteiro | não | onde a bancada grava |
| `virtualizacao` | texto | sim | `systemd-detect-virt` (`none` em máquina física, `kvm`, `docker`...) |
| `kvm` | booleano | sim | `/dev/kvm` existe e é gravável |
| `motor` | texto | sim | `docker`, `podman`, `ambos` ou `nenhum` (só conta se `info` funciona) |
| `distro` | texto | sim | `ID` e `VERSION_ID` do `os-release` |
| `uefi` | booleano | sim | `/sys/firmware/efi` existe |
| `secure_boot` | texto | sim | `ativado`, `desativado`, `indisponivel` (sem UEFI) ou `desconhecido` |
| `tpm` | texto | sim | `2.0`, `1.2` ou `ausente` |
| `root` | booleano | sim | uid 0 |
| `systemd` | booleano | sim | systemd como init |
| `sessao_grafica` | booleano | não | `DISPLAY` ou `WAYLAND_DISPLAY` definido |

## `tipo: "teste"`

| Campo | Tipo | Obrigatório | Significado |
|---|---|---|---|
| `teste` | texto | sim | Identificador estável (`[a-z0-9][a-z0-9._-]*`, até 100). Ex.: `lite.polkit.nega.app-install`. |
| `descricao` | texto | sim | Frase curta do que foi verificado. |
| `resultado` | texto | sim | `ok`, `falha`, `pulado`, `info` ou `humano`. |
| `esperado` | texto | não | O que o desenho promete. |
| `obtido` | texto | não | O que foi observado. |
| `motivo` | texto | se `pulado` | Por que não rodou. |
| `criterio` | texto | se `humano` | Critério de sucesso do passo manual. |
| `passo` | inteiro ≥ 1 | se `humano` | Número do passo na ordem do módulo. |
| `evidencia` | texto | não | Caminho relativo de um arquivo de apoio, se houver. |

Semântica do `resultado`: `ok` é obtido igual ao esperado; `falha`, diferente (resultado útil, não erro do pacote); `pulado` não rodou e `motivo` explica; `info` é medida ou observação sem esperado fixo (ou comportamento que o dono já documentou como lacuna); `humano` é um passo para uma pessoa.

## `tipo: "medida"`

| Campo | Tipo | Obrigatório | Significado |
|---|---|---|---|
| `nome` | texto | sim | Mesmo padrão de `teste`. Ex.: `ram-ociosa-usada`. |
| `valor` | número | sim | Valor numérico (inteiro ou decimal; nunca texto). |
| `unidade` | texto | sim | `MB`, `KiB`, `s`, `percent`, `bytes`, `docs`... |
| `contexto` | objeto | não | Pares chave/valor simples (texto, número ou booleano) que dizem em que condição foi medido: `base`, `cpu`, `ram_convidado_mb`, `duracao_s`, `estado`. |

## Exemplo

```jsonl
{"esquema":"beta.bancada/v1","tipo":"ambiente","execucao":"20261217T101500Z","modulo":"05-imagens-bootc","data_utc":"2026-12-17T10:15:03Z","ambiente":{"arquitetura":"x86_64","kernel":"6.12.48+deb13-amd64","cpu_modelo":"Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz","nivel_x86_64":3,"ram_mb":7843,"virtualizacao":"none","kvm":true,"motor":"podman","distro":"debian 13","uefi":true,"secure_boot":"ativado","tpm":"2.0","root":true,"systemd":true}}
{"esquema":"beta.bancada/v1","tipo":"medida","execucao":"20261217T101500Z","modulo":"05-imagens-bootc","data_utc":"2026-12-17T11:02:40Z","nome":"ram-ociosa-usada","valor":412,"unidade":"MB","contexto":{"base":"fedora-bootc","cpu":"host","ram_convidado_mb":2048,"estado":"ocioso-sem-login"}}
{"esquema":"beta.bancada/v1","tipo":"teste","execucao":"20261217T101500Z","modulo":"05-imagens-bootc","data_utc":"2026-12-17T11:40:12Z","teste":"fedora-bootc.rollback","descricao":"[fedora-bootc] bootc rollback volta a v1 (reinicio em 74s)","resultado":"ok","esperado":"digest sha256:...","obtido":"digest sha256:..."}
```

Exemplos completos, válidos e inválidos, em [../testes/exemplos/](../testes/exemplos/). O arquivo `esperado.tsv` dessa pasta diz qual mensagem de erro cada exemplo inválido deve provocar.

## Pacote de relatório (`beta.bancada.relatorio/v1`)

`coletar-relatorio.sh` cria `bancada-<execução>[-<rótulo>].tar.gz` com os `.jsonl`, `preparar.txt`, resumos fixos e um `manifest.json`:

```json
{"esquema":"beta.bancada.relatorio/v1","execucao":"...","rotulo":"E2-notebook-01 ou null","criado_utc":"...",
 "ambiente":{...mesmo objeto do tipo ambiente...},
 "modulos":{"02-politicas-sistema":{"ok":60,"falha":1,"pulado":3,"info":8,"humano":4}},
 "arquivos":[{"caminho":"preparar.jsonl","bytes":1234,"sha256":"..."}],
 "aviso":"..."}
```

## Versionamento

Mudança que não quebra leitor (campo opcional novo, valor novo de `contexto`) mantém `v1`. Mudança que quebra (campo obrigatório novo, enum alterado) vira `v2` e o validador passa a aceitar as duas.
