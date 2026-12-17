#!/bin/sh
# Gera poc/.env com segredos aleatórios de laboratório. Não sobrescreve o que já existe. Sem rede.
set -eu
cd "$(dirname "$0")/.."
[ -f .env ] && { echo ".env já existe, mantido"; exit 0; }
rnd() { LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24; }
umask 077
cat > .env <<EOF
COMPOSE_PROJECT_NAME=beta-workspace
MAIL_DOMAIN=teste.beta.test
REALM=beta-3106705
KC_ADMIN_SENHA=$(rnd)
BETA_LAB_SENHA_USUARIOS=$(rnd)
BETA_CLIENTE_APP_NEXTCLOUD_SECRET=$(rnd)
STALWART_ADMIN_SENHA=$(rnd)
NC_ADMIN_SENHA=$(rnd)
PG_SENHA=$(rnd)
JITSI_APP_SECRET=$(rnd)
JICOFO_AUTH_PASSWORD=$(rnd)
JVB_AUTH_PASSWORD=$(rnd)
JIBRI_RECORDER_PASSWORD=$(rnd)
BETA_FAIXA_NAT=172.16.0.0/12
EOF
echo ".env gerado"
