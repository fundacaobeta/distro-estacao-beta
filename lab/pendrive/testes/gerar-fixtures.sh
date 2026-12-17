#!/usr/bin/env bash
# Gera uma pasta de teste com um "pendrive de mentira": um ESP pequeno (tar.zst com arquivos EFI falsos), tres candidatas
# (kernel, initramfs e raiz falsos; a raiz de uma delas vira duas partes), manifesto beta.pendrive/v2 e, se houver
# minisign, chave de teste e assinatura. Tudo em PASTA (efemera).
# Uso: gerar-fixtures.sh PASTA   (cria PASTA/{manifesto.json,...} e PASTA/teste.pub; a chave privada fica em PASTA/../chave-teste.key)
set -eu
D=$1; mkdir -p "$D"
AQUI=$(cd "$(dirname "$0")/.." && pwd)
M="python3 $AQUI/lib/manifesto.py"
aleatorio() { python3 -c 'import os,sys; sys.stdout.buffer.write(os.urandom(int(sys.argv[1])))' "$1"; }
W="$D/../fx"; rm -rf "$W"; mkdir -p "$W/esp/EFI/BOOT" "$W/esp/EFI/debian"
aleatorio 200000 > "$W/esp/EFI/BOOT/BOOTX64.EFI"; aleatorio 300000 > "$W/esp/EFI/BOOT/grubx64.efi"
EXT=$(du -sk "$W/esp" | awk '{print $1 * 1024}')
tar -C "$W/esp" -cf - EFI | zstd -q -f -o "$D/beta-esp.tar.zst"
$M meta --esp --arquivo "$D/beta-esp.tar.zst" --tamanho-extraido "$EXT" --origem "teste" > "$D/../esp.meta"

cand() { # id base edicao arquitetura bootc divide(0|1)
  local id=$1 base=$2 ed=$3 arq=$4 bootc=$5 div=$6
  aleatorio $((1024 * 1024)) > "$D/$id.vmlinuz"
  aleatorio $((1024 * 1024)) > "$D/$id.initrd.img"
  aleatorio $((3 * 1024 * 1024)) > "$D/$id.raiz.squashfs"
  if [ "$div" = 1 ]; then
    # a raiz vira duas partes (como os ativos de release de menos de 2 GiB); so as partes ficam na pasta
    head -c $((1024 * 1024)) "$D/$id.raiz.squashfs" > "$D/$id.raiz.squashfs.parte-000"
    tail -c +$((1024 * 1024 + 1)) "$D/$id.raiz.squashfs" > "$D/$id.raiz.squashfs.parte-001"
    mv "$D/$id.raiz.squashfs" "$D/../$id.raiz.squashfs"
    RAIZ="$D/../$id.raiz.squashfs"
  else
    RAIZ="$D/$id.raiz.squashfs"
  fi
  $M meta --candidata --id "$id" --base "$base" --edicao "$ed" --arquitetura "$arq" --bootc "$bootc" \
    --kernel "$D/$id.vmlinuz" --initrd "$D/$id.initrd.img" --raiz "$RAIZ" --partes-dir "$D" > "$D/../$id.meta"
}
cand debian-lite debian lite x86-64 false 0
cand fedora-bootc-lite fedora-bootc lite x86-64 true 1
cand alma-atomic-lite alma-atomic lite x86-64-v2 true 0
$M gerar --versao teste-1 --commit 0123456 --bancada-commit 0123456 --data-utc 2026-12-16T00:00:00Z \
  "$D/../esp.meta" "$D/../debian-lite.meta" "$D/../fedora-bootc-lite.meta" "$D/../alma-atomic-lite.meta" > "$D/manifesto.json"
if command -v minisign >/dev/null 2>&1; then
  rm -f "$D/../chave-teste.key" "$D/teste.pub"
  minisign -G -W -f -p "$D/teste.pub" -s "$D/../chave-teste.key" >/dev/null
  minisign -S -s "$D/../chave-teste.key" -m "$D/manifesto.json" -x "$D/manifesto.json.minisig" >/dev/null
fi
echo "fixtures em $D"
