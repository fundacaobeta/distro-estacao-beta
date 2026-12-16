#!/bin/sh
# Teste de integracao: Chromium headless (Debian 13) com a extensao carregada, servidor HTTPS local,
# host de mensagens nativas falso e verificacao dos eventos recebidos. Precisa de Docker.
# Variaveis: BETA_EXT_IMAGEM (nome da imagem), BETA_EXT_PLATAFORMA (ex.: linux/amd64).
set -eu
DIR=$(cd "$(dirname "$0")" && pwd)
EXT=$(cd "$DIR/.." && pwd)
IMAGEM=${BETA_EXT_IMAGEM:-beta-ext-teste:1}
PLAT=${BETA_EXT_PLATAFORMA:+--platform $BETA_EXT_PLATAFORMA}
chmod +x "$DIR/host_falso.py"
# shellcheck disable=SC2086
docker build $PLAT -q -t "$IMAGEM" "$DIR" >/dev/null
# shellcheck disable=SC2086
docker run --rm $PLAT --name "beta-ext-teste-$$" \
  -v "$EXT:/ext:ro" -v "$DIR:/teste:ro" "$IMAGEM" python3 /teste/teste.py
