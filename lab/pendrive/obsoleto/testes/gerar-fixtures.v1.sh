#!/usr/bin/env bash
# Gera uma pasta de teste com um "pendrive de mentira": live FAT pequeno, tres imagens falsas (uma dividida em
# partes), manifesto beta.pendrive/v1 e, se houver minisign, chave de teste e assinatura. Tudo em PASTA (efemera).
# Uso: gerar-fixtures.sh PASTA   (cria PASTA/{manifesto.json,...} e PASTA/teste.pub; a chave privada fica em PASTA/../chave-teste.key)
set -eu
D=$1; mkdir -p "$D"
AQUI=$(cd "$(dirname "$0")/.." && pwd)
M="python3 $AQUI/lib/manifesto.py"
aleatorio() { python3 -c 'import os,sys; sys.stdout.buffer.write(os.urandom(int(sys.argv[1])))' "$1"; }
aleatorio $((6 * 1024 * 1024)) > "$D/../live.fat"
SHAF=$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$D/../live.fat")
zstd -q -f "$D/../live.fat" -o "$D/beta-live-fat.img.zst"
aleatorio $((3 * 1024 * 1024)) > "$D/debian-lite.qcow2"
aleatorio $((2 * 1024 * 1024)) > "$D/fedora-bootc-lite.qcow2.full"
# a segunda imagem vira duas partes (como os ativos de release de menos de 2 GiB)
head -c $((1024 * 1024)) "$D/fedora-bootc-lite.qcow2.full" > "$D/fedora-bootc-lite.qcow2.parte-000"
tail -c +$((1024 * 1024 + 1)) "$D/fedora-bootc-lite.qcow2.full" > "$D/fedora-bootc-lite.qcow2.parte-001"
mv "$D/fedora-bootc-lite.qcow2.full" "$D/../fedora-bootc-lite.qcow2"
aleatorio $((2 * 1024 * 1024)) > "$D/alma-atomic-lite.qcow2"
$M meta --live --arquivo "$D/beta-live-fat.img.zst" --tamanho-particao $((6 * 1024 * 1024)) --sha256-particao "$SHAF" > "$D/../live.meta"
$M meta --id debian-lite --base debian --edicao lite --arquivo "$D/debian-lite.qcow2" --tamanho-virtual 10737418240 > "$D/../i1.meta"
$M meta --id fedora-bootc-lite --base fedora-bootc --edicao lite --arquivo "$D/../fedora-bootc-lite.qcow2" --partes-dir "$D" --tamanho-virtual 10737418240 --bootc true > "$D/../i2.meta"
$M meta --id alma-atomic-lite --base alma-atomic --edicao lite --arquivo "$D/alma-atomic-lite.qcow2" --tamanho-virtual 10737418240 --arquitetura x86-64-v2 --bootc true > "$D/../i3.meta"
$M gerar --versao teste-1 --commit 0123456 --bancada-commit 0123456 --data-utc 2026-12-16T00:00:00Z "$D/../live.meta" "$D/../i1.meta" "$D/../i2.meta" "$D/../i3.meta" > "$D/manifesto.json"
if command -v minisign >/dev/null 2>&1; then
  rm -f "$D/../chave-teste.key" "$D/teste.pub"
  minisign -G -W -f -p "$D/teste.pub" -s "$D/../chave-teste.key" >/dev/null
  minisign -S -s "$D/../chave-teste.key" -m "$D/manifesto.json" -x "$D/manifesto.json.minisig" >/dev/null
fi
echo "fixtures em $D"
