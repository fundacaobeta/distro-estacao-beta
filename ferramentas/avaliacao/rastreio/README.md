# avaliacao/rastreio

Três checagens da spec [laboratorio/avaliacao-de-qualidade](../../../docs/specs/laboratorio/avaliacao-de-qualidade/spec.md). Todas só avisam; nenhuma bloqueia.

| Script | Requisito | O que faz | Saída (`../saida/`) |
|---|---|---|---|
| `rastreio.py` | R2, CA2 | Lê os `R<n>` e `CA<n>` de `docs/specs/*/*/spec.md`, procura as marcas nos testes e classifica cada CA | `rastreio.json` |
| `evidencias.py` | R5, CA5 | Confere cada número marcado no texto com o arquivo de resultado versionado | `evidencias.json` |
| `validade.py` | R6, CA6 | Avisa entradas de `pesquisa/componentes/licencas.yaml` com mais de 90 dias | `validade.json` |

`sh avaliar.sh` roda os três. `sh testar.sh` prova CA2, CA5 e CA6 com fixtures próprias.

## Marca de cobertura (R2)
Comentário em qualquer arquivo de teste, com um ou mais IDs e a spec: `# CA3 CA5 gestao/configuracao-como-codigo`. Só marque quando o teste de fato exercita o CA inteiro (o que a spec chama de automático). CA que só roda em contêiner leva `[conteiner]` na marca, ou `BETA_COM_DOCKER` nas 25 linhas seguintes.

Estados: `automatico`, `conteiner`, `humano` (o CA ou uma tarefa do `tasks.md` que o cita tem `[humano]`) e `descoberto`. Um CA com teste e com parte `[humano]` fica `automatico` e leva `parte_humana: true`.

## Marca de evidência (R5)
`<!-- evidencia: <caminho> <chave>=<valor> -->` logo depois do número no `.md`. O caminho é relativo à raiz.

- Chave: caminho JSON/JSONL (`[sessao=xfce,navegador=nenhum].pss_usuario_kib`), ou regex no log (`re:/Queries per second:\s+([\d.]+)/`), com `+ - * /`, parênteses e as funções `media`, `soma`, `min`, `max`, `mediana` e `n`.
- Filtro entre colchetes: `k=v`, `k=@outro_campo`, `k~@outro<=N`, `k<=N`, `k>=N`, `k<N`, `k>N`. Linha sem o campo não entra numa comparação.
- Valor: `160` (arredonda para 160), `160~1` (±1), `40~3%` (±3%), `159..161` (faixa).

Exemplo: `Xfce 160 MiB <!-- evidencia: lab/resultados/rodada-1/de.jsonl media([sessao=xfce,navegador=nenhum].pss_usuario_kib)/1024=160~1 -->`.

`numeros.yaml` lista os números principais e diz quais estão sem resultado versionado. Esses saem como "sem evidência" no relatório.
