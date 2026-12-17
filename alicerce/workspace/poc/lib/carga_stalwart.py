"""Carga sintética pequena no Stalwart: N mensagens de ~20 KB inseridas por IMAP APPEND (XOAUTH2) na caixa de bruno,
mais leituras JMAP Email/query. Não é o teste de 500 caixas (CA10). O SMTP não serve para carga aqui porque o limite
de taxa padrão do Stalwart (mensagens por sessão e por destinatário) barra o envio em rajada."""
import imaplib, json, os, ssl, sys, time, urllib.request, email.utils
N = int(sys.argv[1]) if len(sys.argv) > 1 else 500
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
KC = "http://beta-workspace-keycloak:8080/realms/%s/protocol/openid-connect/token" % os.environ["REALM"]
d = ("grant_type=password&client_id=app-stalwart&scope=openid&username=bruno&password=%s" % os.environ["BETA_LAB_SENHA_USUARIOS"]).encode()
tok = json.load(urllib.request.urlopen(urllib.request.Request(KC, d)))["access_token"]
u = "bruno@" + os.environ["MAIL_DOMAIN"]
im = imaplib.IMAP4_SSL("beta-workspace-stalwart", 993, ssl_context=ctx)
im.authenticate("XOAUTH2", lambda c: ("user=%s\x01auth=Bearer %s\x01\x01" % (u, tok)).encode())
corpo = ("linha de texto do corpo da mensagem de carga. " * 440)[:20000]
t0 = time.time()
n_ok = 0
for i in range(N):
    msg = ("From: carga%d@exemplo.test\r\nTo: %s\r\nSubject: carga %d\r\nDate: %s\r\nMessage-ID: <carga%d@ws>\r\n\r\n%s\r\n"
           % (i % 20, u, i, email.utils.formatdate(), i, corpo)).encode()
    try:
        im.append("INBOX", None, None, msg); n_ok += 1
    except Exception as e:   # com N alto o servidor derrubou a conexão em ~2 mil: limite padrão não identificado
        print("interrompido em", i, type(e).__name__); break
dt = time.time() - t0
N = n_ok
im = imaplib.IMAP4_SSL("beta-workspace-stalwart", 993, ssl_context=ctx)
im.authenticate("XOAUTH2", lambda c: ("user=%s\x01auth=Bearer %s\x01\x01" % (u, tok)).encode())
im.select("INBOX"); typ, dat = im.search(None, "ALL")
print("inseridas %d mensagens de 20 KB em %.1f s (%.0f msg/s); INBOX tem %d" % (N, dt, N / dt, len(dat[0].split())))
t0 = time.time(); typ, dat = im.search(None, "TEXT", "inexistente"); print("busca de texto em %.2f s" % (time.time() - t0))
im.logout()
