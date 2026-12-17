#!/bin/sh
# Sobe o OpenUEM pelo compose oficial (open-uem/openuem-docker, Apache-2.0) num commit fixo.
# Executado em 2026-12-17: os 6 serviços sobem (o notification-worker fica de fora). Agente: openuem/inscrever-agente.sh.
# Serviços do compose oficial: postgres:17, cert-manager (one-shot), ocsp-responder, nats, 3 workers e console.
# Mínimo viável para a PoC: os mesmos 7; o notification-worker pode ficar parado (só SMTP).
set -eu
cd "$(dirname "$0")/.."
COMMIT=666f016f3224b8bb9563884618a7cae860c1f555
D=segredos/openuem-docker
[ -d $D ] || { mkdir -p $D; curl -fsSL "https://github.com/open-uem/openuem-docker/archive/$COMMIT.tar.gz" | tar xz -C $D --strip-components=1; }
cd $D
sed -e "s/^DATABASE_PASSWORD=.*/DATABASE_PASSWORD=$(openssl rand -hex 12)/" \
    -e "s/^CONSOLE_JWT_KEY=.*/CONSOLE_JWT_KEY=$(openssl rand -hex 16)/" \
    -e 's/^OPENUEM_ORGCOUNTRY=.*/OPENUEM_ORGCOUNTRY="BR"/' -e 's#^TZ=.*#TZ=America/Sao_Paulo#' .env-example > .env
COMPOSE_PROJECT_NAME=beta-control-openuem docker compose up openuem-certs
COMPOSE_PROJECT_NAME=beta-control-openuem docker compose up -d db ocsp-responder nats-server agents-worker cert-manager-worker console
# Agente: instalar openuem-agent (apt.openuem.eu / rpm.openuem.eu) e copiar ca.cer, sftp.cer, agent.cer, agent.key
# de certificates/ para /etc/openuem-agent/certificates/ (docs/02-Installation/02-Agent/02-linux.md upstream).
