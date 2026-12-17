#!/bin/sh
# Gitea (MIT, SQLite) mínimo dentro do dind, rede dokploy-network, alias beta-dokploy-git.
# Tentativas que NÃO servem: HTTP "burro" (o Dokploy clona com --depth 1) e git:// (o Dokploy trata como SSH).
# Uso: sh git-lab.sh iniciar | sh git-lab.sh commit <versao>
# Repo público http://beta-dokploy-git:3000/lab/app.git (Dockerfile + index.html). Tudo pela API HTTP, sem git no host.
set -eu
DIND=${BETA_DOKPLOY_DIND:-beta-dokploy-dind}
GITEA=${BETA_DOKPLOY_GITEA:-gitea/gitea:1.24}
ESTADO=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
dx() { docker exec "$DIND" docker "$@"; }
# curl dentro da rede (imagem curlimages/curl, --rm)
cu() { dx run --rm --network dokploy-network curlimages/curl -s "$@"; }
b64() { printf '%s' "$1" | base64 | tr -d '\n'; }
case "${1:-}" in
iniciar)
  dx volume create beta-dokploy-git-data >/dev/null
  if ! dx ps -a --format '{{.Names}}' | grep -qx beta-dokploy-git; then
    dx run -d --name beta-dokploy-git --network dokploy-network --network-alias beta-dokploy-git \
      -e GITEA__security__INSTALL_LOCK=true -e GITEA__database__DB_TYPE=sqlite3 \
      -e GITEA__server__ROOT_URL=http://beta-dokploy-git:3000/ -e GITEA__server__DISABLE_SSH=true \
      -e GITEA__service__DISABLE_REGISTRATION=true -e GITEA__repository__DEFAULT_BRANCH=main \
      -v beta-dokploy-git-data:/data "$GITEA" >/dev/null
    sleep 12
    PW=$(openssl rand -hex 12)
    dx exec -u git beta-dokploy-git gitea admin user create --admin --username lab --password "$PW" --email lab@beta.local --must-change-password=false >/dev/null
    mkdir -p "$ESTADO"; printf '%s\n' "$PW" > "$ESTADO/gitea.pw"; chmod 600 "$ESTADO/gitea.pw"
    cu -u "lab:$PW" -H 'content-type: application/json' -X POST http://beta-dokploy-git:3000/api/v1/user/repos \
      -d '{"name":"app","private":false,"default_branch":"main"}' >/dev/null
    for par in "Dockerfile:$(b64 'FROM nginx:alpine
COPY index.html /usr/share/nginx/html/index.html
')" "index.html:$(b64 'app-exemplo versao=1
')"; do
      cu -u "lab:$PW" -H 'content-type: application/json' -X POST "http://beta-dokploy-git:3000/api/v1/repos/lab/app/contents/${par%%:*}" \
        -d "{\"content\":\"${par#*:}\",\"message\":\"versao 1\",\"branch\":\"main\"}" >/dev/null
    done
  fi
  ;;
commit)
  V=${2:?versao}; PW=$(cat "$ESTADO/gitea.pw")
  SHA=$(cu -u "lab:$PW" http://beta-dokploy-git:3000/api/v1/repos/lab/app/contents/index.html | sed -n 's/.*"sha":"\([0-9a-f]*\)".*/\1/p' | head -1)
  cu -u "lab:$PW" -H 'content-type: application/json' -X PUT http://beta-dokploy-git:3000/api/v1/repos/lab/app/contents/index.html \
    -d "{\"content\":\"$(b64 "app-exemplo versao=$V
")\",\"sha\":\"$SHA\",\"message\":\"versao $V\",\"branch\":\"main\"}" | sed -n 's/.*"sha":"\([0-9a-f]*\)".*/commit-ou-blob \1/p' | head -1
  ;;
*) echo "uso: $0 iniciar | commit <versao>" >&2; exit 2;;
esac
