#!/bin/sh
# Uso: sh ci/cadeia/plantar.sh <plantados|limpo> <diretorio-destino> [caso...]
# Materializa os casos de fixtures/<conjunto>/ no destino. Os arquivos guardados
# levam o sufixo .plantado para que scanners e Dependabot não os tratem como
# código real do repositório. O segredo falso é gerado aqui, a cada execução,
# e nunca é guardado no repositório.
set -eu
RAIZ=$(cd "$(dirname "$0")" && pwd)
CONJ=${1:?informe plantados ou limpo}
DEST=${2:?informe o diretorio de destino}
shift 2
case "$CONJ" in plantados|limpo) ;; *) echo "conjunto invalido: $CONJ" >&2; exit 2 ;; esac
[ -d "$RAIZ/fixtures/$CONJ" ] || { echo "sem fixtures/$CONJ" >&2; exit 2; }
mkdir -p "$DEST"

if [ $# -gt 0 ]; then casos=$*; else
  casos=$(ls "$RAIZ/fixtures/$CONJ")
  if [ "$CONJ" = plantados ]; then casos="$casos segredo"; fi
fi
for caso in $casos; do
  if [ "$caso" = segredo ]; then
    [ "$CONJ" = plantados ] || continue
    mkdir -p "$DEST/segredo"
    # AKIA + 16 caracteres de [A-Z2-7] aleatórios: casa com a regra aws-access-token.
    sufixo=$(LC_ALL=C tr -dc 'A-Z2-7' </dev/urandom | head -c 16)
    seg=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 40)
    {
      printf 'aws_access_key_id = AKIA%s\n' "$sufixo"
      printf 'aws_secret_access_key = %s\n' "$seg"
    } > "$DEST/segredo/credenciais.env"
    continue
  fi
  [ -d "$RAIZ/fixtures/$CONJ/$caso" ] || { echo "caso inexistente: $caso" >&2; exit 2; }
  mkdir -p "$DEST/$caso"
  for f in "$RAIZ/fixtures/$CONJ/$caso"/*.plantado; do
    nome=$(basename "$f" .plantado)
    cp "$f" "$DEST/$caso/$nome"
  done
done
# O workflow precisa estar em .github/workflows para o zizmor reconhecê-lo.
if [ -d "$DEST/acao-sem-sha" ]; then
  mkdir -p "$DEST/acao-sem-sha/.github/workflows"
  mv "$DEST/acao-sem-sha/ci.yml" "$DEST/acao-sem-sha/.github/workflows/ci.yml"
fi
