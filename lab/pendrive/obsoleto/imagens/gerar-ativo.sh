#!/bin/bash
# Gera, numa maquina x86-64 Linux (CI ou local), o ativo de UMA candidata: imagem de contêiner, disco raw, qcow2
# comprimido, partes de ate 1900 MiB e o arquivo .meta para o manifesto.
# Uso (como root):  imagens/gerar-ativo.sh BASE EDICAO SAIDA_DIR
#   BASE   = debian | fedora-bootc | alma-atomic       EDICAO = lite | comum
# Ambiente: BETA_TRABALHO (pasta de trabalho grande, padrao /var/tmp/beta-pendrive-trabalho)
#           BETA_BIB (imagem do bootc-image-builder, padrao: digest fixado abaixo)
# Ferramentas: podman, qemu-utils, python3; para Debian tambem mkosi (rodando em debian:13, ver o workflow).
# NAO foi executado fora do CI: precisa de x86-64 (ver ESTUDO.md, "o que nao foi verificado").
set -euo pipefail
BASE=${1:?base}; ED=${2:?edicao}; SAIDA=${3:?saida}
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
ID=$BASE-$ED
BIB=${BETA_BIB:-quay.io/centos-bootc/bootc-image-builder@sha256:02251daf6d6f8432bed6c46b4bce14ffefc3880bbdd3265cc8f17134a450ad3f}
W=${BETA_TRABALHO:-/var/tmp/beta-pendrive-trabalho}/$ID
[ "$(uname -m)" = x86_64 ] || { echo "ERRO: construa em x86-64 (esta maquina e $(uname -m))" >&2; exit 1; }
[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root (podman rootful e bootc-image-builder)" >&2; exit 1; }
case "$ED" in lite) CF=Containerfile ;; comum) CF=Containerfile.comum ;; *) echo "edicao invalida: $ED" >&2; exit 2 ;; esac
mkdir -p "$W/saida" "$SAIDA"; rm -rf "${W:?}/saida"/*
ARQUITETURA=x86-64; BOOTC=false; PLAT=linux/amd64

if [ "$BASE" = debian ]; then
  echo "== mkosi: $ID"
  sh "$RAIZ/lab/pendrive/imagens/debian/gerar-mkosi.sh" "$ED" "$W/mkosi"
  ( cd "$W/mkosi" && mkosi --force --output-dir "$W/saida" build )
  RAW=$(ls "$W"/saida/*.raw | head -1)
else
  BOOTC=true
  [ "$BASE" = alma-atomic ] && { PLAT=linux/amd64/v2; ARQUITETURA=x86-64-v2; }
  echo "== podman build: $ID ($PLAT)"
  podman build --platform "$PLAT" -f "$RAIZ/estacao/imagens/$BASE/$CF" -t "localhost/beta-pendrive/$ID:base" "$RAIZ/estacao/imagens"
  podman build --platform "$PLAT" --build-arg "BASE=localhost/beta-pendrive/$ID:base" -f "$AQUI/teste/Containerfile.bootc" -t "localhost/beta-pendrive/$ID:ci" "$AQUI/teste"
  echo "== bootc-image-builder --type raw: $ID"
  podman run --rm --privileged --security-opt label=type:unconfined_t \
    -v "$W/saida:/output" -v /var/lib/containers/storage:/var/lib/containers/storage \
    -v "$AQUI/bib-config.toml:/config.toml:ro" \
    "$BIB" --type raw --rootfs xfs --local --config /config.toml "localhost/beta-pendrive/$ID:ci"
  RAW=$(find "$W/saida" -name '*.raw' | head -1)
fi
[ -f "$RAW" ] || { echo "ERRO: nao achei o disco raw em $W/saida" >&2; exit 1; }
echo "== qcow2 comprimido (zstd)"
VIRT=$(sh "$AQUI/converter-qcow2.sh" "$RAW" "$SAIDA/$ID.qcow2")
rm -f "$RAW"; podman rmi -f "localhost/beta-pendrive/$ID:ci" "localhost/beta-pendrive/$ID:base" >/dev/null 2>&1 || true
sh "$AQUI/dividir.sh" "$SAIDA/$ID.qcow2"
python3 "$RAIZ/lab/pendrive/lib/manifesto.py" meta --id "$ID" --base "$BASE" --edicao "$ED" --arquivo "$SAIDA/$ID.qcow2" \
  --partes-dir "$SAIDA" --tamanho-virtual "$VIRT" --arquitetura "$ARQUITETURA" --bootc "$BOOTC" > "$SAIDA/$ID.meta"
# Com partes, o arquivo inteiro nao e publicado: so as partes e o .meta.
ls "$SAIDA/$ID.qcow2.parte-"* >/dev/null 2>&1 && rm -f "$SAIDA/$ID.qcow2"
ls -la "$SAIDA"
