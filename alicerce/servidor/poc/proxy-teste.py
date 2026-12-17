#!/usr/bin/env python3
"""Prova do oauth2-proxy na frente do painel. Roda DENTRO da rede do dind (python:3-alpine), via proxy-testar.sh.
Uso: python proxy-teste.py URL_PROXY USUARIO_TI SENHA_TI USUARIO_FORA SENHA_FORA ADMIN_EMAIL ADMIN_SENHA
Imprime linhas "RESULTADO <nome> ok|FALHA ...". Código de saída 1 se alguma falhar.
"""
import http.cookiejar, json, re, sys, urllib.error, urllib.parse, urllib.request

PROXY, U_OK, P_OK, U_FORA, P_FORA, ADM, ADM_PW = sys.argv[1:8]
falhas = 0


class SemRedirecionar(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *a, **k):
        return None


def cliente(seguir):
    jar = http.cookiejar.CookieJar()
    hs = [urllib.request.HTTPCookieProcessor(jar)] + ([] if seguir else [SemRedirecionar()])
    return urllib.request.build_opener(*hs), jar


def chamar(op, url, dados=None, cab=None):
    r = urllib.request.Request(url, dados, cab or {})
    try:
        with op.open(r, timeout=60) as x:
            return x.status, x.geturl(), x.read().decode(errors="replace"), x.headers
    except urllib.error.HTTPError as e:
        return e.code, url, e.read().decode(errors="replace"), e.headers


def res(nome, ok, detalhe=""):
    global falhas
    falhas += 0 if ok else 1
    print("RESULTADO", nome, "ok" if ok else "FALHA", detalhe)


def entrar(usuario, senha):
    """Fluxo completo de código com PKCE. Devolve (cliente, status final, url final, corpo)."""
    op, jar = cliente(True)
    st, u, b, _ = chamar(op, PROXY + "/")
    m = re.search(r'action="([^"]+)"', b)
    if not m:
        return op, st, u, b
    act = m.group(1).replace("&amp;", "&")
    st, u, b, _ = chamar(op, act, urllib.parse.urlencode({"username": usuario, "password": senha}).encode(),
                         {"content-type": "application/x-www-form-urlencoded"})
    return op, st, u, b


# 1. Sem sessão: redireciona ao Keycloak e nunca devolve o painel.
op, _ = cliente(False)
st, _, b, h = chamar(op, PROXY + "/")
loc = h.get("Location", "")
if st == 302 and loc.startswith("/oauth2/start"):
    st, _, b, h = chamar(op, PROXY + loc)
    loc = h.get("Location", "")
q = urllib.parse.parse_qs(urllib.parse.urlparse(loc).query)
res("sem-sessao-redireciona-ao-keycloak", st == 302 and "/realms/beta/protocol/openid-connect/auth" in loc and "Dokploy" not in b,
    f"status={st} destino={loc.split('?')[0]}")
res("pkce-s256-no-pedido", q.get("code_challenge_method") == ["S256"] and bool(q.get("code_challenge")),
    f"code_challenge_method={q.get('code_challenge_method')}")
for caminho in ("/api/auth/get-session", "/api/trpc/user.get", "/dashboard/projects"):
    st, _, b, h = chamar(op, PROXY + caminho, cab={"Accept": "application/json"})
    res("sem-sessao-" + caminho, st in (302, 401, 403) and "Dokploy" not in b, f"status={st}")

# 2. Usuário do grupo beta-ti: o painel abre.
op, st, u, b = entrar(U_OK, P_OK)
res("beta-ti-painel-abre", st == 200 and u.startswith(PROXY) and "Dokploy" in b, f"status={st} url={u.split('?')[0]}")
st, _, b, _ = chamar(op, PROXY + "/api/auth/get-session")
res("beta-ti-sessao-do-proxy-chega-ao-dokploy", st == 200, f"status={st}")
st, _, b, _ = chamar(op, PROXY + "/oauth2/userinfo")
try:
    info = json.loads(b)
except ValueError:
    info = {}
res("beta-ti-userinfo-tem-grupo", "beta-ti" in (info.get("groups") or []), f"email={info.get('email')} groups={info.get('groups')}")

# 3. Login próprio do Dokploy por trás do proxy (a TI mantém essa conta; ver ESTUDO §5.3).
corpo = json.dumps({"email": ADM, "password": ADM_PW}).encode()
st, _, b, _ = chamar(op, PROXY + "/api/auth/sign-in/email", corpo, {"content-type": "application/json", "origin": PROXY})
res("login-local-do-dokploy-por-tras-do-proxy", st == 200 and ("token" in b or "user" in b), f"status={st}")

# 4. Usuário fora do grupo: autenticou no Keycloak e o proxy recusa.
op, st, u, b = entrar(U_FORA, P_FORA)
res("fora-do-grupo-recebe-403", st == 403 and "Dokploy" not in b, f"status={st}")
st, _, b, _ = chamar(op, PROXY + "/api/auth/get-session", cab={"Accept": "application/json"})
res("fora-do-grupo-sem-acesso-a-api", st in (401, 403) and '"user"' not in b, f"status={st}")

sys.exit(1 if falhas else 0)
