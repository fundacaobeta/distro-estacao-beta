# Tarefas — aplicativos/beta-apps-artcraft

Legenda: `[humano]` exige pessoa (aprovação, contato institucional, usuário, jurídico, hardware).

## Fase 0: medição e prova de conceito
- [ ] T1 Reexecutar a rodada 1 e a rodada 1b de #60 em x86_64 e na versão estável. Resultado esperado: relatório que confirma ou corrige 100% de abertura, 0,28% de perda de texto, 7/16.893 fórmulas e 67% de DOCX com mesma paginação.
- [ ] T2 Rodada 2 de layout: documentos que o órgão publicou em DOCX e em PDF, comparados ao Word (contagem de páginas de `docProps/app.xml`). Resultado: linha de base contra o Word e lista dos documentos mais divergentes. Parte do corpus de Betim exige [humano] para a autorização.
- [ ] T3 Verificar `MimeType=` dos `.deb` do WordCraft, GridCraft, DeckCraft e PdfCraft com `dpkg -x` e `desktop-file-validate`. Resultado: lista de tipos declarados e lacunas.
- [ ] T4 Medir RAM e tempo de abertura em 4 GB e 2 GB com GPU antiga, e a versão WebAssembly no navegador. Resultado: valor X do critério G e decisão sobre a edição Lite. Hardware físico: [humano].
- [ ] T5 Captura de tráfego com cada app aberto e inativo, e verificação de MCP desligado. Resultado: ausência de telemetria comprovada ou issue upstream.

## Fase 1: critérios e processo
- [ ] T6 Escrever a tabela de critérios A a M (medida, responsável, fonte) em arquivo versionado. Resultado: tabela com o critério M incluído.
- [ ] T7 Aprovar a tabela de critérios e o responsável por critério. [humano]
- [ ] T8 Escrever o processo de inclusão, promoção, rebaixamento e remoção de apps. Resultado: documento com regras de #8 e a regra de rebaixamento por perda de A, H ou K.
- [ ] T9 Escrever a regra operacional de documento oficial (assinatura gov.br, PDF/A, DOCX com senha, exceção registrada). Resultado: `docs/operacao/documento-oficial.md`.
- [ ] T10 Aprovar a regra operacional e a data de corte (proposta 15/06/2027). [humano]

## Fase 2: catálogo e pacote
- [ ] T11 Criar `catalogo/apps.yaml` com os apps dos perfis administrativo, escola, saúde, arte e craft, e com os níveis. Resultado: arquivo validado por esquema na CI.
- [ ] T12 Listar as lacunas sem alternativa livre (corte a laser, vinil, etc.). Resultado: seção de lacunas no catálogo.
- [ ] T13 Pacote `beta-fontes-metricas` (Carlito, Caladea, Liberation 2.x, Croscore). Resultado: pacote instalável e licenças listadas. Conferir a licença de Taquoma e Springald antes de incluir.
- [ ] T14 Empacotar os quatro apps de escritório com versão fixada e assinatura, via pipeline de `seguranca/cadeia-de-software-segura`. Resultado: `.deb` e imagem OCI assinados.
- [ ] T15 Criar `.desktop` e `mimeapps.list` para DOCX, XLSX, PPTX, ODT e PDF. Resultado: `xdg-mime query default` devolve o app ArtCraft em instalação limpa.
- [ ] T16 Verificação na CI: nenhum pacote LibreOffice, Collabora ou OnlyOffice em imagem alguma. Resultado: falha da CI se aparecer.
- [ ] T17 Desligar Launcher, autoatualização e MCP por configuração do sistema. Resultado: teste de T5 sem conexões.

## Fase 3: contribuição ao upstream
- [ ] T18 Acompanhar semanalmente storytold/artcraft#3128, storytold/wordcraft#11088, pdfcraft#8192, gridcraft#735 e wordcraft#5827. Resultado: registro de estado e data. Escrita nos repositórios do upstream só com aprovação do dono.
- [ ] T19 Abrir issue upstream para cada documento longo que mais diverge no layout (arquivo ou URL do PNCP, sha256, dois PDFs, página da divergência), sem números do LibreOffice. [humano] aprova a publicação.
- [ ] T20 Abrir issues upstream para pt-BR do GridCraft e do DeckCraft, DOCX com senha, PDF/A, Orca e impressão, em ordem de bloqueio. [humano] aprova a publicação.
- [ ] T21 Contato institucional com a ArtCraft Team: política de marca, CLA, roteiro de PKCS#11, apoio a pt-BR e a leitor de tela, canal estável. [humano]
- [ ] T22 Definir forma e valor de financiamento por marco entregue. [humano]
- [ ] T23 Contribuições de código (pt-BR, impressão) em sala limpa, com revisão. A IA propõe, a pessoa aprova o PR. [humano]
- [ ] T24 Parecer jurídico sobre Microsoft Core Fonts opcionais. [humano]

## Fase 4: piloto e promoção
- [ ] T25 Teste de acessibilidade com Orca e usuário real. [humano]
- [ ] T26 Revisão de pt-BR por falante nativo. [humano]
- [ ] T27 Piloto com 20 usuários por 30 dias, com aceitação medida. [humano]
- [ ] T28 Revisão da data de corte e do estado de cada critério. Resultado: decisão do dono sobre prorrogação. [humano]
- [ ] T29 Publicar o relatório de prontidão (A a M) com estado por app. Resultado: relatório versionado, com limites declarados.
