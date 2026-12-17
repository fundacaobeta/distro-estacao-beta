#!/bin/sh
# Keycloak 26.4 federado ao LDAPS do DC com o realm de config/renderizadores (keycloak-config-cli, VARSUBSTITUTION).
set -eu; . "$(dirname "$0")/lib.sh"
CLI_IMG=${CLI_IMG:-adorsys/keycloak-config-cli:6.6.0-26.5.5}
PY=${PY:-$RAIZ/.venv/bin/python}; [ -x "$PY" ] || PY=python3
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
"$PY" "$RAIZ/config/renderizadores/renderizar.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$T" --so keycloak >/dev/null
REALM_ARQ=$(ls "$T"/keycloak/realm-*.json); REALM=$(basename "$REALM_ARQ" .json | sed 's/^realm-//')
[ -f "$ESTADO/senha-keycloak-admin" ] || { openssl rand -base64 18 | tr -d '/+=' | sed 's/$/aA1/' > "$ESTADO/senha-keycloak-admin"; chmod 600 "$ESTADO/senha-keycloak-admin"; }
docker rm -f $KC >/dev/null 2>&1 || true
docker run -d --name $KC --network $REDE --ip $IP_KC --dns $IP_DC -m 1536m \
  -v "$ESTADO/ca-dc.pem:/ca/ca-dc.pem:ro" -e KC_TRUSTSTORE_PATHS=/ca/ca-dc.pem \
  -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD="$(cat "$ESTADO/senha-keycloak-admin")" \
  -e KC_HTTP_ENABLED=true -e KC_HOSTNAME_STRICT=false -e KC_HEALTH_ENABLED=true \
  quay.io/keycloak/keycloak:26.4 start-dev >/dev/null
i=0; until docker exec $KC sh -c 'exec 3<>/dev/tcp/127.0.0.1/9000 && printf "GET /health/ready HTTP/1.0\r\n\r\n" >&3 && grep -q UP <&3' 2>/dev/null; do i=$((i+1)); [ $i -gt 90 ] && { docker logs $KC | tail; echo "Keycloak não subiu"; exit 1; }; sleep 2; done
echo "Keycloak no ar"
# valores dos segredos do realm: bind real do AD; os demais são dummies gerados (sem Entra/gov.br de verdade neste laboratório)
rnd() { openssl rand -hex 12; }
{ echo "BETA_LDAP_BIND_DN=$(sdc samba-tool user show svc-keycloak --attributes=distinguishedName | sed -n 's/^distinguishedName: //p')"; echo "BETA_LDAP_BIND_CREDENCIAL=$(senha svc-keycloak)"
  for v in $("$PY" -c "import json,sys;print(' '.join(json.load(open('$T/keycloak/variaveis-de-ambiente.json'))['variaveis']))"); do
    case $v in BETA_LDAP_*) ;; *) echo "$v=lab-$(rnd)";; esac; done; } > "$ESTADO/keycloak.env"; chmod 600 "$ESTADO/keycloak.env"
# Lacuna do renderizador (ver ESTUDO.md): o realm não traz o mapper de username (sAMAccountName). Sem ele o Keycloak
# não pede o atributo ao AD e recusa todo usuário ("null username"). O laboratório o acrescenta aqui e não toca config/.
if [ "${SEM_MAPPER_USERNAME:-0}" = 1 ]; then cp "$REALM_ARQ" "$ESTADO/realm.json"; else
"$PY" - "$REALM_ARQ" "$ESTADO/realm.json" <<'P'
import json,sys
r=json.load(open(sys.argv[1]))
for c in r["components"]["org.keycloak.storage.UserStorageProvider"]:
    c["subComponents"]["org.keycloak.storage.ldap.mappers.LDAPStorageMapper"].append({"name":"username","providerId":"user-attribute-ldap-mapper","config":{
      "ldap.attribute":["sAMAccountName"],"user.model.attribute":["username"],"read.only":["true"],"always.read.value.from.ldap":["false"],"is.mandatory.in.ldap":["true"]}})
json.dump(r,open(sys.argv[2],"w"),indent=1,sort_keys=True)
P
fi
docker run --rm --network $REDE --env-file "$ESTADO/keycloak.env" \
  -e KEYCLOAK_URL=http://$IP_KC:8080 -e KEYCLOAK_USER=admin -e KEYCLOAK_PASSWORD="$(cat "$ESTADO/senha-keycloak-admin")" \
  -e IMPORT_VARSUBSTITUTION_ENABLED=true -e IMPORT_FILES_LOCATIONS=/cfg/realm.json -v "$ESTADO/realm.json:/cfg/realm.json:ro" $CLI_IMG 2>&1 | tail -15
echo "$REALM" > "$ESTADO/realm-nome"
