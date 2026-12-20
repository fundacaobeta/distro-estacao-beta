#!/bin/sh
# Uso: sh ci/release/preparar.sh [--rapido]
# Confere que a versão do repositório está pronta para ser etiquetada. Não usa rede, não cria
# tag e não publica nada: no fim, imprime o comando de tag assinada que uma pessoa executa.
#   VERSION, CHANGELOG.md e docs/RELEASE-<versão>.md têm de concordar;
#   Cargo.toml do agente, manifest.json e package.json da extensão e package.json dos sites
#   têm de ter a versão do repositório (spec produto/release-0-1-0, R5 e R6);
#   a árvore de trabalho tem de estar limpa;
#   os testes rápidos (docs e config) têm de passar. --rapido salta os testes.
# BETA_RELEASE_RAIZ troca a raiz do repositório (usado em ci/release/testar.sh).
set -eu
RAPIDO=0
for a in "$@"; do
  case "$a" in
    --rapido) RAPIDO=1 ;;
    *) echo "uso: sh ci/release/preparar.sh [--rapido]" >&2; exit 2 ;;
  esac
done
RAIZ=${BETA_RELEASE_RAIZ:-$(cd "$(dirname "$0")/../.." && pwd)}
cd "$RAIZ"
falhas=0
ok() { echo "ok    - $1"; }
falha() { echo "FALHA - $1" >&2; falhas=$((falhas + 1)); }

[ -f VERSION ] || { echo "FALHA - VERSION ausente" >&2; exit 1; }
V=$(tr -d ' \t\r\n' < VERSION)
case "$V" in
  [0-9]*.[0-9]*.[0-9]*) ok "VERSION = $V" ;;
  *) echo "FALHA - VERSION '$V' não é X.Y.Z" >&2; exit 1 ;;
esac
if printf '%s' "$V" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then :; else
  echo "FALHA - VERSION '$V' não é X.Y.Z" >&2; exit 1
fi

# CHANGELOG: a seção da versão existe e é a primeira
if [ -f CHANGELOG.md ]; then
  primeira=$(grep -m1 -E '^## \[[0-9]' CHANGELOG.md || true)
  case "$primeira" in
    "## [$V]"*) ok "CHANGELOG.md: primeira seção é $V" ;;
    *) falha "CHANGELOG.md: a primeira seção numerada deveria ser [$V] e é '${primeira:-nenhuma}'" ;;
  esac
else
  falha "CHANGELOG.md ausente"
fi

# Notas da versão
NOTAS="docs/RELEASE-$V.md"
if [ -f "$NOTAS" ]; then
  if grep -m1 '^# ' "$NOTAS" | grep -qF "$V"; then ok "$NOTAS: título cita $V"
  else falha "$NOTAS: o título não cita $V"; fi
else
  falha "$NOTAS ausente"
fi

# Versões dos componentes
conferir_json() { # arquivo
  [ -f "$1" ] || return 0
  v=$(sed -n 's/^[[:space:]]*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$1" | head -n1)
  if [ "$v" = "$V" ]; then ok "$1 = $V"; else falha "$1 tem '$v' e a versão é $V"; fi
}
if [ -f alicerce/agente/Cargo.toml ]; then
  v=$(sed -n 's/^version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' alicerce/agente/Cargo.toml | head -n1)
  if [ "$v" = "$V" ]; then ok "alicerce/agente/Cargo.toml = $V"; else falha "alicerce/agente/Cargo.toml tem '$v' e a versão é $V"; fi
fi
conferir_json alicerce/extensao-navegador/manifest.json
conferir_json alicerce/extensao-navegador/package.json
conferir_json apps/estacao/package.json
conferir_json apps/alicerce/package.json

# O núcleo do tenant tem versão própria (ADR produto/versao-0-1-0-e-versionamento); só informa.
if [ -f config/nucleo/VERSAO ]; then echo "info  - núcleo do tenant: $(tr -d ' \t\r\n' < config/nucleo/VERSAO) (versão própria, não muda com a do repositório)"; fi

# Árvore limpa
if git rev-parse --git-dir >/dev/null 2>&1; then
  sujo=$(git status --porcelain)
  if [ -z "$sujo" ]; then ok "árvore de trabalho limpa"
  else falha "árvore de trabalho com alterações não commitadas"; printf '%s\n' "$sujo" | head -n 10 >&2; fi
else
  falha "não é um repositório git"
fi

# Testes rápidos
if [ "$RAPIDO" = 1 ]; then
  echo "info  - testes rápidos saltados (--rapido)"
else
  if python3 ferramentas/docs/validar.py >/dev/null 2>&1; then ok "ferramentas/docs/validar.py"; else falha "ferramentas/docs/validar.py (rode-o para ver os erros)"; fi
  if sh ci/testar.sh config >/dev/null 2>&1; then ok "ci/testar.sh config"; else falha "ci/testar.sh config (rode-o para ver os erros)"; fi
fi

if [ "$falhas" -ne 0 ]; then
  echo "$falhas conferência(s) falharam. Nenhuma tag foi sugerida." >&2
  exit 1
fi

cat <<EOF

Tudo confere para a versão $V. Este script não cria tag nem publica.
Para etiquetar, uma pessoa executa (com a chave dela):

  git tag -s v$V -m "Estação Beta e BETA Alicerce $V" HEAD

Depois de revisar, a publicação (push da tag e GitHub Release) é decisão humana.
EOF
