#!/bin/sh
# Mede o Dokploy núcleo em três cenários. Só para/escala (reversível); não remove nada.
# Pressupõe o laboratório montado (subir.sh, git-lab.sh, s3-lab.sh, app e bancos criados).
set -eu
cd "$(dirname "$0")"
dk() { docker exec beta-dokploy-dind docker "$@"; }
APP=$(dk service ls --format '{{.Name}}' | grep '^beta-app-exemplo' | head -1)
PG=$(dk service ls --format '{{.Name}}' | grep '^beta-pg-exemplo' | head -1)
VK=$(dk service ls --format '{{.Name}}' | grep '^beta-valkey' | head -1)
for c in beta-dokploy-keycloak beta-dokploy-git beta-dokploy-s3 beta-dokploy-registry; do dk stop "$c" >/dev/null 2>&1 || true; done
dk service scale "$APP=0" "$PG=0" "$VK=0" >/dev/null 2>&1
sleep 25; sh medir.sh "1-core-sem-app" 3
dk service scale "$APP=1" >/dev/null 2>&1
sleep 30; sh medir.sh "2-core-com-1-app" 3
dk service scale "$PG=1" "$VK=1" >/dev/null 2>&1
sleep 30; sh medir.sh "3-core-app-pg-valkey" 3
