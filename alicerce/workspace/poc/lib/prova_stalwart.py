#!/usr/bin/env python3
"""Prova do Stalwart contra o Keycloak. Roda em contêiner na rede beta-workspace-rede.
Autentica com token OIDC do Keycloak (XOAUTH2 no SMTP/IMAP, Bearer em JMAP/CalDAV/CardDAV).
Saída: linhas 'OK|FALHA <teste> <detalhe>'. Código de saída 1 se algo falhar."""
import base64, imaplib, json, os, smtplib, ssl, sys, time, urllib.request, uuid
from email.message import EmailMessage

KC = "http://beta-workspace-keycloak:8080/realms/%s/protocol/openid-connect/token" % os.environ["REALM"]
HOST = "beta-workspace-stalwart"
DOM = os.environ["MAIL_DOMAIN"]
SENHA = os.environ["BETA_LAB_SENHA_USUARIOS"]
EICAR = r"X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*"
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
falhas = 0


def log(ok, nome, det=""):
    global falhas
    falhas += 0 if ok else 1
    print(("OK    " if ok else "FALHA ") + nome + (" | " + str(det)[:300] if det else ""), flush=True)


def token(usuario):
    d = ("grant_type=password&client_id=app-stalwart&scope=openid&username=%s&password=%s" % (usuario, SENHA)).encode()
    return json.load(urllib.request.urlopen(urllib.request.Request(KC, d)))["access_token"]


def http(metodo, url, tok, corpo=None, cab=None):
    r = urllib.request.Request(url, data=corpo, method=metodo, headers={"Authorization": "Bearer " + tok, **(cab or {})})
    try:
        with urllib.request.urlopen(r, context=ctx, timeout=20) as f:
            return f.status, f.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")


def xoauth(user, tok):
    return "user=%s\x01auth=Bearer %s\x01\x01" % (user, tok)


def enviar(de, para, assunto, tok, anexo=None, porta=465):
    m = EmailMessage(); m["From"] = de; m["To"] = para; m["Subject"] = assunto
    m.set_content("Corpo de teste do Workspace.")
    if anexo:
        m.add_attachment(anexo, maintype="application", subtype="octet-stream", filename="teste.com")
    s = smtplib.SMTP_SSL(HOST, porta, timeout=30, context=ctx); s.ehlo()
    try:
        s.auth("XOAUTH2", lambda c=None: xoauth(de, tok), initial_response_ok=True)
        r = s.send_message(m)
        return ("aceita", r)
    except smtplib.SMTPDataError as e:
        return ("recusada", (e.smtp_code, e.smtp_error))
    except smtplib.SMTPResponseException as e:
        return ("erro", (e.smtp_code, e.smtp_error))
    finally:
        try: s.quit()
        except Exception: pass


A, B = "ana@" + DOM, "bruno@" + DOM
ta, tb = token("ana"), token("bruno")
log(True, "token Keycloak ana e bruno", "app-stalwart")

# sem token válido: recusado
st, _ = http("GET", "https://%s/jmap/session" % HOST, "token-invalido")
log(st == 401, "token inválido recusado no JMAP", st)

# JMAP
st, corpo = http("GET", "https://%s/jmap/session" % HOST, ta)
sess = json.loads(corpo) if st == 200 else {}
log(st == 200 and "urn:ietf:params:jmap:mail" in sess.get("capabilities", {}), "JMAP sessão (ana)", st)
log("urn:ietf:params:jmap:calendars" in sess.get("capabilities", {}) and "urn:ietf:params:jmap:contacts" in sess.get("capabilities", {}),
    "JMAP anuncia calendars e contacts")

# SMTP ana -> bruno (submissão 587, XOAUTH2)
assunto = "prova-" + uuid.uuid4().hex[:8]
r = enviar(A, B, assunto, ta)
log(r[0] == "aceita", "SMTP envio ana->bruno (465 TLS implícito, XOAUTH2)", r)
time.sleep(3)

# IMAP bruno lê (993, XOAUTH2)
achou = False
try:
    im = imaplib.IMAP4_SSL(HOST, 993, ssl_context=ctx)
    im.authenticate("XOAUTH2", lambda c: xoauth(B, tb).encode())
    log(True, "IMAP login XOAUTH2 (bruno, 993)")
    im.select("INBOX"); typ, d = im.search(None, "SUBJECT", assunto); achou = bool(d[0].split())
    im.logout()
except Exception as e:
    log(False, "IMAP login XOAUTH2 (bruno, 993)", e)
log(achou, "IMAP recebimento da mensagem de ana", assunto)

# JMAP Email/query de bruno
cab = {"Content-Type": "application/json"}
st, corpo = http("GET", "https://%s/jmap/session" % HOST, tb); sb = json.loads(corpo)
conta = list(sb["primaryAccounts"].values())[0]
req = {"using": ["urn:ietf:params:jmap:core", "urn:ietf:params:jmap:mail"],
       "methodCalls": [["Email/query", {"accountId": conta, "filter": {"subject": assunto}}, "0"]]}
st, corpo = http("POST", sb["apiUrl"].replace("http://", "https://") if sb["apiUrl"].startswith("http://") else sb["apiUrl"], tb, json.dumps(req).encode(), cab)
ids = json.loads(corpo)["methodResponses"][0][1].get("ids", []) if st == 200 else []
log(len(ids) == 1, "JMAP Email/query encontra a mensagem (bruno)", (st, ids))

# SMTP recebimento externo, porta 25 sem autenticação (simula outro servidor entregando)
ass25 = "externo-" + uuid.uuid4().hex[:8]
m = EmailMessage(); m["From"] = "remetente@exemplo.test"; m["To"] = B; m["Subject"] = ass25; m.set_content("entrega pela porta 25")
try:
    s = smtplib.SMTP(HOST, 25, timeout=30); s.ehlo(); s.send_message(m); s.quit(); log(True, "SMTP porta 25 recebe de remetente externo")
except Exception as e:
    log(False, "SMTP porta 25 recebe de remetente externo", e)

# CalDAV
ics = ("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//beta//ws//PT\r\nBEGIN:VEVENT\r\nUID:%s\r\nDTSTAMP:20261217T120000Z\r\n"
       "DTSTART:20261218T130000Z\r\nDTEND:20261218T140000Z\r\nSUMMARY:Reuniao de prova\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n") % uuid.uuid4()
rid = uuid.uuid4().hex[:8]   # nome novo por execução: o Stalwart recusa (403) trocar o UID de um recurso existente
cal = "https://%s/dav/cal/ana%%40%s/default/prova-%s.ics" % (HOST, DOM, rid)
st, _ = http("PUT", cal, ta, ics.encode(), {"Content-Type": "text/calendar"})
log(st in (201, 204), "CalDAV PUT evento (ana)", st)
st, corpo = http("GET", cal, ta)
log(st == 200 and "Reuniao de prova" in corpo, "CalDAV GET evento (ana)", st)
rep = ('<?xml version="1.0"?><C:calendar-query xmlns:D="DAV:" xmlns:C="urn:ietf:params:xml:ns:caldav"><D:prop><D:getetag/></D:prop>'
       '<C:filter><C:comp-filter name="VCALENDAR"><C:comp-filter name="VEVENT"/></C:comp-filter></C:filter></C:calendar-query>')
st, corpo = http("REPORT", "https://%s/dav/cal/ana%%40%s/default/" % (HOST, DOM), ta, rep.encode(), {"Depth": "1", "Content-Type": "application/xml"})
log(st == 207 and "prova-%s.ics" % rid in corpo, "CalDAV REPORT calendar-query acha o evento", st)
st, _ = http("GET", cal, tb)
log(st in (403, 404), "CalDAV isolamento: bruno não lê o calendário de ana", st)

# CardDAV
vc = "BEGIN:VCARD\r\nVERSION:3.0\r\nUID:%s\r\nFN:Contato de Prova\r\nN:Prova;Contato;;;\r\nEMAIL:contato@exemplo.test\r\nEND:VCARD\r\n" % uuid.uuid4()
card = "https://%s/dav/card/ana%%40%s/default/prova-%s.vcf" % (HOST, DOM, rid)
st, _ = http("PUT", card, ta, vc.encode(), {"Content-Type": "text/vcard"})
log(st in (201, 204), "CardDAV PUT contato (ana)", st)
st, corpo = http("GET", card, ta)
log(st == 200 and "Contato de Prova" in corpo, "CardDAV GET contato (ana)", st)

# Antivírus: EICAR por submissão (milter ClamAV no estágio DATA)
r = enviar(A, B, "eicar-" + uuid.uuid4().hex[:6], ta, anexo=EICAR.encode())
log(r[0] == "recusada", "EICAR recusado no SMTP (milter ClamAV)", r)
r = enviar(A, B, "limpo-" + uuid.uuid4().hex[:6], ta, anexo=b"conteudo inofensivo " * 50)
log(r[0] == "aceita", "anexo limpo aceito (controle)", r)
# EICAR entregue por outro servidor (porta 25)
m = EmailMessage(); m["From"] = "atacante@exemplo.test"; m["To"] = B; m["Subject"] = "eicar-externo"; m.set_content("x")
m.add_attachment(EICAR.encode(), maintype="application", subtype="octet-stream", filename="teste.com")
try:
    s = smtplib.SMTP(HOST, 25, timeout=30); s.ehlo(); s.send_message(m); s.quit(); log(False, "EICAR recusado na porta 25", "aceito")
except smtplib.SMTPDataError as e:
    log(True, "EICAR recusado na porta 25 (entrada externa)", (e.smtp_code, e.smtp_error))
except Exception as e:
    log(False, "EICAR recusado na porta 25", e)
time.sleep(2)
im = imaplib.IMAP4_SSL(HOST, 993, ssl_context=ctx); im.authenticate("XOAUTH2", lambda c: xoauth(B, tb).encode()); im.select("INBOX")
typ, d = im.search(None, "SUBJECT", "eicar"); log(not d[0].split(), "nenhuma mensagem EICAR chegou à caixa de bruno", d)
im.logout()
sys.exit(1 if falhas else 0)
