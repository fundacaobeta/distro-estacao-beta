# shellcheck shell=sh
# Uso: . lib/rodar-py.sh; py ARQUIVO.py  (Python 3.13 alpine na rede do laboratório, com o .env no ambiente)
py() {
  f="$1"; shift
  docker run --rm --network beta-workspace-rede -e REALM -e MAIL_DOMAIN -e BETA_LAB_SENHA_USUARIOS -e JITSI_APP_SECRET \
    -e KC_ADMIN_SENHA -e BETA_FAIXA_NAT -e NC_ADMIN_SENHA -e BETA_CLIENTE_APP_NEXTCLOUD_SECRET -v "$PWD/lib:/lib-ws:ro" -v "$PWD/estado:/estado" \
    python:3.13-alpine sh -c "pip install -q --disable-pip-version-check requests websockets 2>/dev/null; python /lib-ws/$f $*"
}
