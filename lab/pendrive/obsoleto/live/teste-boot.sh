#!/bin/bash
# Teste de boot do live no CI: monta um disco com so a particao BETA-LIVE, boota em QEMU com UEFI e Secure Boot
# (OVMF com as chaves da Microsoft, que o shim do Debian aceita) e espera a marca BETA-PENDRIVE-PRONTO no console serial.
# Uso: teste-boot.sh PASTA_COM_beta-live-fat.img.zst [TEMPO_MAXIMO_S]    (variavel BETA_TESTE_SEM_SB=1 boota sem Secure Boot)
# Precisa de: qemu-system-x86, ovmf, zstd, python3. Usa KVM se existir, senao emulacao (lenta: ate 15 min).
set -eu
D=${1:?pasta}; LIM=${2:-900}
AQUI=$(cd "$(dirname "$0")" && pwd)
LIB="$AQUI/../lib"
W=$(mktemp -d /var/tmp/beta-teste-boot.XXXXXX); trap 'kill $(cat "$W/qemu.pid" 2>/dev/null) 2>/dev/null; rm -rf "$W"' EXIT
if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then sudo apt-get update -qq; sudo apt-get install -y -qq qemu-system-x86 ovmf zstd >/dev/null; fi
if [ -f "$D/beta-live-fat.img.zst" ]; then cp "$D/beta-live-fat.img.zst" "$W/live.zst"; else cat "$D"/beta-live-fat.img.zst.parte-* > "$W/live.zst"; fi
zstd -q -d "$W/live.zst" -o "$W/live.fat"
TAM=$(wc -c < "$W/live.fat")
DISCO=$((TAM + 2 * 1048576))
python3 -c 'import sys; open(sys.argv[1],"wb").truncate(int(sys.argv[2]))' "$W/disco.img" "$DISCO"
python3 "$LIB/gpt.py" escrever "$W/disco.img" --tamanho-bytes "$DISCO" --particao "BETA-LIVE:esp:2048:$((TAM / 512))" >/dev/null
dd if="$W/live.fat" of="$W/disco.img" bs=1M seek=1 conv=notrunc status=none
. "$LIB/candidata.sh"
SB=1; [ "${BETA_TESTE_SEM_SB:-0}" = 1 ] && SB=0
COD=$(cand_ovmf codigo "$SB"); VARS=$(cand_ovmf vars "$SB"); cp "$VARS" "$W/vars.fd"
ACEL="-accel tcg -cpu max"; [ -w /dev/kvm ] && ACEL="-enable-kvm -cpu host"
EXTRA=""; [ "$SB" = 1 ] && EXTRA="-global driver=cfi.pflash01,property=secure,value=on"
# shellcheck disable=SC2086
qemu-system-x86_64 -machine q35,smm=on $ACEL -smp 2 -m 2048 $EXTRA \
  -drive if=pflash,format=raw,readonly=on,file="$COD" -drive if=pflash,format=raw,file="$W/vars.fd" \
  -drive file="$W/disco.img",if=virtio,format=raw -display none -serial "file:$W/serial.txt" \
  -daemonize -pidfile "$W/qemu.pid"
t=0
while [ $t -lt "$LIM" ]; do
  if grep -q 'BETA-PENDRIVE-PRONTO' "$W/serial.txt" 2>/dev/null; then
    linha=$(grep 'BETA-PENDRIVE-PRONTO' "$W/serial.txt" | head -1 | tr -d '\r')
    echo "ok: $linha (em ${t}s)"
    if [ "$SB" = 1 ]; then case "$linha" in *secureboot=1*) ;; *) echo "FALHA: bootou, mas o Secure Boot nao estava ativo ($linha)" >&2; exit 1 ;; esac; fi
    exit 0
  fi
  sleep 5; t=$((t + 5))
done
echo "FALHA: o live nao chegou ao menu em ${LIM}s. Fim do console serial:" >&2
tail -n 30 "$W/serial.txt" >&2 || true
exit 1
