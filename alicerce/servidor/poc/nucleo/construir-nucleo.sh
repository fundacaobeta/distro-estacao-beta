#!/bin/sh
# Constrói a imagem do Dokploy SÓ com o núcleo Apache-2.0 e varre o resultado.
# Uso: construir-nucleo.sh [tag, padrão v0.31.12]   Variáveis: BETA_DOKPLOY_FONTE (checkout, padrão /tmp/beta-dokploy/fonte),
#   BETA_DOKPLOY_ARVORE (destino vazio, padrão /tmp/beta-dokploy/nucleo-$tag)
# BETA_DOKPLOY_SO_VARRER=1 pula clone e build e só varre a imagem existente.
# Etapas: 1) clona o repositório oficial se faltar (rede); 2) aplica nucleo/aplicar-nucleo.sh; 3) docker build com o
# Dockerfile do próprio Dokploy; 4) varre a imagem: nenhum caminho "proprietary" e nenhum símbolo das rotas pagas.
set -eu
TAG=${1:-v0.31.12}
AQUI=$(cd "$(dirname "$0")" && pwd)
FONTE=${BETA_DOKPLOY_FONTE:-/tmp/beta-dokploy/fonte}
ARV=${BETA_DOKPLOY_ARVORE:-/tmp/beta-dokploy/nucleo-$TAG}
IMG=beta-dokploy-nucleo:$TAG
if [ -z "${BETA_DOKPLOY_SO_VARRER:-}" ]; then
[ -d "$FONTE/.git" ] || git clone -q https://github.com/Dokploy/dokploy.git "$FONTE"
git -C "$FONTE" cat-file -e "$TAG^{tag}" 2>/dev/null || git -C "$FONTE" fetch -q --depth 1 origin tag "$TAG"
sh "$AQUI/aplicar-nucleo.sh" "$FONTE" "$TAG" "$ARV"
docker build --platform linux/arm64 -t "$IMG" -f "$ARV/Dockerfile" "$ARV"
fi
echo "== varredura de $IMG"
docker run --rm --entrypoint sh "$IMG" -c '
  n=$(find / -xdev -ipath "*proprietary*" -not -path "/proc/*" -not -path "*/node_modules/*" 2>/dev/null | wc -l)
  m=$(grep -rIl "getForwardAuthServerStatus\|deployForwardAuthOnServer\|listSsoProvidersForOrg\|removeForwardAuthProxy\|getAuditLogs" /app/dist /app/dist-server 2>/dev/null | wc -l)
  # T31: nada executável pode puxar a imagem oficial nem falar com serviço da Dokploy Inc. Referência com ":" é
  # imagem (links para github.com/dokploy/dokploy não contam).
  k=$(grep -rIlF -e "dokploy/dokploy:" -e "hub.docker.com/v2/repositories/dokploy" -e "licenses-api.dokploy.com" \
        -e "dokploy/monitoring:" /app/dist /app/dist-server 2>/dev/null | wc -l)
  # a biblioteca posthog-js do navegador traz o próprio host padrão e só roda com chave vinda do servidor (nula aqui)
  p=$(grep -rIlF -e "us.i.posthog.com" -e "phc_v5vhi" /app/dist-server 2>/dev/null | wc -l)
  k=$((k + p))
  echo "caminhos com proprietary: $n"; echo "arquivos com símbolos do código pago: $m"
  echo "arquivos com imagem dokploy/* ou serviço da Dokploy Inc.: $k"
  [ "$n" = 0 ] && [ "$m" = 0 ] && [ "$k" = 0 ]'
echo "ok: $IMG sem /proprietary"
