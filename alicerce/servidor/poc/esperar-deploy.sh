#!/bin/sh
# Espera o status da aplicação mudar de "running" para "done" ou "error". Uso: esperar-deploy.sh <applicationId>
cd "$(dirname "$0")"
for i in $(seq 1 60); do
  s=$(python3 dok.py q application.one "{\"applicationId\":\"$1\"}" | sed -n 's/.*"applicationStatus": "\(.*\)".*/\1/p' | head -1)
  [ "$s" = running ] || [ "$i" -gt 1 ] && [ "$s" != running ] && { echo "$s"; [ "$s" = done ]; exit; }
  sleep 4
done; echo timeout; exit 1
