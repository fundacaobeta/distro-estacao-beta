# Spec produto/operacao-gerenciada — Operação gerenciada e modelo comercial

## 1. Contexto
O dono decidiu o modelo comercial: o software é aberto e gratuito para autogestão, e a Fundação Beta oferece operação gerenciada a 20% do custo da nuvem contratada pelo órgão (#27). Os 20% cobrem a operação técnica cotidiana. Atendimento humano 24/7, implantação, migração, profissionais dedicados e desenvolvimento são cobrados à parte. A #33 trata do órgão sem equipe de TI e da continuidade entre gestões (dossiê de transição, acesso remoto auditado). A #20 define os serviços de base, backup, recuperação de desastre (DR), monitoramento e atualização dos servidores, que formam o que a operação gerenciada opera. Esta spec não é parecer jurídico.

## 2. Objetivo
Definir o catálogo de serviços, o escopo fechado do que entra nos 20%, a forma de cálculo e os entregáveis de continuidade, de modo que a Fundação consiga operar o piloto de Betim e depois contratar com outros órgãos, com equipe de 1 IA + 1–2 pessoas + comunidade.

## 3. Requisitos
- R1. O software da Estação Beta e do BETA Alicerce é publicado aberto e gratuito. Nenhum recurso do produto depende da operação gerenciada.
- R2. A operação gerenciada custa 20% do valor líquido faturado ao órgão pela nuvem que ele próprio contratou, com **valor mínimo mensal por órgão**. A base de cálculo é só a nuvem: as estações não entram na base (decisão do dono, pergunta 16a de #27). A Beta não revende nuvem.
- R3. O escopo dos 20% é uma lista fechada: monitoramento automatizado, atualização de sistema e de aplicações, backup com teste de restauração trimestral, correção de rotina e relatório mensal.
- R4. Ficam fora dos 20% e têm SKU próprio: atendimento humano 24/7 (por nível de SLA), implantação, migração, profissional dedicado, desenvolvimento, resposta a incidente grave e DR real.
- R5. O catálogo de serviços tem um SKU por item de R3 e R4, com descrição, unidade de cobrança e exemplos do que entra e do que não entra.
- R6. A cláusula-modelo de contrato define base de cálculo, teto, piso, reajuste e saída.
- R7. O contrato inclui um dossiê de transição em formato padrão, entregue a cada ano e na troca de gestão: acessos administrativos, certificados, contratos, inventário, runbooks e `tenant.yaml`.
- R8. O acesso remoto da operação ao ambiente do órgão exige termo de responsabilidade e deixa trilha de auditoria consultável pelo órgão.
- R9. O órgão consegue operar sozinho se a Fundação ou o parceiro falhar: configuração como código e dados exportáveis, sem dependência de ferramenta que só a Beta tenha.
- R10. O gestor sem TI recebe um relatório mensal por e-mail com saúde do parque, backups, certificados a vencer e incidentes (decisão provisória de #33: console fica para depois do piloto).
- R11. A operação cotidiana é automatizada o bastante para ser executada por um agente de IA, com aprovação humana para mudanças em produção.
- R12. Existe uma planilha de custo da Beta com premissas explícitas que sustenta o percentual e o valor mínimo por órgão (e faixas, se forem adotadas).
- R13. A remuneração tem controle do incentivo perverso: relatório trimestral de otimização de custo de nuvem (hipótese a validar, ver pergunta Q2).

## 4. Critérios de aceite
- CA1 (R1, R2). Um órgão de teste instala e opera o stack sem contato com a Beta, e um contrato-modelo de 20% não cita revenda de nuvem.
- CA2 (R3, R4, R5). O catálogo lista cada item de R3 e R4 com SKU, e nenhum item aparece nos dois grupos.
- CA3 (R6). A cláusula-modelo define por escrito: valor líquido faturado, tratamento de créditos, descontos e impostos, teto mensal, valor mínimo por órgão, índice de reajuste e prazo de saída.
- CA4 (R7, R9). Um dossiê de exemplo, gerado para o piloto de Betim, permite a uma pessoa de fora refazer o ambiente em hardware novo a partir do repositório e dos backups, dentro de um prazo que o plano define na fase 2.
- CA5 (R8). Um acesso remoto de teste aparece na trilha de auditoria com quem, quando, onde e motivo.
- CA6 (R10). O relatório mensal de exemplo traz os quatro indicadores de R10 e chega por e-mail sem ação humana.
- CA7 (R12). A planilha mostra o custo mensal de operar um órgão de 10 PCs e um de 7 mil PCs, e o resultado do percentual sobre uma fatura de nuvem real ou simulada de cada um.
- CA8 (R4). O restore trimestral de backup é executado e registrado em pelo menos um ciclo no piloto.
- CA9 (R11). Pelo menos as rotinas de atualização e de backup do piloto rodam por agente de IA, com registro das aprovações humanas.

## 5. Fora de escopo
- Parecer jurídico final (a spec só lista as perguntas e encaminha).
- Preço do atendimento 24/7, da implantação e do desenvolvimento (definido no catálogo, depois da planilha de custo).
- Console web para o gestor leigo (relatório por e-mail primeiro).
- Revenda de nuvem.
- Detalhe técnico dos serviços de base e do servidor de aplicação (spec servidores/servidor-de-aplicacao).

## 6. Dependências
- Specs: servidores/servidor-de-aplicacao (serviços de base, backup, DR, monitoramento; dono desse contrato), gestao/configuracao-como-codigo (`tenant.yaml`, dossiê reproduzível), gestao/inventario-auditoria-lgpd (trilha de acesso), gestao/beta-control-uem, produto/governanca-e-licencas.
- ADRs: `docs/adr/produto/modelo-comercial-aberto-20-por-cento.md`, `docs/adr/produto/equipe-ia-e-comunidade.md`, `docs/adr/produto/custo-zero-de-licenca.md`, `docs/adr/produto/produto-nacional-betim-homologacao.md`.

## 7. Perguntas em aberto
- Q1 (#27 P5). O valor mínimo mensal por órgão está decidido, mas o número não: qual valor cobre o custo da Beta? Depende da planilha de custo (R12).
- Q2 (#27 P2). Faixas decrescentes e relatório de otimização ficam como sugestão, sem decisão do dono.
- Q3 (#27 P4, perguntas 1 a 5). Qual é a natureza jurídica da Fundação Beta (o portal de Betim a descreve como fundação pública municipal, e a lei de criação e o estatuto não foram lidos) e quais são os limites territorial e de receita própria? **[humano: Diretoria Jurídica]**
- Q4 (#27 P4). Qual enquadramento na Lei 14.133 vale para contratar a Beta: dispensa do art. 75, IX, art. 75, XV, inexigibilidade (art. 74), licitação por registro de preços ou consórcio? Há jurisprudência contra remuneração percentual sobre contrato de terceiro (TCE-MG, TCU)? **[humano: jurídico]**
- Q5 (#27 pergunta 3). A operação pode ser contratada como um serviço único, ou o jurídico exige separar operação, 24/7, migração e desenvolvimento? **[humano: jurídico]**
- Q6 (#33 P1). Quem opera o órgão sem TI: Fundação, parceiro regional com a Fundação como retaguarda (sugestão), ou o órgão com treinamento?
- Q7 (#27 pergunta 10). A base é só a nuvem. Como a Beta cobra a gestão das estações (BETA Control), que não aparece na fatura de nuvem, ou ela fica dentro do valor mínimo? Pede decisão sobre um SKU à parte.
