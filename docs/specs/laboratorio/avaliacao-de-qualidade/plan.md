# Plano — laboratorio/avaliacao-de-qualidade

## 1. Arquitetura
Tudo fica em `ferramentas/avaliacao/`, em Python 3 com PyYAML e sem rede. Os alvos `make avaliar` e `make placar` são os pontos de entrada, e o CI chama `make avaliar`. Cada avaliação é um módulo com saída JSON em `ferramentas/avaliacao/saida/`, ignorada pelo Git. As linhas de base versionadas ficam em `ferramentas/avaliacao/base/`.

| Módulo | Requisito | Entrada | Saída |
|---|---|---|---|
| `proibidos.py` | R1 | `config/nucleo/proibidos.yaml` | achados com a ADR de cada item |
| `rastreio.py` | R2 | `docs/specs/**/spec.md` e marcas `# CA<n> dominio/feature` nos testes | matriz por spec |
| `pulados.py` | R3 | linhas `RESUMO ok=N falhou=N pulado=N` e contagens do `unittest` | contagem por área contra `base/pulados.json` |
| `mutacao.sh` | R4 | baterias das políticas da estação (diretório `estacao/politicas/`) | mutações que sobrevivem |
| `evidencias.py` | R5 | marcas `<!-- evidencia: caminho chave=valor -->` nos `.md` | divergências |
| `validade.py` | R6 | `pesquisa/componentes/licencas.yaml` | entradas vencidas |
| `perguntas.py` | R7 | `ferramentas/avaliacao/perguntas.yaml` | checagem das fontes; com `--responder CMD`, a nota |
| `roteiros/*.md` | R8 | prompts versionados | relatórios em `lab/resultados/avaliacoes/<data>-<tipo>.md` |
| `relatorio-agente.schema.json` | R9 | relatório final de frente | validação |
| `placar.py` | R10 | resultados de `lab/`, `estacao/` e `ci/cadeia` | `docs/PLACAR.md` gerado |

## 2. Componentes e licenças
Python, PyYAML (MIT) e jsonschema (MIT), que já estão no `.venv`. Nenhum componente novo.

## 3. Contratos
- **`proibidos.yaml`:** lista de `{id, padrao (regex), onde (globs), adr, excecoes: [{caminho, motivo}]}`.
- **Marca de cobertura:** comentário `CA<n> <dominio>/<feature>` no teste. Vários IDs por linha são aceitos.
- **Marca de evidência:** `<!-- evidencia: <caminho> <chave>=<valor> -->` logo depois do número citado. A chave é um caminho JSON, JSONL (`[i].campo`) ou uma expressão regular no texto do log.
- **Linha `RESUMO`:** uma por `testar.sh`, emitida pelo próprio script ou inferida pelo `pulados.py` a partir de `Ran N tests`, `skipped=N`, `OK`/`FALHOU` e das mensagens "pulado".

## 4. Decisões
Os limiares começam como **aviso**, exceto R1 (proibidos) e R3 (pulados), que bloqueiam desde já. Isso fica pendente de confirmação do dono (pergunta 1 da spec).

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Falso positivo de R1 em texto de doc que cita o proibido | R1 só varre os arquivos do produto, não `docs/` nem `ESTUDO.md` |
| Marcas de cobertura de enfeite, que não testam o CA | Amostragem na revisão e avaliação por IA (R8) que lê o teste |
| Golden set desatualizado | A checagem determinística quebra quando a fonte muda |
| Custo e não-determinismo das avaliações por IA | Fora do CI, datadas, comparadas por tendência |

## 6. Estratégia de teste
Cada módulo tem teste com fixtures que provam os CA: plantar o proibido, remover a marca, pular um teste, trocar um número, envelhecer uma data. O `ferramentas/avaliacao/testar.sh` entra em `make test-ferramentas`.
