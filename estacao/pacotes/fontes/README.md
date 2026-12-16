# Fontes métricas livres da Estação Beta

Fontes livres que substituem, em largura e altura de linha, as fontes da Microsoft mais usadas nos documentos de prefeituras, mais a regra de fontconfig que liga cada nome Microsoft à substituta. Decisão: ADR `estacao/fontes-metricas-livres`. Requisitos: R9, R10 e R11 da spec `estacao/edicoes-e-ambiente-grafico`. Nenhuma fonte da Microsoft entra na imagem.

Os binários **não** ficam no repositório. O repositório guarda o commit fixado, a URL e o sha256 de cada arquivo (`fontes.json`, `SHA256SUMS`), e o script baixa e confere.

## Conteúdo

| Caminho | Para quê |
|---|---|
| `fontes.json` | Manifesto: repositório, commit, arquivos e licenças de cada fonte do Zorin |
| `SHA256SUMS` | sha256 de cada fonte e de cada arquivo de licença (37 arquivos) |
| `scripts/baixar_fontes.py` | Baixa nos commits fixados e confere o sha256. Objetos Git LFS (Intos) são tratados |
| `conf.d/30-beta-metric-aliases.conf` | Regras fontconfig (nome Microsoft para substituta) |
| `teste/` | Testes em contêiner e resultados registrados (`resultado-*.txt`) |
| `empacotamento/` | Camada de imagem (`Containerfile.camada`) e esboço de pacote deb/rpm (`nfpm.yaml`) |

## Inventário de licenças

Conferido em 15/12/2026 na fonte primária (`gh api` em modo leitura): arquivo de licença no commit fixado, cabeçalho de copyright e texto "SIL OPEN FONT LICENSE Version 1.1". O campo "licença" da API do GitHub só foi usado como pista, não como prova (a API devolve `NOASSERTION` para o Smack Dab, embora o `OFL.txt` seja OFL-1.1).

### Substitutas do Zorin

Os três primeiros repositórios são da organização `ZorinOS`. Os demais estão em `muglug` (conta pessoal; o `offaux-fonts` do mesmo autor fixa os mesmos commits e o Zorin 18.2 cita essas fontes). Não achei repositório do ZorinOS para Hindoe UI, Fauxdana, Intos, Outfit Gothic e Carlito26 Light.

| Fonte | Substitui | Licença | URL (commit fixado) | Commit | Arquivo (sha256) | Aprovada |
|---|---|---|---|---|---|---|
| Taquoma | Tahoma | OFL-1.1 (+ aviso DejaVu/Bitstream Vera) | https://github.com/ZorinOS/taquoma/tree/096b3c862107af86f23a836ff30d0b5be07d1877 | `096b3c862107` | `Taquoma-Regular.ttf` `31fd3dddc79cf5bd9169546c8763fdf9263171a789b0dc81c6599f0f3172f36f` | sim |
| Springald | Trebuchet MS | OFL-1.1 (base Cabin) | https://github.com/ZorinOS/springald/tree/f52b9d77b510dcb1616a100abd644282b004abd1 | `f52b9d77b510` | `Springald-Regular.ttf` `9ef4b4b9f7104de9255d8a38c73cc7f0980213de8c2b5bfdca382cc38d46006c` | sim |
| Smack Dab | Impact | OFL-1.1 (base Anton e Oswald) | https://github.com/ZorinOS/smack-dab/tree/4d96e303940f1c797f53e05f72656ffd53312e2b | `4d96e303940f` | `SmackDab-Regular.ttf` `7c7f9d4ba0c8babc030630207150df4220722300df923793606e990c50c99e31` | sim |
| Hindoe UI | Segoe UI | OFL-1.1 (base Hind e Selawik, ambas OFL) | https://github.com/muglug/hindoe-ui/tree/865e07b046f4b4f9a9900a711e76aaf372d496d7 | `865e07b046f4` | `HindoeUI-Regular.ttf` `20aa2def4d886cc066f2ba23c599cb59de0c7273a0ec83e5f28d27db376775e1` | sim |
| Fauxdana | Verdana | OFL-1.1 (base DejaVu Sans) | https://github.com/muglug/fauxdana/tree/9b42542baa6235d57dcb50a709c97ed4b340cc4d | `9b42542baa62` | `Fauxdana-Regular.ttf` `174c4c70f390dc37aa5ec4441db250a06ef5f04999eced2338a34785f69bcb13` | sim |
| Intos | Aptos | OFL-1.1 (base Inter) | https://github.com/muglug/intos/tree/fef9315c14da9e4b23b4c3cac8e718998d4e4736 | `fef9315c14da` | `Intos-Regular.ttf` `4de204b6414d30f9f49b9375dc9b71ccea1683e55ac37de6c8d541abbc760eea` | sim |
| Outfit Gothic | Century Gothic | OFL-1.1 (base Outfit) | https://github.com/muglug/Outfit-Fonts/tree/8df2c26472feb206899ec5ba83a6c41592960b85 | `8df2c26472fe` | `OutfitGothic-Regular.ttf` `8a2c10c02cb7795b6ca6fb555f412ae551fb29f219f63fec80785bb922ed3a69` | sim |
| Carlito26 Light | Calibri Light | OFL-1.1 (base Lato, nome reservado "Lato") | https://github.com/muglug/lato-source/tree/70ca4aaeece201367378f3f903530f62d19dcc4d | `70ca4aaeece2` | `Carlito-Light.ttf` `ccb75da208571248117da649cc5e03b49f89dbb894e108880634e5d0bd0d0b68` | sim, com ressalva |

Os sha256 dos demais pesos (Bold, Italic, Light etc.) e dos arquivos de licença estão em `SHA256SUMS`.

Ressalvas:
- **Carlito26 Light:** o `LICENSE.txt` cita só o copyright do Lato. O nome "Carlito Light" lembra a fonte Carlito (Google/Carlito Project, nome reservado "Carlito"), cujo aviso não aparece nesse repositório. A OFL permite a redistribuição, mas a origem do nome fica como pendência `[humano]` antes de incluir na imagem (R10 exige o aviso de copyright empacotado).
- **Repositórios de terceiro (`muglug`):** um único mantenedor, sem lançamento versionado. Por isso o commit é fixado e o sha256 conferido. Se o repositório sumir, a imagem continua reproduzível só se houver espelho: sugestão de espelhar os cinco commits em `fundacaobeta`.
- **Nomes reservados (RFN):** nenhuma substituta usa um nome reservado de outra fonte (Selawik e Lato aparecem só como origem). Conferir de novo a cada atualização de commit.
- **Marcas:** as regras citam nomes Microsoft (Tahoma, Segoe UI, Aptos etc.) apenas como nomes de família no fontconfig. Não há fonte, logotipo ou arquivo da Microsoft. O parecer sobre o uso dos nomes e de métricas medidas é `[humano]` (já previsto em R11).

### Fontes do Debian 13 (trixie)

Versões e licenças lidas do arquivo `copyright` dos pacotes (`teste/resultado-debian.txt` e `teste/resultado-liberation.txt`).

| Pacote | Substitui | Versão | Licença declarada no pacote | Fonte upstream | Aprovada |
|---|---|---|---|---|---|
| `fonts-crosextra-carlito` | Calibri | 20230309-2 | OFL-1.1 (empacotamento Debian em GPL-2+) | https://github.com/googlefonts/carlito | sim |
| `fonts-crosextra-caladea` | Cambria | 20200211-2 | OFL-1.1 (empacotamento Debian em Apache-2.0) | https://github.com/huertatipografica/Caladea | sim |
| `fonts-liberation2` (pacote de transição) → `fonts-liberation` | Arial, Times New Roman, Courier New | 1:2.1.5-3 | SIL-OFL-1.1 (empacotamento em GPL-2+) | https://github.com/liberationfonts | sim |
| `fonts-croscore` (Arimo, Tinos, Cousine) | Arial, Times New Roman, Courier New | 20201225-2 | OFL-1.1 (o arquivo `copyright` também cita GPL-3+ em arquivos auxiliares) | cabeçalho do pacote aponta `googlei18n/noto-fonts` | sim |

Sha256 dos arquivos instalados estão em `teste/resultado-debian.txt` e `teste/resultado-liberation.txt` (por exemplo `Carlito-Regular.ttf` `f6418f70...c6595`, `Caladea-Regular.ttf` `f1e89927...5153cd`). No Debian 13, `fonts-liberation2` é só um pacote de transição que depende de `fonts-liberation` 2.1.5.

## Regras fontconfig

`conf.d/30-beta-metric-aliases.conf` usa `<alias binding="same">` com `<accept>`: a substituta entra depois do nome pedido, então a regra só vale quando a fonte está instalada. Cobre Arial, Times New Roman, Courier New, Calibri, Cambria (já cobertos pelo Debian, repetidos para o Fedora e o AlmaLinux), Tahoma, Trebuchet MS, Segoe UI, Verdana, Aptos, Century Gothic, Impact e Calibri Light.

Não cobertos: Aptos Display, Aptos Narrow e Aptos Serif (o repositório Intos tem variantes, mas o manifesto só traz o Intos regular), Georgia e Comic Sans.

## Como reproduzir

```sh
# 1. baixar e conferir (usa gh autenticado em leitura e curl)
python3 estacao/pacotes/fontes/scripts/baixar_fontes.py --dest "$DESTINO"
# 2. fc-match em contêiner Debian 13, antes e depois
FONTES_DIR="$DESTINO" estacao/pacotes/fontes/teste/testar_fc_match.sh
# 3. WordCraft na imagem beta-lab:layout (3 DOCX do corpus, passados pelo número)
FONTES_DIR="$DESTINO" CORPUS_DOCX="$CORPUS/docx" estacao/pacotes/fontes/teste/wordcraft_antes_depois.sh 0008 0055 0042
```

O prefixo dos contêineres é `beta-fontes` (variável `PREFIXO`).

## Resultados dos testes (rodados)

**fc-match em Debian 13 (`teste/resultado-fc-match.txt`).** Depois de instalar as fontes e a regra, os 12 nomes pedidos resolvem para a substituta esperada: Calibri para Carlito, Cambria para Caladea, Arial para Arimo, Times New Roman para Tinos, Courier New para Cousine, Tahoma para Taquoma, Segoe UI para Hindoe UI, Verdana para Fauxdana, Trebuchet MS para Springald, Century Gothic para Outfit Gothic, Aptos para Intos, Impact para Smack Dab. Antes (só fontes do Debian), os sete últimos nomes caíam em Liberation Mono, que não é uma fonte de texto proporcional. Com o Calibri Light, o resultado é `Carlito,Carlito Light` com o arquivo `Carlito-Light.ttf`. Isso atende o CA9 (`fc-match Calibri` retorna Carlito e `fc-match Cambria` retorna Caladea). No Debian 13, Arial resolve para Arimo, e não para Liberation Sans, pela regra do próprio Debian.

**Camada de imagem.** `empacotamento/Containerfile.camada` foi construída (imagem local `beta-fontes-camada:teste`, 197 MB) e `fc-match` dentro dela devolveu as substitutas esperadas para Calibri, Tahoma, Segoe UI, Verdana, Trebuchet MS, Century Gothic, Aptos e Impact. O `nfpm.yaml` **não foi testado** (o `nfpm` não está instalado).

**WordCraft (`teste/resultado-wordcraft.txt`, `teste/resultado-pdffonts.txt`).** Imagem `beta-lab:layout`, 3 DOCX do corpus detectados pelo XML: 0008 (Segoe UI, Tahoma, Calibri), 0055 (Verdana, Arial) e 0042 (Segoe UI, Tahoma, Verdana, Calibri). Três estados: A (imagem como está), B (só fontes métricas do Debian) e C (B + substitutas do Zorin + regra).

| DOCX | Nota do CLI em A | Nota em B e C | Páginas A / B / C |
|---|---|---|---|
| 0008 | "Calibri is drawn in Liberation Sans, which measures differently..." | nenhuma | 105 / 104 / 104 |
| 0055 | idem | nenhuma | 42 / 43 / 43 |
| 0042 | idem | nenhuma | 268 / 269 / 269 |

Achados:
1. O CLI imprime a nota **só para o Calibri**, que some quando o Carlito está instalado (B e C). Ele não imprime nota para Tahoma, Segoe UI nem Verdana, nem antes nem depois. Portanto a nota não serve de indicador para essas fontes.
2. A instalação das substitutas do Zorin **não mudou nada** no WordCraft nesses três documentos: as páginas de B e C são iguais, e as fontes embutidas nos PDFs de 0008 e 0055 são idênticas em B e C (Carlito, Liberation, DejaVu Sans, Source Sans 3). O `fc-match` já devolve Taquoma, Hindoe UI e Fauxdana em C, mas o CLI não as usa. Pelo teste, o WordCraft tem tabela própria de substituição (o binário cita Carlito e Caladea e não cita Taquoma, Hindoe, Fauxdana nem Springald) e ignora o fontconfig para esses nomes. Em B o CLI usou Carlito e Arimo/Liberation, o que mostra que a tabela dele reconhece as famílias do Debian.
3. Consequência: o ganho de Taquoma, Hindoe UI, Fauxdana e companhia no ArtCraft depende de o WordCraft consultar o fontconfig ou conhecer esses nomes. O ganho do CA10 só se confirma depois disso. As poucas páginas de diferença entre A e B (+1 ou -1) vêm das fontes do Debian, não das do Zorin.

Limites: são 3 documentos, sem referência do Word, então o teste não mede fidelidade e não substitui o CA10 (99 DOCX). O ambiente é arm64 nativo. Não renderizei páginas para olhar a diferença visual.

## Pendências `[humano]`

- Aceitar ou barrar o Carlito26 Light (ressalva acima).
- Parecer jurídico sobre o uso dos nomes Microsoft nas regras e sobre fontes de métrica compatível (R11).
- Decidir se espelha os repositórios `muglug` em `fundacaobeta`.

## Ajustes sugeridos às specs

- `estacao/edicoes-e-ambiente-grafico`, R10 e CA9/CA10: acrescentar que o WordCraft precisa consultar o fontconfig (ou ganhar na tabela interna Taquoma, Hindoe UI, Fauxdana, Springald, Outfit Gothic, Intos e Smack Dab) para o CA10 valer. Pedido a `aplicativos/beta-apps-artcraft`, respeitando a sala limpa: sem medições de outras suítes.
- R10: o ADR e a spec dizem que Taquoma e Springald são "OFL-1.1 depois de conferir". Conferido: ambas OFL-1.1. Hindoe UI, Fauxdana, Intos, Outfit Gothic e Smack Dab também são OFL-1.1 e podem entrar.
- R10 / ADR: lembrar que Taquoma e Fauxdana derivam do DejaVu Sans, então o pacote leva também o aviso DejaVu/Bitstream Vera (`LICENSE-DejaVu.txt`).

## Empacotamento

Duas formas, as duas a partir do mesmo `SHA256SUMS`:

- **Camada de imagem (preferida, base imutável):** `empacotamento/Containerfile.camada`. Instala as quatro famílias do Debian e copia as do Zorin para `/usr/share/fonts/truetype/beta/<id>/`, os avisos para `/usr/share/doc/beta-fontes/<id>/` e a regra para `/etc/fonts/conf.d/`. No Fedora bootc e no AlmaLinux 10 Atomic, trocar o `apt-get` pelos pacotes `google-carlito-fonts`, `google-crosextra-caladea-fonts`, `liberation-fonts` e `google-croscore-*` (nomes a conferir na base escolhida; não testado).
- **Pacote deb/rpm:** `empacotamento/nfpm.yaml` (pacote `beta-fontes-metricas`, arquitetura `all`, dependência `fontconfig`), para quem instala fora da imagem. Não testado.

O pacote leva, para cada fonte, o arquivo de licença e o `SHA256SUMS`. Se o Carlito26 Light for barrado, remover o item `carlito26-light` de `fontes.json` e a linha "Calibri Light" da regra.
