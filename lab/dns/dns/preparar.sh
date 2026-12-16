#!/usr/bin/env bash
# Prepara o laboratorio de DNS: rede, imagem de ferramentas, listas, consultas, servidor de listas e resolvedor "stub".
# Uso: ./preparar.sh   (requer Docker, curl, python3). Nada e instalado fora do Docker e deste diretorio.
set -euo pipefail
LAB=$(cd "$(dirname "$0")" && pwd)
BASE=${LISTAS_URL:-https://raw.githubusercontent.com/hagezi/dns-blocklists/main/wildcard}
mkdir -p "$LAB/listas" "$LAB/queries"
docker network inspect dnslab >/dev/null 2>&1 || docker network create --subnet 172.29.0.0/24 dnslab >/dev/null
docker build -q -t dnslab-tools -f "$LAB/Dockerfile.tools" "$LAB" >/dev/null
for f in tif-onlydomains.txt ultimate-onlydomains.txt; do
  [ -s "$LAB/listas/$f" ] || curl -fsSL "$BASE/$f" -o "$LAB/listas/$f"
done
echo "sha256 das listas baixadas (compare com MANIFESTO-LISTAS.txt; as listas mudam todo dia):"
( cd "$LAB/listas" && shasum -a 256 tif-onlydomains.txt ultimate-onlydomains.txt )
( cd "$LAB" && python3 gen-data.py )   # gera blocklist*.txt, rpz.lab.zone e queries/queries.txt (semente fixa)
docker rm -f dl-nginx dl-stub >/dev/null 2>&1 || true
docker run -d --name dl-stub  --network dnslab --ip 172.29.0.2 -v "$LAB/conf/stub.conf:/etc/unbound/unbound.conf:ro" dnslab-tools unbound -d -c /etc/unbound/unbound.conf >/dev/null
docker run -d --name dl-nginx --network dnslab --ip 172.29.0.3 -v "$LAB/conf/nginx.conf:/etc/nginx/conf.d/default.conf:ro" -v "$LAB/listas:/usr/share/nginx/html:ro" nginx:alpine >/dev/null
echo "pronto. Rode, por exemplo: ./run-blocky.sh   ./run-unbound.sh   ./run-pdns.sh   ./run-agh.sh [on|off]   ./run-pihole.sh   ./run-technitium.sh"
