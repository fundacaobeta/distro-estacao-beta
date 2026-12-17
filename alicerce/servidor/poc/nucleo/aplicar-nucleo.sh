#!/bin/sh
# Gera uma árvore do Dokploy SEM as pastas "proprietary" a partir de um checkout git.
# Uso: aplicar-nucleo.sh <checkout-do-dokploy> <tag> <destino-vazio>
# Não apaga nada: exporta com `git archive` excluindo as pastas e depois aplica os stubs.
set -eu
[ $# -eq 3 ] || { echo "uso: $0 <checkout> <tag> <destino-vazio>" >&2; exit 2; }
SRC=$1; TAG=$2; DST=$3
AQUI=$(cd "$(dirname "$0")" && pwd)
[ -d "$DST" ] && [ -n "$(ls -A "$DST")" ] && { echo "destino não está vazio: $DST" >&2; exit 2; }
mkdir -p "$DST"
git -C "$SRC" archive "$TAG" | tar -x -C "$DST" --exclude='*/proprietary' --exclude='*/proprietary/*' \
  --exclude='LICENSE_PROPRIETARY.md'
# Os stubs entram em pastas "beta-nucleo" (nome diferente, código Beta sob Apache-2.0)
cp -R "$AQUI/stubs/." "$DST/"
# Reaponta os imports. Só arquivos de código fora dos testes. Sem arquivos .bak.
find "$DST/apps" "$DST/packages" -type f \( -name '*.ts' -o -name '*.tsx' \) -not -path '*/node_modules/*' -not -path '*/__test__/*' |
while read -r f; do
  if grep -q 'proprietary' "$f"; then
    perl -pi -e 's#services/proprietary/#services/beta-nucleo/#g; s#routers/proprietary/#routers/beta-nucleo/#g; s#components/proprietary/#components/beta-nucleo/#g; s#"\./proprietary/#"./beta-nucleo/#g' "$f"
  fi
done
# Saídas para a Dokploy Inc. e troca de imagem pelo painel (T31): falha se o trecho mudar
sh "$AQUI/neutralizar-saidas.sh" "$DST"
echo "referências restantes a 'proprietary' em código (fora de testes):"
grep -rIn --exclude-dir=node_modules --exclude-dir=__test__ proprietary "$DST/apps" "$DST/packages" || echo "(nenhuma)"
