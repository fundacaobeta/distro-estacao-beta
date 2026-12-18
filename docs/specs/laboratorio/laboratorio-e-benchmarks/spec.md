# Spec laboratorio/laboratorio-e-benchmarks — Laboratório reprodutível e benchmarks

## 1. Contexto
A #59 reuniu benchmarks publicados e apontou onze lacunas (L1 a L11) que só medição própria fecha. A #60 entregou a rodada 1 em contêineres Debian 13 arm64 (15/12/2026): ArtCraft com documentos reais de prefeituras, RAM de ambientes gráficos, navegadores e agentes, e a rodada 1b de fidelidade de layout com o LibreOffice como régua. A #53 define o laboratório com 36 máquinas reais de Betim, em cinco estratos e seis semanas, para escolher a base (Debian 13, Fedora bootc ou AlmaLinux 10 Atomic) e dimensionar as edições. A #36 traz a coleta de compras públicas 2015–2026 e pede que os scripts sejam versionados. Os números da rodada 1 comparam candidatos entre si, mas **não** valem como consumo de máquina real.

## 2. Objetivo
Manter um laboratório em dois níveis, ambos reprodutíveis por qualquer pessoa a partir do repositório: (1) contêineres, rápidos e baratos, para comparar candidatos; (2) máquinas reais de Betim, que decidem a base e os pisos. Os scripts, os formatos de saída e as regras de decisão ficam versionados. Execução por agente de IA, com pessoas na parte física.

## 3. Requisitos
- R1. Os scripts do laboratório de contêineres ficam em `lab/` no repositório: `Dockerfile`, `Dockerfile.de`, `Dockerfile.de2`, `Dockerfile.agentes`, `Dockerfile.layout`, `bench_office.py`, `perda_texto.py`, `bench_layout.py`, `paginas_word.py`, `bench_de.sh`, `bench_de_lxqt.sh`, `bench_agentes.sh`, `bench_gui.sh` e `corpus_pncp.py`.
- R2. Os scripts de coleta de compras ficam em `pesquisa/compras/`: `coleta.py`, `coleta_preco.py`, `coleta_legado.py` e `analise.py`, com um `README.md` com a ordem de execução.
- R3. Os caminhos fixos dos scripts (`/tmp/estacao-beta/lab/...`, `/tmp/pncp`, `/corpus`, `/out`) passam a ser parâmetros ou variáveis de ambiente com o valor atual como padrão.
- R4. Cada script de medição grava **JSONL** (um objeto por linha) ou JSON com os campos definidos no contrato do plano. Um campo novo nunca muda o significado de um campo existente.
- R5. Cada execução grava um arquivo `execucao.json` com data, versões das imagens e dos pacotes (com SHA-256 dos `.deb` do ArtCraft), arquitetura, hardware ou contêiner, parâmetros e repetições.
- R6. Os resultados brutos (JSONL) de cada rodada ficam versionados em `lab/resultados/<rodada>/`, sem dado pessoal.
- R7. Toda medição de memória usa **PSS** (soma de `Pss` de `smaps_rollup`), separando o servidor gráfico virtual. Nas máquinas reais, usa também `MemAvailable` e `/proc/pressure/memory`.
- R8. O corpus de documentos é baixado pelo `corpus_pncp.py` e descrito em `meta.jsonl` com URL de origem e **SHA-256** de cada arquivo. Os arquivos baixados **não** são versionados no repositório.
- R9. O corpus de Betim (DOCX, XLSX, PPTX, ODS reais, anonimizados) é montado por pessoa autorizada e fica fora do repositório público, com lista de hashes e regra de anonimização versionadas.
- R10. O laboratório de máquinas reais segue a amostra de 36 máquinas: E1 (RAM de 2 GB, 8 máquinas), E2 (4 GB, 12), E3 (8 GB ou mais, 6), E4 (portaria e periféricos, 6) e E5 (usuários voluntários, 4). Cada máquina roda pelo menos duas bases em semanas diferentes.
- R11. O laboratório de máquinas reais segue o cronograma de seis semanas: S1 inventário e preparação, S2 instalação e identidade, S3 periféricos, tokens e controle de execução, S4 atualização, rollback e rede ruim, S5 uso real, S6 fechamento.
- R12. O laboratório mede as métricas da tabela da #53: cobertura de hardware, memória, desempenho, instalação, identidade, periféricos, tokens, controle de execução, atualização, offline, esforço de manutenção e edição.
- R13. As lacunas L1 a L11 de #59 têm cada uma uma medição planejada e um resultado "passou, falhou ou não testado".
- R14. A decisão da base segue os critérios eliminatórios e classificatórios da #53 e a regra de decisão, que o dono ainda precisa confirmar (ver Q1).
- R15. O inventário das 36 máquinas é publicado sem dado pessoal, com a tabela de percentual por RAM e por nível de CPU. Esses dois números definem o ramo da regra de decisão.
- R16. Os resultados de benchmarks de LibreOffice e de qualquer suíte concorrente ficam **só no laboratório interno**. Relatos ao upstream do ArtCraft citam os arquivos por URL e SHA-256, sem medições de outras suítes e sem capturas de tela.
- R17. O laboratório documenta as limitações de cada rodada (arquitetura, ausência de GPU e de serviços de sistema, versão nightly) no próprio relatório.
- R19. A **homologação Alpha cobre a prefeitura inteira** (decisão do dono), em **ondas sorteadas e estratificadas por perfil de hardware**. O inventário completo do parque de Betim (mais de 7 mil máquinas) define os estratos. Cada onda é um sorteio estratificado, com semente e lista de sorteados registradas, e a primeira onda inclui os estratos E1 a E5. As 36 máquinas do laboratório são a **fase de escolha da base**, que antecede as ondas e não as substitui.
- R18. O laboratório mede o esforço de manutenção em horas-pessoa para gerar imagem, trocar de ciclo e adicionar driver, para aplicar o critério de "desenvolver o mínimo".

## 4. Critérios de aceite
- CA1 (R1, R2). `lab/` e `pesquisa/compras/` existem no repositório com os arquivos de R1 e R2 e passam em `python3 -m py_compile` e `bash -n`.
- CA2 (R3, R5). Rodar `bench_office.py word` em contêiner novo com `CORPUS` e `OUT` passados por ambiente gera `office.jsonl` e `execucao.json`.
- CA3 (R4). Um validador de esquema confere os campos obrigatórios de cada JSONL da rodada 1 e falha se faltar algum.
- CA4 (R6, R17). A rodada 1 está em `lab/resultados/rodada-1/` com os números abaixo reproduzíveis dentro de uma tolerância descrita no relatório: WordCraft abre 100% dos 152 documentos <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,abre_exit=0])/n([app=wordcraft,grupo=pncp])*100=100 --> do PNCP e gera PDF em 99% <!-- evidencia: lab/resultados/rodada-1/office.jsonl n([app=wordcraft,grupo=pncp,pdf_exit=0])/n([app=wordcraft,grupo=pncp])*100=99 -->; perda de texto de 0,28% das palavras <!-- evidencia: lab/resultados/rodada-1/perda_texto_pdf.json soma([grupo=pncp].faltam)/soma([grupo=pncp].palavras)*100=0.28 -->; GridCraft recalcula 16.893 fórmulas <!-- evidencia: lab/resultados/rodada-1/office.jsonl soma([app=gridcraft].check_resumo.totals.formulaCells)=16893 --> com 7 divergências <!-- evidencia: lab/resultados/rodada-1/office.jsonl soma([app=gridcraft].check_resumo.totals.mismatched)=7 --> (0,04%); Xfce 159–161 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=xfce,navegador=nenhum].pss_usuario_kib)/1024=159..161 -->, MATE 142, <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=mate,navegador=nenhum].pss_usuario_kib)/1024=142 --> LXQt 88 e <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=lxqtm,navegador=nenhum].pss_usuario_kib)/1024=88 --> Plasma 462–463 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=plasma,navegador=nenhum].pss_usuario_kib)/1024=462..463 --> de PSS; Chromium cerca de 40% menos RAM que Firefox ESR <!-- evidencia: lab/resultados/rodada-1/de.jsonl 100*(1-([sessao=xfce,navegador=chromium].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024/(([sessao=xfce,navegador=firefox].pss_usuario_kib-[sessao=xfce,navegador=nenhum,rep=1].pss_usuario_kib)/1024))=40~3 --> nos 3 sites; osquery 20 MB <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].osquery_pss_kib)/1024=20 --> e Wazuh 26 MB <!-- evidencia: lab/resultados/rodada-1/agentes.jsonl media([*].wazuh_pss_kib)/1024=26 -->.
- CA5 (R4, R12). A rodada 1b, guardada em `lab/resultados/rodada-1/` (`layout_A.jsonl` e `layout_B.jsonl`), reproduz, na condição B, 63% de documentos com o mesmo número de páginas <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl 100*n([frac_5mm>=0,paginas_lo=@paginas_wc])/n([frac_5mm>=0])=63 --> (151 documentos) <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl n([frac_5mm>=0])=151 -->, 67% só em DOCX (99) <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl 100*n([ext=docx,paginas_lo=@paginas_wc])/n([ext=docx])=67 -->, 76% com diferença de até 1 página <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl 100*n([frac_5mm>=0,paginas_lo~@paginas_wc<=1])/n([frac_5mm>=0])=76 --> e mediana de 30% de palavras na mesma página e a até 5 mm. Nas 47 amostras <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl n([paginas_lo<=3,frac_5mm>=0])=47 --> de até 3 páginas, a mediana é de 100% a até 5 mm <!-- evidencia: lab/resultados/rodada-1/layout_B.jsonl mediana([paginas_lo<=3,frac_5mm>=0].frac_5mm)*100=100 -->.
- CA6 (R8, R9). O corpus PNCP tem 152 documentos de escritório, e cada linha de `meta.jsonl` tem `sha256`. Uma varredura confirma que nenhum arquivo do corpus entrou no repositório.
- CA7 (R10, R11, R15). Ao fim de S1, o inventário das 36 máquinas está publicado com o percentual por RAM e por nível de CPU.
- CA8 (R12, R13). O relatório final traz todas as métricas de R12 por base e por estrato, e a tabela L1 a L11 com resultado.
- CA9 (R14). O relatório aplica a regra de decisão e indica a base recomendada por edição, com o rascunho do ADR da base como "proposto".
- CA10 (R7). Em máquina real, o relatório traz PSS e `MemAvailable` por edição em E1 e E2, e eventos de OOM em 8 horas.
- CA11 (R16). Revisão de um relato ao upstream confirma que traz arquivo por URL e SHA-256 e nenhuma medição de outra suíte.
- CA13 (R19). O plano de ondas lista, por onda, o tamanho, a semente do sorteio, o número de máquinas por estrato e o critério de parada. O sorteio é reproduzível com a semente e o inventário. Nenhum estrato do inventário fica sem máquina na primeira onda, exceto se tiver menos máquinas que o mínimo declarado.
- CA12 (R18). O relatório registra as horas-pessoa por ciclo de imagem, por rebase e por driver.

## 5. Fora de escopo
- Execução das ondas de homologação Alpha na prefeitura inteira (só o método de amostragem e o plano ficam aqui; a operação é de estacao/instalador-e-provisionamento e gestao/beta-control-uem).
- Escolha final de ambiente gráfico e de navegador (spec estacao/edicoes-e-ambiente-grafico) e da base (spec estacao/base-e-build): o laboratório só fornece os números.
- Implementação de patches no ArtCraft.
- Teste de segurança ofensivo além da bateria de contornos de #7 (spec estacao/travas-shadow-ti).
- Benchmarks de nuvem ou de servidores.
- Teste de Windows via Wine (L9) além da lista de aplicativos de Betim, que fica na spec aplicativos/compatibilidade-windows.

## 6. Dependências
- Specs: estacao/base-e-build (imagens candidatas A, B e C), estacao/edicoes-e-ambiente-grafico (candidatos de desktop), aplicativos/beta-apps-artcraft (builds e relato ao upstream), gestao/beta-control-uem (agente de teste), gestao/inventario-auditoria-lgpd (coleta de inventário), hardware/hardware-e-obsolescencia (consome as tabelas e o inventário), estacao/travas-shadow-ti (bateria de contornos), aplicativos/certificados-e-assinatura (tokens).
- ADRs: `docs/adr/estacao/base-da-distro.md` (Proposto; o laboratório o fecha), `docs/adr/estacao/imutavel-preferido.md` (Aceito (delegado)), `docs/adr/estacao/edicoes-lite-comum-escolar.md`, `docs/adr/estacao/chromium-navegador-padrao.md`, `docs/adr/estacao/fontes-metricas-livres.md`, `docs/adr/aplicativos/escritorio-somente-artcraft.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/desenvolver-o-minimo.md`.

## 7. Perguntas em aberto
- Q1 (#53 P3). Quem decide e confirma a regra de saída do laboratório? A regra de decisão por percentual de CPU anterior a v2 e RAM abaixo de 4 GB é proposta, não decisão.
- Q2 (#53 pergunta 1). Quem fornece as 36 máquinas, as impressoras e os tokens, e em quais unidades de Betim? **[humano]**
- Q3 (#53 pergunta 2). Há restrição para reinstalar máquinas de produção, e qual backup do estado local? **[humano]**
- Q4 (#53 pergunta 3). O link ruim do teste (2 Mbit/s, 5% de perda) representa unidades reais? Qual é o pior link do parque?
- Q5 (#53 pergunta 4). Quais três famílias de token estão em uso (SafeNet, SafeSign, Watchdata ou Feitian)?
- Q6 (#53 pergunta 5). O agente do BETA Control já existe para o laboratório, ou o enrolamento é manual na S2?
- Q7 (#53 pergunta 6). Quem opera o espelho local e o registro OCI durante o laboratório?
- Q8 (#53 pergunta 7). O inventário (modelo, serial, usuário) entra na LGPD? Quem aprova a coleta?
- Q9 (#53 P1, P2). O tamanho de 36 máquinas e a duração de seis semanas são sugestão, e a decisão do dono está em aberto para o laboratório da base. O tamanho de cada onda Alpha, o número de ondas e os estratos exatos também estão em aberto (R19).
- Q10 (#60). Como o relato de layout ao upstream do ArtCraft evita a régua do LibreOffice sob a regra de sala limpa? O texto da #60 sugere enviar os dois PDFs, o que conflita com R16.
