#!/bin/sh
# Prova o laboratório de fato: realm na API de administração, DNS que filtra, registro OCI e backup.
# Uso: verificar.sh <porta keycloak> <porta dns> <porta registro> <arquivo da senha admin>
set -eu
KC=$1; DNS=$2; REG=$3; ARQ=$4
REALM=beta-3106705
falhas=0
ok()  { echo "ok    $1"; }
nok() { echo "FALHA $1"; falhas=$((falhas + 1)); }

SENHA=$(cat "$ARQ")
TOKEN=$(curl -s -d client_id=admin-cli -d username=admin --data-urlencode "password=$SENHA" \
  -d grant_type=password "http://127.0.0.1:$KC/realms/master/protocol/openid-connect/token" |
  python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])') || TOKEN=
[ -n "$TOKEN" ] && ok "token de administrador do Keycloak" || { nok "token de administrador"; exit 1; }
api() { curl -s -H "Authorization: Bearer $TOKEN" "http://127.0.0.1:$KC/admin/realms$1"; }

api "/$REALM" | python3 -c '
import sys,json
r=json.load(sys.stdin)
assert r["realm"]=="'$REALM'" and r["enabled"], r
assert r["registrationAllowed"] is False
print("ok    realm", r["realm"], "criado e ativo; sessao ociosa", r["ssoSessionIdleTimeout"], "s")' || nok "realm $REALM"

api "/$REALM/clients?max=100" | python3 -c '
import sys,json
c={x["clientId"]:x for x in json.load(sys.stdin)}
esperados=["beta-portal","beta-painel","beta-control","app-glpi","app-nextcloud"]
faltam=[e for e in esperados if e not in c]
assert not faltam, faltam
for e in esperados:
    x=c[e]
    assert x["attributes"].get("pkce.code.challenge.method")=="S256", e
    assert not x["implicitFlowEnabled"] and not x["directAccessGrantsEnabled"], e
    assert not any("*" in u for u in x["redirectUris"]), e
print("ok    clientes OIDC", ",".join(esperados), "com PKCE S256, sem implicito, sem password grant, sem curinga")' || nok "clientes OIDC"

api "/$REALM/groups?max=100" | python3 -c '
import sys,json
g={x["name"] for x in json.load(sys.stdin)}
assert {"beta-ti","beta-servidor","sec-saude","sec-administracao","org-gabinete"} <= g, g
print("ok    grupos", len(g), "criados (beta-*, sec-*, org-*)")' || nok "grupos"

api "/$REALM/authentication/flows" | python3 -c '
import sys,json
f={x["alias"] for x in json.load(sys.stdin)}
assert "beta-navegador" in f, f
print("ok    fluxo de MFA beta-navegador presente")' || nok "fluxo de MFA"
api "/$REALM" | python3 -c '
import sys,json;assert json.load(sys.stdin)["browserFlow"]=="beta-navegador"; print("ok    browserFlow = beta-navegador")' || nok "browserFlow"

# Federação LDAP: sincroniza e conta os usuários de teste.
ID=$(api "/$REALM/components?type=org.keycloak.storage.UserStorageProvider" | python3 -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])') || ID=
if [ -n "$ID" ]; then
  curl -s -X POST -H "Authorization: Bearer $TOKEN" "http://127.0.0.1:$KC/admin/realms/$REALM/user-storage/$ID/sync?action=triggerFullSync" >/dev/null
  N=$(api "/$REALM/users?max=50" | python3 -c 'import sys,json;print(",".join(sorted(u["username"] for u in json.load(sys.stdin))))')
  case "$N" in *ana.teste*ti.teste*) ok "federacao LDAP sincronizou: $N" ;; *) nok "federacao LDAP: usuarios=[$N]" ;; esac
  # Associação aos grupos (issue #65): o usuário precisa estar nos grupos do diretório, não só existir.
  for par in "ana.teste:beta-servidor,sec-saude" "ti.teste:beta-ti,sec-administracao"; do
    u=${par%%:*}; esperados=${par#*:}
    uid=$(api "/$REALM/users?username=$u&exact=true" | python3 -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])' 2>/dev/null) || uid=
    if [ -z "$uid" ]; then nok "grupos de $u: usuario nao encontrado"; continue; fi
    G=$(api "/$REALM/users/$uid/groups" | python3 -c 'import sys,json;print(",".join(sorted(g["name"] for g in json.load(sys.stdin))))' 2>/dev/null) || G=
    ESP=$(echo "$esperados" | tr ',' '\n' | sort | paste -sd, -)
    [ "$G" = "$ESP" ] && ok "grupos de $u pela federacao LDAP: $G" || nok "grupos de $u: obtidos=[$G] esperados=[$ESP]"
  done
  # mapeamento_grupos (grupo nativo -> papel Beta): nativo.teste só está em TI-Prefeitura no diretório
  # e precisa receber beta-ti (e o papel de MFA, pois beta-ti está em mfa.exigir_para) pelo grupo do realm.
  uid=$(api "/$REALM/users?username=nativo.teste&exact=true" | python3 -c 'import sys,json;print(json.load(sys.stdin)[0]["id"])' 2>/dev/null) || uid=
  if [ -z "$uid" ]; then nok "mapeamento_grupos: nativo.teste nao encontrado"; else
    G=$(api "/$REALM/users/$uid/groups" | python3 -c 'import sys,json;print(",".join(sorted(g["name"] for g in json.load(sys.stdin))))' 2>/dev/null) || G=
    R=$(api "/$REALM/users/$uid/role-mappings/realm/composite" | python3 -c 'import sys,json;print(",".join(sorted(r["name"] for r in json.load(sys.stdin) if r["name"].startswith("beta-")  )))' 2>/dev/null) || R=
    case ",$G," in *,TI-Prefeitura,*) ok "nativo.teste esta no grupo nativo TI-Prefeitura ($G)" ;; *) nok "nativo.teste sem TI-Prefeitura (grupos=[$G])" ;; esac
    case ",$R," in *,beta-ti,*) ok "mapeamento_grupos: TI-Prefeitura -> papel beta-ti ($R)" ;; *) nok "nativo.teste sem beta-ti (papeis=[$R])" ;; esac
    case ",$R," in *,beta-mfa-obrigatorio,*) ok "nativo.teste herda beta-mfa-obrigatorio" ;; *) nok "nativo.teste sem beta-mfa-obrigatorio (papeis=[$R])" ;; esac
  fi
else nok "componente LDAP ausente"; fi

# DNS: o filtro bloqueia o domínio de teste e resolve o permitido pelo Unbound.
B=$(dig +short +time=3 +tries=1 @127.0.0.1 -p "$DNS" bloqueado.teste.beta A | head -1)
[ "$B" = "0.0.0.0" ] && ok "DNS bloqueou bloqueado.teste.beta -> $B" || nok "DNS nao bloqueou (resposta: '$B')"
P=$(dig +short +time=3 +tries=1 @127.0.0.1 -p "$DNS" permitido.teste.beta A | head -1)
[ "$P" = "10.20.30.40" ] && ok "DNS resolveu permitido.teste.beta -> $P (filtro -> Unbound)" || nok "DNS nao resolveu o permitido (resposta: '$P')"

# Registro OCI.
CODE=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$REG/v2/")
[ "$CODE" = 200 ] && ok "registro OCI (Zot) responde /v2/ 200" || nok "registro OCI: HTTP $CODE"

# Backup: ao menos um snapshot e repositório íntegro.
SNAP=$(docker exec beta-3106705-backup restic snapshots --json 2>/dev/null | python3 -c 'import sys,json;print(len(json.load(sys.stdin)))' 2>/dev/null || echo 0)
[ "$SNAP" -ge 1 ] && ok "backup restic com $SNAP snapshot(s)" || nok "backup sem snapshot ($SNAP)"

[ "$falhas" -eq 0 ] && echo "TUDO OK" || { echo "$falhas falha(s)"; exit 1; }
