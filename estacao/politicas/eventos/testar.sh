#!/bin/sh
# Testes dos eventos de seguranca. Padrao: validacao estatica (sem rede, sem Docker, so python3).
# BETA_COM_DOCKER=1 roda tambem testes/rodar-docker.sh (Wazuh logtest, bateria de contornos, auditctl).
# BETA_COM_WAZUH5=1 roda wazuh5/testar5.sh (logtest no Wazuh 5.0; precisa de lab/deteccao/wazuh5/subir.sh no ar).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
python3 "$AQUI/testes/validar_estatico.py" "$AQUI"
python3 "$AQUI/testes/validar_wazuh5.py" "$AQUI"
[ "${BETA_COM_WAZUH5:-0}" = 1 ] && sh "$AQUI/wazuh5/testar5.sh"
[ "${BETA_COM_DOCKER:-0}" = 1 ] || { echo "eventos: testes em conteiner pulados (BETA_COM_DOCKER=1)"; exit 0; }
sh "$AQUI/testes/rodar-docker.sh"
