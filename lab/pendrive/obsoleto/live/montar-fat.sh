#!/bin/sh
# Monta a particao FAT32 BETA-LIVE (arquivo, sem root e sem montar nada) a partir da arvore "binary/" do live-build.
# Uso: montar-fat.sh ARVORE_DIR SAIDA.fat        (ARVORE_DIR contem EFI/, boot/ e live/)
# Imprime: tamanho_bytes sha256 (do arquivo FAT, descomprimido).
set -eu
ARV=${1:?arvore}; OUT=${2:?saida}
[ -d "$ARV/live" ] && [ -d "$ARV/EFI" ] || { echo "ERRO: $ARV nao parece a arvore do live (faltam live/ ou EFI/)" >&2; exit 1; }
kib=$(du -sk "$ARV" | awk '{print $1}')
# folga de 10% + 128 MiB para a tabela FAT e a arredondagem de clusters; multiplo de 1 MiB
mib=$(( (kib * 11 / 10 / 1024) + 128 )); [ "$mib" -ge 64 ] || mib=64
rm -f "$OUT"
mkfs.vfat -F 32 -n BETA-LIVE -C "$OUT" $((mib * 1024)) >/dev/null
mcopy -s -p -m -Q -i "$OUT" "$ARV"/* ::
fsck.vfat -n "$OUT" >/dev/null || { echo "ERRO: fsck.vfat reprovou a imagem" >&2; exit 1; }
if command -v sha256sum >/dev/null 2>&1; then h=$(sha256sum "$OUT" | awk '{print $1}'); else h=$(shasum -a 256 "$OUT" | awk '{print $1}'); fi
echo "$(( mib * 1048576 )) $h"
