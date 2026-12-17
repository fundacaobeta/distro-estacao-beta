#!/usr/bin/env python3
"""Decisão 2: força bruta atrás de NAT.
Prova (a) a proteção do Nextcloud continua LIGADA para um IP fora da lista de exceção; (b) a faixa de NAT da lista de
exceção não é travada por uma estação com senha velha; (c) o bloqueio por conta é do Keycloak: a conta com senha velha
é bloqueada, e as outras contas do mesmo IP seguem entrando.
O IP "de fora" é simulado com X-Forwarded-For direto no Nextcloud (o peer, nesta rede Docker, é proxy confiável)."""
import concurrent.futures as cf, html, os, re, sys, time
import requests
requests.packages.urllib3.disable_warnings()
REALM = os.environ["REALM"]; SENHA = os.environ["BETA_LAB_SENHA_USUARIOS"]
KC = "http://beta-workspace-keycloak:8080"
NC = "http://beta-workspace-nextcloud"          # direto, sem o Caddy: dá para escolher o X-Forwarded-For
HOST = {"Host": "nextcloud.teste.beta.test"}
import random
FORA = "203.0.113.%d" % random.randint(1, 254)    # faixa de documentação (RFC 5737): "IP de fora da faixa de NAT". Aleatório: o Nextcloud lembra o IP por 12 h
falhas = 0


def log(ok, nome, det=""):
    global falhas
    falhas += 0 if ok else 1
    print(("OK    " if ok else "FALHA ") + nome + (" | " + str(det)[:300] if det else ""), flush=True)


def token(cliente, usuario, senha=SENHA):
    return requests.post(f"{KC}/realms/{REALM}/protocol/openid-connect/token",
                         data={"grant_type": "password", "client_id": cliente, "username": usuario, "password": senha, "scope": "openid"}, timeout=30)


def senha_de_app(usuario):
    """Login OIDC de navegador (Caddy, https) e senha de aplicativo: o que a estação usa no WebDAV."""
    s = requests.Session(); s.verify = False
    r = s.get("https://nextcloud.teste.beta.test/apps/user_oidc/login/1", timeout=30)
    acao = html.unescape(re.search(r'<form[^>]+id="kc-form-login"[^>]+action="([^"]+)"', r.text).group(1))
    s.post(acao, data={"username": usuario, "password": SENHA, "credentialId": ""}, timeout=60)
    r = s.get("https://nextcloud.teste.beta.test/ocs/v2.php/core/getapppassword?format=json",
              headers={"OCS-APIRequest": "true", "Accept": "application/json"}, timeout=30)
    return r.json()["ocs"]["data"]["apppassword"]


APP = {u: senha_de_app(u) for u in ("ana", "bruno")}


def valida(xff, usuario="bruno"):
    """Requisição legítima: PROPFIND no WebDAV com a senha de aplicativo da estação do usuário."""
    h = dict(HOST, Depth="0")
    if xff:
        h["X-Forwarded-For"] = xff
    return requests.request("PROPFIND", f"{NC}/remote.php/dav/files/{usuario}/", auth=(usuario, APP[usuario]), headers=h, timeout=120).status_code


def ruim(xff):
    """Estação com senha velha: Basic com a senha antiga da carla."""
    h = dict(HOST)
    if xff:
        h["X-Forwarded-For"] = xff
    return requests.request("PROPFIND", f"{NC}/remote.php/dav/files/carla/", auth=("carla", "senha-velha-da-estacao"),
                            headers=dict(h, Depth="0"), timeout=300).status_code


def rajada(xff, n=60):
    t0 = time.time()
    with cf.ThreadPoolExecutor(30) as ex:
        cod = list(ex.map(lambda _: ruim(xff), range(n)))
    return {c: cod.count(c) for c in sorted(set(cod))}, round(time.time() - t0)


# 0. base: as duas formas de requisição legítima funcionam antes da rajada
log(valida(None) == 207 and valida(FORA) == 207, "antes da rajada: requisição válida passa do IP do NAT e do IP de fora")

# 1. IP de fora da lista: a proteção do Nextcloud continua ligada
res, seg = rajada(FORA)
v = valida(FORA)
log(v == 429, "IP fora da faixa de NAT: senha velha em rajada leva a 429 também para requisição válida (proteção ligada)", f"{res} em {seg}s; válida={v}")

# 2. IP na faixa de NAT (lista de exceção): a mesma rajada não trava ninguém
res, seg = rajada(None)
v1, v2 = valida(None), valida(None, "ana")
log(v1 == 207 and v2 == 207, "IP na faixa de NAT: a mesma rajada de senha velha NÃO trava bruno nem ana", f"{res} em {seg}s; bruno={v1}, ana={v2}")

# 3. o bloqueio por conta é do Keycloak
r = requests.post(f"{KC}/realms/master/protocol/openid-connect/token",
                  data={"grant_type": "password", "client_id": "admin-cli", "username": "admin", "password": os.environ["KC_ADMIN_SENHA"]}, timeout=30)
adm = {"Authorization": "Bearer " + r.json()["access_token"]}
uid = requests.get(f"{KC}/admin/realms/{REALM}/users?username=carla&exact=true", headers=adm, timeout=30).json()[0]["id"]
st0 = requests.get(f"{KC}/admin/realms/{REALM}/attack-detection/brute-force/users/{uid}", headers=adm, timeout=30).json()
cods = [token("app-artcraft", "carla", "senha-velha-da-estacao").status_code for _ in range(7)]
st = requests.get(f"{KC}/admin/realms/{REALM}/attack-detection/brute-force/users/{uid}", headers=adm, timeout=30).json()
log(not st0.get("disabled") and st.get("disabled") is True, "Keycloak: a conta carla é bloqueada pelas senhas velhas (brute force detection do realm)", f"antes={st0.get('numFailures')}/{st0.get('disabled')}, depois={st.get('numFailures')}/{st.get('disabled')}, códigos={cods}")
c = token("app-artcraft", "carla")
log(c.status_code in (400, 401) and "access_token" not in c.json(), "Keycloak: com a conta bloqueada nem a senha certa da carla entra", f"{c.status_code} {c.json().get('error_description')}")
log(token("app-artcraft", "ana").status_code == 200 and token("app-artcraft", "bruno").status_code == 200,
    "Keycloak: ana e bruno (mesmo IP) continuam entrando com a conta da carla bloqueada")
log(valida(None) == 207, "Nextcloud: bruno segue acessando o WebDAV do mesmo IP")
# desbloqueio administrativo: o laboratório volta ao estado inicial (a conta tem de poder ser liberada por quem administra)
requests.delete(f"{KC}/admin/realms/{REALM}/attack-detection/brute-force/users/{uid}", headers=adm, timeout=30)
log(token("app-artcraft", "carla").status_code == 200, "Keycloak: a administração libera a conta e a senha certa volta a valer")
sys.exit(1 if falhas else 0)
