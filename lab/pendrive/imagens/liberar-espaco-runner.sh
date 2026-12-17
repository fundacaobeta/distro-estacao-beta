#!/bin/sh
# Libera espaco num runner EFEMERO do GitHub Actions (ubuntu-latest tem ~14 GB livres; o build precisa de mais).
# Remove so pacotes de ferramentas pre-instaladas que este workflow nao usa. Recusa rodar fora do GitHub Actions.
# Lista exatamente o que vai apagar antes de apagar (e o runner e descartado no fim do job).
set -eu
[ "${GITHUB_ACTIONS:-}" = true ] || { echo "ERRO: so roda no GitHub Actions (runner efemero)." >&2; exit 1; }
ALVOS="/usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/share/boost /usr/share/swift /opt/hostedtoolcache/CodeQL /usr/local/.ghcup"
echo "== Antes"; df -h / /mnt | sed 's/^/  /'
echo "== Vai apagar (caminho e tamanho):"
for d in $ALVOS; do [ -e "$d" ] && du -sh "$d" 2>/dev/null | sed 's/^/  /'; done
for d in $ALVOS; do [ -e "$d" ] && sudo rm -rf "$d"; done
docker system prune -af >/dev/null 2>&1 || true
echo "== Depois"; df -h / /mnt | sed 's/^/  /'
