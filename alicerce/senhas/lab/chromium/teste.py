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
# So no laboratorio: o padrao do Chromium (DeveloperToolsAvailability=0) proibe o DevTools/CDP em extensao
# instalada por politica ("Not allowed" no Target.attachToTarget). A Estacao mantem o padrao.
with open(os.path.join(os.path.dirname(POL), "lab-devtools.json"), "w") as f:
    json.dump({"DeveloperToolsAvailability": 1}, f)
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
    def __init__(self, url, sessao=None, ws=None):
        self.ws = ws or websocket.create_connection(url, timeout=60, suppress_origin=True)
        self.n = 0
        self.sessao = sessao

    def cmd(self, m, **p):
        self.n += 1
        msg = {"id": self.n, "method": m, "params": p}
        if self.sessao:
            msg["sessionId"] = self.sessao
        self.ws.send(json.dumps(msg))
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
        # Avalia no proprio service worker da extensao. Navegar uma pagina para chrome-extension://
        # troca de processo e derruba o websocket do CDP.
        # O alvo do service worker recusa conexao direta ("Target is not inspectable"):
        # conecta no navegador e anexa ao alvo com sessao plana.
        nav = Alvo(json.load(urllib.request.urlopen("http://127.0.0.1:9222/json/version"))["webSocketDebuggerUrl"])
        sess = nav.cmd("Target.attachToTarget", targetId=sw["id"], flatten=True)["sessionId"]
        t = Alvo(None, sessao=sess, ws=nav.ws)
        nome = t.js("chrome.runtime.getManifest().name + ' ' + chrome.runtime.getManifest().version")
        print("  manifesto:", nome)
        gerido = t.js("chrome.storage.managed.get(null)")
        print("  chrome.storage.managed =", json.dumps(gerido))
        verifica((gerido or {}).get("environment", {}).get("base") == SERVIDOR, f"managed storage devolve environment.base = {SERVIDOR}")
        eu = t.js("chrome.management.getSelf().then(m => ({installType: m.installType, mayDisable: m.mayDisable}))")
        print("  chrome.management.getSelf =", json.dumps(eu))
        verifica(eu.get("installType") == "admin", "installType = admin (instalada pela politica)")
        verifica(eu.get("mayDisable") is False, "usuario nao pode desativar (mayDisable = false)")
        # estado da politica segundo o navegador, numa aba nova (a pagina usa shadow DOM e carrega assincrona)
        req = urllib.request.Request("http://127.0.0.1:9222/json/new?chrome://policy", method="PUT")
        pag = json.load(urllib.request.urlopen(req))
        p = Alvo(pag["webSocketDebuggerUrl"])
        texto = """(() => { const out = []; const anda = (n) => { if (n.shadowRoot) anda(n.shadowRoot);
          for (const c of n.childNodes) { if (c.nodeType === 3) out.push(c.textContent); else anda(c); } };
          anda(document.body); return out.join(' ').replace(/\\s+/g, ' '); })()"""
        txt = esperar(lambda: (lambda v: v if "ExtensionInstallForcelist" in v else None)(p.js(texto)), 20) or ""
        verifica("ExtensionInstallForcelist" in txt, "chrome://policy lista ExtensionInstallForcelist")
        trecho = txt.split("ExtensionInstallForcelist", 1)[1][:160] if txt else ""
        print("  chrome://policy:", trecho.strip())
finally:
    proc.terminate()
print("RESULTADO:", "FALHOU" if falhas else "OK")
sys.exit(1 if falhas else 0)
