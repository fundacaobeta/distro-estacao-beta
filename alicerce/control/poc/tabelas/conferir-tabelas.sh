#!/bin/sh
# T11 / CA10: falha se alguma consulta do osquery usa tabela fora da lista aprovada.
# Uso: conferir-tabelas.sh LISTA ARQUIVO...
#   LISTA   arquivo com uma tabela por linha (# comenta) ou .md com a tabela em `crase` na 1ª coluna
#   ARQUIVO .sql (arquivo inteiro é SQL) ou .yml/.yaml (lê só os valores de `query:`, inline ou bloco `|`/`>`)
# Saída: uma linha "FORA_DA_LISTA arquivo tabela" por violação. Código 1 se houver violação, 2 em erro de uso.
# Limites: não entende SQL completo. Nomes após FROM/JOIN são tabelas, exceto subconsultas e nomes de CTE (WITH x AS).
# Não confere o filtro de caminho da tabela `file` (a lista restringe a caminhos fixos; isso exige revisão humana).
set -eu
[ $# -ge 2 ] || { echo "uso: $0 LISTA ARQUIVO..." >&2; exit 2; }
lista=$1; shift
[ -r "$lista" ] || { echo "lista ilegível: $lista" >&2; exit 2; }

ler_lista() {
  case "$1" in
    *.md) sed -n 's/^| *`\([a-z_0-9]*\)`.*/\1/p' "$1" ;;
    *)    sed 's/#.*//; s/[[:space:]]//g' "$1" | grep -v '^$' || true ;;
  esac
}
permitidas=$(ler_lista "$lista")
[ -n "$permitidas" ] || { echo "lista vazia: $lista" >&2; exit 2; }

extrair_sql() {
  case "$1" in
    *.yml|*.yaml)
      awk '
        function ind(s) { match(s, /^ */); return RLENGTH }
        bloco && (ind($0) > base || $0 ~ /^[[:space:]]*$/) { print; next }
        { bloco = 0 }
        /^[[:space:]-]*query:[[:space:]]*[|>][-+]?[[:space:]]*$/ { bloco = 1; base = ind($0); next }
        /^[[:space:]-]*query:/ { sub(/^[[:space:]-]*query:[[:space:]]*/, ""); print }
      ' "$1" ;;
    *) cat "$1" ;;
  esac
}

viol=0
for arq in "$@"; do
  [ -r "$arq" ] || { echo "arquivo ilegível: $arq" >&2; exit 2; }
  # Tokeniza: parênteses, vírgulas e ponto e vírgula viram tokens próprios. Strings viram ''.
  usadas=$(extrair_sql "$arq" | tr 'A-Z' 'a-z' | sed "s/--.*//; s/'[^']*'/''/g; s/[\"\`]//g; s/(/ ( /g; s/)/ ) /g; s/,/ , /g; s/;/ ; /g" |
    tr '\n\t' '  ' | awk '{
      for (i = 1; i <= NF; i++) tok[++n] = $i
    } END {
      for (i = 1; i <= n; i++) {
        if (tok[i] == "with" || (tok[i] == "," && emcte)) {
          if (i + 2 <= n && tok[i+2] == "as") { cte[tok[i+1]] = 1; emcte = 1 }
          else if (i + 1 <= n && tok[i+1] == "recursive" && tok[i+3] == "as") { cte[tok[i+2]] = 1; emcte = 1 }
        }
        if (tok[i] == "select") emcte = 0
        if ((tok[i] == "from" || tok[i] == "join") && i < n) {
          nome = tok[i+1]
          if (nome == "(" ) continue
          sub(/^.*\./, "", nome)
          if (nome ~ /^[a-z_][a-z_0-9]*$/ && !(nome in cte)) print nome
        }
      }
    }' | sort -u)
  for t in $usadas; do
    if ! printf '%s\n' "$permitidas" | grep -qx "$t"; then
      echo "FORA_DA_LISTA $arq $t"; viol=1
    fi
  done
done
exit $viol
