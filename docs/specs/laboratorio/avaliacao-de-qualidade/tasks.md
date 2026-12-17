# Tarefas — laboratorio/avaliacao-de-qualidade

## Fase 1: determinísticas (sem rede)
- [ ] T1 `proibidos.yaml` e `proibidos.py`, com as ADRs atuais. Resultado: CA1 verde.
- [ ] T2 `rastreio.py` e as marcas `CA<n>` nos testes que já cobrem CAs. Resultado: matriz gerada (CA2).
- [ ] T3 `pulados.py` e a linha de base, ligados ao `ci/testar.sh`. Resultado: CA3 verde.
- [ ] T4 `mutacao.sh` para as baterias de travas. Resultado: CA4 e a lista de mutações sobreviventes.
- [ ] T5 `evidencias.py` e as marcas nos números principais (RAM, QPS, ArtCraft). Resultado: CA5 verde.
- [ ] T6 `validade.py`. Resultado: CA6 verde.
- [ ] T7 `perguntas.yaml` com 50 ou mais perguntas e `perguntas.py`. Resultado: CA7 verde.
- [ ] T8 `make avaliar`, `make placar`, área `ci` no Makefile e passo no CI. Resultado: CA9 e CA10 verdes.

## Fase 2: avaliações por IA
- [ ] T9 Roteiros de consistência, auditor e redação. Primeira rodada com relatório datado. Resultado: CA8.
- [ ] T10 Executor do golden set com um agente que só lê o repositório. Resultado: primeira nota.
- [ ] T11 Esquema do relatório de agente (R9), aplicado nas próximas frentes.

## Fase 3: decisões
- [ ] T12 `[humano]` Limiares bloqueantes, modelo das avaliações por IA e meta do Scorecard (perguntas 1 a 3 da spec).
