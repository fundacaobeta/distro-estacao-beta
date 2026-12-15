# Tarefas — hardware/hardware-e-obsolescencia

Marca `[humano]`: tarefa que um agente de IA não executa sozinho (compra, acesso físico, aprovação, jurídico).

## Fase 1 — Medição e prova de conceito
- [ ] T1 Rodar `pesquisa/compras/analise.py` sobre os dados brutos e reproduzir as tabelas da #36 (RAM, armazenamento, SO, preço). Resultado: tabelas idênticas às da #36 ou diferenças explicadas.
- [ ] T2 Repetir as páginas do PNCP que falharam e recontar editais e municípios. Resultado: contagem nova com data, ainda como piso.
- [ ] T3 Escrever o script de coleta de hardware (RAM, nível de CPU, disco, TPM, firmware, GPU, SMART) e rodá-lo nas máquinas do laboratório. Resultado: JSONL por máquina.
- [ ] T4 [humano] Autorizar a coleta do inventário em Betim e em um segundo órgão e confirmar o tratamento de dados (LGPD). Resultado: autorização registrada.
- [ ] T5 Publicar o levantamento de parque sem dado pessoal: contagem por RAM, CPU, disco e TPM. Resultado: tabela de dois órgãos.
- [ ] T6 [humano] Medir boot e abertura de aplicativos antes e depois do SSD em quatro máquinas (2 GB, 4 GB HDD, 4 GB SSD, 8 GB). Resultado: planilha de L6.

## Fase 2 — Regras e classificação
- [ ] T7 Escrever `hardware/classificacao.yaml` com pisos provisórios por edição. Resultado: arquivo validado por esquema.
- [ ] T8 Implementar a regra de classificação e testes unitários com os quatro casos de máquina. Resultado: testes passam.
- [ ] T9 Rodar a regra no inventário de Betim e listar as máquinas por classe. Resultado: tabela com motivos.
- [ ] T10 [humano] Revisar 20 máquinas de fronteira e aprovar os pisos. Resultado: aprovação registrada; ajuste do YAML.
- [ ] T11 Gerar a tabela de fim de suporte por geração de CPU, GPU e navegador, com aviso de 12 meses. Resultado: tabela datada.

## Fase 3 — Certificação e periféricos
- [ ] T12 Definir o formato `hardware/certificacao/*.yaml` e a página estática da lista. Resultado: página gerada a partir dos arquivos.
- [ ] T13 [humano] Obter uma máquina de cada modelo prioritário (Positivo Master N844/N644, Lenovo M75q, Daten, Acer, Samsung XE310XDA) por compra, empréstimo ou doação.
- [ ] T14 [humano] Rodar a bateria de testes de R5 nessas máquinas (acesso físico) e registrar os resultados em YAML.
- [ ] T15 Conferir se o firmware de cada modelo está no LVFS e registrar. Resultado: coluna `lvfs` preenchida.
- [ ] T16 Inventariar as impressoras, os scanners e os tokens de Betim e montar `hardware/perifericos.yaml`. Resultado: status e forma de entrega por modelo.
- [ ] T17 [humano] Testar impressoras e tokens fisicamente nas bases candidatas. Resultado: matriz modelo × base.
- [ ] T18 [humano] Testar o firmware aberto (Coreboot ou MrChromebox) nos Chromebooks XE310XDA e Positivo. Resultado: lista do que roda.

## Fase 4 — Recondicionamento, kit SSD e decisões
- [ ] T19 Escrever o procedimento de apagamento seguro e o modelo de certificado. Resultado: `docs/procedimentos/apagamento-seguro.md` e script.
- [ ] T20 [humano] Executar o recondicionamento de uma máquina de Betim (coleta, apagamento, SSD, instalação, selo). Resultado: máquina e certificado.
- [ ] T21 [humano] Decidir o modelo de fornecimento, os perfis do catálogo, os recondicionados e a exigência de PPB (Q1 a Q4). Resultado: comentário "Decisão do dono" nas issues e proposta de ADR de hardware.
- [ ] T22 [humano] Obter parecer jurídico sobre PPB, margem de preferência e destinação de resíduos de bens públicos.
- [ ] T23 Gerar o painel interno de compras por município a partir de `registros_normalizados.json`. Resultado: tabela por município com ano e tipo.
- [ ] T24 [humano] Definir o uso comercial do painel e do kit SSD (Q7). Resultado: decisão registrada.
- [ ] T25 Escrever o texto de aviso de fim de suporte e a integração com o BETA Control. Resultado: aviso de teste recebido em uma máquina.
