#!/usr/bin/env python3
"""Prova do login do Jitsi (decisão 3): o navegador passa pelo Keycloak antes da sala, por um adaptador OIDC que assina o JWT
da sala pedida. XMPP sobre WebSocket com o token, como o navegador faz. Casos: (1) sem login não entra; (2) com login entra;
(3) usuário de fora do grupo não cria sala; (4) o token de uma sala não abre outra. Não prova áudio nem vídeo."""
import asyncio, base64, hashlib, hmac, html, json, os, re, ssl, sys, uuid, urllib.parse
import time
import requests, websockets
requests.packages.urllib3.disable_warnings()
REALM = os.environ["REALM"]; SENHA = os.environ["BETA_LAB_SENHA_USUARIOS"]
WS = "wss://jitsi.teste.beta.test/xmpp-websocket"
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
falhas = 0


def log(ok, nome, det=""):
    global falhas
    falhas += 0 if ok else 1
    print(("OK    " if ok else "FALHA ") + nome + (" | " + str(det)[:300] if det else ""), flush=True)


def token(cliente, usuario="ana"):
    r = requests.post(f"http://beta-workspace-keycloak:8080/realms/{REALM}/protocol/openid-connect/token",
                      data={"grant_type": "password", "client_id": cliente, "username": usuario, "password": SENHA, "scope": "openid"}, timeout=30)
    return r.json()["access_token"]


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def jwt_hs256(claims, segredo, alg="HS256"):
    """JWT de teste: assinado com `segredo` (errado, de propósito) ou sem assinatura (alg none)."""
    h = b64(json.dumps({"typ": "JWT", "alg": alg}).encode()) + "." + b64(json.dumps(claims).encode())
    sig = b"" if alg == "none" else hmac.new(segredo.encode(), h.encode(), hashlib.sha256).digest()
    return h + "." + b64(sig)


def claims_de(tok):
    p = tok.split(".")[1]; p += "=" * (-len(p) % 4)
    return json.loads(base64.urlsafe_b64decode(p))


def entrar_pelo_navegador(sala, usuario):
    """O que o navegador faz: lê o tokenAuthUrl do config.js do Jitsi, vai ao adaptador, que manda ao Keycloak (formulário),
    volta ao adaptador e é devolvido à sala com o JWT no fragmento da URL. Devolve (jwt|None, resumo, texto da última página)."""
    s = requests.Session(); s.verify = False
    cfg = s.get("https://jitsi.teste.beta.test/config.js", timeout=30).text
    m = re.search(r"config\.tokenAuthUrl = '([^']+)'", cfg)
    if not m:
        return None, "config.js sem tokenAuthUrl", ""
    estado = urllib.parse.quote(json.dumps({"room": sala, "roomSafe": sala}))
    r = s.get(m.group(1).replace("{state}", estado), timeout=30)       # adaptador -> Keycloak
    if "beta-workspace-keycloak" not in r.url:
        return None, "não foi levado ao Keycloak: " + r.url[:120], r.text[:200]
    f = re.search(r'<form[^>]+id="kc-form-login"[^>]+action="([^"]+)"', r.text)
    r = s.post(html.unescape(f.group(1)), data={"username": usuario, "password": SENHA, "credentialId": ""}, allow_redirects=True, timeout=60)
    for h in [*r.history, r]:                                           # o fragmento só aparece no Location do redirect
        loc = h.headers.get("Location", "")
        if "#" in loc and "jwt=" in loc.split("#", 1)[1]:
            frag = urllib.parse.parse_qs(loc.split("#", 1)[1])
            return json.loads(frag["jwt"][0]), "ok -> " + loc.split("#")[0], r.text
    return None, f"sem jwt (parou em {r.url.split('?')[0]}, HTTP {r.status_code})", re.sub(r"\s+", " ", re.sub("<[^>]+>", " ", r.text))


async def ler_ate(w, padrao, tempo=25, acum=None):
    """Lê quadros até um casar com o padrão regex; devolve o quadro."""
    fim = asyncio.get_event_loop().time() + tempo
    while True:
        r = await asyncio.wait_for(w.recv(), max(0.1, fim - asyncio.get_event_loop().time()))
        if acum is not None:
            acum.append(r)
        if re.search(padrao, r):
            return r


async def sessao(sala, tok, nick="usuario", entrar=False, esperar_jingle=False):
    """Autentica; pede a conferência ao Jicofo; opcionalmente entra no MUC e espera o session-initiate (JVB alocado)."""
    url = WS + "?room=" + sala + ("&token=" + tok if tok else "")
    async with websockets.connect(url, subprotocols=["xmpp"], ssl=ctx, open_timeout=20) as w:
        open_ = '<open xmlns="urn:ietf:params:xml:ns:xmpp-framing" to="meet.jitsi" version="1.0"/>'
        await w.send(open_); await asyncio.wait_for(w.recv(), 10); await asyncio.wait_for(w.recv(), 10)   # <open/> e <features/>
        await w.send('<auth xmlns="urn:ietf:params:xml:ns:xmpp-sasl" mechanism="ANONYMOUS"/>')
        r = await asyncio.wait_for(w.recv(), 10)
        if "<success" not in r:
            return False, re.sub(r"\s+", " ", r)[:200], None, None
        await w.send(open_); await asyncio.wait_for(w.recv(), 10); await asyncio.wait_for(w.recv(), 10)
        await w.send('<iq type="set" id="b1" xmlns="jabber:client"><bind xmlns="urn:ietf:params:xml:ns:xmpp-bind"/></iq>')
        r = await asyncio.wait_for(w.recv(), 10)
        jid = re.search(r"<jid>([^<]+)</jid>", r)
        jid = jid.group(1) if jid else None
        req = ('<iq to="focus.meet.jitsi" type="set" id="c1" xmlns="jabber:client"><conference xmlns="http://jitsi.org/protocol/focus" '
               'machine-uid="%s" room="%s@muc.meet.jitsi"><property name="authentication" value="true"/></conference></iq>' % (uuid.uuid4().hex, sala))
        await w.send(req)
        resp = await ler_ate(w, r"id=.c1.", 20)
        entrou, detalhe = None, ""
        if entrar:
            await w.send('<presence to="%s@muc.meet.jitsi/%s" xmlns="jabber:client"><x xmlns="http://jabber.org/protocol/muc"/>'
                         '<nick xmlns="http://jabber.org/protocol/nick">%s</nick></presence>' % (sala, nick, nick))
            try:   # presença própria do MUC (status 110): a pessoa entrou. Ou presença de erro: o MUC recusou
                q = await ler_ate(w, r"status code=.110.|<presence[^>]*type=.error.", 15)
                entrou = q if "110" in q else None
                detalhe = re.sub(r"\s+", " ", q)[:200]
            except asyncio.TimeoutError:
                detalhe = "sem resposta do MUC"
        return True, jid, resp, entrou, detalhe


async def main():
    sala = "sala-" + uuid.uuid4().hex[:6]; outra = "sala-" + uuid.uuid4().hex[:6]
    print("== salas", sala, outra)
    SEG = os.environ["JITSI_APP_SECRET"]
    # --- 1. sem login não entra
    ok, det, *_ = await sessao(sala, None)
    log(not ok, "1. sem token: autenticação recusada", det)
    ok, det, *_ = await sessao(sala, token("app-artcraft"))
    log(not ok, "1. token RS256 do Keycloak (o caminho antigo, room=*) já não vale: recusado", det)
    agora = int(time.time())
    base = {"aud": "beta-jitsi", "iss": "beta-jitsi", "sub": "jitsi.teste.beta.test", "room": sala, "exp": agora + 600, "context": {"user": {"name": "x"}}}
    ok, det, *_ = await sessao(sala, jwt_hs256(base, "segredo-errado"))
    log(not ok, "1. JWT HS256 assinado com outro segredo: recusado", det)
    ok, det, *_ = await sessao(sala, jwt_hs256(base, "", "none"))
    log(not ok, "1. JWT sem assinatura (alg none): recusado", det)
    # --- navegador: a página do Jitsi manda para o Keycloak
    jwt_a, resumo, _ = entrar_pelo_navegador(sala, "ana")
    log(bool(jwt_a), "2. navegador: Jitsi -> adaptador -> formulário do Keycloak -> volta à sala com o JWT (ana)", resumo)
    if not jwt_a:
        sys.exit(1)
    c = claims_de(jwt_a)
    log(c.get("room") == sala and c.get("room") != "*" and c.get("aud") == c.get("iss") == "beta-jitsi",
        "2. o JWT é da sala pedida (room=<sala>, nunca *), com aud=iss=beta-jitsi", {k: c.get(k) for k in ("room", "aud", "iss", "sub", "exp")})
    # --- 2. com login entra
    ok, jid, resp, *_ = await sessao(sala, jwt_a)
    log(ok, "2. com o JWT do adaptador o Prosody autentica ana", jid)
    log(bool(resp) and "ready='true'" in resp.replace('"', "'"), "2. o Jicofo aceita a sala (conference-request ready=true)", re.sub(r"\s+", " ", resp or "")[:160])
    ok, jid, resp, ent, _ = await sessao(sala, jwt_a, "ana", True)
    log(ok and bool(ent), "2. ana cria e entra na sala (MUC, presença própria status 110)", "ok" if ent else "sem presença")
    # --- 3. fora do grupo não cria sala
    jwt_b, resumo, texto = entrar_pelo_navegador("sala-b-" + uuid.uuid4().hex[:6], "bruno")
    log(jwt_b is None and "Sem permissão" in texto, "3. bruno (fora do grupo beta-gestor): o Keycloak nega e nenhum JWT é emitido", resumo + " | " + texto[:100])
    ok, det, *_ = await sessao(sala, None, "bruno")
    log(not ok, "3. bruno sem JWT também não entra na sala da ana", det)
    # --- 4. o token de uma sala não abre outra
    ok, _j, _r, ent, det = await sessao(outra, jwt_a, "ana", True)
    log(not ent, "4. o JWT da sala A não deixa entrar na sala B (o MUC recusa)", det)
    jwt_o, resumo, _ = entrar_pelo_navegador(outra, "ana")
    ok, jid, resp, ent, _ = await sessao(outra, jwt_o, "ana", True)
    log(bool(jwt_o) and claims_de(jwt_o)["room"] == outra and ok and bool(ent), "4. ana pede a sala B e recebe outro JWT, só da sala B, que entra", resumo)
    ok, _j, _r, ent, det = await sessao(sala, jwt_o, "ana", True)
    log(not ent, "4. e o JWT da sala B não deixa entrar na sala A", det)

asyncio.run(main())
# 6) página e configuração do front-end
h = requests.get("https://jitsi.teste.beta.test/", verify=False, timeout=20)
log(h.status_code == 200 and "jitsi" in h.text.lower(), "Jitsi web responde por HTTPS (via proxy)", h.status_code)
c = requests.get("https://jitsi.teste.beta.test/config.js", verify=False, timeout=20).text
log("websocket" in c and "beta-workspace" not in c, "config.js aponta para xmpp-websocket", re.findall(r"websocket: '[^']+'", c)[:1])
log("tokenAuthUrl = 'https://jitsi.teste.beta.test/oidc/auth?state={state}'" in c, "config.js tem o tokenAuthUrl do adaptador", re.findall(r"tokenAuthUrl = '[^']+'", c))
sys.exit(1 if falhas else 0)
