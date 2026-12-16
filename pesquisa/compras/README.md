# Pesquisa de compras de computadores no setor público (issue #36)

Mede o que o setor público comprou de computadores entre 2015 e 2026, para dimensionar edições, hardware e obsolescência. Coleta de 14 a 15/12/2026.

## Fontes e scripts
| Período | Fonte | Script | Saída bruta |
|---|---|---|---|
| 2015–2020 | Compras.gov.br dados abertos, `modulo-legado/4_consultarItensPregoes` (Decreto 7.174, só federal), filtrado por descrição de computador; só situação "homologado" entra na análise | `coleta_legado.py` | `legado.jsonl` |
| 2021–2026 | `modulo-pesquisa-preco/1_consultarMaterial`, PDMs CATMAT 6661, 6484, 13156, 9726, 8435 (analisados) e 17186, 5521, 19246 (coletados, sem registros ou tablet) | `coleta_preco.py` | `preco.jsonl` |
| 2021–2026 | PNCP `api/search` (microcomputador, notebook, computador desktop, chromebook, thin client) e itens de até 400 compras sorteadas por ano (semente 42) | `coleta.py [busca|itens|tudo]` | `busca.jsonl`, `itens.jsonl` |
| | Normalização e tabelas | `analise.py` | `registros_normalizados.json`, `resumo-anual.csv` |

As faixas de RAM, disco, núcleos e SO vêm da descrição padronizada do item CATMAT (ex.: "MEMÓRIA RAM: SUPERIOR A 8 GB"). Os percentuais são ponderados pela quantidade comprada, e itens sem a informação saem do denominador (o `%desconh` vai junto).

## Como reproduzir
```
export PNCP_OUT=pesquisa/compras/dados        # fora do git
python3 pesquisa/compras/coleta_preco.py
python3 pesquisa/compras/coleta_legado.py     # leva dezenas de minutos
python3 pesquisa/compras/coleta.py tudo
python3 pesquisa/compras/analise.py > saida.txt
```
`analise.py` só precisa de `preco.jsonl` e `legado.jsonl`. As variáveis estão no cabeçalho de cada script (`PNCP_OUT`, `PDMS`, `ANO_INI`, `ANO_FIM`, `POR_ANO`, `RESUMO`). Os dados mudam com o tempo, então uma nova coleta não dará os mesmos números.

## O que fica no git
- Os scripts, `resumo-anual.csv` (7 KB: RAM, disco, SO e núcleos por ano em %, preço mediano e unidades por esfera), `analise-rodada-1.txt` (saída completa da rodada 1) e `dados-brutos-rodada-1.sha256` (sha256, linhas e bytes dos quatro JSONL brutos).
- Os JSONL brutos (7 a 35 MB cada) ficam fora do git, assim como `registros_normalizados.json` (3,4 MB). Quem tiver os brutos confere o sha256 e roda `analise.py`.

## Limites (da issue #36)
- 2015–2018: a maior parte dos itens não tem RAM legível (85–97% sem informação), porque a descrição era texto livre. A fonte é só federal.
- Quantidades: a pesquisa de preço inclui atas de registro de preço, e a quantidade registrada pode superar a comprada.
- PNCP: a busca é textual e algumas páginas falharam mesmo com retentativas (11 avisos em `coleta.err` da rodada 1: microcomputador, notebook, computador desktop e chromebook). A contagem de editais e de municípios é um piso. Repita `coleta.py busca` para completar; ele pula o que já gravou.
- Um valor de 2025 foi descartado por um registro fora da escala; `analise.py` ignora quantidades acima de 100 mil por registro.
- CPU: a geração do processador não está na descrição CATMAT; a relação com o Windows 11 foi inferida pelo ano.
- Isto mede o fluxo de compras, e não o parque instalado.

## Verificação feita
- `analise.py` sobre os `preco.jsonl` e `legado.jsonl` da rodada 1 gera saída de texto idêntica a `analise-rodada-1.txt` (`diff` sem diferença) e o `resumo-anual.csv` com 222 linhas.
- `py_compile` em todos os scripts. Os três coletores não foram executados de novo, pois dependem de rede e levam muito tempo.
