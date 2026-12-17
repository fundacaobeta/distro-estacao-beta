#!/bin/sh
# Publica o conteudo da Beta no Wazuh 5.x do laboratorio (contêiner beta-deteccao5-servidor). Uso: sh publicar.sh [--ate test|custom]
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
S=${BETA_SERVIDOR5:-beta-deteccao5-servidor}
docker exec "$S" rm -rf /tmp/beta-wazuh5
docker cp "$AQUI" "$S":/tmp/beta-wazuh5
docker exec "$S" python3 /tmp/beta-wazuh5/publicar.py /tmp/beta-wazuh5 "$@"
