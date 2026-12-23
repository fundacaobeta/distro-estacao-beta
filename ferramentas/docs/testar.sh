#!/bin/sh
# Testes da área docs: validador de diagramas Mermaid (validar.py roda à parte, em ci/testar.sh).
# Sem rede. O teste do Mermaid injeta diagramas inválidos e confere que são reprovados.
set -eu
cd "$(dirname "$0")/../.."
OK=0; FALHOU=0; PULADO=0

if ! command -v node >/dev/null 2>&1 || [ ! -d ferramentas/docs/node_modules/mermaid ]; then
  echo "pulado: node ou dependências do Mermaid ausentes (yarn install em ferramentas/docs)"
  PULADO=$((PULADO + 1))
else
  if saida=$(node ferramentas/docs/mermaid.mjs 2>&1); then rc=0; else rc=$?; fi
  echo "$saida" | grep -v '^RESUMO' || true
  if [ "$rc" = 0 ]; then OK=$((OK + 1)); else FALHOU=$((FALHOU + 1)); fi
  TMP=$(mktemp -d "${TMPDIR:-/tmp}/beta-mermaid.XXXXXX")
  trap 'rm -rf "$TMP"' EXIT INT TERM
  printf '# t\n\n```mermaid\nflowchart LR\n  A --> B\n```\n' >"$TMP/bom.md"
  printf '# t\n\n```mermaid\nflowchart LR\n  A -->\n```\n' >"$TMP/sintaxe.md"
  printf '# t\n\n```mermaid\nflowchart LR\n  A --> B\n  click A "http://x"\n```\n' >"$TMP/click.md"
  printf '# t\n\n```mermaid\nflowchart LR\n  A["<b>x</b>"] --> B\n```\n' >"$TMP/html.md"
  printf '# t\n\n```mermaid\nnaoexiste\n  A\n```\n' >"$TMP/tipo.md"
  if node ferramentas/docs/mermaid.mjs "$TMP/bom.md" >/dev/null 2>&1; then echo "ok mermaid aceita diagrama válido"; OK=$((OK + 1)); else echo "FALHA mermaid reprovou diagrama válido"; FALHOU=$((FALHOU + 1)); fi
  for f in sintaxe click html tipo; do
    if saida=$(node ferramentas/docs/mermaid.mjs "$TMP/$f.md" 2>&1); then
      echo "FALHA mermaid aprovou diagrama inválido ($f)"; FALHOU=$((FALHOU + 1))
    elif echo "$saida" | grep -q "$f.md:[0-9]"; then echo "ok mermaid reprova $f com arquivo e linha"; OK=$((OK + 1))
    else echo "FALHA mermaid reprovou $f sem apontar arquivo e linha"; FALHOU=$((FALHOU + 1)); fi
  done
fi
echo "RESUMO ok=$OK falhou=$FALHOU pulado=$PULADO"
[ "$FALHOU" = 0 ]
