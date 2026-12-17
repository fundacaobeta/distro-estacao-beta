#!/usr/bin/env python3
"""Cliente mínimo (só stdlib) da API do Dokploy do laboratório.

Uso:
  dok.py init                      cria admin, verifica senha e grava a chave de API em $BETA_DOKPLOY_ESTADO
  dok.py q <procedimento> [json]   consulta (GET tRPC)       ex.: dok.py q project.all
  dok.py m <procedimento> [json]   mutação (POST tRPC)       ex.: dok.py m project.create '{"name":"x"}'

O estado (senha do admin e chave) vai para $BETA_DOKPLOY_ESTADO (padrão /tmp/beta-dokploy/estado), fora do repositório.
A senha é gerada na hora. Nada de segredo vai para o repositório.
"""
import http.cookiejar
import json
import os
import secrets
import sys
import urllib.error
import urllib.request

BASE = os.environ.get("BETA_DOKPLOY_URL", "http://127.0.0.1:13000")
ESTADO = os.environ.get("BETA_DOKPLOY_ESTADO", "/tmp/beta-dokploy/estado")
EMAIL = "lab@beta.local"


def _abrir(req, jar=None):
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(jar)) if jar is not None else urllib.request.build_opener()
    try:
        with op.open(req, timeout=120) as r:
            return r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()


def _post(path, corpo, jar=None, extra=None):
    h = {"content-type": "application/json", "origin": BASE}
    h.update(extra or {})
    return _abrir(urllib.request.Request(BASE + path, json.dumps(corpo).encode(), h, method="POST"), jar)


def init():
    os.makedirs(ESTADO, mode=0o700, exist_ok=True)
    pw_file = os.path.join(ESTADO, "admin.pw")
    if os.path.exists(os.path.join(ESTADO, "api.key")):
        print("já inicializado")
        return
    pw = open(pw_file).read().strip() if os.path.exists(pw_file) else "A" + secrets.token_hex(10) + "b#9"
    with open(pw_file, "w") as f:
        f.write(pw)
    os.chmod(pw_file, 0o600)
    jar = http.cookiejar.CookieJar()
    st, b = _post("/api/auth/sign-up/email", {"email": EMAIL, "password": pw, "name": "Lab", "lastName": "Beta"}, jar)
    if st >= 400:
        st, b = _post("/api/auth/sign-in/email", {"email": EMAIL, "password": pw}, jar)
    assert st < 400, (st, b[:200])
    st, b = _post("/api/trpc/sensitiveAction.verifyPassword", {"json": {"password": pw}}, jar)
    assert st < 400, (st, b[:200])
    st, b = _abrir(urllib.request.Request(BASE + "/api/trpc/user.get", headers={"origin": BASE}), jar)
    org = json.loads(b)["result"]["data"]["json"]["organizationId"]
    st, b = _post("/api/trpc/user.createApiKey", {"json": {"name": "lab", "rateLimitEnabled": False, "metadata": {"organizationId": org}}}, jar)
    assert st < 400, (st, b[:300])
    chave = json.loads(b)["result"]["data"]["json"]["key"]
    p = os.path.join(ESTADO, "api.key")
    with open(p, "w") as f:
        f.write(chave)
    os.chmod(p, 0o600)
    print("ok: admin e chave de API criados em", ESTADO)


def chamar(tipo, proc, arg):
    chave = open(os.path.join(ESTADO, "api.key")).read().strip()
    h = {"x-api-key": chave, "content-type": "application/json"}
    entrada = json.loads(arg) if arg else None
    if tipo == "q":
        url = BASE + "/api/trpc/" + proc
        if entrada is not None:
            from urllib.parse import quote
            url += "?input=" + quote(json.dumps({"json": entrada}))
        st, b = _abrir(urllib.request.Request(url, headers=h))
    else:
        corpo = {"json": entrada} if entrada is not None else {"json": None}
        st, b = _abrir(urllib.request.Request(BASE + "/api/trpc/" + proc, json.dumps(corpo).encode(), h, method="POST"))
    try:
        d = json.loads(b)
        out = d["result"]["data"]["json"] if "result" in d else d
    except Exception:
        out = b
    print(json.dumps(out, indent=1, ensure_ascii=False) if not isinstance(out, str) else out)
    return 0 if st < 400 else 1


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "init":
        init()
    elif len(sys.argv) >= 3 and sys.argv[1] in ("q", "m"):
        sys.exit(chamar(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None))
    else:
        print(__doc__)
        sys.exit(2)
