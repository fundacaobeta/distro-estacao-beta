#!/bin/sh
# Roda o OpenTofu (imagem oficial) contra o Docker de um dind com Swarm, para provar o módulo `aplicacao`.
# Uso: sh aplicar-modulo.sh <init|plan|apply|output|show> [args]   (não oferece destroy: remover exige lista aprovada)
# Variáveis: BETA_DOKPLOY_DIND_TOFU (padrão beta-dokploy-dind-tofu), BETA_DOKPLOY_IMAGEM (nome@sha256:...),
#   BETA_DOKPLOY_ESTADO (estado e segredos fora do repositório). A raiz roda na rede do dind (tcp://127.0.0.1:2375).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
E=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
DIND=${BETA_DOKPLOY_DIND_TOFU:-beta-dokploy-dind-tofu}
IMAGEM_TOFU=${BETA_TOFU_IMAGEM:-ghcr.io/opentofu/opentofu:1.13}
cmd=${1:?uso: aplicar-modulo.sh init|plan|apply|output|show}; shift
case "$cmd" in init|plan|apply|output|show) ;; *) echo "comando não permitido: $cmd" >&2; exit 2;; esac
[ -n "${BETA_DOKPLOY_IMAGEM:-}" ] || [ "$cmd" = init ] || [ "$cmd" = output ] || [ "$cmd" = show ] || { echo "defina BETA_DOKPLOY_IMAGEM=nome@sha256:..." >&2; exit 2; }
mkdir -p "$E/tofu"
extra=
case "$cmd" in apply) extra="-auto-approve";; esac
[ "$cmd" = init ] && extra="-backend-config=path=/estado/aplicacao.tfstate -input=false"
# shellcheck disable=SC2086
exec docker run --rm --network "container:$DIND" \
  -v "$RAIZ":/work -w /work/alicerce/servidor/poc/tofu-aplicacao \
  -v "$E/tofu":/estado -v beta-infra-plugins:/plugins \
  -e TF_PLUGIN_CACHE_DIR=/plugins -e TF_DATA_DIR=/estado/dados -e TF_IN_AUTOMATION=1 \
  -e "TF_VAR_imagem_dokploy=${BETA_DOKPLOY_IMAGEM:-}" -e "TF_VAR_oidc_client_secret=$(cat "$E/proxy-client.secret")" \
  "$IMAGEM_TOFU" "$cmd" $extra "$@"
