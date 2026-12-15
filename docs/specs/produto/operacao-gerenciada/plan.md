# Plano — produto/operacao-gerenciada

## 1. Arquitetura
A operação gerenciada é um serviço, não um componente de software. Ela se apoia em três peças que outras specs entregam:

1. **Código do ambiente do órgão** (`tenant.yaml`, módulos OpenTofu, catálogo de aplicativos), em repositório do órgão ou da Fundação (gestao/configuracao-como-codigo).
2. **Observabilidade e backup** dos servidores (servidores/servidor-de-aplicacao): métricas e alertas, backup 3-2-1 com restore testado, atualização por canais.
3. **UEM das estações** (gestao/beta-control-uem) e inventário/auditoria (gestao/inventario-auditoria-lgpd).

Sobre isso, esta spec acrescenta quatro artefatos de produto:
- **Catálogo de serviços** (SKUs) e **escopo fechado dos 20%**.
- **Contrato-modelo** com base de cálculo (só nuvem), teto, valor mínimo por órgão, reajuste e saída.
- **Dossiê de transição**, gerado a partir do repositório e dos backups.
- **Relatório mensal ao gestor**, gerado pela telemetria já existente e enviado por e-mail.

Quem executa: um agente de IA roda as rotinas (atualizar, fazer backup, restaurar em ambiente de teste, gerar relatório e dossiê) e abre pedidos de aprovação. As pessoas aprovam mudanças em produção, atendem o 24/7 contratado à parte e tratam o jurídico e o comercial.

```
repositório do órgão (tenant.yaml, OpenTofu) ─┐
monitoramento + backup + atualização ─────────┼─> rotinas do agente de IA ─> relatório mensal (e-mail)
UEM + inventário + trilha de acesso ──────────┘                           └> dossiê de transição (anual)
                                  aprovação humana para produção
```

## 2. Componentes escolhidos e licenças
Nada novo é desenvolvido. Cada função usa o que já está escolhido nas specs donas.

| Função | Componente | Licença | Dono do contrato |
|---|---|---|---|
| Código do ambiente | OpenTofu, Git | MPL-2.0, GPL-2.0 | gestao/configuracao-como-codigo |
| Monitoramento e alertas | Prometheus, Alertmanager, Grafana (ou Zabbix; decisão do servidor) | Apache-2.0, AGPL-3.0 (Grafana), AGPL-3.0/GPL (Zabbix) | servidores/servidor-de-aplicacao |
| Backup | restic ou borg; pgBackRest | BSD-2, BSD-3, MIT | servidores/servidor-de-aplicacao |
| UEM | Fleet Free ou OpenUEM (PoC) | MIT (Fleet Free), AGPL (OpenUEM) | gestao/beta-control-uem |
| Relatório mensal | Script sobre as métricas e o inventário, envio por SMTP | código novo mínimo, licença do repositório | esta spec |
| Planilha de custo | Arquivo CSV/ODS versionado | n/a | esta spec |

Todos os itens estão na edição livre, conforme `docs/adr/produto/custo-zero-de-licenca.md`.

## 3. Contratos
- **Catálogo de serviços:** `docs/produto/catalogo-servicos.md`, tabela com `sku`, `nome`, `inclui`, `não inclui`, `unidade`, `SLA`, `exemplo`. Mudança passa por pull request e por aprovação humana.
- **Escopo dos 20%:** a lista de R3 é um bloco único do catálogo e do contrato-modelo, sem itens implícitos.
- **Cláusula-modelo:** `docs/produto/contrato-modelo.md`. Campos obrigatórios: base de cálculo (valor líquido faturado ao órgão, sem créditos ou subsídios do provedor), teto mensal, valor mínimo por órgão, índice de reajuste, prazo e procedimento de saída, entrega do dossiê.
- **Dossiê de transição:** diretório `dossie/<AAAA-MM>/` no repositório do órgão com `acessos.md` (sem segredos, só onde estão), `certificados.csv` (nome, validade, responsável), `contratos.md`, `inventario.csv`, `runbooks/` e o `tenant.yaml` vigente. Os segredos ficam no cofre do órgão e o dossiê aponta para o cofre.
- **Trilha de acesso remoto:** formato e armazenamento pertencem a gestao/inventario-auditoria-lgpd. Esta spec exige só os campos quem, quando, onde, motivo e a consulta pelo órgão.
- **Relatório mensal:** `relatorio-AAAA-MM.md` com quatro blocos (parque, backups, certificados a vencer, incidentes). A fonte dos dados é a mesma do monitoramento.
- **Planilha de custo:** `docs/produto/custo-operacao.csv` com colunas `item`, `unidade`, `custo_unitario`, `premissa`, `fonte`.

## 4. Decisões
- ADR `docs/adr/produto/modelo-comercial-aberto-20-por-cento.md`: aberto, 20% da nuvem com operação cotidiana, 24/7 e projetos à parte.
- ADR `docs/adr/produto/equipe-ia-e-comunidade.md`: rotinas automatizadas por agente, humano na aprovação e no atendimento.
- ADR `docs/adr/produto/custo-zero-de-licenca.md`: só componentes na edição livre.
- Escolha local: a nuvem é contratada pelo órgão direto com o provedor (sugestão de #27 P3, opções a ou c). A Beta não revende nuvem. Evita regras de revenda e questões tributárias.
- Escolha local: o relatório por e-mail vem antes de qualquer console (#33 P3, sugestão b no piloto).
- Escolha local: nenhum valor de percentual, valor mínimo ou faixa vai a público antes do parecer jurídico e da planilha de custo.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Percentual sobre contrato de terceiro questionado por controle externo | Parecer jurídico antes de contratar fora de Betim; planilha de composição de custo; comparação com preços publicados |
| Incentivo para o órgão gastar mais nuvem | Relatório trimestral de otimização; faixas decrescentes (a decidir) |
| Órgão pequeno rende pouco | Valor mínimo mensal por órgão (decidido) |
| Órgão sem nuvem tem base zero | Definir equivalência ou outro modelo para servidor local |
| Dependência da Fundação (lock-in) | Dossiê anual, código no repositório do órgão, dados exportáveis |
| Equipe pequena não sustenta o 24/7 | 24/7 só como SKU à parte, com parceiro ou pessoa contratada |
| Agente de IA aplica mudança errada em produção | Aprovação humana por mudança; snapshot e backup antes de atualizar; rollback testado |
| Referências de mercado inventadas | Usar só fontes lidas: o cartão do fornecedor britânico é um exemplo isolado, e a referência "BCS" não foi confirmada |

## 6. Estratégia de teste
- **Piloto de Betim:** as rotinas rodam em ambiente de Betim, com relação interna ao município, e geram relatório e dossiê reais.
- **Restore:** restauração trimestral automatizada em ambiente de teste, com resultado registrado.
- **Dossiê:** uma pessoa que não participou da operação refaz o ambiente só com o dossiê e o repositório (teste de transição).
- **Trilha de acesso:** acesso remoto de teste conferido na trilha.
- **Contrato:** revisão do contrato-modelo pelo jurídico, com lista de objeções registrada.
- **Custo:** planilha comparada com a fatura de nuvem do piloto, para checar se o percentual cobre o custo.
