#!/bin/sh
# Converte um disco raw em qcow2 com os clusters comprimidos em zstd (qemu >= 5.1).
# O qcow2 comprimido e legivel direto pelo QEMU como imagem base (backing file): o live nao precisa descomprimir.
# Uso: converter-qcow2.sh DISCO.raw SAIDA.qcow2
set -eu
qemu-img convert -f raw -O qcow2 -c -o compression_type=zstd -W "${1:?raw}" "${2:?saida}"
qemu-img check "$2" >/dev/null
qemu-img info --output=json "$2" | python3 -c 'import json,sys; print(json.load(sys.stdin)["virtual-size"])'
