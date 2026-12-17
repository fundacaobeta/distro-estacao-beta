# Roda DENTRO da rede do dind (python:3-alpine). Faz o login por código OIDC: Dokploy -> Keycloak -> Dokploy.
import http.cookiejar, json, re, sys, urllib.request, urllib.error, urllib.parse
D = "http://dokploy:3000"; USER, PW = sys.argv[1], sys.argv[2]
jar = http.cookiejar.CookieJar()
op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))
def call(url, data=None, headers=None, method=None):
    h = {"origin": D}; h.update(headers or {})
    r = urllib.request.Request(url, data, h, method=method)
    try:
        with op.open(r, timeout=60) as x: return x.status, x.geturl(), x.read().decode()
    except urllib.error.HTTPError as e: return e.code, url, e.read().decode()
st, u, b = call(D + "/api/auth/sign-in/sso", json.dumps({"providerId": "keycloak", "callbackURL": "/dashboard/projects"}).encode(), {"content-type": "application/json"})
print("RESULTADO sign-in/sso:", st, b[:200])
try: url = json.loads(b)["url"]
except Exception: sys.exit(1)
print("RESULTADO redireciona para:", url.split("?")[0])
st, u, b = call(url)
m = re.search(r'action="([^"]+)"', b)
if not m: print("RESULTADO sem formulário de login do Keycloak:", st, b[:200]); sys.exit(1)
act = m.group(1).replace("&amp;", "&")
st, u, b = call(act, urllib.parse.urlencode({"username": USER, "password": PW}).encode(), {"content-type": "application/x-www-form-urlencoded"})
print("RESULTADO após login no Keycloak:", st, u.split("?")[0], b[:160].replace("\n", " "))
st, u, b = call(D + "/api/auth/get-session")
try:
    s = json.loads(b); print("RESULTADO sessão:", s and s.get("user", {}).get("email"))
except Exception: print("RESULTADO sessão:", st, b[:120])
