#!/bin/sh
# Alternativa ao CI: constroi tudo numa maquina x86-64 Linux sua (como root), sem GitHub Actions.
# Util se o repositorio continuar privado (plano Free: 500 MB) ou para repetir um lote sem esperar o CI.
# Uso: sudo lab/pendrive/construir-local.sh PASTA_DE_SAIDA [VERSAO]
# Precisa de: podman, qemu-utils, mkosi (para o Debian), python3, minisign (para assinar), 60 GB livres, internet.
# A pasta de saida fica pronta para o gravador: preparar-pendrive.sh --pasta PASTA_DE_SAIDA/lote ...
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
OUT=${1:?pasta de saida}; VERSAO=${2:-local-$(date -u +%Y%m%d)}
[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root (sudo)" >&2; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "ERRO: precisa de x86-64; esta maquina e $(uname -m)" >&2; exit 1; }
LOTE="$OUT/lote"; META="$OUT/meta"; mkdir -p "$LOTE" "$META"
export BETA_LIVE_VERSAO="$VERSAO"
sh "$AQUI/live/construir.sh" "$LOTE"
T=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["tamanho_particao"])' "$LOTE/beta-live.meta")
S=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha256_particao"])' "$LOTE/beta-live.meta")
sh "$AQUI/imagens/dividir.sh" "$LOTE/beta-live-fat.img.zst"
python3 "$AQUI/lib/manifesto.py" meta --live --arquivo "$LOTE/beta-live-fat.img.zst" --partes-dir "$LOTE" --tamanho-particao "$T" --sha256-particao "$S" > "$META/beta-live.meta.json"
ls "$LOTE"/beta-live-fat.img.zst.parte-* >/dev/null 2>&1 && rm -f "$LOTE/beta-live-fat.img.zst"
for base in debian fedora-bootc alma-atomic; do
  for ed in lite comum; do
    bash "$AQUI/imagens/gerar-ativo.sh" "$base" "$ed" "$LOTE"
    mv "$LOTE/$base-$ed.meta" "$META/"
  done
done
COMMIT=$(cd "$RAIZ" && git rev-parse HEAD 2>/dev/null || echo 0000000)
sh "$AQUI/imagens/montar-release.sh" "$META" "$LOTE" "$VERSAO" "$COMMIT"
echo "Pronto: $LOTE (assine o manifesto.json com a chave da Fundacao se ainda nao estiver assinado)"
