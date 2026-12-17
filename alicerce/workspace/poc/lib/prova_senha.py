"""Achado: login por senha (IMAP LOGIN, Basic no CalDAV) com diretório OIDC."""
import imaplib, os, ssl, urllib.request, base64
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
u = "ana@" + os.environ["MAIL_DOMAIN"]; s = os.environ["BETA_LAB_SENHA_USUARIOS"]
try:
    im = imaplib.IMAP4_SSL("beta-workspace-stalwart", 993, ssl_context=ctx); im.login(u, s); print("IMAP LOGIN com senha do Keycloak: ACEITO")
except Exception as e:
    print("IMAP LOGIN com senha do Keycloak: RECUSADO", e)
r = urllib.request.Request("https://beta-workspace-stalwart/jmap/session", headers={"Authorization": "Basic " + base64.b64encode(f"{u}:{s}".encode()).decode()})
try:
    print("JMAP Basic com senha do Keycloak:", urllib.request.urlopen(r, context=ctx).status)
except Exception as e:
    print("JMAP Basic com senha do Keycloak:", e)
