#!/usr/bin/env python3
"""Dentro do conteiner Debian 13: instala a politica gerada, abre o Chromium headless e prova que
(1) a extensao oficial do Bitwarden e instalada a forca e (2) chrome.storage.managed devolve a URL.
Variaveis: BETA_SERVIDOR (URL), BETA_ESPERA (segundos, padrao 150)."""
import json, os, subprocess, sys, time, urllib.request
import websocket

ID = "nngceckbapebfimnlniiiahkandclblb"
SERVIDOR = os.environ.get("BETA_SERVIDOR", "https://beta-senhas-vw")
ESPERA = int(os.environ.get("BETA_ESPERA", "150"))
POL = "/etc/chromium/policies/managed/beta-senhas.json"

os.makedirs(os.path.dirname(POL), exist_ok=True)
with open(POL, "w") as f:
    f.write(subprocess.check_output(["python3", "/senhas/politica/gerar.py", "--servidor", SERVIDOR, "--bloquear-demais"], text=True))
os.chmod(POL, 0o644)
print("politica instalada:", POL)

proc = subprocess.Popen(["chromium", "--headless=new", "--no-sandbox", "--disable-gpu", "--remote-debugging-port=9222",
                         "--user-data-dir=/tmp/perfil", "about:blank"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def alvos():
    return json.load(urllib.request.urlopen("http://127.0.0.1:9222/json/list"))


def esperar(fn, t):
    fim = time.time() + t
    while time.time() < fim:
        try:
            v = fn()
            if v:
                return v
        except Exception:
            pass
        time.sleep(2)


class Alvo:
    def __init__(self, url):
        self.ws = websocket.create_connection(url, timeout=60, suppress_origin=True)
        self.n = 0

    def cmd(self, m, **p):
        self.n += 1
        self.ws.send(json.dumps({"id": self.n, "method": m, "params": p}))
        while True:
            r = json.loads(self.ws.recv())
            if r.get("id") == self.n:
                if "error" in r:
                    raise RuntimeError(r["error"])
                return r["result"]

    def js(self, expr):
        r = self.cmd("Runtime.evaluate", expression=expr, returnByValue=True, awaitPromise=True)
        if "exceptionDetails" in r:
            raise RuntimeError(json.dumps(r["exceptionDetails"])[:300])
        return r["result"].get("value")


falhas = []


def verifica(c, msg):
    print(("  ok    " if c else "  FALHA ") + msg)
    if not c:
        falhas.append(msg)


try:
    print(f"aguardando instalacao forcada (ate {ESPERA}s)...")
    sw = esperar(lambda: next(a for a in alvos() if a["url"].startswith(f"chrome-extension://{ID}/")), ESPERA)
    verifica(sw is not None, f"extensao {ID} instalada e em execucao (alvo: {sw['type'] if sw else '-'})")
    if sw:
        pag = next(a for a in alvos() if a["type"] == "page")
        t = Alvo(pag["webSocketDebuggerUrl"])
        t.cmd("Page.navigate", url=f"chrome-extension://{ID}/popup/index.html")
        time.sleep(3)
        nome = t.js("chrome.runtime.getManifest().name + ' ' + chrome.runtime.getManifest().version")
        print("  manifesto:", nome)
        gerido = t.js("chrome.storage.managed.get(null)")
        print("  chrome.storage.managed =", json.dumps(gerido))
        verifica(gerido.get("environment", {}).get("base") == SERVIDOR, f"managed storage devolve environment.base = {SERVIDOR}")
        # estado da politica segundo o navegador
        t.cmd("Page.navigate", url="chrome://policy")
        time.sleep(3)
        txt = t.js("document.body.innerText")
        verifica("ExtensionInstallForcelist" in txt, "chrome://policy lista ExtensionInstallForcelist")
        verifica("Error" not in txt.split("ExtensionInstallForcelist")[1][:200], "ExtensionInstallForcelist sem erro")
        prefs = json.load(open("/tmp/perfil/Default/Secure Preferences")) if os.path.exists("/tmp/perfil/Default/Secure Preferences") else {}
        st = prefs.get("extensions", {}).get("settings", {}).get(ID, {})
        print("  install_type (location/policy):", st.get("location"), st.get("was_installed_by_default"), st.get("from_webstore"))
        verifica(st.get("location") == 5, "origem da instalacao = politica (location 5, EXTERNAL_POLICY)")
finally:
    proc.terminate()
print("RESULTADO:", "FALHOU" if falhas else "OK")
sys.exit(1 if falhas else 0)
