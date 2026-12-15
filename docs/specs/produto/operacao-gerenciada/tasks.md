# Tarefas — produto/operacao-gerenciada

Marca `[humano]`: tarefa que um agente de IA não executa sozinho (decisão, jurídico, atendimento, aprovação).

## Fase 1 — Medição e prova de conceito
- [ ] T1 Levantar o custo real de operar o piloto de Betim por 2 meses (horas de pessoa, horas de agente, custo de nuvem). Resultado: `docs/produto/custo-operacao.csv` com premissas e fonte.
- [ ] T2 [humano] Obter a fatura de nuvem (ou a estimativa) do piloto de Betim. Resultado: valor mensal líquido registrado na planilha.
- [ ] T3 Simular o percentual de 20% sobre duas faturas (órgão de 10 PCs e órgão de 7 mil PCs) e e sobre valores mínimos por órgão. Resultado: tabela de receita contra custo na planilha.
- [ ] T4 Rodar um restore completo de backup em ambiente de teste do piloto. Resultado: log com tempo e dados recuperados.

## Fase 2 — Escopo, catálogo e entregáveis
- [ ] T5 Escrever o catálogo de serviços com SKU para cada item de R3 e R4. Resultado: `docs/produto/catalogo-servicos.md`, sem item repetido nos dois grupos.
- [ ] T6 Escrever exemplos do que entra e do que não entra nos 20% (cinco por lado). Resultado: seção de exemplos no catálogo.
- [ ] T7 [humano] Revisar o catálogo e aprovar o escopo fechado. Resultado: aprovação registrada no pull request.
- [ ] T8 Gerar o dossiê de transição do piloto por script a partir do repositório e do inventário. Resultado: `dossie/<AAAA-MM>/` completo, sem segredos.
- [ ] T9 [humano] Pessoa de fora refaz o ambiente de teste só com o dossiê. Resultado: lista de lacunas do dossiê e tempo gasto.
- [ ] T10 Corrigir o gerador do dossiê com as lacunas de T9. Resultado: segunda tentativa de T9 sem lacuna crítica.
- [ ] T11 Gerar o relatório mensal por script (parque, backups, certificados, incidentes) e enviar por SMTP. Resultado: e-mail recebido pelo gestor de teste.
- [ ] T12 Registrar a trilha de acesso remoto para um acesso de teste. Resultado: entrada com quem, quando, onde e motivo.
- [ ] T13 Escrever o termo de responsabilidade do acesso remoto (rascunho). Resultado: `docs/produto/termo-acesso-remoto.md`.
- [ ] T14 [humano] Revisar e aprovar o termo de acesso remoto.

## Fase 3 — Contrato e jurídico
- [ ] T15 Escrever a cláusula-modelo (base de cálculo só nuvem, teto, valor mínimo por órgão, reajuste, saída, dossiê) com campos em aberto marcados. Resultado: `docs/produto/contrato-modelo.md`.
- [ ] T16 Preparar a lista de perguntas jurídicas de Q3 a Q5 com os textos legais citados e o contexto de #27. Resultado: documento de encaminhamento com responsável e prazo.
- [ ] T17 [humano] Encaminhar as perguntas à Diretoria Jurídica da Fundação e obter parecer (natureza jurídica, art. 75 IX e XV, inexigibilidade, percentual sobre contrato de terceiro, serviço único ou separado). Resultado: parecer anexado.
- [ ] T18 [humano] Ler a lei de criação e o estatuto da Fundação e registrar o que dizem sobre atuar para outros entes e cobrar por serviço.
- [ ] T19 [humano] Definir o valor do mínimo por órgão (Q1) e decidir faixas (Q2) com base na planilha e no parecer. Resultado: decisão registrada na #27 e ajuste do ADR de modelo comercial.
- [ ] T20 Atualizar o contrato-modelo e o catálogo com as decisões de T19. Resultado: campos em aberto zerados.

## Fase 4 — Operação
- [ ] T21 Automatizar as rotinas de atualização e de backup para execução por agente de IA com pedido de aprovação. Resultado: duas rotinas rodando no piloto com registro das aprovações.
- [ ] T22 [humano] Aprovar as mudanças de produção que o agente propuser no piloto, durante o primeiro mês.
- [ ] T23 Definir a lista de exigências para o parceiro regional (retaguarda do órgão sem TI) conforme #33 P1. Resultado: documento de requisitos do parceiro.
- [ ] T24 [humano] Escolher o primeiro parceiro regional e o modelo de atendimento 24/7 à parte.
- [ ] T25 Publicar o relatório trimestral de otimização do piloto (modelo). Resultado: documento com custo de nuvem, desperdício e meta.
