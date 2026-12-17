#!/bin/sh
# Testa o conteudo 5.x (decoders YAML e regras Sigma) no Wazuh 5.0 do laboratorio: publica ate o espaco test e roda o logtest.
# Precisa do conteiner beta-deteccao5-servidor no ar (lab/deteccao/wazuh5/subir.sh).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd); EV=$(cd "$AQUI/.." && pwd)
S=${BETA_SERVIDOR5:-beta-deteccao5-servidor}
sh "$AQUI/publicar.sh" --ate test >/dev/null
docker exec "$S" rm -rf /tmp/beta-eventos; docker cp "$EV" "$S":/tmp/beta-eventos
docker exec "$S" python3 /tmp/beta-eventos/wazuh5/testar5.py /tmp/beta-eventos
