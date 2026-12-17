#!/usr/bin/env bash
# Testa lab/pendrive/imagem-8gb.sh com um lote de mentira (debian-lite e debian-comum de poucos MiB): recusas, simulacao e,
# no macOS (hdiutil, sem root), a imagem inteira: GPT, .xz, sha256 e volta do .xz para a imagem gravada.
# Uso: testes/imagem-8gb.sh   (grava so em pasta temporaria; nunca em dispositivo)
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
M="python3 $AQUI/lib/manifesto.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/beta-pendrive-8gb-teste.XXXXXX"); trap 'rm -rf "$T"' EXIT
P="$T/p"; mkdir -p "$P" "$T/meta"
falhas=0; erro() { echo "FALHA: $*" >&2; falhas=$((falhas + 1)); }
aleatorio() { python3 -c 'import os,sys; sys.stdout.buffer.write(os.urandom(int(sys.argv[1])))' "$1"; }

# lote de mentira: ESP + debian-lite + debian-comum
mkdir -p "$T/esp/EFI/BOOT" "$T/esp/EFI/debian"
aleatorio 100000 > "$T/esp/EFI/BOOT/BOOTX64.EFI"; aleatorio 100000 > "$T/esp/EFI/BOOT/grubx64.efi"
tar -C "$T/esp" -cf - EFI | zstd -q -f -o "$P/beta-esp.tar.zst"
$M meta --esp --arquivo "$P/beta-esp.tar.zst" --tamanho-extraido 300000 --origem teste > "$T/meta/esp.meta"
for ed in lite comum; do
  id=debian-$ed
  aleatorio 524288 > "$P/$id.vmlinuz"; aleatorio 524288 > "$P/$id.initrd.img"; aleatorio $((2 * 1048576)) > "$P/$id.raiz.squashfs"
  $M meta --candidata --id "$id" --base debian --edicao "$ed" --arquitetura x86-64 --bootc false \
    --kernel "$P/$id.vmlinuz" --initrd "$P/$id.initrd.img" --raiz "$P/$id.raiz.squashfs" --partes-dir "$P" > "$T/meta/$id.meta"
done
$M gerar --versao teste-8gb --commit 0123456 --bancada-commit 0123456 --data-utc 2026-12-17T00:00:00Z \
  "$T/meta/esp.meta" "$T/meta/debian-lite.meta" "$T/meta/debian-comum.meta" > "$P/manifesto.json"

S="$AQUI/imagem-8gb.sh"
# recusas
bash "$S" >/dev/null 2>&1 && erro "sem argumentos deveria falhar"
bash "$S" --pasta "$P" --saida "$T/s0" --tamanho-mib 99999 >/dev/null 2>&1 && erro "tamanho acima do limite de 8 GB deveria falhar"
bash "$S" --pasta "$P" --saida "$T/s0" --tamanho-mib abc >/dev/null 2>&1 && erro "tamanho nao numerico deveria falhar"
mkdir -p "$T/falta"; cp "$P/manifesto.json" "$P/beta-esp.tar.zst" "$T/falta/"
bash "$S" --pasta "$T/falta" --saida "$T/s0" >/dev/null 2>&1 && erro "pasta sem as candidatas deveria falhar"
# simulacao e imagem inteira (so macOS: o hdiutil nao pede root; no Linux o losetup pede e o CI faz esse teste com o lote real)
if [ "$(uname -s)" = Darwin ]; then
  bash "$S" --pasta "$P" --saida "$T/s0" --tamanho-mib 100 --simular >/dev/null 2>&1 && erro "100 MiB nao comporta as candidatas: o gravador deveria recusar"
  bash "$S" --pasta "$P" --saida "$T/s1" --tamanho-mib 1400 --simular >"$T/sim.txt" 2>&1 || { tail -5 "$T/sim.txt" >&2; erro "simulacao"; }
  grep -q 'debian-lite,debian-comum' "$T/sim.txt" || erro "a simulacao deveria listar debian-lite e debian-comum"
  ls "$T/s1"/*.img >/dev/null 2>&1 && erro "a simulacao nao pode criar a imagem"
  N=beta-pendrive-8gb-debian-LAB-sem-assinatura
  bash "$S" --pasta "$P" --saida "$T/s2" --tamanho-mib 1400 >"$T/img.txt" 2>&1 || { tail -15 "$T/img.txt" >&2; erro "gerar a imagem"; }
  [ "$(wc -c < "$T/s2/$N.img" | tr -d ' ')" = $((1400 * 1048576)) ] || erro "tamanho da imagem"
  xz -t "$T/s2/$N.img.xz" || erro "xz -t"
  ( cd "$T/s2" && shasum -a 256 -c "$N.img.xz.sha256" >/dev/null ) || erro "sha256 do .xz"
  [ "$(xz -dc "$T/s2/$N.img.xz" | shasum -a 256 | cut -d' ' -f1)" = "$(shasum -a 256 "$T/s2/$N.img" | cut -d' ' -f1)" ] || erro ".xz nao volta a imagem gravada"
  [ "$(xxd -s 512 -l 8 -p "$T/s2/$N.img")" = 4546492050415254 ] || erro "sem cabecalho GPT"
  grep -q 'SEM assinatura' "$T/img.txt" || erro "a saida deveria avisar que a imagem e sem assinatura"
  # a segunda execucao na mesma saida recusa (nao sobrescreve nem apaga)
  bash "$S" --pasta "$P" --saida "$T/s2" --tamanho-mib 1400 >/dev/null 2>&1 && erro "segunda execucao deveria recusar a imagem existente"
fi
[ "$falhas" -eq 0 ] && echo "imagem-8gb: ok" || { echo "imagem-8gb: $falhas falha(s)" >&2; exit 1; }
