# perguntas: golden set, roteiros de IA e esquema do relatório de agente

Módulo de `laboratorio/avaliacao-de-qualidade` (R7, R8 parcial, R9).

| Arquivo | Para quê |
|---|---|
| `perguntas.yaml` | 80 perguntas de um novo integrante, com resposta esperada, termos exigidos e proibidos, e fonte com trecho literal. |
| `perguntas.py` | Checagem determinística (padrão) e pontuação de respostas. |
| `roteiros/` | Prompts de consistência, auditor (TCE/CGU) e redação. Relatórios vão para `lab/resultados/avaliacoes/<data>-<tipo>.md`. |
| `relatorio-agente.schema.json` | Esquema (2020-12) do relatório final de uma frente de agente. |
| `validar_relatorio.py`, `exemplos/` | Validador e um exemplo válido e um inválido. |
| `avaliar.sh`, `testar.sh` | Rodam no repositório real e nas fixtures. |

## Uso
```
ferramentas/avaliacao/perguntas/avaliar.sh                      # checagem; sempre sai 0 (aviso)
.venv/bin/python ferramentas/avaliacao/perguntas/perguntas.py   # checagem; sai 1 se falhar
perguntas.py --responder "CMD"      # CMD recebe a pergunta no stdin e responde no stdout
perguntas.py --respostas r.jsonl    # linhas {"id": "Q001", "resposta": "..."}
perguntas.py --responder CMD --minimo 0.8   # sai 1 se a nota ficar abaixo
RESPONDER="CMD" avaliar.sh          # checagem mais pontuação
validar_relatorio.py relatorio.json
```
Saídas (ignoradas pelo Git): `saida/perguntas.json` e `saida/perguntas-nota.json` (nota, nota por tipo, falhas).

## Campos de uma pergunta
`id`, `dominio`, `tipo` (`decisao`, `contrato`, `numero`, `processo`), `status_fonte` (`Aceito`, `Proposto`, `Substituído`), `pergunta`, `resposta_esperada`, `deve_conter` e `nao_deve_conter` (expressões regulares sem distinção de maiúsculas) e `fonte` (`arquivo` relativo à raiz e `trecho` literal).
Um erro típico que também pode ser citado em uma resposta correta ("o Firefox não é usado") usa lookbehind em `nao_deve_conter`, por exemplo `(?<!não )usa\w* o Firefox`.

## O que a checagem confere
Mínimo de 50 perguntas; ids únicos; os 10 domínios cobertos; regex válidas; a `resposta_esperada` passa nas próprias regras; cada fonte existe e contém o trecho (espaços normalizados); em ADR, `status_fonte` consta na linha `Status` da ADR.
