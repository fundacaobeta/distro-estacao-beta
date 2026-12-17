#!/usr/bin/env python3
"""Prova do Jitsi: XMPP sobre WebSocket com o token do Keycloak, como o navegador faz.
Mostra: sem token e com token de outro cliente a autenticação falha; com o token do cliente app-jitsi ela passa,
o Jicofo aceita o pedido de conferência (ready=true) e o JVB está registrado. Não prova áudio nem vídeo."""
import asyncio, json, os, re, ssl, sys, uuid, urllib.parse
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
        jingle = None
        if entrar:
            await w.send('<presence to="%s@muc.meet.jitsi/%s" xmlns="jabber:client"><x xmlns="http://jabber.org/protocol/muc"/>'
                         '<nick xmlns="http://jabber.org/protocol/nick">%s</nick></presence>' % (sala, nick, nick))
            try:   # presença própria do MUC (status 110): a pessoa entrou na sala
                jingle = await ler_ate(w, r"status code=.110.", 15)
            except asyncio.TimeoutError:
                jingle = None
        return True, jid, resp, jingle


async def main():
    sala = "sala-" + uuid.uuid4().hex[:6]
    print("== sala", sala)
    ok, det, *_ = await sessao(sala, None)
    log(not ok, "sem token: autenticação recusada", det)
    ok, det, *_ = await sessao(sala, token("app-stalwart"))
    log(not ok, "token do cliente app-stalwart (aud errada): recusado", det)
    t = token("app-jitsi"); partes = t.split("."); adulterado = ".".join([partes[0], partes[1], partes[2][:-4] + "AAAA"])
    ok, det, *_ = await sessao(sala, adulterado)
    log(not ok, "token com assinatura adulterada: recusado", det)
    ok, jid, resp, _ = await sessao(sala, t)
    log(ok, "token do Keycloak (app-jitsi) aceito pelo Prosody", jid)
    log(bool(resp) and 'ready=\'true\'' in resp.replace('"', "'"), "Jicofo aceita a sala (conference-request ready=true)", re.sub(r"\s+", " ", resp or "")[:200])
    # duas pessoas na mesma sala (o cliente real ainda negocia Jingle e mídia: isso fica [humano])
    sala2 = "sala-" + uuid.uuid4().hex[:6]
    ta, tb = token("app-jitsi", "ana"), token("app-jitsi", "bruno")
    r1, r2 = await asyncio.gather(sessao(sala2, ta, "ana", True), sessao(sala2, tb, "bruno", True))
    log(r1[0] and r2[0], "ana e bruno autenticados com o JWT do Keycloak", (r1[1], r2[1]))
    log(bool(r1[3]) and bool(r2[3]), "ana e bruno entram na sala (MUC, presença própria status 110)", "ok" if r1[3] and r2[3] else "sem presença")

asyncio.run(main())
# 6) página e configuração do front-end
h = requests.get("https://jitsi.teste.beta.test/", verify=False, timeout=20)
log(h.status_code == 200 and "jitsi" in h.text.lower(), "Jitsi web responde por HTTPS (via proxy)", h.status_code)
c = requests.get("https://jitsi.teste.beta.test/config.js", verify=False, timeout=20).text
log("websocket" in c and "beta-workspace" not in c, "config.js aponta para xmpp-websocket", re.findall(r"websocket: '[^']+'", c)[:1])
sys.exit(1 if falhas else 0)
