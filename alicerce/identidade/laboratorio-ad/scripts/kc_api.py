"""Roda dentro da estação (só python3 stdlib): sincroniza o LDAP e imprime {usuario: [grupos]} lidos pela API admin do Keycloak.
Entrada por variáveis: KC_URL, KC_ADMIN_SENHA, KC_REALM."""
import json, os, urllib.parse, urllib.request, time
U = os.environ["KC_URL"]; R = os.environ["KC_REALM"]
def req(m, p, body=None, tok=None, form=None):
    h = {}
    d = None
    if tok: h["Authorization"] = "Bearer " + tok
    if form is not None: d = urllib.parse.urlencode(form).encode()
    elif body is not None: d = json.dumps(body).encode(); h["Content-Type"] = "application/json"
    r = urllib.request.Request(U + p, data=d, method=m, headers=h)
    try:
        with urllib.request.urlopen(r, timeout=120) as x:
            t = x.read(); return x.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()
_, tk = req("POST", "/realms/master/protocol/openid-connect/token",
            form={"grant_type": "password", "client_id": "admin-cli", "username": "admin", "password": os.environ["KC_ADMIN_SENHA"]})
tok = tk["access_token"]
_, comps = req("GET", f"/admin/realms/{R}/components?type=org.keycloak.storage.UserStorageProvider", tok=tok)
ldap = [c for c in comps if c["providerId"] == "ldap"][0]
out = {"componente": ldap["name"], "connectionUrl": ldap["config"]["connectionUrl"]}
# testa o bind pelo LDAPS (usa o truststore do Keycloak)
st, r = req("POST", f"/admin/realms/{R}/testLDAPConnection", tok=tok,
            body={"action": "testAuthentication", "connectionUrl": ldap["config"]["connectionUrl"][0], "bindDn": os.environ["KC_BIND_DN"],
                  "bindCredential": os.environ["KC_BIND_CRED"], "useTruststoreSpi": "ldapsOnly", "connectionTimeout": "", "authType": "simple"})
out["testLDAPConnection"] = st
st, r = req("POST", f"/admin/realms/{R}/user-storage/{ldap['id']}/sync?action=triggerFullSync", tok=tok)
out["sync_usuarios"] = r
subs = req("GET", f"/admin/realms/{R}/components?parent={ldap['id']}&type=org.keycloak.storage.ldap.mappers.LDAPStorageMapper", tok=tok)[1]
g = [s for s in subs if s["providerId"] == "group-ldap-mapper"][0]
st, r = req("POST", f"/admin/realms/{R}/user-storage/{ldap['id']}/mappers/{g['id']}/sync?direction=fedToKeycloak", tok=tok)
out["sync_grupos"] = r
_, users = req("GET", f"/admin/realms/{R}/users?max=200", tok=tok)
if not isinstance(users, list): raise SystemExit("users: %r" % (users,))
res = {}
for u in users:
    _, gs = req("GET", f"/admin/realms/{R}/users/{u['id']}/groups", tok=tok)
    if not isinstance(gs, list): raise SystemExit("groups de %s: %r" % (u["username"], gs))
    res[u["username"]] = sorted(x["name"] for x in gs)
out["usuarios"] = res
# papeis efetivos do realm (diretos, por grupo e compostos): o que o token leva em realm_access.roles
papeis = {}
for u in users:
    _, rs = req("GET", f"/admin/realms/{R}/users/{u['id']}/role-mappings/realm/composite", tok=tok)
    if not isinstance(rs, list): raise SystemExit("papeis de %s: %r" % (u["username"], rs))
    papeis[u["username"]] = sorted(x["name"] for x in rs if x["name"].startswith("beta-"))
out["papeis"] = papeis
_, grupos = req("GET", f"/admin/realms/{R}/groups?max=100", tok=tok)
out["grupos_do_realm"] = sorted(x["name"] for x in grupos)
print(json.dumps(out, ensure_ascii=False, indent=1, sort_keys=True))
