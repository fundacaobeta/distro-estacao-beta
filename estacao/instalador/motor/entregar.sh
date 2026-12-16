#!/bin/sh
# Entrega ao sistema que o `bootc install` gravou os arquivos do instalador (manifesto, selo,
# configuracao da maquina, pacote do tenant, perfil). Roda DENTRO do conteiner de instalacao (ou da
# midia de instalacao), depois do `bootc install to-disk`, com o bootc da propria imagem.
#
# Uso: entregar.sh DISCO_OU_IMAGEM PASTA_DE_ENTREGA
#   DISCO_OU_IMAGEM  arquivo de imagem (usa losetup) ou dispositivo de bloco ja gravado pelo bootc
#   PASTA_DE_ENTREGA raiz de preparo com etc/estacao-beta e var/lib/estacao-beta
#
# Como: monta a particao "root" e usa `bootc install mount --sysroot X --latest Y` (bootc >= 1.17):
# Y e a implantacao com /usr somente leitura (composefs) e /etc e /var gravaveis. Copia so
# etc/estacao-beta e var/lib/estacao-beta. A politica NAO e copiada: vem na imagem e o
# beta-firstboot a aplica depois de validar o manifesto.
# Nunca escolhe disco sozinho e nunca grava em outro lugar que nao seja o alvo informado.
set -eu
ALVO=${1:?disco ou imagem}; ENTREGA=${2:?pasta de entrega}
[ -d "$ENTREGA/etc/estacao-beta" ] || { echo "entregar: $ENTREGA/etc/estacao-beta nao existe" >&2; exit 2; }
BASE=/run/beta-entrega
SYS=$BASE/sysroot; DEP=$BASE/implantacao
LOOP=""
limpar() {
  umount -R "$DEP" 2>/dev/null || true
  umount "$SYS" 2>/dev/null || true
  [ -n "$LOOP" ] && losetup -d "$LOOP" 2>/dev/null || true
}
trap limpar EXIT
mkdir -p "$SYS" "$DEP"
if [ -f "$ALVO" ]; then
  LOOP=$(losetup -fP --show "$ALVO"); DEV=$LOOP
elif [ -b "$ALVO" ]; then
  DEV=$ALVO
else
  echo "entregar: $ALVO nao e arquivo nem dispositivo de bloco" >&2; exit 2
fi
# particao do sistema: a de nome GPT "root" (o bootc to-disk a nomeia assim). sfdisk le a tabela do
# proprio disco; lsblk PARTLABEL depende do udev, que nao existe no conteiner.
RAIZPART=""
for _ in 1 2 3 4 5; do
  RAIZPART=$(sfdisk -d "$DEV" 2>/dev/null | awk '/name="root"/{print $1; exit}')
  [ -n "$RAIZPART" ] && [ -b "$RAIZPART" ] && break
  sleep 1
done
[ -n "$RAIZPART" ] || { echo "entregar: particao root nao encontrada em $DEV" >&2; exit 1; }
mount "$RAIZPART" "$SYS"
bootc install mount --sysroot "$SYS" --latest "$DEP"
# So o que o instalador prepara. tar preserva modo; a raiz e a implantacao, nao o disco do host.
# navegador.origem.json e saida da politica (instalar.sh): o beta-firstboot a regrava depois de validar.
( cd "$ENTREGA" && tar --owner=0 --group=0 --numeric-owner --exclude=etc/estacao-beta/navegador.origem.json -cf - etc/estacao-beta var/lib/estacao-beta ) | tar -xpf - -C "$DEP"
sync
echo "entregar: $(cd "$ENTREGA" && find etc/estacao-beta var/lib/estacao-beta -type f ! -name navegador.origem.json | wc -l) arquivos entregues na implantacao de $RAIZPART"
