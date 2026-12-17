#!/bin/sh
# Jitsi (web, prosody, jicofo, jvb): sobe e roda a prova de login por JWT do Keycloak.
set -eu
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
. lib/rodar-py.sh
sh jitsi/gerar-modelo.sh >/dev/null
docker compose --profile video up -d proxy jitsi-prosody jitsi-jicofo jitsi-jvb jitsi-web
sleep 45
py prova_jitsi.py | tee resultados/jitsi.txt
sh jitsi/verificar-jvb.sh | tee -a resultados/jitsi.txt
sh lib/medir-ram.sh "vídeo (Jitsi + proxy + Keycloak)" | tee resultados/ram-video.txt
