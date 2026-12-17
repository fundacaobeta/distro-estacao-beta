#!/usr/bin/env bash
# Provas do desenho de boot direto que cabem num contêiner Debian 13 privilegiado (qualquer arquitetura, inclusive arm64):
#   A. o ESP: shim e GRUB assinados do Debian (amd64) extraidos dos pacotes, executaveis EFI (PE) e tar reprodutivel;
#   B. o layout: gravador num disco virtual real (GPT, BETA-BOOT FAT32 tipo ESP, BETA-RES FAT32), fsck.vfat, rotulos, arquivos;
#   C. o menu: grub-script-check no grub.cfg gravado e nos menus das 6 candidatas (com e sem as opcoes de teste);
#   D. a regra udev de isolamento: udevadm verify;
#   E. o isolamento no kernel: beta-isolar marca um "disco interno" (loop) como somente leitura e a gravacao e recusada, com o
#      hash do disco igual antes e depois; o pendrive continua gravavel so em BETA-RES; o disco que aparece depois (--um) tambem;
#   F. a raiz na RAM: squashfs em BETA-BOOT montado so leitura + overlay sobre tmpfs; o pendrive nao muda (hash igual).
# O que NAO prova: boot x86 de verdade, Secure Boot, dracut/live-boot no kernel real (ver testes/initramfs-conteiner.sh e o CI).
# Precisa de Docker. Contêiner efemero (--rm, nome beta-pendrive-boot); nao deixa imagem nem volume.
set -eu
AQUI=$(cd "$(dirname "$0")/../../.." && pwd)
docker run --rm --privileged --name beta-pendrive-boot -v "$AQUI:/repo:ro" debian:13 bash -c '
  set -e
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null
  apt-get install -y -qq --no-install-recommends python3 zstd tar dosfstools util-linux mount parted squashfs-tools grub-common udev procps ca-certificates e2fsprogs file >/dev/null 2>&1
  modprobe vfat 2>/dev/null || true; modprobe squashfs 2>/dev/null || true; modprobe overlay 2>/dev/null || true
  L=/repo/lab/pendrive
  ok() { echo "  ok    $*"; }
  W=$(mktemp -d /tmp/beta-boot.XXXXXX)
  # loops sao do kernel (valem fora do contêiner): so desanexa os que ESTE teste criou, mesmo se falhar no meio
  limpa() { for m in $(findmnt -rn -o TARGET | grep "^$W" | sort -r); do umount $m 2>/dev/null; done; for l in $(cat $W/loops 2>/dev/null); do losetup -d $l 2>/dev/null; done; }
  trap limpa EXIT
  mkloop() { l=$(losetup --find --show "$@"); echo $l >> $W/loops; echo $l; }

  echo "== A. ESP com shim e GRUB assinados do Debian (amd64) [pacotes reais]"
  mkdir -p $W/esp && sh $L/boot/gerar-esp.sh $W/esp >$W/esp.log 2>&1 || { cat $W/esp.log; exit 1; }
  tar --zstd -tf $W/esp/beta-esp.tar.zst | sort > $W/esp.lista
  for f in EFI/BOOT/BOOTX64.EFI EFI/BOOT/grubx64.efi EFI/BOOT/mmx64.efi EFI/debian/grubx64.efi EFI/debian/shimx64.efi; do
    grep -qx "$f" $W/esp.lista && ok "tem $f" || { echo "  FALHA falta $f"; exit 1; }
  done
  # fbx64.efi ao lado do BOOTX64.EFI faz o shim entrar em laço de reinício em mídia removível (CI, 17/12/2026)
  grep -qx "EFI/BOOT/fbx64.efi" $W/esp.lista && { echo "  FALHA fbx64.efi no ESP (laço de reinício)"; exit 1; } || ok "sem fbx64.efi no ESP"
  mkdir $W/esp/x && tar --zstd -xf $W/esp/beta-esp.tar.zst -C $W/esp/x
  file $W/esp/x/EFI/BOOT/BOOTX64.EFI | grep -q "x86-64.*EFI\|PE32+" && ok "BOOTX64.EFI e um executavel EFI x86-64: $(file -b $W/esp/x/EFI/BOOT/BOOTX64.EFI | cut -c1-70)" || { file $W/esp/x/EFI/BOOT/BOOTX64.EFI; exit 1; }
  file $W/esp/x/EFI/BOOT/grubx64.efi | grep -q "x86-64.*EFI\|PE32+" && ok "grubx64.efi e um executavel EFI x86-64"
  python3 - $W/esp/beta-esp.meta.json <<PY
import json,sys; m=json.load(open(sys.argv[1])); assert m["_tipo"]=="esp" and m["tamanho_extraido"]>0; print("  ok    meta do ESP:", m["origem"].strip())
PY

  echo "== B. layout no disco virtual (gravador, Linux, FAT32 de verdade)"
  mkdir -p $W/p; bash $L/testes/gerar-fixtures.sh $W/p >/dev/null
  cp $W/esp/beta-esp.tar.zst $W/p/beta-esp.tar.zst
  python3 $L/lib/manifesto.py meta --esp --arquivo $W/p/beta-esp.tar.zst --tamanho-extraido $(python3 -c "import json;print(json.load(open(\"$W/esp/beta-esp.meta.json\"))[\"tamanho_extraido\"])") --origem "pacotes reais" > $W/esp.meta
  python3 $L/lib/manifesto.py gerar --versao teste-boot --commit 0123456 --bancada-commit 0123456 --data-utc 2026-12-17T00:00:00Z $W/esp.meta $W/debian-lite.meta $W/fedora-bootc-lite.meta $W/alma-atomic-lite.meta > $W/p/manifesto.json
  export BETA_PENDRIVE_RESERVA_MIB=40 BETA_PENDRIVE_FOLGA_MIB=3 BETA_PENDRIVE_BOOT_MIN_MIB=40
  bash $L/preparar-pendrive.sh --pasta $W/p --sem-assinatura --alvo-arquivo $W/pendrive.img --tamanho-alvo-mib 300 --executar >$W/grava.txt 2>&1 || { tail -20 $W/grava.txt; exit 1; }
  grep -q "^PRONTO" $W/grava.txt && ok "gravador: PRONTO ($(grep -c "sha256 confere" $W/grava.txt) arquivos conferidos pelo hash)"
  H0=$(sha256sum $W/pendrive.img | cut -d" " -f1)
  LOOPA=$(mkloop -P $W/pendrive.img)
  b=$(basename $LOOPA); for n in 1 2; do [ -b ${LOOPA}p$n ] || { mm=$(cat /sys/block/$b/${b}p$n/dev); mknod ${LOOPA}p$n b ${mm%%:*} ${mm##*:}; }; done
  [ "$(blkid -s LABEL -o value ${LOOPA}p1)" = BETA-BOOT ] && ok "particao 1: rotulo FAT BETA-BOOT" || exit 1
  [ "$(blkid -s LABEL -o value ${LOOPA}p2)" = BETA-RES ] && ok "particao 2: rotulo FAT BETA-RES" || exit 1
  [ "$(blkid -s TYPE -o value ${LOOPA}p1)" = vfat ] && [ "$(blkid -s TYPE -o value ${LOOPA}p2)" = vfat ] && ok "as duas sao vfat"
  [ "$(blkid -p -s PART_ENTRY_TYPE -o value ${LOOPA}p1)" = c12a7328-f81f-11d2-ba4b-00a0c93ec93b ] && ok "BETA-BOOT tem o tipo GPT de ESP (c12a7328...)" || exit 1
  [ "$(blkid -p -s PART_ENTRY_NAME -o value ${LOOPA}p1)" = BETA-BOOT ] && ok "nome GPT BETA-BOOT"
  fsck.vfat -n ${LOOPA}p1 >/dev/null && fsck.vfat -n ${LOOPA}p2 >/dev/null && ok "fsck.vfat limpo nas duas"
  fdisk -l $LOOPA 2>/dev/null | grep -q "EFI System" && ok "fdisk ve a particao EFI System"
  mkdir -p $W/boot $W/res; mount -o ro ${LOOPA}p1 $W/boot; mount -o ro ${LOOPA}p2 $W/res
  (cd $W/boot && find . -type f | sort | sed "s/^/        /")
  for f in EFI/BOOT/BOOTX64.EFI EFI/BOOT/grubx64.efi EFI/debian/grub.cfg EFI/BOOT/grub.cfg beta/manifesto.json beta/debian-lite/vmlinuz beta/debian-lite/initrd.img beta/debian-lite/filesystem.squashfs beta/fedora-bootc-lite/raiz.squashfs beta/alma-atomic-lite/raiz.squashfs; do
    [ -s $W/boot/$f ] || { echo "  FALHA falta $f no BETA-BOOT"; exit 1; }
  done
  ok "BETA-BOOT tem EFI/, o menu e /beta/<id>/ de cada candidata"
  [ -d $W/res/bancada ] && [ -s $W/res/LEIA-ME.txt ] && ok "BETA-RES tem bancada/ e LEIA-ME.txt"

  echo "== C. grub-script-check"
  grub-script-check $W/boot/EFI/debian/grub.cfg && ok "menu gravado no pendrive"
  grep -c "^menuentry" $W/boot/EFI/debian/grub.cfg | grep -qx 3 && ok "uma entrada por candidata (3)"
  for ids in debian-lite,fedora-bootc-lite,alma-atomic-lite,debian-comum,fedora-bootc-comum,alma-atomic-comum; do
    cp $W/p/manifesto.json $W/m6.json
    python3 - $W/m6.json <<PY
import json,sys,copy
sys.path.insert(0,"$L/lib"); import manifesto as M
m=json.load(open(sys.argv[1])); base={c["id"]:c for c in m["candidatas"]}
for b,e in [("debian","comum"),("fedora-bootc","comum"),("alma-atomic","comum")]:
    c=copy.deepcopy(base[b+"-lite"]); c["id"]=b+"-"+e; c["edicao"]=e; c["boot"]["args"]=M.args_boot(b,c["id"]); m["candidatas"].append(c)
json.dump(m,open(sys.argv[1],"w"))
assert not M.erros_manifesto(m), M.erros_manifesto(m)
PY
    python3 $L/lib/manifesto.py grub $W/m6.json --ids $ids > $W/g6.cfg && grub-script-check $W/g6.cfg && ok "menu das 6 candidatas"
    python3 $L/lib/manifesto.py grub $W/m6.json --ids $ids --padrao debian-lite --extra beta.auto=inventario > $W/g6t.cfg && grub-script-check $W/g6t.cfg && ok "menu de teste (entrada padrao e beta.auto)"
  done
  # um argumento perigoso e recusado antes de virar menu
  python3 $L/lib/manifesto.py grub $W/p/manifesto.json --ids debian-lite --extra "x; reboot" >/dev/null 2>&1 && { echo "  FALHA aceitou --extra perigoso"; exit 1; } || ok "--extra com ponto e virgula e recusado"

  echo "== D. regra udev de isolamento"
  udevadm verify $L/imagens/pendrive/rootfs/usr/lib/udev/rules.d/60-beta-isolamento.rules && ok "udevadm verify aceita 60-beta-isolamento.rules"

  echo "== E. isolamento no kernel (loop = disco interno de mentira)"
  umount $W/boot $W/res
  truncate -s 64M $W/interno.img; mkfs.ext4 -q -F $W/interno.img
  mkdir -p $W/i; mount -o loop $W/interno.img $W/i; echo dado-do-usuario > $W/i/importante.txt; sync; umount $W/i
  H1=$(sha256sum $W/interno.img | cut -d" " -f1)
  LOOPB=$(mkloop $W/interno.img)
  export BETA_ISOLAR_INCLUIR="loop*" BETA_ISOLAR_RUN=$W/run
  sh $L/imagens/pendrive/rootfs/usr/libexec/beta/pendrive/beta-isolar 2>&1 | sed "s/^/        /"
  [ "$(blockdev --getro $LOOPB)" = 1 ] && ok "disco interno ($LOOPB): somente leitura no kernel" || { echo "  FALHA $LOOPB nao ficou ro"; exit 1; }
  [ "$(blockdev --getro $LOOPA)" = 0 ] && ok "disco do pendrive ($LOOPA): continua gravavel" || { echo "  FALHA o pendrive ficou ro"; exit 1; }
  [ "$(cat $W/run/pendrive-disco)" = "$b" ] && ok "pendrive identificado pela particao BETA-BOOT: $b"
  if dd if=/dev/zero of=$LOOPB bs=512 count=64 conv=notrunc 2>$W/dd.err; then echo "  FALHA gravou no disco interno"; exit 1; else ok "dd no disco interno recusado: $(tail -1 $W/dd.err | cut -c1-70)"; fi
  if mount -t ext4 -o rw $LOOPB $W/i 2>$W/m.err; then touch $W/i/x 2>/dev/null && { echo "  FALHA montou rw e gravou"; exit 1; }; umount $W/i; fi
  [ "$(sha256sum $W/interno.img | cut -d" " -f1)" = "$H1" ] && ok "hash do disco interno igual antes e depois (CA2, em contêiner)" || { echo "  FALHA hash mudou"; exit 1; }
  mount -t vfat -o rw ${LOOPA}p2 $W/res && echo teste > $W/res/escrita.txt && sync && umount $W/res && ok "BETA-RES do pendrive aceita gravacao"
  truncate -s 32M $W/quente.img; LOOPC=$(mkloop $W/quente.img)
  sh $L/imagens/pendrive/rootfs/usr/libexec/beta/pendrive/beta-isolar --um $LOOPC 2>/dev/null
  [ "$(blockdev --getro $LOOPC)" = 1 ] && ok "disco que aparece depois do boot (--um, chamado pela regra udev): somente leitura"
  # sem a particao BETA-BOOT o script nao pode poupar nada: tudo somente leitura, ate o pendrive (falha segura)
  blockdev --setrw $LOOPB $LOOPC 2>/dev/null; unset BETA_ISOLAR_INCLUIR BETA_ISOLAR_RUN

  echo "== F. raiz em overlay na RAM sobre o squashfs do pendrive"
  mkdir -p $W/r/bin $W/r/etc; cp /bin/true $W/r/bin/; echo candidata > $W/r/etc/hostname
  mksquashfs $W/r $W/raiz.squashfs -comp xz -Xbcj x86 -b 1M -noappend -no-progress -quiet
  mount -t vfat -o rw ${LOOPA}p1 $W/boot && mkdir -p $W/boot/beta/teste && cp $W/raiz.squashfs $W/boot/beta/teste/ && sync && umount $W/boot
  H2=$(sha256sum $W/pendrive.img | cut -d" " -f1)
  mount -t vfat -o ro ${LOOPA}p1 $W/boot
  mkdir -p $W/lower $W/ram $W/merged; mount -t squashfs -o loop,ro $W/boot/beta/teste/raiz.squashfs $W/lower
  mount -t tmpfs -o size=64m tmpfs $W/ram; mkdir $W/ram/up $W/ram/work
  mount -t overlay overlay -o lowerdir=$W/lower,upperdir=$W/ram/up,workdir=$W/ram/work $W/merged
  echo mudou > $W/merged/etc/hostname; echo novo > $W/merged/etc/novo; rm $W/merged/bin/true
  [ "$(cat $W/merged/etc/hostname)" = mudou ] && [ ! -e $W/merged/bin/true ] && ok "overlay: a raiz aceita escrita e remocao"
  [ "$(cat $W/lower/etc/hostname)" = candidata ] && [ -e $W/lower/bin/true ] && ok "a camada de baixo (squashfs no pendrive) continua intacta"
  findmnt -no FSTYPE,SOURCE $W/merged | grep -q overlay && ok "findmnt: $(findmnt -no FSTYPE,SOURCE $W/merged | tr -s " ")"
  findmnt -no FSTYPE $W/ram | grep -qx tmpfs && ok "a camada de cima esta em tmpfs (RAM)"
  umount $W/merged $W/lower $W/ram $W/boot; sync
  [ "$(sha256sum $W/pendrive.img | cut -d" " -f1)" = "$H2" ] && ok "o pendrive nao mudou durante o uso da raiz (hash igual antes e depois)" || { echo "  FALHA o pendrive mudou"; exit 1; }
  echo; echo "boot-conteiner: ok"
' 2>&1
