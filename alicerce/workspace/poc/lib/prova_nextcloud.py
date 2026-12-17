#!/usr/bin/env python3
"""Prova do Nextcloud: login OIDC no Keycloak (fluxo de navegador simulado), WebDAV, CalDAV, CardDAV e antivírus.
Roda em contêiner na rede beta-workspace-rede. Saída 'OK|FALHA'."""
import html, json, os, re, sys, uuid
import requests
requests.packages.urllib3.disable_warnings()
V = dict(verify=False)

NC = "https://nextcloud.teste.beta.test"
REALM = os.environ["REALM"]; SENHA = os.environ["BETA_LAB_SENHA_USUARIOS"]
EICAR = r"X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*"
falhas = 0


def log(ok, nome, det=""):
    global falhas
    falhas += 0 if ok else 1
    print(("OK    " if ok else "FALHA ") + nome + (" | " + str(det)[:300] if det else ""), flush=True)


# 1. Login OIDC: Nextcloud -> Keycloak (formulário) -> Nextcloud
s = requests.Session(); s.verify = False; requests.packages.urllib3.disable_warnings()
r = s.get(NC + "/apps/user_oidc/login/1", allow_redirects=True, timeout=30)
log("beta-workspace-keycloak" in r.url, "redirecionado ao Keycloak", r.url.split("?")[0])
m = re.search(r'<form[^>]+id="kc-form-login"[^>]+action="([^"]+)"', r.text) or re.search(r'action="([^"]+login-actions[^"]+)"', r.text)
if not m:
    log(False, "formulário de login do Keycloak", r.text[:200]); sys.exit(1)
r = s.post(html.unescape(m.group(1)), data={"username": "ana", "password": SENHA, "credentialId": ""}, allow_redirects=True, timeout=60)
log(r.url.startswith(NC), "volta ao Nextcloud após login", r.url.split("?")[0])
h = {"OCS-APIRequest": "true", "Accept": "application/json"}
u = s.get(NC + "/ocs/v2.php/cloud/user?format=json", headers=h, timeout=30)
d = u.json()["ocs"]["data"] if u.status_code == 200 else {}
log(d.get("id") == "ana" and d.get("email") == "ana@teste.beta.test", "sessão do Nextcloud é o usuário ana do Keycloak", d.get("id"))

# 2. Senha de aplicativo (é o que clientes de arquivos e o ArtCraft usam por WebDAV)
r = s.get(NC + "/ocs/v2.php/core/getapppassword?format=json", headers=h, timeout=30)
ap = r.json()["ocs"]["data"]["apppassword"] if r.status_code == 200 else None
log(bool(ap), "senha de aplicativo emitida para ana", r.status_code)
au = ("ana", ap)
D = NC + "/remote.php/dav"

# 3. WebDAV: enviar e ler
nome = "prova-%s.txt" % uuid.uuid4().hex[:6]; conteudo = "conteudo de prova do Workspace\n" * 20
r = requests.put(f"{D}/files/ana/{nome}", data=conteudo.encode(), auth=au, timeout=30, **V)
log(r.status_code in (201, 204), "WebDAV PUT arquivo", r.status_code)
r = requests.get(f"{D}/files/ana/{nome}", auth=au, timeout=30, **V)
log(r.status_code == 200 and r.text == conteudo, "WebDAV GET devolve o mesmo conteúdo", r.status_code)
r = requests.request("PROPFIND", f"{D}/files/ana/", auth=au, headers={"Depth": "1"}, timeout=30, **V)
log(r.status_code == 207 and nome in r.text, "WebDAV PROPFIND lista o arquivo", r.status_code)
r = requests.put(f"{D}/files/ana/prova.odt", data=b"PK\x03\x04 conteudo aberto de exemplo " * 40, auth=au, timeout=30, **V)
log(r.status_code in (201, 204), "WebDAV PUT de arquivo em formato aberto (.odt, o que o ArtCraft abre)", r.status_code)

# 4. Bearer do Keycloak direto no WebDAV (ArtCraft com token OIDC)
tk = requests.post(f"http://beta-workspace-keycloak:8080/realms/{REALM}/protocol/openid-connect/token",
                   data={"grant_type": "password", "client_id": "app-artcraft", "username": "bruno", "password": SENHA, "scope": "openid"}, timeout=30).json()["access_token"]
r = requests.request("PROPFIND", f"{D}/files/bruno/", headers={"Authorization": "Bearer " + tk, "Depth": "0"}, timeout=30, **V)
log(r.status_code == 207, "WebDAV com Bearer do Keycloak (bruno, provisionado no primeiro acesso)", r.status_code)

# 5. CalDAV e CardDAV
ics = ("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//beta//ws//PT\r\nBEGIN:VEVENT\r\nUID:%s\r\nDTSTAMP:20261217T120000Z\r\n"
       "DTSTART:20261218T130000Z\r\nDTEND:20261218T140000Z\r\nSUMMARY:Reuniao Nextcloud\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n") % uuid.uuid4()
r = requests.put(f"{D}/calendars/ana/personal/prova.ics", data=ics.encode(), auth=au, headers={"Content-Type": "text/calendar"}, timeout=30, **V)
log(r.status_code in (201, 204), "CalDAV PUT evento", r.status_code)
r = requests.get(f"{D}/calendars/ana/personal/prova.ics", auth=au, timeout=30, **V)
log(r.status_code == 200 and "Reuniao Nextcloud" in r.text, "CalDAV GET evento", r.status_code)
vc = "BEGIN:VCARD\r\nVERSION:3.0\r\nUID:%s\r\nFN:Contato Nextcloud\r\nN:Nextcloud;Contato;;;\r\nEND:VCARD\r\n" % uuid.uuid4()
r = requests.put(f"{D}/addressbooks/users/ana/contacts/prova.vcf", data=vc.encode(), auth=au, headers={"Content-Type": "text/vcard"}, timeout=30, **V)
log(r.status_code in (201, 204), "CardDAV PUT contato", r.status_code)
r = requests.get(f"{D}/addressbooks/users/ana/contacts/prova.vcf", auth=au, timeout=30, **V)
log(r.status_code == 200 and "Contato Nextcloud" in r.text, "CardDAV GET contato", r.status_code)

# 6. Antivírus: EICAR recusado, arquivo limpo aceito
r = requests.put(f"{D}/files/ana/eicar-{uuid.uuid4().hex[:4]}.txt", data=EICAR.encode(), auth=au, timeout=60, **V)
log(r.status_code >= 400 and "irus" in r.text, "EICAR recusado no upload (files_antivirus + ClamAV)", (r.status_code, re.sub(r"\s+", " ", re.sub("<[^>]+>", " ", r.text))[:160]))
r = requests.put(f"{D}/files/ana/limpo.txt", data=b"limpo", auth=au, timeout=30, **V)
log(r.status_code in (201, 204), "arquivo limpo aceito (controle)", r.status_code)

# 7. Nextcloud Talk: conversa de grupo, mensagem e leitura (chat; a chamada com mídia fica [humano])
oh = {"OCS-APIRequest": "true", "Accept": "application/json"}
r = requests.post(NC + "/ocs/v2.php/apps/spreed/api/v4/room", auth=au, headers=oh, data={"roomType": 2, "roomName": "Sala de prova"}, timeout=30, **V)
tk = r.json()["ocs"]["data"]["token"] if r.status_code in (200, 201) else None
log(bool(tk), "Talk: conversa criada", r.status_code)
if tk:
    msg = "ola do Talk " + uuid.uuid4().hex[:6]
    r = requests.post(NC + "/ocs/v2.php/apps/spreed/api/v1/chat/" + tk, auth=au, headers=oh, data={"message": msg}, timeout=30, **V)
    log(r.status_code in (200, 201), "Talk: mensagem enviada", r.status_code)
    r = requests.get(NC + "/ocs/v2.php/apps/spreed/api/v1/chat/" + tk, auth=au, headers=oh, params={"lookIntoFuture": 0, "limit": 20}, timeout=30, **V)
    log(r.status_code == 200 and msg in r.text, "Talk: mensagem lida de volta", r.status_code)
sys.exit(1 if falhas else 0)
