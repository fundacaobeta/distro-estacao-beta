#!/bin/sh
# Prova o gerador do placar com fixtures (CA9): valores vindos dos resultados, "sem dado" quando falta,
# deteccao de placar desatualizado. Sem rede, sem Docker; nao toca no repositorio real.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
PY=python3; [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
falha() { echo "FALHA: $*" >&2; exit 1; }
G="$PY $AQUI/gerar.py"
# 1. raiz vazia: nenhuma linha inventa valor
mkdir -p "$T/vazio"
$G --raiz "$T/vazio" --saida "$T/vazio.md" >/dev/null
grep -q 'OpenSSF Scorecard.*sem dado' "$T/vazio.md" || falha "scorecard ausente deveria ser 'sem dado'"
grep -q 'Mutação das baterias de travas | sem dado' "$T/vazio.md" || falha "mutacao ausente deveria ser 'sem dado'"
grep -q 'ArtCraft: abertura, PDF e fórmulas | sem dado' "$T/vazio.md" || falha "office ausente deveria ser 'sem dado'"
awk -F' [|] ' '/^\| / && !/^\| Métrica/ && !/^\|---/ && $2 ~ /[0-9]/ { print "valor com numero: " $0; bad=1 } END { exit bad }' "$T/vazio.md" || falha "placar vazio traz numero"
# 2. fixtures: os valores saem dos arquivos
R="$T/raiz"
mkdir -p "$R/ci/cadeia" "$R/estacao/politicas/rede/testes/resultados" "$R/ferramentas/avaliacao/saida" "$R/lab/deteccao/resultados"
printf '{"date":"2026-01-02T10:00:00-03:00","scorecard":{"version":"v9"},"score":7.5,"checks":[{"name":"A","score":0},{"name":"B","score":10},{"name":"C","score":-1}]}\n' > "$R/ci/cadeia/scorecard-linha-de-base.json"
printf 'comum\tx\tBLOQUEIA\tBLOQUEIA\tok\ncomum\ty\tBLOQUEIA\tPASSA\tFALHA\ncomum\tz\tBLOQUEIA\tBLOQUEIA\tok\ncomum\tw\tPASSA\tPASSA\tok\nsem-fw\tq\tPASSA\tPASSA\tok\n' > "$R/estacao/politicas/rede/testes/resultados/rede.tsv"
printf '{"gerado":"2026-01-03T00:00:00Z","baterias":[{"nome":"b1","base":"base-ok","total":4,"mortas":1,"sobreviventes":3}]}\n' > "$R/ferramentas/avaliacao/saida/mutacao.json"
printf '## ssh\n5551\t10\t4.42\tagente\tfalhas\n## varredura\n100574\t-\tSEM ALERTA em 30s\t-\t-\n' > "$R/lab/deteccao/resultados/t3-rodada1.txt"
$G --raiz "$R" --saida "$R/PLACAR.md" >/dev/null
grep -q '| 7.5 de 10 (Scorecard v9; 1 de 3 verificações com nota 0, 1 sem avaliação) |' "$R/PLACAR.md" || falha "nota do Scorecard"
grep -q 'edição comum | 2 de 3 (67%)' "$R/PLACAR.md" || falha "contornos de rede por edicao (sem-fw nao conta)"
grep -q 'bateria b1 | 1 de 4 mutações mortas (25%); 3 sobreviventes' "$R/PLACAR.md" || falha "taxa de mutacao"
grep -q 'ataque ssh, tempo até o alerta | primeiro alerta em 4,42 s' "$R/PLACAR.md" || falha "tempo ate o alerta"
grep -q 'ataque varredura, tempo até o alerta | sem alerta das regras 100574 em 30s' "$R/PLACAR.md" || falha "ataque sem alerta"
grep -q '| 2026-01-02 |' "$R/PLACAR.md" || falha "data do resultado"
# 3. cada linha tem seis colunas e versao
awk -F' [|] ' '/^\| / && !/^\| Métrica/ && !/^\|---/ { if (NF != 6) { print "linha com " NF " colunas: " $0; bad=1 } } END { exit bad }' "$R/PLACAR.md" || falha "tabela malformada"
# 4. --verificar: em dia, desatualizado (valor mudou), em dia (so a versao mudou)
$G --raiz "$R" --saida "$R/PLACAR.md" --verificar >/dev/null || falha "placar recem-gerado deveria estar em dia"
sed 's/7.5 de 10/8.0 de 10/' "$R/PLACAR.md" > "$R/velho.md"
$G --raiz "$R" --saida "$R/velho.md" --verificar >/dev/null && falha "placar com valor trocado deveria estar desatualizado"
sed 's/| sem-git |$/| abc1234 |/' "$R/PLACAR.md" > "$R/outra-versao.md"
$G --raiz "$R" --saida "$R/outra-versao.md" --verificar >/dev/null || falha "mudar so a versao nao deveria contar como desatualizado"
# 5. repositorio real: gera sem erro num arquivo temporario e so le resultados
$G --raiz "$RAIZ" --saida "$T/real.md" >/dev/null || falha "geracao no repositorio real"
grep -q '^## Orçamento de RAM' "$T/real.md" || falha "placar real sem secao de RAM"
echo "placar: ok"
