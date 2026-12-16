# Laboratório e benchmarks (nível 1: contêineres)

Scripts, manifestos e resultados da rodada 1 do laboratório. A spec é `docs/specs/laboratorio/laboratorio-e-benchmarks` (contratos JSONL no `plan.md`). `lab/wine/` pertence a outro domínio e não é descrito aqui.

## Organização
| Pasta | Conteúdo |
|---|---|
| `office/` | `Dockerfile` e `Dockerfile.layout`; `bench_office.py` (abertura, conversão, texto), `perda_texto.py` e `perda_pdf.py` (palavras perdidas), `bench_layout.py` (layout contra o LibreOffice, só como régua), `paginas_word.py`, `bench_gui.sh` (PSS dos apps com janela) |
| `desktop/` | `Dockerfile.de`, `Dockerfile.de2`, `bench_de.sh` e `bench_de_lxqt.sh`: PSS por ambiente gráfico (xfce, lxqt, mate, plasma) e navegador |
| `agentes/` | `Dockerfile.agentes`, `bench_agentes.sh`: PSS e CPU de osquery e Wazuh agent |
| `corpus/` | `corpus_pncp.py` (coleta), `gerar_manifesto.py`, `baixar.py`, `manifesto-pncp.csv`, `manifesto-poi.csv` |
| `resultados/rodada-1/` | medições da rodada 1 e `sanear.py` |
| `verificar.sh` | verificação estática, usada por `make test` |

Os scripts leem caminhos de variáveis de ambiente ou argumentos; o cabeçalho de cada um traz o uso. Dentro dos contêineres os padrões são `/corpus` (entrada) e `/out` (saída).

## Corpus: só URL e sha256
Os documentos não entram no git. Os anexos do PNCP são atos oficiais (Lei 9.610/1998, art. 8o) e seguem a sala limpa do ArtCraft; os arquivos do Apache POI são Apache-2.0. O manifesto tem `arquivo`, `origem_url`, `nome_original`, `sha256`, `bytes` e `licenca_nota`.

```
python3 lab/corpus/baixar.py --destino lab/corpus/dados                 # reconstrói tudo e confere o sha256
python3 lab/corpus/baixar.py --destino lab/corpus/dados --grupo poi --limite 3
python3 lab/corpus/baixar.py --destino lab/corpus/dados --so-conferir   # só confere o que já existe
```
`lab/corpus/dados/` não deve ser versionado (adicionar ao `.gitignore`). Limites:
- 60 PDFs do PNCP (`pncp/pdf/`) não tinham a origem registrada na coleta. Estão no manifesto só com o sha256 e o `baixar.py` os ignora (`sem-origem`). Esse subconjunto não é reconstruível.
- Os anexos de `.zip` são extraídos pelo `nome_original` e conferidos pelo sha256. O PNCP pode retirar ou alterar anexos, e o POI é lido da ref `trunk`; nesses casos o arquivo aparece como `falha-sha256` ou `falha-download`.

## Rodar um benchmark
```
docker build -t beta-lab:artcraft -f lab/office/Dockerfile lab/office     # exige os .deb do ArtCraft em lab/office/pkgs/
docker build -t beta-lab:layout  -f lab/office/Dockerfile.layout lab/office
docker run --rm -v "$PWD/lab/corpus/dados:/corpus:ro" -v "$PWD/saida:/out" -v "$PWD/lab/office:/lab:ro" \
    beta-lab:layout python3 /lab/bench_layout.py B
```
Os `.deb` do ArtCraft não são versionados; a imagem da rodada 1 usou a versão nightly. Fixe o sha256 dos `.deb` no `execucao.json` da rodada.

## Resultados da rodada 1
`resultados/rodada-1/` tem `office.jsonl`, `layout_A.jsonl`, `layout_B.jsonl`, `paginas_word.json`, `perda_texto.json`, `perda_texto_pdf.json`, `de.jsonl`, `agentes.jsonl` e `gui.jsonl`. São medições nossas em contêiner arm64 sem GPU. Elas valem para comparar candidatos, e não substituem a máquina real (nível 2). Ainda não há `execucao.json` da rodada 1.

Para versionar um resultado novo, passe-o por `resultados/sanear.py <entrada> <saida>`. Ele remove `exemplo_faltam` (palavras dos documentos) e as listas `mismatches` e `examples` do `check_resumo` do GridCraft (fórmulas e células dos documentos). Os `layout_*.jsonl` e `paginas_word.json` só têm medidas e nomes de arquivo do corpus.

## Verificação
`lab/verificar.sh` (ou `make test` na raiz) compila os `.py`, roda `bash -n` nos `.sh`, valida os JSON/JSONL/CSV versionados e confirma que não restou texto de documento. Não roda benchmarks nem usa rede.

O que foi executado nesta entrega: `verificar.sh`; `baixar.py` com 3 arquivos (PNCP direto, PNCP dentro de zip e POI; sha256 conferido, e a conferência detecta um arquivo adulterado); `bench_layout.py A`, `perda_texto.py` e `bench_office.py word` em `beta-lab:layout` com 3 documentos (os valores de layout e de texto são iguais aos da rodada 1). Não foram executados: `bench_de*.sh`, `bench_agentes.sh`, `bench_gui.sh`, `perda_pdf.py`, `paginas_word.py`, `corpus_pncp.py` (coleta em rede) e os `docker build`; só passaram na checagem de sintaxe.
