#!/bin/sh
# T12 / CA10: confere se o GitOps do tenant mantém a trava de tabelas do agente (--disable_tables do osquery.flags do pacote).
# Motivo: se as configurações do agente tiverem `command_line_flags`, o orbit troca o osquery.flags da estação pelo que vem do Fleet
# (orbit/pkg/update/flag_runner.go). Uma tabela barrada no pacote e ausente no GitOps volta a funcionar na primeira sincronização.
# Uso: conferir-trava.sh OSQUERY.FLAGS GITOPS.yml...
#   OSQUERY.FLAGS  o flagfile que vai no pacote (fleetctl package --osquery-flagfile), com `--disable_tables=a,b,c`
#   GITOPS.yml     arquivo com `command_line_flags:` (agent_options do default.yml ou do arquivo de fleet/equipe)
# Regra: o conjunto de `disable_tables` do GitOps tem de ser IGUAL ao do pacote (a ordem não importa).
# Saída, uma linha por violação, "CÓDIGO arquivo [tabela]": TABELA_RELIGADA (barrada no pacote, ausente no GitOps), TABELA_EXTRA (só no GitOps),
# SEM_COMMAND_LINE_FLAGS, COMMAND_LINE_FLAGS_VAZIO ({} ou null: o orbit limpa o arquivo), SEM_DISABLE_TABLES (outras flags: o orbit descarta a trava).
# Código 1 se houver violação, 2 em erro de uso. Não entende YAML completo: lê `chave: valor` simples, em bloco, e `{}`/`null`.
set -eu
[ $# -ge 2 ] || { echo "uso: $0 OSQUERY.FLAGS GITOPS.yml..." >&2; exit 2; }
flags=$1; shift
[ -r "$flags" ] || { echo "flagfile ilegível: $flags" >&2; exit 2; }
lista() { tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' | sort -u || true; }
pacote=$(sed 's/#.*//' "$flags" | sed -n 's/^[[:space:]]*--disable_tables=\(.*\)$/\1/p' | lista)
[ -n "$pacote" ] || { echo "o flagfile não traz --disable_tables: $flags" >&2; exit 2; }

# Lê as linhas do awk na entrada padrão e imprime as violações do arquivo $1.
analisa() {
  while IFS= read -r l; do
    case $l in
      VAZIO) echo "COMMAND_LINE_FLAGS_VAZIO $1" ;;
      SEM)   echo "SEM_DISABLE_TABLES $1" ;;
      OK*)   gitops=$(printf '%s' "${l#OK?}" | lista)
             for t in $pacote; do printf '%s\n' "$gitops" | grep -qx "$t" || echo "TABELA_RELIGADA $1 $t"; done
             for t in $gitops; do printf '%s\n' "$pacote" | grep -qx "$t" || echo "TABELA_EXTRA $1 $t"; done ;;
    esac
  done
}

viol=0
for arq in "$@"; do
  [ -r "$arq" ] || { echo "arquivo ilegível: $arq" >&2; exit 2; }
  # Uma linha por ocorrência de command_line_flags: VAZIO, SEM (há flags, mas não disable_tables) ou "OK<TAB>valor de disable_tables".
  # Sem nenhuma ocorrência, o awk imprime AUSENTE.
  res=$(awk -v q="'" '
    function ind(s) { match(s, /^ */); return RLENGTH }
    function limpa(v) { sub(/[[:space:]]+#.*$/, "", v); gsub(/^[[:space:]]+|[[:space:]]+$/, "", v); gsub("^[\"" q "]|[\"" q "]$", "", v); return v }
    function fecha() { if (!ativo) return; print (!filhos ? "VAZIO" : (achou ? "OK\t" valor : "SEM")); ativo = 0 }
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    ativo && ind($0) <= base { fecha() }
    ativo { filhos = 1; if ($0 ~ /^[[:space:]]*disable_tables:/) { v = $0; sub(/^[[:space:]]*disable_tables:[[:space:]]*/, "", v); valor = limpa(v); achou = 1 }; next }
    /^[[:space:]]*command_line_flags:/ {
      v = $0; sub(/^[[:space:]]*command_line_flags:[[:space:]]*/, "", v); v = limpa(v); n++
      if (v == "{}" || v == "null" || v == "~") { print "VAZIO"; next }
      ativo = 1; base = ind($0); achou = 0; valor = ""; filhos = 0; next
    }
    END { fecha(); if (!n) print "AUSENTE" }
  ' "$arq")
  if [ "$res" = AUSENTE ]; then echo "SEM_COMMAND_LINE_FLAGS $arq"; viol=1; continue; fi
  saida=$(printf '%s\n' "$res" | analisa "$arq")
  if [ -n "$saida" ]; then printf '%s\n' "$saida"; viol=1; fi
done
[ $viol -eq 0 ]
