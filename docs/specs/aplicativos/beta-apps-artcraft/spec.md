# Spec aplicativos/beta-apps-artcraft — Escritório com ArtCraft e catálogo por perfil

## 1. Contexto
A issue #8 propôs o catálogo BETA Apps em três níveis (Experimental, Homologado, Padrão). A issue #52 adotou a suíte Crafting Apps do ArtCraft (17 apps em Rust, licença permissiva, sem app estável em 15/12/2026). A issue #58 registra a decisão do dono: **o escritório é somente ArtCraft, sem LibreOffice na distro e sem plano B** (nem OnlyOffice). O LibreOffice existe só como régua de medida no laboratório. A issue #60 trouxe as primeiras medições e as contribuições já publicadas no upstream.

## 2. Objetivo
Entregar texto, planilha, apresentação e PDF com WordCraft, GridCraft, DeckCraft e PdfCraft, instalados pelo BETA Control em versões fixadas. Os critérios de prontidão A a L de #8 passam a ser a **lista de prioridades de contribuição ao upstream**. Eles não servem mais como gatilho para trocar de suíte. Além do escritório, o catálogo por perfil (arte, craft, escola, saúde, administrativo) usa os apps livres de cada função.

## 3. Requisitos
- **R1.** A imagem e o catálogo não contêm LibreOffice nem outra suíte de escritório. Texto, planilha, apresentação e PDF vêm de WordCraft, GridCraft, DeckCraft e PdfCraft.
- **R2.** O LibreOffice pode ser usado só no laboratório, como régua de fidelidade de layout. Nenhum pacote dele entra em repositório, perfil ou servidor da Beta.
- **R3.** Os apps ArtCraft são instalados apenas pelo repositório da Beta, com versão fixada e pacote assinado. O ArtCraft Launcher e qualquer autoatualização ficam desligados. MCP e canal de controle ficam desligados por padrão.
- **R4.** O ArtCraft Studio (IA generativa com nuvem) não entra no catálogo. Só a suíte Crafting Apps entra.
- **R5.** As fontes métricas livres (Carlito, Caladea, Liberation 2.x, Croscore, Tahoma/Taquoma e Trebuchet/Springald quando a licença for confirmada) vêm instaladas. Esse é requisito de primeira ordem para a fidelidade de layout.
- **R6.** Cada critério A a L de #8 tem forma de medir, responsável e resultado publicado. Acrescenta-se o critério **M**: documento em Calibri, Cambria ou Aptos mantém a paginação com a fonte métrica instalada.
- **R7.** Cada lacuna de critério vira uma issue no upstream (`storytold/*`), com arquivo ou URL do PNCP, sha256 e passos para reproduzir. As issues seguem a regra de sala limpa do upstream: nenhum número ou captura do LibreOffice, e quem contribui não lê código GPL, LGPL ou AGPL no mesmo trabalho.
- **R8.** A Beta não mantém fork. Mudança local fica atrás de configuração. Se um patch for inevitável, o pacote é renomeado conforme a política de marca e o PR segue ao upstream.
- **R9.** O risco de documento oficial que o ArtCraft ainda não atende é coberto por **regra operacional** publicada, sem outra suíte. Exemplos: assinatura ICP-Brasil feita no assinador gov.br, ou exceção pontual registrada pela TI do órgão.
- **R10.** O catálogo por perfil publica nível (Experimental, Homologado, Padrão) de cada app, o processo de inclusão, promoção, rebaixamento e remoção, e uma lista de lacunas sem alternativa livre madura (por exemplo corte a laser).
- **R11.** Os formatos de arquivo e as associações de tipo (DOCX, XLSX, PPTX, ODT, PDF) apontam para os apps ArtCraft. A existência de `MimeType=` nos `.deb` é verificada, e um `.desktop` próprio cobre o que faltar.
- **R12.** Existe uma data de corte (proposta: 15/06/2027). Na data, o que não cumprir critério não troca de suíte. O trabalho segue como contribuição ao upstream, com testes, issues e código.

## 4. Critérios de aceite
- **CA1 (R1, R2):** a imagem do perfil de escritório não contém nenhum pacote `libreoffice*` nem `collabora*` nem `onlyoffice*`. A verificação é uma lista de pacotes da imagem, na CI.
- **CA2 (R3):** em máquina de teste, nenhum app ArtCraft se atualiza sozinho. A captura de tráfego mostra zero conexões do Launcher, e o MCP está desligado.
- **CA3 (R5):** com as fontes métricas instaladas, a rodada de layout reproduz ou supera: **67%** dos DOCX com o mesmo número de páginas da régua <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl 100*n([ext=docx,paginas_lo=@paginas_wc])/n([ext=docx])=67 -->, mediana de **30%** das palavras na mesma página e a até 5 mm, **100%** (mediana) <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl mediana([paginas_lo<=3,frac_5mm>=0].frac_5mm)*100=100 --> em documentos de até 3 páginas. Linha de base sem fontes: 52% <!-- evidencia: lab/resultados/rodada-1/layout_A.jsonl 100*n([ext=docx,paginas_lo=@paginas_wc])/n([ext=docx])=52 -->, 11% e 98% <!-- evidencia: lab/resultados/rodada-1/layout_A.jsonl mediana([paginas_lo<=3,frac_5mm>=0].frac_5mm)*100=98 -->.
- **CA4 (R6):** uma tabela publicada mostra, para A a M, a medida, o responsável, o resultado e a issue upstream correspondente. A tabela fica no laboratório e é referenciada aqui.
- **CA5 (R6, R12):** a linha de base de fidelidade da rodada 1 se mantém. WordCraft abre **100%** <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,abre_exit=0])/n([app=wordcraft,grupo=pncp])*100=100 --> dos DOC, DOCX, ODT e RTF do corpus PNCP (152 documentos) <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp])=152 --> e gera PDF de 99% <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,pdf_exit=0])/n([app=wordcraft,grupo=pncp])*100=99 -->. A perda de texto é de no máximo **0,28%** <!-- evidencia: lab/resultados/rodada-1/perda_texto_pdf.json soma([grupo=pncp].faltam)/soma([grupo=pncp].palavras)*100=0.28 --> das palavras. GridCraft diverge em no máximo **7 de 16.893** <!-- evidencia: lab/resultados/rodada-1/office.jsonl soma([app=gridcraft].check_resumo.totals.mismatched)=7 --> células com fórmula (0,04%). Uma regressão <!-- evidencia: lab/resultados/rodada-1/office.jsonl 100*soma([app=gridcraft].check_resumo.totals.mismatched)/soma([app=gridcraft].check_resumo.totals.formulaCells)=0.04 --> em qualquer uma dessas medidas abre issue.
- **CA6 (R7):** as issues e comentários já publicados constam no acompanhamento: storytold/artcraft#3128, storytold/wordcraft#11088 (paginação: 64 <!-- evidencia: lab/resultados/rodada-1/paginas_word.json n([app=Microsoft Office Word,paginas_app=@paginas_wc])=64 --> de 88 <!-- evidencia: lab/resultados/rodada-1/paginas_word.json n([app=Microsoft Office Word,paginas_app>=1])=88 --> iguais à contagem do Word; origem: `lab/resultados/rodada-1/paginas_word.json`), comentário em pdfcraft#8192 (PKCS#11 com token A3), comentário em gridcraft#735 (`CELL("width")`, 11 contra 10) e comentário em wordcraft#5827 (DOCX com senha). Cada item tem estado e data da última verificação.
- **CA7 (R9):** a regra operacional para documento oficial existe em texto publicado, com pelo menos três casos: assinatura ICP-Brasil, PDF/A e DOCX com senha.
- **CA8 (R10):** o catálogo por perfil e o processo de promoção e rebaixamento estão versionados. A lista de lacunas existe, mesmo que curta.
- **CA9 (R11):** `desktop-file-validate` passa nos `.desktop` e, para cada tipo (DOCX, XLSX, PPTX, ODT, PDF), `xdg-mime query default` devolve o app ArtCraft correto numa instalação limpa.
- **CA10 (R12):** a decisão sobre a data de corte consta registrada pelo dono.

## 5. Medidas de partida (rodadas 1 e 1b de #60, 15/12/2026)
Corpus de 152 documentos de prefeituras e estados do PNCP (99 DOCX, <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,ext=docx])=99 --> 41 DOC, <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,ext=doc])=41 --> 6 ODT, <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,ext=odt])=6 --> 6 RTF) <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,ext=rtf])=6 -->, mais casos difíceis do Apache POI.

| App | Resultado medido |
|---|---|
| WordCraft | Abriu 100% dos DOC <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,abre_exit=0])/n([app=wordcraft,grupo=pncp])*100=100 -->, DOCX, ODT e RTF; PDF gerado em 99% <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,pdf_exit=0])/n([app=wordcraft,grupo=pncp])*100=99 -->; perda de texto de 0,28% das palavras <!-- evidencia: lab/resultados/rodada-1/perda_texto_pdf.json soma([grupo=pncp].faltam)/soma([grupo=pncp].palavras)*100=0.28 --> (81 de 99 DOCX sem perda); ida e volta DOCX sem perda de texto; não abre DOCX com senha |
| GridCraft | Abriu 100% de 126 planilhas <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=gridcraft,abre_exit=0])=126 -->; 7 de 16.893 fórmulas divergentes <!-- evidencia: lab/resultados/rodada-1/office.jsonl soma([app=gridcraft].check_resumo.totals.mismatched)=7 --> (0,04%) | <!-- evidencia: lab/resultados/rodada-1/office.jsonl 100*soma([app=gridcraft].check_resumo.totals.mismatched)/soma([app=gridcraft].check_resumo.totals.formulaCells)=0.04 -->
| DeckCraft | Abriu 98% dos PPTX válidos |
| PdfCraft | Abriu, extraiu texto e renderizou 100% de 60 PDFs de editais |
| Todos | RAM com interface aberta de 215 a 391 MB por app; instalação de 1,09 GB para os quatro apps |

Os resultados vêm de contêiner arm64 e de versão nightly. A fidelidade em relação ao Microsoft Word fica para a rodada 2, com documentos que o órgão publicou em DOCX e em PDF.

## 6. Fora de escopo
- Qualquer suíte de escritório além do ArtCraft, inclusive como plano B.
- O ArtCraft Studio.
- Fork do ArtCraft.
- Homologar token A3, assinatura e política ICP-Brasil (ver `aplicativos/certificados-e-assinatura`).
- Conversão de macros VBA (ver `aplicativos/compatibilidade-windows`).
- Definir as edições e o ambiente gráfico (ver `estacao/edicoes-e-ambiente-grafico`).
- O contrato de perfil por uso (ver `estacao/instalador-e-provisionamento`).

## 7. Dependências
- ADRs: `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/produto/contribuicao-upstream-artcraft.md`, `docs/adr/estacao/fontes-metricas-livres.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/desenvolver-o-minimo.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/estacao/nenhuma-instalacao-sem-ti.md`, `docs/adr/produto/politica-de-licencas-osi-fsf.md`.
- Specs: `estacao/instalador-e-provisionamento` (dona do contrato de perfil por uso), `estacao/edicoes-e-ambiente-grafico`, `estacao/travas-shadow-ti`, `gestao/beta-control-uem`, `laboratorio/laboratorio-e-benchmarks`, `aplicativos/certificados-e-assinatura`, `aplicativos/compatibilidade-windows`, `seguranca/cadeia-de-software-segura`.

## 8. Perguntas em aberto
- **Data de corte** de 15/06/2027 e prorrogação de 3 meses quando o upstream tiver aceitado o PR correspondente: o dono decidiu que não há plano B, mas não registrou a data (#58).
- **Formato padrão interno de documento.** O GridCraft só importa ODS e o DeckCraft não tem ODP. O dono não respondeu se o padrão interno é OOXML (#58, #35).
- **Microsoft Core Fonts:** instalação opcional, baixada na máquina após parecer jurídico, ou só fontes métricas livres (#58).
- **Política de web apps** (M365 e Google) por órgão ou ligada por padrão onde há contrato (#58, ver `aplicativos/compatibilidade-windows`).
- **Forma e valor do financiamento ao upstream** por marco entregue (#8, #58).
- **Quem decide a promoção de nível** (comitê técnico, TI do órgão ou dono) (#8).
- **Lista de impressoras e GPUs do laboratório** para os critérios E e G (#8).
- **Edição Lite:** se os apps ArtCraft entram na Lite depende da medição de RAM e GPU antiga e do teste da versão WebAssembly no navegador (#52, #8).
- **Alcance de "sem LibreOffice" no servidor:** a pergunta de #58 sobre conversor pontual do acervo antigo fica sem registro de resposta, além da decisão de régua só no laboratório.
