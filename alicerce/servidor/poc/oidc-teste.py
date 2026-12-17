#!/usr/bin/env python3
"""Tenta registrar o Keycloak como provedor OIDC no núcleo do Dokploy e entrar por ele.
Parte 1 (host): login do admin e POST /api/auth/sso/register (endpoint do plugin better-auth, MIT, fora de /proprietary).
Parte 2 (dentro da rede do dind, via contêiner python): fluxo de login por código no Keycloak e volta ao Dokploy.
Resultado impresso em linhas "RESULTADO ...". Segredos lidos de $BETA_DOKPLOY_ESTADO.
"""
import http.cookiejar, json, os, sys, urllib.request, urllib.error
E = os.environ.get("BETA_DOKPLOY_ESTADO", "/tmp/beta-dokploy/estado")
BASE = os.environ.get("BETA_DOKPLOY_URL", "http://127.0.0.1:13000")
rd = lambda n: open(os.path.join(E, n)).read().strip()
jar = http.cookiejar.CookieJar()
op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar))
def post(path, corpo):
    r = urllib.request.Request(BASE + path, json.dumps(corpo).encode(), {"content-type": "application/json", "origin": BASE}, method="POST")
    try:
        with op.open(r, timeout=60) as x: return x.status, x.read().decode()
    except urllib.error.HTTPError as e: return e.code, e.read().decode()
st, b = post("/api/auth/sign-in/email", {"email": "lab@beta.local", "password": rd("admin.pw")})
print("login admin:", st)
st, b = post("/api/auth/sso/register", {
    "providerId": "keycloak", "issuer": "http://beta-dokploy-keycloak:8080/realms/beta", "domain": "beta.local",
    "oidcConfig": {"clientId": "dokploy", "clientSecret": rd("oidc-client.secret"),
                   "discoveryEndpoint": "http://beta-dokploy-keycloak:8080/realms/beta/.well-known/openid-configuration",
                   "scopes": ["openid", "email", "profile"], "pkce": True,
                   "mapping": {"id": "sub", "email": "email", "emailVerified": "email_verified", "name": "name"}}})
print("RESULTADO register:", st, b[:300])
