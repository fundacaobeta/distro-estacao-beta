#!/bin/sh
# Sobe o Fleet Free (sem chave de licença), cria o admin e gera os pacotes fleetd arm64.
# Executado na PoC até a geração dos pacotes (ver ESTUDO.md). Segredos ficam em segredos/ (fora do git).
set -eu
cd "$(dirname "$0")/.."
FLEETCTL_VERSAO=5.0.0
mkdir -p segredos/pacotes bin
[ -f fleet/.env ] || printf 'BETA_FLEET_DB_SENHA=%s\n' "$(openssl rand -hex 12)" > fleet/.env
[ -x bin/fleetctl ] || curl -fsSL "https://github.com/fleetdm/fleet/releases/download/fleet-v${FLEETCTL_VERSAO}/fleetctl_v${FLEETCTL_VERSAO}_macos.tar.gz" | tar xz -C bin --strip-components=1
(cd fleet && docker compose --env-file .env up -d mysql valkey)
until docker inspect -f '{{.State.Health.Status}}' beta-control-fleet-mysql | grep -q healthy; do sleep 2; done
(cd fleet && docker compose --env-file .env run --rm fleet fleet prepare db >/dev/null && docker compose --env-file .env up -d fleet)
until curl -fs localhost:8412/healthz >/dev/null; do sleep 2; done
export FLEETCTL_CONFIG="$PWD/segredos/fleetctl.yml"
bin/fleetctl config set --address http://localhost:8412 --tls-skip-verify >/dev/null
if [ ! -f segredos/fleet-admin-senha ]; then
  printf '%sAa1!\n' "$(openssl rand -hex 10)" > segredos/fleet-admin-senha; chmod 600 segredos/fleet-admin-senha
  bin/fleetctl setup --email admin@beta.lab --name admin --password "$(cat segredos/fleet-admin-senha)" --org-name "Beta Lab"
fi
bin/fleetctl get enroll_secrets | awk '/secret:/{print $2; exit}' > segredos/fleet-enroll-secret
for t in deb rpm; do
  bin/fleetctl package --type=$t --arch=arm64 --fleet-url=http://beta-control-fleet-server:8080 \
    --enroll-secret="$(cat segredos/fleet-enroll-secret)" --insecure --disable-open-folder \
    --outfile="segredos/pacotes/fleet-linux-arm64.$t"
done
