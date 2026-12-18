# Plano — laboratorio/laboratorio-e-benchmarks

## 1. Arquitetura
Dois níveis, o mesmo formato de resultado.

```
Nível 1: contêineres (Debian 13, arm64 ou x86-64)          Nível 2: máquinas reais de Betim (36)
  Dockerfile* ──> imagens de lab                             imagens A (Debian), B (Fedora bootc), C (Alma Atomic)
  corpus_pncp.py ──> corpus (fora do git, hash em meta.jsonl)  instalação por pendrive, espelho local, link limitado
  bench_*.py/.sh ──> JSONL                                   mesmos medidores + roteiros de S1 a S6
        │                                                          │
        └──────────────► lab/resultados/<rodada>/*.jsonl + execucao.json ◄──────────┘
                                   ▼
                    relatório (Markdown) + tabela de decisão ──> rascunho de ADR da base
pesquisa/compras/: coleta.py, coleta_preco.py, coleta_legado.py ──> analise.py ──> registros_normalizados.json
```
O nível 1 serve para comparar candidatos barato e rápido. O nível 2 decide, porque mede x86-64 real, Xorg, drivers e serviços de sistema. O agente de IA monta imagens, roda scripts, valida esquemas e escreve relatórios. As pessoas fornecem as máquinas, instalam por pendrive, trocam periféricos, aplicam o questionário aos usuários de E5 e aprovam a regra de decisão.

## 2. Componentes escolhidos e licenças
| Função | Componente | Licença | Observação |
|---|---|---|---|
| Contêiner | Docker ou Podman | Apache-2.0 | Podman evita o Docker Desktop; a rodada 1 usou Docker |
| Servidor gráfico virtual | Xvfb, Mesa llvmpipe | MIT/X11 | Sem GPU; não vale como máquina real |
| Medidor de memória | `smaps_rollup`, `smem`, `/usr/bin/time` | GPL-2.0, GPL | PSS |
| PDF e caixas de palavras | poppler-utils (`pdftotext -bbox`, `pdfinfo`) | GPL-2.0 | Usado no layout |
| Leitura de DOCX/XLSX de referência | python-docx, openpyxl, lxml | MIT, BSD | Referência de texto e fórmulas |
| Régua de layout | LibreOffice, só em laboratório | MPL-2.0 | Não entra na imagem do produto ([aplicativos/escritorio-somente-artcraft](../../aplicativos/beta-apps-artcraft/spec.md) e o ADR) |
| Agentes medidos | osquery, Wazuh agent | Apache-2.0/GPL-2.0, GPL-2.0 | 20 e 26 MB na rodada 1 <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].osquery_pss_kib)/1024=20 --> |
| Fontes métricas | Carlito, Caladea (SIL OFL), Tahoma do Wine (LGPL) | OFL, LGPL | Condição B do layout |
| Build das imagens A, B e C | Containerfile e CI da spec estacao/base-e-build | a definir lá | Este plano só consome |
| Planilha de campo | CSV versionado | n/a | Tempo de instalação, intervenções, horas-pessoa |

## 3. Contratos
Os campos abaixo vêm dos scripts existentes. Os nomes são parte do contrato.

**`office.jsonl`** (`bench_office.py [word|grid|deck|pdf|tudo]`; um objeto por documento):
- Comuns: `app` (wordcraft, gridcraft, deckcraft, pdfcraft), `grupo` (pncp ou poi), `arquivo`, `ext`, `bytes`.
- Abertura: `abre_exit`, `abre_s`, `abre_rss_kb`. Conversão para PDF: `pdf_exit`, `pdf_s`, `pdf_rss_kb`, `pdf_err`.
- Word: `ref_ok`, `texto_sim` (similaridade das palavras contra o `python-docx`), `rt_exit`, `rt_sim`, `rt_python_docx_abre`, `pdf_sem_strict_exit`, `faltam_glifos`, `faltam_imagens`.
- Grid: `check_exit`, `check_s`, `check_rss_kb`, `check_resumo` (ou `check_saida`).
- Pdf: `texto_exit`, `texto_chars`, `render_exit`.

**`perda_texto.json`** (`perda_texto.py`; lista): `grupo`, `arquivo`, `palavras`, `faltam`, `sobram`, `perda` (faltam/palavras), `exemplo_faltam`. Resumo no terminal: perda total, arquivos sem perda (< 0,5%), com perda > 5% e mediana.

**`layout_<A|B>.jsonl`** (`bench_layout.py <condicao>`; um objeto por documento): `arquivo`, `ext`, `cond`, `paginas_lo`, `paginas_wc`, `palavras_lo`, `palavras_wc`, `palavras_comuns`, `mesma_pagina`, `desloc_mm_mediana`, `desloc_mm_p90`, `frac_2mm`, `frac_5mm`. Condição A: fontes da imagem. Condição B: A mais as fontes métricas livres. Em falha de conversão, o objeto traz só os campos de identificação e o erro.

**`paginas_word.json`** (`paginas_word.py`, condição B): `arquivo`, `app`, `versao`, `paginas_app` (de `docProps/app.xml`), `paginas_wc`, `fontes`. Só entram documentos gravados pelo Microsoft Word na comparação.

**`de.jsonl`** (`bench_de.sh <sessao> [navegador]`, repetido por `rep`): `sessao` (xfce, lxqt, mate, plasma, nenhum), `navegador` (firefox, chromium ou nenhum), `pss_usuario_kib`, `pss_xvfb_kib`, `processos`, `top_mib`, `log`, `rep`. `bench_de_lxqt.sh` é a variante com sessão iniciada à mão.

**`agentes.jsonl`** (`bench_agentes.sh`; uma linha por minuto): `t` (60 a 300), `osquery_pss_kib`, `wazuh_pss_kib`, `osquery_cpu`, `wazuh_cpu`.

**`gui.jsonl`** (`bench_gui.sh`): `app`, `arquivo`, `vivo`, `pss_kib`, e `log` quando o app não sobe, com 25 s de espera após abrir.

**`corpus/pncp/meta.jsonl`** (`corpus_pncp.py`): `arquivo`, `nome_original`, `origem` (URL), `bytes`. **Este plano exige o campo novo `sha256`** (R8), acrescentado sem mudar os outros.

**`execucao.json`** (novo, R5): `rodada`, `data`, `imagem` (digest), `arquitetura`, `host`, `versoes` (pacotes e SHA-256 dos `.deb`), `parametros`, `repeticoes`, `limites`.

**Dados de compras** (`pesquisa/compras/`):
- `coleta.py [busca|itens|tudo]`: gera `busca.jsonl` (campos `numero_controle_pncp`, `orgao_cnpj`, `orgao_nome`, `ano`, `numero_sequencial`, `esfera_id`, `uf`, `municipio_nome`, `description`, `data_publicacao_pncp`, `valor_total_estimado`, `valor_total_homologado`, `modalidade_licitacao_nome`, `srp`) e `itens.jsonl` (`numeroItem`, `descricao`, `informacaoComplementar`, `quantidade`, `valorUnitarioEstimado`, `valorTotal`, `situacaoCompraItemNome`, `unidadeMedida`, `_compra`, `_ano`, `_esfera`, `_uf`). Consultas: microcomputador, notebook, computador desktop, chromebook, thin client; anos 2021–2026; retentativas com espera crescente.
- `coleta_preco.py`: gera `preco.jsonl` do módulo pesquisa-preço do Compras.gov.br para os PDMs 6661, 6484, 13156, 9726, 8435 (e 17186, 5521, 19246 na lista do script). Campos incluem `idCompra`, `dataCompra`, `forma`, `modalidade`, `idItemCompra`, `codigoItemCatalogo`, `quantidade`, `precoUnitario`, `descricaoItem`, `niFornecedor`.
- `coleta_legado.py`: gera `legado.jsonl` de itens de pregão com Decreto 7.174, 2015–2021, filtrados por padrão de descrição de computador, com `id_compra`, `id_compra_item`, `situacao_item`, `descricao_item`, `descricao_detalhada_item`.
- `analise.py`: lê `preco.jsonl` e `legado.jsonl` e gera `registros_normalizados.json`, com RAM, armazenamento, SO e preço por ano, ponderados pela quantidade. Os percentuais da #36 saem daqui.
- Os caminhos fixos `/tmp/pncp` e `/tmp/estacao-beta/lab` viram variáveis (`PNCP_OUT`, `LAB_OUT`, `CORPUS`, `OUT`). Dados brutos grandes ficam fora do git, e o repositório guarda os scripts, os hashes e as tabelas finais.

**Plano de ondas Alpha** (`lab/ondas/plano.yaml` e `lab/ondas/sorteio.py`, a escrever): entrada `inventario.jsonl` completo de Betim; parâmetros `estratos` (combinação de RAM, `cpu_nivel`, `disco_tipo`, `firmware`, GPU e estrato de uso), `tamanho_onda`, `semente`, `minimo_por_estrato`. Saída `onda-<n>.jsonl` com `maquina` (id anônimo), `estrato` e `ordem`, e `onda-<n>.json` com a semente e as contagens. O sorteio estratificado é determinístico para a mesma semente.

**Inventário das máquinas reais** (script a escrever, S1): JSONL com `maquina` (id anônimo), `ram_mib`, `cpu_modelo`, `cpu_nivel` (v1, v2, v3 pelo carregador dinâmico), `disco_tipo`, `disco_gb`, `firmware` (BIOS ou UEFI), `gpu`, `tpm`, `periféricos` e `estrato`. O contrato do inventário geral pertence a gestao/inventario-auditoria-lgpd.

## 4. Decisões
- ADR `docs/adr/estacao/base-da-distro.md` (Proposto): o laboratório existe para fechá-lo.
- ADR `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)): critérios de rollback e travas por `noexec`/`fapolicyd`.
- ADR `docs/adr/estacao/edicoes-lite-comum-escolar.md` e `docs/adr/estacao/chromium-navegador-padrao.md`: a rodada 1 os sustenta, e a máquina real os confirma.
- ADR `docs/adr/estacao/fontes-metricas-livres.md`: a condição B do layout é a evidência.
- ADR `docs/adr/aplicativos/escritorio-somente-artcraft.md`: o LibreOffice é só régua, e não entra na imagem.
- ADR `docs/adr/produto/desenvolver-o-minimo.md`: o critério de horas-pessoa desempata.
- ADR `docs/adr/produto/equipe-ia-e-comunidade.md`: o agente de IA roda os scripts e as pessoas fazem o trabalho físico.
- Escolha local: as 36 máquinas decidem a base. A homologação Alpha depois cobre a prefeitura inteira em ondas sorteadas e estratificadas por perfil de hardware (decisão do dono), com o inventário completo como população.
- Escolha local: PSS como métrica de memória, para dividir a memória compartilhada de modo justo.
- Escolha local: o resultado bruto é versionado e o relatório é derivado, para que alguém reproduza a conta.
- Escolha local: os arquivos do corpus não entram no repositório, só URL e SHA-256, o que atende à sala limpa do ArtCraft e evita redistribuição.
- Escolha local: a regra de decisão da #53 é implementada como script (`lab/decisao.py`), mas só vale depois da confirmação do dono (Q1).

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Contêiner arm64 sem GPU não representa a máquina x86-64 de Betim | Relatar o limite em `execucao.json`; repetir tudo em máquina real (nível 2) |
| Versão nightly do ArtCraft muda entre rodadas | Fixar SHA-256 dos `.deb` e repetir com a versão estável |
| Régua do LibreOffice não é o Word | Rodada 2 com documentos publicados em DOCX e PDF; `paginas_word.py` como indício |
| Posição absoluta pune acúmulo em documento longo | Reportar também número de páginas e página das palavras, não só mm |
| Corpus PNCP quase sem PPTX e ODS | Montar corpus de Betim, anonimizado, fora do repositório |
| Amostra de 36 não representa a prefeitura inteira | Ondas Alpha sorteadas e estratificadas sobre o inventário completo; relatar o viés da fase de laboratório |
| Reinstalar máquinas de produção | Escolher máquinas com backup e autorização; faixa de E5 por voluntários |
| Seis semanas passam por atraso de hardware ou periféricos | S1 só começa com as máquinas e os tokens definidos; checklist de pré-requisitos |
| Dado pessoal no inventário | Identificador anônimo; coleta aprovada por pessoa (Q8) |
| Regra de decisão aceita sem confirmação | Marcar o relatório como "proposto" até a decisão do dono |
| Relato ao upstream expõe medições de outra suíte | Revisão de R16 antes de cada relato; arquivo por URL e SHA-256 |
| Scripts com caminho fixo quebram em outro computador | R3: parâmetros e teste de execução em contêiner limpo |
| Falhas de rede no PNCP deixam páginas sem coletar | Repetir as páginas que falharam e registrar o piso da contagem |

## 6. Estratégia de teste
- **Scripts:** `py_compile`, `bash -n` e `shellcheck` no CI. Execução de fumaça com 3 documentos do corpus em contêiner novo.
- **Esquema:** validador de campos obrigatórios por tipo de JSONL, rodado sobre os resultados da rodada 1 já existentes.
- **Reprodutibilidade:** refazer a rodada 1 em outro host e comparar as medianas com tolerância declarada (PSS dos ambientes gráficos, perda de texto, páginas).
- **Corpus:** conferir que o SHA-256 dos arquivos baixados bate com `meta.jsonl`.
- **Compras:** reproduzir as tabelas da #36 a partir dos dados brutos coletados em 15/12/2026.
- **Máquinas reais:** as métricas de R12 seguem os roteiros de S1 a S6, com planilha preenchida durante a execução. Rollback e corte de energia são repetidos 10 vezes por finalista.
- **Ondas:** teste do sorteio com inventário sintético: mesma semente gera a mesma lista, e a contagem por estrato bate com a proporção do inventário dentro de uma unidade de arredondamento.
- **Decisão:** o script de decisão roda com dados sintéticos para os três ramos da regra e confere a saída esperada.
