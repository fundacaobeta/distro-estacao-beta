#!/bin/sh
# Stalwart + ClamAV: configura por plano declarativo e roda a prova.
set -eu
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
. lib/rede.sh; . lib/rodar-py.sh
sed -e "s/@MAIL_DOMAIN@/$MAIL_DOMAIN/g" -e "s/@REALM@/$REALM/g" stalwart/plano.ndjson.in > estado/plano.ndjson
docker compose --profile email up -d clamav
# 1º start em modo de recuperação: só a API de gestão, sem serviços de e-mail
STALWART_RECOVERY_MODE=1 STALWART_RECOVERY_ADMIN="admin:$STALWART_ADMIN_SENHA" docker compose --profile email up -d --force-recreate stalwart
i=0; until cx -s -m 3 http://beta-workspace-stalwart:8080/healthz/live >/dev/null 2>&1; do i=$((i+1)); [ $i -gt 30 ] && exit 1; sleep 2; done
sc apply --stdin < estado/plano.ndjson
# R2: o binário aceita Tenant sem licença, então a verificação é nossa. Roda aqui, com a API de gestão (modo de recuperação) no ar.
sh stalwart/verificar-sem-enterprise.sh --plano estado/plano.ndjson | tee resultados/stalwart-enterprise.txt
sh stalwart/verificar-sem-enterprise.sh | tee -a resultados/stalwart-enterprise.txt
# 2º start normal: listeners padrão (25, 465, 993, 443...) e o plano aplicado
docker compose --profile email up -d --force-recreate stalwart
i=0; until cx -sk -m 3 https://beta-workspace-stalwart/healthz/live >/dev/null 2>&1; do i=$((i+1)); [ $i -gt 30 ] && exit 1; sleep 2; done
# clamd precisa ter carregado o banco (primeira vez baixa ~300 MB)
i=0; until docker exec beta-workspace-clamav sh -c 'test -S /run/clamav/clamd.ctl' 2>/dev/null; do i=$((i+1)); [ $i -gt 180 ] && { echo "clamd não subiu"; exit 1; }; sleep 5; done
py prova_stalwart.py | tee resultados/stalwart.txt
sh lib/medir-ram.sh "e-mail (Stalwart + ClamAV + Keycloak)" | tee resultados/ram-email.txt
