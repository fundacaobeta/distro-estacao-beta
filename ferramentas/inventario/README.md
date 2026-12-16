# Inventário de hardware (`ferramentas/inventario/`)

Coleta o hardware de cada máquina de Betim, valida, consolida e sorteia as ondas de homologação por perfil de hardware.

Serve a duas decisões:

1. **Escolha da base.** A regra da #53 (`estacao/base-e-build`, CA8) depende da fração do parque com CPU abaixo de x86-64-v2 ou RAM abaixo de 4 GB.
2. **Ondas de homologação.** `laboratorio/laboratorio-e-benchmarks` (R19, CA13) e `hardware/hardware-e-obsolescencia` (R16) pedem ondas sorteadas e estratificadas, com semente e lista registradas.

Tudo usa só a biblioteca padrão do Python 3.8+, Bash e Windows PowerShell 5.1. Não há dependência paga nem pacote externo.

## Fluxo

```
coletar.ps1 / coletar.sh  ->  <id>.json por máquina (beta.inventario/v1)
validar.py                ->  confere contra esquema/beta.inventario.v1.schema.json
consolidar.py             ->  maquinas.csv, resumo.json, relatorio.md
sortear_ondas.py          ->  onda-NN.csv, plano.json, cobertura.md
```

| Arquivo | Função |
|---|---|
| `coletar.ps1` | Coletor Windows (PowerShell 5.1, sem módulos, sem administrador) |
| `coletar.sh` | Coletor Linux (bash, coreutils, sed, awk) |
| `esquema/beta.inventario.v1.schema.json` | JSON Schema (2020-12) do inventário. Campos não previstos são rejeitados |
| `validar.py` | Validador sem dependências (`--com-jsonschema` confere também pelo pacote, se instalado) |
| `consolidar.py` | CSV e relatório, edição sugerida, regra de decisão da base |
| `sortear_ondas.py` | Sorteio estratificado por ondas |
| `regras.json` | Parâmetros: tolerância de RAM, faixas, edição, limite da regra de decisão |
| `beta_inv.py` | Biblioteca comum (carga, atributos derivados) |
| `testes/` | `unittest`, dados sintéticos e fixtures |

## Como a TI de Betim roda

Cada máquina gera um arquivo `<id_maquina>.json`, em que `id_maquina` é o pseudônimo de 16 hex (SHA-256 do serial; sem serial, do UUID da BIOS; sem UUID, do primeiro MAC). Rodar de novo na mesma máquina sobrescreve o arquivo. Rodar sem administrador funciona nos dois sistemas. No Linux, `root` acrescenta o serial da placa.

**Windows, por GPO (recomendado).** Política de computador, script de inicialização (PowerShell), com o script e a pasta de saída num compartilhamento de rede:

```
powershell.exe -NoProfile -ExecutionPolicy Bypass -File \\servidor\beta$\coletar.ps1 -Saida \\servidor\inventario$
```

A conta do computador precisa de permissão de escrita só na pasta `inventario$` (crie um grupo para isso e não dê leitura a quem não consolida). A pasta guarda um arquivo por máquina. Para repetir a coleta periodicamente, use tarefa agendada em vez de script de inicialização.

**Windows ou Linux, por UEM** (Fleet Free ou OpenUEM, spec `gestao/beta-control-uem`). Distribua o script como tarefa pontual e recolha os JSON pelo mesmo canal do agente. A integração com o agente é da spec do UEM; esta pasta só fixa o formato do arquivo.

**Pendrive** (máquina fora do domínio ou sem rede). Copie `coletar.ps1` ou `coletar.sh` e rode com `-Saida` apontando para o pendrive. No Windows, `.\coletar.ps1 -Saida D:\inventario`. No Linux, `./coletar.sh --saida /media/pendrive/inventario`. Junte as pastas num diretório só antes de consolidar.

**Caminhos.** Nenhum caminho é fixo. A saída vem de `-Saida` / `--saida` ou da variável `BETA_INVENTARIO_SAIDA`.

**Depois da coleta** (em qualquer máquina com Python 3):

```
python3 validar.py inventario/
python3 consolidar.py inventario/ --saida resultado/
python3 sortear_ondas.py inventario/ --saida ondas/ --semente "betim-alpha-2027-01" --ondas 50,250,1000,resto
```

Opções úteis:

- `consolidar.py --limite-pct 10` e `--regras minhas-regras.json` mudam os limites sem tocar no código.
- `sortear_ondas.py --dimensoes ram,cpu,disco,firmware,gpu` muda os estratos.
- `sortear_ondas.py --minimo-primeira-onda N` muda o mínimo por estrato na onda 1.
- `sortear_ondas.py --criterio-avanco` e `--criterio-parada` gravam os critérios no `plano.json`.

## O que é coletado (esquema `beta.inventario/v1`)

Fabricante, modelo e serial. CPU: modelo, núcleos, 64 bits, nível x86-64 e as quatro flags v1 a v4. RAM total. Discos internos (tipo SSD ou HDD, barramento, tamanho). GPU (fabricante, modelo, driver, versão). TPM (presença e versão). UEFI ou BIOS e Secure Boot. Sistema operacional e versão. Impressoras (nome, driver, porta, se é virtual). Rede (tipo e MAC). Avisos de seção que falhou.

Um campo novo nunca muda o significado de um campo existente. Mudança incompatível vira `beta.inventario/v2`.

### Como o nível x86-64 é derivado

A definição é a do psABI x86-64, a mesma que o glibc usa nos `glibc-hwcaps`:

| Nível | Exige, além do anterior |
|---|---|
| v1 | CMOV, CX8, FPU, FXSR, MMX, SYSCALL, SSE, SSE2 |
| v2 | CMPXCHG16B, LAHF-SAHF, POPCNT, SSE3, SSSE3, SSE4.1, SSE4.2 |
| v3 | AVX, AVX2, BMI1, BMI2, F16C, FMA, LZCNT, MOVBE, XSAVE |
| v4 | AVX512F, AVX512BW, AVX512CD, AVX512DQ, AVX512VL |

`nivel_x86_64` é o maior nível suportado. O valor 0 indica CPU sem 64 bits. `null` indica desconhecido ou arquitetura que não é x86.

- **Linux (`coletar.sh`).** O método principal é `ld.so --help` (glibc 2.33 ou mais novo), que lista `x86-64-vN (supported, searched)`. Se o `ld.so` não lista os níveis, o script deriva das flags de `/proc/cpuinfo` com a tabela acima (`abm` é o LZCNT no `cpuinfo`). Quando os dois métodos rodam e divergem, vale o `ld.so` e o JSON ganha o aviso `ld.so_e_flags_divergem_...`. O campo `nivel_metodo` diz qual valeu.
- **Windows (`coletar.ps1`).** Usa `IsProcessorFeaturePresent` (kernel32), que lê o que o Windows detectou por CPUID. Não executa código de máquina e não pede administrador. Cobertura exata: v2 é CMPXCHG16B (PF 14), SSE3 (13), SSSE3 (36), SSE4.1 (37) e SSE4.2 (38). POPCNT e LAHF não têm indicador próprio, mas toda CPU com SSE4.2 tem os dois. v3 é v2 mais AVX (39) e AVX2 (40). BMI, FMA, F16C, LZCNT e MOVBE não têm indicador, e toda CPU com AVX2 vendida até hoje os tem. v4 é v3 mais AVX-512F (41), sem checar BW, CD, DQ e VL. **Limite:** v3 e v4 no Windows são aproximações, e o relatório da regra de decisão só usa o corte v1/v2, que é exato. No Windows 7 e 8 os indicadores 36 a 41 podem vir falsos, e o JSON ganha o aviso `nivel_pode_estar_subestimado_so_antigo`.

### RAM

`ram_mb` é o que o sistema enxerga, abaixo da RAM instalada (vídeo integrado e firmware reservam parte). Uma máquina de 4 GB costuma mostrar entre 3,4 e 3,9 GiB, e a faixa "< 4 GB" não pode contá-la errado. O `consolidar.py` calcula a RAM nominal como o maior tamanho padrão (1, 2, 3, 4, 6, 8, 12, 16...) cujo limiar (tamanho × `ram_tolerancia`, padrão 0,85) a máquina alcança. Faixas do relatório: `<4`, `4-8` (inclui 4 e 8) e `>8`. Se 4 GB com vídeo compartilhado pesado cair abaixo de 0,85, ajuste `ram_tolerancia` em `regras.json` depois de olhar o histograma de `ram_mb` do parque.

### Disco

SSD se algum disco interno for SSD, senão HDD. USB e removíveis ficam de fora. No Windows, o tipo vem de `Get-PhysicalDisk`. Se o cmdlet falhar, o script cai para `Win32_DiskDrive` e só reconhece SSD pelo nome do modelo (aviso `disco_tipo_por_heuristica_sem_get_physicaldisk`). Tipo `desconhecido` fica visível no relatório.

### TPM, UEFI e Secure Boot sem administrador

No Windows, `Win32_Tpm` exige administrador. Sem ele, o script procura o dispositivo "Trusted Platform Module x.y" no PnP e registra o método usado em `tpm.metodo`. UEFI ou BIOS vem de `GetFirmwareType`. Secure Boot vem da chave de registro `HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\State`. No Linux, o TPM vem de `/sys/class/tpm`, o firmware de `/sys/firmware/efi` e o Secure Boot da variável EFI `SecureBoot`.

## Regras do `consolidar.py`

- **Edição sugerida** (`regras.json`, bloco `edicoes`). `Nao_suportada` se a CPU não tem 64 bits ou a RAM nominal é menor que 2 GB. `Lite` se a RAM nominal é menor que 4 GB. `Comum` nos demais casos. Com `comum_exige_ssd: true`, HDD cai em Lite. A edição Escolar depende do uso e não é inferida. `Indefinida` indica que faltou dado.
- **Decisão da base** (`decisao_base`, #53 e `estacao/base-e-build` CA8):
  - Ramo **(a)** se mais de `limite_pct` (10) por cento do parque tem CPU abaixo de v2 **ou** RAM nominal abaixo de 4 GB. O Debian lidera a Lite e a pergunta passa a ser "uma ou duas bases".
  - Ramo **(b)** nos demais casos. Um imutável que passe nos critérios do laboratório lidera Lite e Comum.
  - O ramo (c), Debian com ABRoot se nenhum imutável passar, depende do laboratório e o inventário não o decide.
  - Exatamente 10% fica no ramo (b), porque a regra diz "mais de 10%".
  - O relatório mostra o pior e o melhor caso para as máquinas sem dado e diz se a decisão resiste a elas.
- Os limites (10%, 4 GB, v2) são **proposta** da #53 (P3), ainda sem confirmação do dono. **[humano]**

## Regras do `sortear_ondas.py`

- **Estratos** são a combinação das dimensões escolhidas. Padrão: `ram` (até 2 GB, até 4 GB, acima de 4 GB), `cpu` (abaixo de v2, v2, v3 ou mais), `disco` (ssd, hdd) e `firmware` (uefi, bios). Dimensões extras: `tpm`, `gpu`, `so`. Os cortes de RAM estão em `estratos_ram_gb`.
- **Semente obrigatória.** Fica gravada em `plano.json` e `cobertura.md`, junto com o digest SHA-256 da lista de ids do inventário.
- **Reprodutível.** A ordem de sorteio de cada estrato é a ordem de `sha256(semente|id_maquina)`. Com o mesmo inventário e a mesma semente, o resultado é idêntico em qualquer versão do Python. Inventário diferente muda o digest e deve mudar a semente (ou ser registrado como novo plano).
- **Ondas disjuntas.** Cada onda tira a cota de cada estrato do que sobrou, proporcional ao tamanho restante (método do maior resto). `resto` leva todas as máquinas que sobraram.
- **Onda 1 cobre todos os estratos** (CA13). Cada estrato recebe pelo menos `--minimo-primeira-onda` máquinas (padrão 1). Estrato com menos máquinas que o mínimo entra inteiro e fica listado em `estratos_abaixo_do_minimo`. Se a onda 1 for menor que o número de estratos vezes o mínimo, o programa falha em vez de deixar estrato descoberto.
- **Critérios de avanço e parada** não são inventados aqui. Vão como texto para o `plano.json` e começam como "a definir pelo dono". **[humano]**
- A saída `onda-NN.csv` tem id, estrato e atributos de hardware, sem serial, MAC ou hostname. A TI liga o id ao serial pelo JSON bruto, que fica guardado à parte.

## Privacidade (LGPD)

**Finalidade.** Escolher a base da distro e planejar a homologação. O inventário não serve para monitorar pessoas, medir desempenho de servidores ou fiscalizar uso.

**Minimização.**

- Não coleta nome de usuário, perfil, arquivos, histórico, software instalado nem conteúdo de qualquer tipo.
- O hostname só é gravado com `-IncluirHostname` / `--hostname`. Nome de computador pode revelar o usuário (por exemplo `PC-JOAO`), então use só se a TI precisar localizar a máquina. Sem o hostname, o serial identifica a máquina no patrimônio.
- O esquema rejeita campos não previstos (`additionalProperties: false`), o que barra um campo de usuário acrescentado por engano.
- Porta de impressora de rede grava só o tipo (`IP`, `WSD`), sem endereço. O nome da impressora é gravado como está e **pode conter nome de pessoa** em ambientes que nomeiam impressoras assim. Revise a lista de nomes antes de qualquer publicação.
- `serial` e `MAC` identificam o equipamento. São dado pessoal só se ligados a uma pessoa, o que o inventário não faz. Mesmo assim ficam fora dos CSV do consolidar e do sorteio. Use `-SemMac` / `--sem-mac` se a coleta não precisar de MAC.
- O `id_maquina` é pseudônimo, não anonimização: quem tem o serial recalcula o id.

**Retenção e acesso.** O JSON bruto (com serial e MAC) fica só na TI de Betim, em pasta com acesso restrito. Relatórios e CSV agregados não têm esses campos. Publicar fora de Betim só os números agregados (CA7 de `laboratorio-e-benchmarks`, CA10 de `hardware-e-obsolescencia`). O prazo de retenção do bruto e a base legal formal são decisão do controlador. **[humano]**

## Testes

```
cd ferramentas/inventario
python3 -m unittest discover -s testes
```

Os testes usam caminhos relativos e criam diretórios temporários. `testes/gerar_sinteticos.py --saida DIR` gera os ~7000 inventários sintéticos (distribuição hipotética, ancorada nos números de RAM e armazenamento da #36; **não é o parque de Betim**). Os testes do `coletar.sh` só rodam em Linux e são pulados no macOS. O teste de conferência contra o pacote `jsonschema` só roda se ele estiver instalado.

## O que exige pessoa `[humano]`

- Aprovar a coleta e a base legal (Q8 da spec `laboratorio-e-benchmarks`).
- Publicar o script por GPO ou UEM e criar o compartilhamento com a permissão mínima de escrita.
- Rodar `coletar.ps1` em Windows reais de Betim, em pelo menos um modelo de cada fabricante, e conferir o JSON antes do envio em massa (o script não foi executado em Windows nesta entrega).
- Conferir `nivel_x86_64` de uma amostra de máquinas conhecidas, em especial CPU Celeron, Pentium e Atom, que não têm AVX.
- Confirmar os limites da regra de decisão da base (10%, 4 GB, v2) e os critérios de avanço e parada das ondas.
- Definir o tamanho das ondas, o número de ondas e os estratos exatos (Q9).
- Definir retenção do JSON bruto e quem acessa o compartilhamento.
- Máquinas que não foram coletadas (desligadas, fora do domínio) precisam de busca ativa: o relatório só mede quem rodou o coletor.
