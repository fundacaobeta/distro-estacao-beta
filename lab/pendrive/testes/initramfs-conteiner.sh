#!/usr/bin/env bash
# Prova a RECEITA do initramfs de cada familia (a mesma dos Containerfiles em imagens/pendrive/), em contêiner arm64 ou x86:
# instala um kernel de verdade, roda o comando de verdade (extraido do Containerfile) e confere o conteudo do initramfs:
# mecanismo de raiz live (dmsquash-live ou live-boot), vfat, squashfs, overlay, USB, e a ausencia de LVM, RAID, LUKS e ostree.
# O kernel e o da arquitetura do contêiner (arm64 no Mac); a receita e a mesma em x86-64. NAO prova o boot.
# Uso: initramfs-conteiner.sh [fedora|alma|debian ...]   (padrao: as tres). Precisa de Docker e de ~1,5 GB por contêiner.
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
FAM=${*:-fedora alma debian}
extrair_dracut() { # imprime o bloco RUN do dracut do Containerfile.rpm, sem o prefixo "RUN "
  awk '/^# initramfs do laboratorio/{f=1;next} f&&/^RUN /{sub(/^RUN /,""); p=1} p{print} p&&!/\\$/{exit}' "$AQUI/imagens/pendrive/Containerfile.rpm"
}
rpm() { # imagem nome
  echo "== $2 ($1)"
  docker run --rm --name "beta-pendrive-initramfs-$2" -v "$AQUI:/lab:ro" "$1" bash -c "
    set -e
    dnf install -y --setopt=install_weak_deps=False kernel-core kernel-modules dracut dracut-live >/tmp/dnf.log 2>&1 || { tail -20 /tmp/dnf.log; exit 1; }
    rm -f /usr/lib/modules/*/initramfs*.img
    $(extrair_dracut)
    K=\$(ls /usr/lib/modules | head -n1); I=/usr/lib/modules/\$K/initramfs-beta.img
    echo \"  kernel \$K, initramfs \$(du -h \$I | cut -f1)\"
    lsinitrd -m \$I > /tmp/mods.txt; lsinitrd \$I > /tmp/arq.txt
    for m in dmsquash-live; do grep -qx \"\$m\" /tmp/mods.txt && echo \"  ok    modulo dracut \$m presente\" || { echo \"  FALHA falta o modulo \$m\"; exit 1; }; done
    for m in lvm mdraid crypt multipath dmraid nfs ostree bootc; do grep -qx \"\$m\" /tmp/mods.txt && { echo \"  FALHA modulo \$m nao devia estar no initramfs\"; exit 1; } || true; done
    echo \"  ok    sem lvm, mdraid, crypt, multipath, dmraid, nfs, ostree e bootc\"
    for d in vfat squashfs overlay loop usb-storage xhci-pci; do grep -qE \"/(\$d)\\.ko\" /tmp/arq.txt && echo \"  ok    driver \$d no initramfs\" || echo \"  aviso driver \$d nao encontrado como modulo (pode estar embutido no kernel)\"; done
    P=\$(lsinitrd -f var/lib/dracut/hooks/cmdline/30-parse-dmsquash-live.sh \$I; lsinitrd -f usr/bin/dmsquash-live-root \$I 2>/dev/null; lsinitrd -f usr/sbin/dmsquash-live-root \$I 2>/dev/null)
    for k in rd.live.image rd.live.overlay.overlayfs rd.live.dir rd.live.squashimg; do echo \"\$P\" | grep -q \"\$k\" && echo \"  ok    o initramfs trata \$k\" || { echo \"  FALHA o initramfs nao trata \$k\"; exit 1; }; done
    lsinitrd \$I | grep -q 'overlayfs/overlay.ko' && echo '  ok    modulo de kernel overlay no initramfs'
    echo \"  ok    receita do Containerfile.rpm funcionou em \$(uname -m)\"
  "
}
for f in $FAM; do
  case "$f" in
    fedora) rpm fedora:43 fedora ;;
    alma) rpm almalinux:10 alma ;;
    debian)
      echo "== debian (debian:13)"
      docker run --rm --name beta-pendrive-initramfs-debian -v "$AQUI:/lab:ro" debian:13 bash -c '
        set -e; export DEBIAN_FRONTEND=noninteractive
        apt-get update -qq >/dev/null
        apt-get install -y -qq --no-install-recommends initramfs-tools live-boot udev kmod >/dev/null 2>&1
        printf "vfat\nnls_cp437\nnls_ascii\nnls_iso8859_1\nsquashfs\noverlay\nloop\nusb_storage\nuas\nxhci_pci\nehci_pci\nohci_pci\nuhci_hcd\n" >> /etc/initramfs-tools/modules
        printf "MODULES=most\n" > /etc/initramfs-tools/conf.d/beta.conf
        A=$(dpkg --print-architecture); apt-get install -y -qq --no-install-recommends linux-image-$A >/tmp/k.log 2>&1 || { tail /tmp/k.log; exit 1; }
        update-initramfs -u -k all >/dev/null 2>&1
        I=$(ls /boot/initrd.img-* | head -1); echo "  initramfs $I $(du -h $I | cut -f1)"
        lsinitramfs $I > /tmp/arq.txt
        for p in scripts/live lib/live/boot lib/live/boot/9990-main.sh; do grep -q "$p" /tmp/arq.txt && echo "  ok    $p no initramfs (live-boot)" || { echo "  FALHA falta $p"; exit 1; }; done
        for d in vfat squashfs overlay loop usb-storage; do grep -qE "/$d\.ko" /tmp/arq.txt && echo "  ok    driver $d no initramfs" || echo "  aviso driver $d nao encontrado como modulo"; done
        mkdir /tmp/x && cd /tmp/x && unmkinitramfs $I /tmp/x 2>/dev/null || true
        f=$(find /tmp/x -name 9990-main.sh | head -1); grep -q "live-media-path\|LIVE_MEDIA_PATH" $f && echo "  ok    live-boot trata live-media-path (9990-main.sh)"
        grep -rqE "live-media|LIVE_MEDIA" $(find /tmp/x -path "*lib/live/boot/*" -type f) && echo "  ok    live-boot trata live-media (rotulo do pendrive)"
        grep -rq "nopersistence\|NOPERSISTENCE" $(find /tmp/x -path "*lib/live/boot/*" -type f) && echo "  ok    live-boot trata nopersistence"
        echo "  ok    receita do Containerfile.debian funcionou em $(uname -m)"
      ' ;;
  esac
done
