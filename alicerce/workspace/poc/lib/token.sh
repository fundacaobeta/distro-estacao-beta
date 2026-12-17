# shellcheck shell=sh
# Uso: . lib/token.sh; token CLIENTE USUARIO  -> imprime o access_token (direct grant, só laboratório)
token() {
  cx -s -d grant_type=password -d client_id="$1" -d username="$2" -d password="$BETA_LAB_SENHA_USUARIOS" \
     -d scope=openid "http://beta-workspace-keycloak:8080/realms/$REALM/protocol/openid-connect/token" |
  python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])"
}
claims() { python3 -c "
import sys,json,base64
p=sys.stdin.read().strip().split('.')[1]; p+='='*(-len(p)%4); print(json.dumps(json.loads(base64.urlsafe_b64decode(p))))"; }
