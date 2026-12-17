# shellcheck shell=sh
# Funções comuns. Uso: . lib/rede.sh
# curl dentro da rede do laboratório (nada é publicado no host).
cx() { docker run --rm --network beta-workspace-rede curlimages/curl:latest "$@"; }
# stalwart-cli (musl estático, aarch64) dentro da rede. Binário baixado para estado/bin por lib/baixar-cli.sh.
sc() {
  docker run -i --rm --network beta-workspace-rede -e STALWART_URL="${STALWART_URL:-http://beta-workspace-stalwart:8080}" -e STALWART_USER="${STALWART_USER:-admin}" -e STALWART_PASSWORD="$STALWART_ADMIN_SENHA" -v "$PWD/estado/bin/stalwart-cli-aarch64-unknown-linux-musl/stalwart-cli:/usr/local/bin/stalwart-cli:ro" \
    -v "$PWD/estado:/plano:ro" --entrypoint /usr/local/bin/stalwart-cli curlimages/curl:latest "$@"
}
