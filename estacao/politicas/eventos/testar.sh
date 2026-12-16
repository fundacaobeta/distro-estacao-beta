#!/bin/sh
# Testes dos eventos de seguranca. Padrao: validacao estatica (sem rede, sem Docker, so python3).
# BETA_COM_DOCKER=1 roda tambem testes/rodar-docker.sh (Wazuh logtest, bateria de contornos, auditctl).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
python3 "$AQUI/testes/validar_estatico.py" "$AQUI"
[ "${BETA_COM_DOCKER:-0}" = 1 ] || { echo "eventos: testes em conteiner pulados (BETA_COM_DOCKER=1)"; exit 0; }
sh "$AQUI/testes/rodar-docker.sh"
