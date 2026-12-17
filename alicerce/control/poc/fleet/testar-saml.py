#!/usr/bin/env python3
"""T10: login SAML no Fleet Free pelo Keycloak sem navegador (só biblioteca padrão).
Inicia o SSO no Fleet, segue o redirecionamento até o formulário do Keycloak, envia usuário e senha,
posta o SAMLResponse no callback do Fleet e confere o token com GET /api/latest/fleet/me."""
import html, http.cookiejar, json, re, sys, urllib.parse, urllib.request
FLEET = "http://localhost:8412"
senha = open(sys.argv[1]).read().strip()
cj = http.cookiejar.CookieJar()
class SemRedirecionar(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k): return None
abre = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))
abre_sem = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj), SemRedirecionar)
def post(op, url, dados, js=False):
    corpo = json.dumps(dados).encode() if js else urllib.parse.urlencode(dados).encode()
    req = urllib.request.Request(url, corpo, {"Content-Type": "application/json" if js else "application/x-www-form-urlencoded"})
    try: return op.open(req)
    except urllib.error.HTTPError as e: return e
r = post(abre, FLEET + "/api/v1/fleet/sso", {"relay_url": "/dashboard"}, js=True)
url_idp = json.load(r)["url"]
print("1 Fleet -> IdP:", url_idp.split("?")[0])
pagina = abre.open(url_idp.replace("http://beta-control-keycloak:8080", "http://localhost:8413")).read().decode()
acao = html.unescape(re.search(r'id="kc-form-login"[^>]*action="([^"]+)"', pagina, re.S).group(1))
for c in cj: c.secure = False  # Keycloak marca o cookie como Secure; o laboratório é http
print("2 formulário de login do Keycloak: ok")
r = post(abre, acao, {"username": "auditor", "password": senha, "credentialId": ""})
resposta = r.read().decode()
if "SAMLResponse" not in resposta: print(re.sub(r"\s+"," ",re.sub(r"<[^>]+>"," ",resposta))[:500]); sys.exit(1)
saml = html.unescape(re.search(r'name="SAMLResponse" value="([^"]+)"', resposta).group(1))
relay = re.search(r'name="RelayState" value="([^"]*)"', resposta)
acs = html.unescape(re.search(r'<form[^>]*action="([^"]+)"', resposta).group(1))
print("3 SAMLResponse recebido, ACS:", acs)
dados = {"SAMLResponse": saml}
if relay: dados["RelayState"] = html.unescape(relay.group(1))
r = post(abre_sem, acs, dados)
corpo = r.read().decode()
tok = re.search(r'name="token" value="([^"]+)"', corpo) or re.search(r'"token"\s*:\s*"([^"]+)"', corpo) or re.search(r'token=([A-Za-z0-9%+/=_-]+)', corpo + str(r.headers))
print("4 callback do Fleet: HTTP", r.status if hasattr(r, "status") else r.code)
if not tok:
    print(corpo[:600]); sys.exit(1)
me = urllib.request.Request(FLEET + "/api/latest/fleet/me", headers={"Authorization": "Bearer " + urllib.parse.unquote(tok.group(1))})
u = json.load(urllib.request.urlopen(me))["user"]
print("5 /me:", u["email"], "papel global:", u["global_role"], "sso:", u["sso_enabled"])
tk = urllib.parse.unquote(tok.group(1))
r = urllib.request.Request(FLEET + "/api/latest/fleet/reports", json.dumps({"name": "beta-poc-escrita", "query": "SELECT 1"}).encode(),
    {"Authorization": "Bearer " + tk, "Content-Type": "application/json"})
try: urllib.request.urlopen(r); print("6 escrita pelo observer: PERMITIDA (falha)"); sys.exit(1)
except urllib.error.HTTPError as e: print("6 escrita pelo observer: HTTP", e.code)
