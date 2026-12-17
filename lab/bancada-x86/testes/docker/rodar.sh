#!/bin/sh
# Roda a LOGICA de preparar.sh, 01-inventario e 03-rede num conteiner Debian 13 slim (nome beta-bancada-*).
# Nao prova hardware: o conteiner e do Docker (no Mac, arm64) e o 03 usa netns do kernel do Docker Desktop.
# O 03 precisa de --privileged. Remover a imagem no fim: REMOVER_IMAGEM=1.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$AQUI/../../../.." && pwd)
IMG=beta-bancada-teste
docker image inspect "$IMG" >/dev/null 2>&1 || docker build -q -t "$IMG" -f "$AQUI/Dockerfile" "$AQUI" >/dev/null
trap '[ "${REMOVER_IMAGEM:-0}" = 1 ] && docker rmi "$IMG" >/dev/null 2>&1 || true' EXIT
docker run --rm --privileged --name beta-bancada-teste-1 -v "$REPO":/repo:ro \
  -e BANCADA_SAIDA_BASE=/tmp/saida -e BETA_BANCADA_IGNORAR=nao-conteiner -e BETA_BANCADA_CONFIRMO=SIM-DESCARTAVEL -e HOME=/tmp \
  "$IMG" bash -c '
    set -u; B=/repo/lab/bancada-x86
    bash $B/preparar.sh --quieto
    bash $B/modulos/01-inventario.sh
    bash $B/modulos/03-rede.sh
    bash $B/modulos/10-windows.sh
    python3 $B/validar_bancada.py --exigir-ambiente --privacidade --resumo /tmp/saida
    bash $B/coletar-relatorio.sh --rotulo teste-conteiner --lista
  '
