#!/bin/bash
# Teste de boot de uma IMAGEM DE DISCO PRONTA (.img bruto) no CI (x86-64): da boot em QEMU com UEFI (OVMF) e espera a marca
# BETA-PENDRIVE-PRONTO no console serial. Mesma logica do QEMU de teste-boot.sh (que monta o disco a partir de um lote);
# aqui o disco ja existe: e o proprio arquivo que vai para o testador, depois de descomprimido.
# Uso: teste-boot-imagem.sh IMAGEM.img ID [secureboot|sem-secureboot] [TEMPO_MAXIMO_S]
#   ID = a candidata que o menu inicia sozinho (a entrada padrao da imagem; sem tecla, o GRUB espera 30 s).
#   Debian: use secureboot (OVMF com as chaves da Microsoft). A imagem 8 GB so tem Debian.
# O arquivo e aberto para escrita pelo QEMU (as candidatas gravam em BETA-RES): passe uma copia descartavel.
# Precisa de: qemu-system-x86, ovmf. Usa KVM se existir, senao emulacao (lenta).
set -eu
IMG=${1:?imagem}; ID=${2:?id}; MODO=${3:-secureboot}; LIM=${4:-1500}
case "$MODO" in secureboot) SB=1 ;; sem-secureboot) SB=0 ;; *) echo "modo invalido: $MODO" >&2; exit 2 ;; esac
[ -f "$IMG" ] || { echo "FALHA: imagem nao encontrada: $IMG" >&2; exit 1; }
W=$(mktemp -d "${BETA_TRABALHO_TESTE:-/var/tmp}/beta-teste-imagem.XXXXXX"); trap 'kill $(cat "$W/qemu.pid" 2>/dev/null) 2>/dev/null; rm -rf "$W"' EXIT
if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then apt-get update -qq; apt-get install -y -qq qemu-system-x86 ovmf >/dev/null; fi

cod=""; vars=""
for c in /usr/share/OVMF/OVMF_CODE_4M.$([ $SB = 1 ] && echo secboot.)fd /usr/share/OVMF/OVMF_CODE.$([ $SB = 1 ] && echo secboot.)fd; do [ -f "$c" ] && { cod=$c; break; }; done
for v in /usr/share/OVMF/OVMF_VARS_4M.$([ $SB = 1 ] && echo ms.)fd /usr/share/OVMF/OVMF_VARS.$([ $SB = 1 ] && echo ms.)fd; do [ -f "$v" ] && { vars=$v; break; }; done
[ -n "$cod" ] && [ -n "$vars" ] || { echo "FALHA: OVMF nao encontrado" >&2; exit 1; }
cp "$vars" "$W/vars.fd"
ACEL="-accel tcg -cpu max"; [ -w /dev/kvm ] && ACEL="-enable-kvm -cpu host"
EXTRA=""; [ "$SB" = 1 ] && EXTRA="-global driver=cfi.pflash01,property=secure,value=on"
# shellcheck disable=SC2086
qemu-system-x86_64 -machine q35,smm=on $ACEL -smp 2 -m 4096 $EXTRA \
  -drive if=pflash,format=raw,readonly=on,file="$cod" -drive if=pflash,format=raw,file="$W/vars.fd" \
  -drive file="$IMG",if=none,id=usb0,format=raw -device qemu-xhci -device usb-storage,drive=usb0,removable=on \
  -display none -serial "file:$W/serial.txt" -daemonize -pidfile "$W/qemu.pid"
t=0
while [ $t -lt "$LIM" ]; do
  if grep -q 'BETA-PENDRIVE-PRONTO' "$W/serial.txt" 2>/dev/null; then
    linha=$(grep 'BETA-PENDRIVE-PRONTO' "$W/serial.txt" | head -1 | tr -d '\r')
    echo "ok: $linha (em ${t}s)"
    case "$linha" in *"candidata=$ID"*) ;; *) echo "FALHA: a marca nao e da candidata $ID ($linha)" >&2; exit 1 ;; esac
    case "$linha" in *raiz=overlay*|*raiz=tmpfs*) ;; *) echo "FALHA: a raiz nao esta em overlay na RAM ($linha)" >&2; exit 1 ;; esac
    if [ "$SB" = 1 ]; then case "$linha" in *secureboot=1*) ;; *) echo "FALHA: bootou, mas o Secure Boot nao estava ativo ($linha)" >&2; exit 1 ;; esac; fi
    exit 0
  fi
  sleep 5; t=$((t + 5))
done
echo "FALHA: a imagem nao chegou a candidata $ID em ${LIM}s. Fim do console serial:" >&2
tail -n 40 "$W/serial.txt" >&2 || true
exit 1
