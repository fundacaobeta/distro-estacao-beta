#!/bin/sh
# OBSOLETO desde a decisão 3 (adaptador OIDC, JWT HS256): o Prosody não lê mais o JWKS do Keycloak e o compose não monta este modelo.
# Fica como registro do caminho antigo (ESTUDO, seção 5). Nenhuma fase o chama.
# Gera estado/jitsi-meet.cfg.lua: o modelo do jitsi/prosody:stable com UMA linha a mais (cache_keys_url, só no VirtualHost principal),
# para o Prosody validar o JWT do Keycloak pelo JWKS. O mod_auth_token já suporta a opção; o modelo docker não a expõe.
set -eu
cd "$(dirname "$0")/.."
mkdir -p estado
docker run --rm --entrypoint cat jitsi/prosody:stable /defaults/conf.d/jitsi-meet.cfg.lua > estado/jitsi-meet.cfg.lua.orig
awk 'BEGIN{d=0} {print} !d && /allow_empty_token = \{\{ \$JWT_ALLOW_EMPTY \}\}/ {print "    cache_keys_url = \"{{ .Env.JWT_CACHE_KEYS_URL }}\""; d=1}' \
  estado/jitsi-meet.cfg.lua.orig > estado/jitsi-meet.cfg.lua
diff estado/jitsi-meet.cfg.lua.orig estado/jitsi-meet.cfg.lua || true
