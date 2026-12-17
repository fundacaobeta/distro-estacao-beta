#!/bin/sh
# Gera o ativo "esp": beta-esp.tar.zst com o shim e o GRUB ASSINADOS do Debian 13 (cadeia de Secure Boot da Microsoft).
# Nao compila nada: extrai os arquivos dos pacotes shim-signed e grub-efi-amd64-signed (amd64) com dpkg-deb, em qualquer
# arquitetura (so baixa os .deb de amd64). Roda em debian:13 (CI ou contêiner local), como root ou nao.
# Uso: boot/gerar-esp.sh SAIDA_DIR       Saidas: SAIDA_DIR/beta-esp.tar.zst e SAIDA_DIR/beta-esp.meta.json (pelo manifesto.py)
# O menu (grub.cfg) NAO esta aqui: o gravador o gera a partir do manifesto e das candidatas escolhidas.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
SAIDA=${1:?pasta de saida}
mkdir -p "$SAIDA"
W=$(mktemp -d "${TMPDIR:-/tmp}/beta-esp.XXXXXX"); trap 'rm -rf "$W"' EXIT
if [ "$(dpkg --print-architecture)" != amd64 ]; then dpkg --add-architecture amd64; fi
apt-get update -qq >/dev/null
( cd "$W" && apt-get -o APT::Sandbox::User=root download shim-signed:amd64 shim-helpers-amd64-signed:amd64 grub-efi-amd64-signed:amd64 >/dev/null )
mkdir -p "$W/x" "$W/esp/EFI/BOOT" "$W/esp/EFI/debian"
ORIGEM=""
for d in "$W"/*.deb; do dpkg-deb -x "$d" "$W/x"; ORIGEM="$ORIGEM$(dpkg-deb -f "$d" Package) $(dpkg-deb -f "$d" Version); "; done
S="$W/x/usr/lib/shim"; G="$W/x/usr/lib/grub/x86_64-efi-signed"
cp "$S/shimx64.efi.signed" "$W/esp/EFI/BOOT/BOOTX64.EFI"
# MokManager e fallback (pacote shim-helpers-amd64-signed): so para quem precisar inscrever uma chave; nao e usado no boot normal
# Só o MokManager (mmx64). O fallback (fbx64) NÃO entra: em mídia removível, o shim chama o fbx64 quando ele está ao lado
# do BOOTX64.EFI; o fbx64 tenta criar entradas na NVRAM e reinicia a máquina, e sem NVRAM persistente isso vira laço
# ("Reset System" a cada boot, visto no QEMU do CI em 17/12/2026). Pendrive não precisa de entrada de boot gravada.
for h in mmx64; do [ -f "$S/$h.efi.signed" ] && cp "$S/$h.efi.signed" "$W/esp/EFI/BOOT/$h.efi"; done
[ ! -e "$W/esp/EFI/BOOT/fbx64.efi" ] || { echo "ERRO: fbx64.efi no ESP causa laço de reinício" >&2; exit 1; }
cp "$G/grubx64.efi.signed" "$W/esp/EFI/BOOT/grubx64.efi"
# o mesmo par em EFI/debian: o GRUB assinado do Debian le o grub.cfg de /EFI/debian (prefixo embutido)
cp "$S/shimx64.efi.signed" "$W/esp/EFI/debian/shimx64.efi"; cp "$G/grubx64.efi.signed" "$W/esp/EFI/debian/grubx64.efi"
for f in BOOT/BOOTX64.EFI BOOT/grubx64.efi; do [ "$(head -c 2 "$W/esp/EFI/$f")" = MZ ] || { echo "ERRO: $f nao e um executavel EFI (PE)" >&2; exit 1; }; done
EXT=$(du -sk "$W/esp" | awk '{print $1 * 1024}')
# tar reprodutivel: ordem, dono e data fixos
tar -C "$W/esp" --sort=name --owner=0 --group=0 --numeric-owner --mtime='@0' -cf - EFI | zstd -q -19 -f -o "$SAIDA/beta-esp.tar.zst"
python3 "$AQUI/../lib/manifesto.py" meta --esp --arquivo "$SAIDA/beta-esp.tar.zst" --tamanho-extraido "$EXT" --origem "$ORIGEM" > "$SAIDA/beta-esp.meta.json"
ls -la "$SAIDA"
