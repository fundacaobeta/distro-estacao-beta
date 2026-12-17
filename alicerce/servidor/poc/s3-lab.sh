#!/bin/sh
# Garage (AGPL-3.0, S3 compatível) de nó único dentro do dind, rede dokploy-network, alias beta-dokploy-s3.
# Cria bucket "backups" e chave; grava as credenciais (geradas na hora) em $BETA_DOKPLOY_ESTADO/s3.env.
set -eu
DIND=beta-dokploy-dind
GARAGE=${BETA_DOKPLOY_GARAGE:-dxflrs/garage:v2.1.0}
ESTADO=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
dx() { docker exec "$DIND" docker "$@"; }
mkdir -p "$ESTADO"
if ! dx ps -a --format '{{.Names}}' | grep -qx beta-dokploy-s3; then
  RPC=$(openssl rand -hex 32)
  docker exec "$DIND" sh -c "mkdir -p /etc/beta-garage && cat > /etc/beta-garage/garage.toml <<CFG
metadata_dir = \"/var/lib/garage/meta\"
data_dir = \"/var/lib/garage/data\"
db_engine = \"sqlite\"
replication_factor = 1
rpc_bind_addr = \"[::]:3901\"
rpc_secret = \"$RPC\"
[s3_api]
s3_region = \"garage\"
api_bind_addr = \"[::]:3900\"
[admin]
api_bind_addr = \"[::]:3903\"
CFG"
  dx volume create beta-dokploy-s3-data >/dev/null
  dx run -d --name beta-dokploy-s3 --network dokploy-network --network-alias beta-dokploy-s3 \
    -v /etc/beta-garage/garage.toml:/etc/garage.toml -v beta-dokploy-s3-data:/var/lib/garage "$GARAGE" >/dev/null
  sleep 4
  ID=$(dx exec beta-dokploy-s3 /garage node id -q | cut -d@ -f1)
  dx exec beta-dokploy-s3 /garage layout assign -z dc1 -c 2G "$ID" >/dev/null
  dx exec beta-dokploy-s3 /garage layout apply --version 1 >/dev/null
  sleep 3
  dx exec beta-dokploy-s3 /garage bucket create backups >/dev/null
  dx exec beta-dokploy-s3 /garage key create beta-lab >/dev/null
  dx exec beta-dokploy-s3 /garage bucket allow --read --write --owner backups --key beta-lab >/dev/null
  dx exec beta-dokploy-s3 /garage key info beta-lab --show-secret > "$ESTADO/garage-key.txt"
  chmod 600 "$ESTADO/garage-key.txt"
fi
cat "$ESTADO/garage-key.txt" | sed -E 's/(Secret key:).*/\1 ***/'
