#!/bin/sh
# Jitsi (web, prosody, jicofo, jvb, adaptador OIDC): sobe e roda a prova de login pelo Keycloak e das salas.
set -eu
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
. lib/rodar-py.sh
docker compose --profile video up -d proxy jitsi-prosody jitsi-jicofo jitsi-jvb jitsi-web jitsi-oidc
docker exec beta-workspace-proxy caddy reload --config /etc/caddy/Caddyfile >/dev/null 2>&1   # o Caddyfile é montado por arquivo: o proxy já no ar precisa recarregar
sleep 45
py prova_jitsi.py | tee resultados/jitsi.txt
sh jitsi/verificar-jvb.sh | tee -a resultados/jitsi.txt
sh lib/medir-ram.sh "vídeo (Jitsi + proxy + Keycloak)" | tee resultados/ram-video.txt
