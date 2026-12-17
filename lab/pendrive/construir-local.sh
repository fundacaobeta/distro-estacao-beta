#!/bin/sh
# Alternativa ao CI: constroi o ESP e as 6 candidatas numa maquina x86-64 Linux sua (como root), sem GitHub Actions.
# Util se o repositorio continuar privado (plano Free: 500 MB) ou para repetir um lote sem esperar o CI.
# Uso: sudo lab/pendrive/construir-local.sh PASTA_DE_SAIDA [VERSAO]
# Precisa de: podman, squashfs-tools, rsync, python3, apt (para o ESP), minisign (para assinar), 60 GB livres, internet.
# A pasta de saida fica pronta para o gravador: preparar-pendrive.sh --pasta PASTA_DE_SAIDA/lote ...
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
OUT=${1:?pasta de saida}; VERSAO=${2:-local-$(date -u +%Y%m%d)}
[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root (sudo)" >&2; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "ERRO: precisa de x86-64; esta maquina e $(uname -m)" >&2; exit 1; }
LOTE="$OUT/lote"; META="$OUT/meta"; mkdir -p "$LOTE" "$META"
export BETA_LIVE_VERSAO="$VERSAO"
# ESP: shim e GRUB assinados do Debian (precisa de apt e de um Debian ou Ubuntu; em outra distro rode boot/gerar-esp.sh num contêiner debian:13)
sh "$AQUI/boot/gerar-esp.sh" "$LOTE"
mv "$LOTE/beta-esp.meta.json" "$META/"
for base in debian fedora-bootc alma-atomic; do
  for ed in lite comum; do
    bash "$AQUI/imagens/gerar-candidata.sh" "$base" "$ed" "$LOTE"
    mv "$LOTE/$base-$ed.meta" "$META/"
  done
done
COMMIT=$(cd "$RAIZ" && git rev-parse HEAD 2>/dev/null || echo 0000000)
sh "$AQUI/imagens/montar-release.sh" "$META" "$LOTE" "$VERSAO" "$COMMIT"
echo "Pronto: $LOTE (assine o manifesto.json com a chave da Fundacao se ainda nao estiver assinado)"
