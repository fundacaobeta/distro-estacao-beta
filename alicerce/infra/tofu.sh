#!/bin/sh
# Executa o OpenTofu pela imagem oficial, sem instalar nada no host.
# Uso: alicerce/infra/tofu.sh <diretorio relativo a alicerce/infra> <argumentos do tofu...>
# Exemplo: alicerce/infra/tofu.sh ambientes/laboratorio apply -auto-approve
# Variáveis: BETA_TOFU_IMAGEM (imagem), BETA_TOFU_SOCKET=1 (monta o socket do Docker, para o provedor docker).
set -eu
INFRA=$(cd "$(dirname "$0")" && pwd)
IMAGEM=${BETA_TOFU_IMAGEM:-ghcr.io/opentofu/opentofu:1.13}
DIR=${1:?uso: tofu.sh <diretorio> <args...>}
shift
SOCKET=
if [ "${BETA_TOFU_SOCKET:-0}" = 1 ]; then
  SOCKET="-v /var/run/docker.sock:/var/run/docker.sock"
fi
# O cache de provedores fica num volume nomeado, para não baixar de novo.
# shellcheck disable=SC2086
exec docker run --rm \
  --name "beta-infra-tofu-$$" \
  --add-host host.docker.internal:host-gateway \
  -v "$INFRA":/work -w "/work/$DIR" \
  -v beta-infra-plugins:/plugins -e TF_PLUGIN_CACHE_DIR=/plugins \
  -e TF_IN_AUTOMATION=1 \
  -e TF_ENCRYPTION -e TF_VAR_segredos -e TF_VAR_senha_admin \
  $SOCKET \
  "$IMAGEM" "$@"
