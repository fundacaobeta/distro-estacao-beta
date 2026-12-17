#!/bin/bash
# Teste de boot de UMA candidata no CI (x86-64): monta um pendrive virtual com o gravador (so essa candidata, entrada padrao
# sem menu), da boot em QEMU com UEFI (OVMF) e espera a marca BETA-PENDRIVE-PRONTO no console serial.
# Debian: com Secure Boot (OVMF com as chaves da Microsoft); Fedora e Alma: sem Secure Boot (o shim do Debian nao aceita o kernel deles).
# Uso: teste-boot.sh PASTA_DOS_ATIVOS ID [TEMPO_MAXIMO_S]     (PASTA tem ID.meta, ID.vmlinuz..., e e so leitura)
# Precisa de: root (losetup), apt, qemu-system-x86, ovmf, zstd, python3, dosfstools. Usa KVM se existir, senao emulacao (lenta).
# Prova: shim assinado -> GRUB -> kernel -> initramfs -> raiz squashfs em overlay na RAM -> systemd -> beta-pronto.
set -eu
D=${1:?pasta}; ID=${2:?id}; LIM=${3:-1500}
AQUI=$(cd "$(dirname "$0")" && pwd)
LAB="$AQUI/.."
W=$(mktemp -d "${BETA_TRABALHO_TESTE:-/var/tmp}/beta-teste-boot.XXXXXX"); trap 'kill $(cat "$W/qemu.pid" 2>/dev/null) 2>/dev/null; rm -rf "$W"' EXIT
if ! command -v qemu-system-x86_64 >/dev/null 2>&1; then apt-get update -qq; apt-get install -y -qq qemu-system-x86 ovmf zstd dosfstools >/dev/null; fi
mkdir -p "$W/lote"
# O shim e o GRUB assinados vêm dos pacotes do Debian 13. No runner (Ubuntu), o apt do host não tem o
# shim-helpers-amd64-signed, então o ESP é gerado num contêiner debian:13, como no job "esp" do workflow.
if command -v docker >/dev/null 2>&1; then
  docker run --rm -v "$(cd "$LAB/../.." && pwd):/repo:ro" -v "$W/lote:/saida" debian:13 sh -c \
    'apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends python3 zstd tar ca-certificates >/dev/null && sh /repo/lab/pendrive/boot/gerar-esp.sh /saida' >/dev/null
else
  sh "$AQUI/gerar-esp.sh" "$W/lote" >/dev/null
fi
for f in "$D"/"$ID".*; do ln -s "$(readlink -f "$f")" "$W/lote/$(basename "$f")"; done
# Sob sudo o git recusa o repo ("dubious ownership") mas ainda imprime "HEAD" no stdout; so aceito hexadecimal.
COMMIT=$(git -c safe.directory='*' -C "$LAB/../.." rev-parse --verify HEAD 2>/dev/null || true)
case "$COMMIT" in *[!0-9a-f]*|"") COMMIT=0000000 ;; esac
python3 "$LAB/lib/manifesto.py" gerar --versao teste-boot --commit "$COMMIT" --bancada-commit "$COMMIT" "$W/lote/beta-esp.meta.json" "$D/$ID.meta" > "$W/lote/manifesto.json"
MIN=$(python3 "$LAB/lib/manifesto.py" minimo "$W/lote/manifesto.json" --ids "$ID")
MIB=$(( MIN / 1048576 + 512 ))
SB=0; python3 "$LAB/lib/manifesto.py" lista "$W/lote/manifesto.json" | awk -F'\t' '$5=="sim"{f=1} END{exit !f}' && SB=1
bash "$LAB/preparar-pendrive.sh" --pasta "$W/lote" --sem-assinatura --alvo-arquivo "$W/disco.img" --tamanho-alvo-mib "$MIB" \
  --ids "$ID" --entrada-padrao "$ID" --arg-extra "beta.auto=inventario" --executar >"$W/grava.txt" 2>&1 || { tail -20 "$W/grava.txt" >&2; echo "FALHA: o gravador nao terminou" >&2; exit 1; }
tail -2 "$W/grava.txt"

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
  -drive file="$W/disco.img",if=none,id=usb0,format=raw -device qemu-xhci -device usb-storage,drive=usb0,removable=on \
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
echo "FALHA: $ID nao chegou ao menu em ${LIM}s. Fim do console serial:" >&2
tail -n 40 "$W/serial.txt" >&2 || true
exit 1
