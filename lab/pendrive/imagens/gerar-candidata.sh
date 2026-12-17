#!/bin/bash
# Gera, numa maquina x86-64 Linux (CI ou local), os tres arquivos de UMA candidata que da boot direto do pendrive:
# kernel, initramfs e raiz squashfs; mais as partes (<2 GiB) e o .meta para o manifesto.
# Uso (como root):  imagens/gerar-candidata.sh BASE EDICAO SAIDA_DIR
#   BASE   = debian | fedora-bootc | alma-atomic       EDICAO = lite | comum
# Passos: (1) imagem da edicao em estacao/imagens/<base>; (2) camada do pendrive (imagens/pendrive/Containerfile.*: kernel e
# initramfs com mecanismo de raiz live, firmware, bancada, isolamento dos discos); (3) exporta o sistema de arquivos;
# (4) squashfs xz; (5) copia kernel e initramfs. Nao ha disco raw, qcow2, bootc-image-builder nem mkosi.
# Ambiente: BETA_TRABALHO (pasta de trabalho grande, padrao /var/tmp/beta-pendrive-trabalho), BETA_LIVE_VERSAO (versao gravada na imagem).
# Ferramentas: podman, squashfs-tools, python3, tar, rsync.
# NAO foi executado fora de contêiner arm64 (so os passos sem x86): precisa de x86-64 (ver ESTUDO.md, "o que nao foi verificado").
set -euo pipefail
BASE=${1:?base}; ED=${2:?edicao}; SAIDA=${3:?saida}
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
ID=$BASE-$ED
W=${BETA_TRABALHO:-/var/tmp/beta-pendrive-trabalho}/$ID
[ "$(uname -m)" = x86_64 ] || { echo "ERRO: construa em x86-64 (esta maquina e $(uname -m))" >&2; exit 1; }
[ "$(id -u)" = 0 ] || { echo "ERRO: rode como root (podman rootful e mksquashfs)" >&2; exit 1; }
case "$ED" in lite) CF=Containerfile ;; comum) CF=Containerfile.comum ;; *) echo "edicao invalida: $ED" >&2; exit 2 ;; esac
case "$BASE" in debian) CL=Containerfile.debian ;; fedora-bootc|alma-atomic) CL=Containerfile.rpm ;; *) echo "base invalida: $BASE" >&2; exit 2 ;; esac
ARQUITETURA=x86-64; BOOTC=false; PLAT=linux/amd64
[ "$BASE" != debian ] && BOOTC=true
[ "$BASE" = alma-atomic ] && { PLAT=linux/amd64/v2; ARQUITETURA=x86-64-v2; }
VERSAO=${BETA_LIVE_VERSAO:-dev-$(date -u +%Y%m%d)}
rm -rf "${W:?}"; mkdir -p "$W/ctx" "$W/raiz" "$SAIDA"

echo "== contexto da camada do pendrive"
cp -a "$AQUI/pendrive/rootfs" "$W/ctx/rootfs"
grep -v '^#' "$AQUI/pendrive/inclusao.txt" | grep -v '^$' | while read -r c; do
  mkdir -p "$W/ctx/repo/$(dirname "$c")"
  rsync -a --exclude 'saida/' --exclude 'resultados/' --exclude '__pycache__/' --exclude 'target/' --exclude '.venv/' --exclude 'node_modules/' \
    --exclude '*.qcow2' --exclude '*.raw' --exclude '*.img' --exclude 'obsoleto/' "$RAIZ/$c" "$W/ctx/repo/$(dirname "$c")/"
done

echo "== podman build da edicao: $ID ($PLAT)"
# As camadas seguintes usam o ID da imagem (--iidfile), nao a tag: com --platform linux/amd64/v2 (Alma) o podman nao reconhece a
# imagem local pela tag (a variante gravada difere da pedida), tenta puxar de docker://localhost e falha. Por ID nao ha busca em registro.
# A camada do pendrive nao leva --platform nem puxa nada (--pull=never): herda a plataforma da base, e o host ja e x86-64.
podman build --platform "$PLAT" --iidfile "$W/base.iid" -f "$RAIZ/estacao/imagens/$BASE/$CF" -t "localhost/beta-pendrive/$ID:base" "$RAIZ/estacao/imagens"
BASEIMG=$(cat "$W/base.iid")
echo "== podman build da camada do pendrive: $ID"
podman build --pull=never --iidfile "$W/pendrive.iid" --build-arg "BASE=$BASEIMG" --build-arg "ID=$ID" --build-arg "ED=$ED" \
  --build-arg "BASEID=$BASE" --build-arg "VERSAO=$VERSAO" -f "$AQUI/pendrive/$CL" -t "localhost/beta-pendrive/$ID:pendrive" "$W/ctx"

echo "== exportar o sistema de arquivos"
CID=$(podman create "$(cat "$W/pendrive.iid")" /bin/true)
podman export "$CID" | tar -xf - -C "$W/raiz" --numeric-owner
podman rm "$CID" >/dev/null

echo "== kernel e initramfs"
if [ "$BASE" = debian ]; then
  KER=$(ls "$W"/raiz/boot/vmlinuz-* | sort -V | tail -1); V=${KER##*/vmlinuz-}
  INI="$W/raiz/boot/initrd.img-$V"
else
  KER=$(ls "$W"/raiz/usr/lib/modules/*/vmlinuz | head -1); INI="$(dirname "$KER")/initramfs-beta.img"
fi
[ -f "$KER" ] && [ -f "$INI" ] || { echo "ERRO: kernel ou initramfs ausente ($KER, $INI)" >&2; exit 1; }
cp "$KER" "$SAIDA/$ID.vmlinuz"; cp "$INI" "$SAIDA/$ID.initrd.img"
# o kernel e o initramfs ficam fora do squashfs (o GRUB os carrega do FAT32); remove as copias de dentro
rm -f "$W"/raiz/boot/vmlinuz-* "$W"/raiz/boot/initrd.img-* "$W"/raiz/usr/lib/modules/*/initramfs*.img "$W"/raiz/usr/lib/modules/*/vmlinuz

echo "== squashfs (xz)"
mksquashfs "$W/raiz" "$SAIDA/$ID.raiz.squashfs" -comp xz -Xbcj x86 -b 1M -noappend -no-progress -quiet
TAM=$(wc -c < "$SAIDA/$ID.raiz.squashfs")
[ "$TAM" -lt 4294967295 ] || { echo "ERRO: a raiz tem $TAM bytes e o FAT32 so aceita ate 4 GiB. Enxugue a imagem." >&2; exit 1; }
rm -rf "${W:?}/raiz"; podman rmi -f "$(cat "$W/pendrive.iid")" "$BASEIMG" "localhost/beta-pendrive/$ID:pendrive" "localhost/beta-pendrive/$ID:base" >/dev/null 2>&1 || true

for f in vmlinuz initrd.img raiz.squashfs; do sh "$AQUI/dividir.sh" "$SAIDA/$ID.$f"; done
python3 "$RAIZ/lab/pendrive/lib/manifesto.py" meta --candidata --id "$ID" --base "$BASE" --edicao "$ED" --arquitetura "$ARQUITETURA" --bootc "$BOOTC" \
  --kernel "$SAIDA/$ID.vmlinuz" --initrd "$SAIDA/$ID.initrd.img" --raiz "$SAIDA/$ID.raiz.squashfs" --partes-dir "$SAIDA" > "$SAIDA/$ID.meta"
# Com partes, o arquivo inteiro nao e publicado: so as partes e o .meta.
for f in vmlinuz initrd.img raiz.squashfs; do ls "$SAIDA/$ID.$f.parte-"* >/dev/null 2>&1 && rm -f "$SAIDA/$ID.$f"; done
ls -la "$SAIDA"
