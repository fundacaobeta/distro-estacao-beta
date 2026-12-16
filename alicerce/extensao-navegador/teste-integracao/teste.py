#!/usr/bin/env python3
"""Teste de integracao da extensao no Chromium headless (rodar dentro do conteiner, via rodar.sh).
Controla o navegador por CDP (modulo websocket-client). Caminhos configuraveis por variavel:
BETA_EXT_DIR (extensao), BETA_TESTE_DIR (este diretorio), BETA_PORTA (porta HTTPS)."""
import json, os, shutil, subprocess, sys, tempfile, time, urllib.request
import websocket

EXT = os.environ.get("BETA_EXT_DIR", "/ext")
AQUI = os.environ.get("BETA_TESTE_DIR", "/teste")
PORTA = int(os.environ.get("BETA_PORTA", "8443"))
CDP = 9222
sys.path.insert(0, AQUI)
import servidor  # noqa: E402

falhas = []
ok_n = 0


def verifica(cond, msg):
    global ok_n
    if cond:
        ok_n += 1
        print(f"  ok   {msg}")
    else:
        falhas.append(msg)
        print(f"  FALHA {msg}")


def ext_id():
    import base64, hashlib
    chave = json.load(open(os.path.join(EXT, "manifest.json")))["key"]
    h = hashlib.sha256(base64.b64decode(chave)).hexdigest()[:32]
    return "".join(chr(ord("a") + int(c, 16)) for c in h)


class Alvo:
    """Conexao CDP a um alvo (aba ou service worker)."""
    def __init__(self, ws_url):
        self.ws = websocket.create_connection(ws_url, timeout=30, suppress_origin=True)
        self.n = 0

    def cmd(self, metodo, **params):
        self.n += 1
        self.ws.send(json.dumps({"id": self.n, "method": metodo, "params": params}))
        while True:
            r = json.loads(self.ws.recv())
            if r.get("id") == self.n:
                if "error" in r:
                    raise RuntimeError(r["error"])
                return r["result"]

    def js(self, expr, espera=False):
        r = self.cmd("Runtime.evaluate", expression=expr, returnByValue=True, awaitPromise=espera)
        if "exceptionDetails" in r:
            raise RuntimeError(json.dumps(r["exceptionDetails"])[:400])
        return r["result"].get("value")


def alvos():
    return json.load(urllib.request.urlopen(f"http://127.0.0.1:{CDP}/json/list"))


def esperar(fn, tempo=20, passo=0.3):
    fim = time.time() + tempo
    while time.time() < fim:
        try:
            v = fn()
            if v:
                return v
        except Exception:
            pass
        time.sleep(passo)
    return None


def aba():
    return Alvo(next(a for a in alvos() if a["type"] == "page")["webSocketDebuggerUrl"])


def sw():
    def achar():
        for a in alvos():
            if a["type"] == "service_worker" and a["url"].endswith("/src/sw.js"):
                return Alvo(a["webSocketDebuggerUrl"])
    return esperar(achar, 20)


def navegar(pg, url, pronto):
    pg.cmd("Page.navigate", url=url)
    ok = esperar(lambda: pg.js("document.readyState") == "complete" and pg.js(pronto), 20)
    if not ok:
        raise RuntimeError(f"navegacao nao concluiu: {url}")


def ciclo(agora_mais_ms=16 * 60 * 1000):
    s = sw()
    s.js(f"__beta.ciclo(Date.now()+{agora_mais_ms})", espera=True)
    time.sleep(0.5)
    return s


def log_nm(caminho):
    if not os.path.exists(caminho):
        return []
    return [json.loads(l) for l in open(caminho) if l.strip()]


def eventos_de(entradas):
    return [e for x in entradas if x["msg"].get("op") == "eventos" for e in x["msg"]["eventos"]]


def soma(eventos, tipo, dominio, metodo=None):
    return sum(e["dados"]["contagem"] for e in eventos
               if e["tipo"] == tipo and e["dados"]["dominio"] == dominio and (metodo is None or e["dados"].get("metodo") == metodo))


def main():
    tmp = tempfile.mkdtemp(prefix="beta-ext-")
    cert, chave = os.path.join(tmp, "c.pem"), os.path.join(tmp, "k.pem")
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", chave, "-out", cert,
                    "-days", "1", "-subj", "/CN=teste"], check=True, capture_output=True)
    servidor.criar(PORTA, cert, chave)
    perfil = os.path.join(tmp, "perfil")
    log = os.path.join(tmp, "nm.log")
    eid = ext_id()
    base = f"https://app.exemplo.test:{PORTA}"
    politica_dir = "/etc/chromium/policies/managed"
    politica = os.path.join(politica_dir, "beta-teste.json")

    env = dict(os.environ, BETA_NM_LOG=log, BETA_NM_CATALOGO="exemplo.test")
    chromium = subprocess.Popen([
        "chromium", "--headless=new", "--no-sandbox", "--disable-gpu", "--no-first-run",
        f"--user-data-dir={perfil}", f"--remote-debugging-port={CDP}", "--remote-allow-origins=*",
        f"--load-extension={EXT}", "--disable-features=DisableLoadExtensionCommandLineSwitch",
        "--ignore-certificate-errors",
        "--host-resolver-rules=MAP *.exemplo.test 127.0.0.1, MAP *.gov.br 127.0.0.1, MAP accounts.google.com 127.0.0.1, MAP *.novo.test 127.0.0.1",
        "about:blank"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        if not esperar(lambda: alvos(), 30):
            raise RuntimeError("Chromium nao subiu")
        print(f"Chromium: {subprocess.run(['chromium', '--version'], capture_output=True, text=True).stdout.strip()}; extensao {eid}")
        pg = aba()
        pg.cmd("Page.enable")
        verifica(sw() is not None, "service worker da extensao carregou (--load-extension)")
        # o alvo aparece antes de o modulo terminar de executar: espera os listeners existirem
        esperar(lambda: sw().js("typeof __beta === 'object'"), 20)

        # ---- Fase A: sem host nativo -> eventos ficam na fila local
        print("Fase A: host nativo ausente")
        navegar(pg, f"{base}/", "location.pathname=='/'")
        navegar(pg, f"{base}/login", "!!document.getElementById('f')")
        pg.js("document.querySelector('[name=usuario]').value='maria.silva'; document.querySelector('[type=password]').value='minhasenha-xyz';")
        pg.js("document.getElementById('b').click()")
        esperar(lambda: pg.js("document.body.innerText.includes('login recebido')"), 15)
        navegar(pg, f"{base}/entrar-google", "location.hostname=='accounts.google.com' && location.pathname.startsWith('/o/oauth2')")
        navegar(pg, f"https://portal.prefeitura.gov.br:{PORTA}/", "location.pathname=='/'")
        navegar(pg, f"{base}/entrar-sso", "location.hostname=='sso.prefeitura.gov.br'")
        navegar(pg, f"https://127.0.0.1:{PORTA}/", "location.pathname=='/'")
        s = ciclo()
        fila = s.js("chrome.storage.local.get('fila').then(r => r.fila || [])", espera=True)
        estado = s.js("chrome.storage.local.get('estado').then(r => r.estado || {})", espera=True)
        verifica(len(fila) >= 4, f"eventos guardados na fila local sem host ({len(fila)})")
        verifica(estado.get("host") == "ausente", "estado indica host ausente")
        verifica(not os.path.exists(log), "nada chegou ao host (inexistente)")

        # ---- Fase B: host instalado -> reenvio da fila
        print("Fase B: host nativo instalado, reenvio")
        nmdir = os.path.join(perfil, "NativeMessagingHosts")
        os.makedirs(nmdir, exist_ok=True)
        json.dump({"name": "br.beta.agente", "description": "host falso de teste", "path": os.path.join(AQUI, "host_falso.py"),
                   "type": "stdio", "allowed_origins": [f"chrome-extension://{eid}/"]},
                  open(os.path.join(nmdir, "br.beta.agente.json"), "w"))
        s = sw()
        s.js("__beta.config(true)", espera=True)
        ciclo()
        entradas = log_nm(log)
        ops = [x["msg"].get("op") for x in entradas]
        verifica("config" in ops, "extensao pediu op config ao host")
        verifica(all(x["msg"].get("v") == 1 for x in entradas), "todas as mensagens com v=1")
        ev = eventos_de(entradas)
        verifica(all(len(x["msg"].get("eventos", [])) <= 256 for x in entradas), "no maximo 256 eventos por mensagem")
        verifica(all(x["origem_chamada"] and x["origem_chamada"][0].startswith(f"chrome-extension://{eid}") for x in entradas),
                 "host chamado pela origem da extensao")
        for e in ev:
            d = e["dados"]
            print(f"       {e['tipo']:10} {d['dominio']:20} {d.get('metodo', ''):8} x{d['contagem']}")
        verifica(soma(ev, "saas.uso", "exemplo.test") >= 3, "uso de exemplo.test contado (eTLD+1)")
        verifica(soma(ev, "saas.uso", "prefeitura.gov.br") >= 2, "uso de prefeitura.gov.br (PSL: gov.br)")
        verifica(soma(ev, "saas.uso", "google.com") >= 1, "uso de google.com (accounts.google.com)")
        verifica(soma(ev, "saas.uso", "127.0.0.1") == 0 and not any("127.0.0.1" in e["dados"]["dominio"] for e in ev), "IP ignorado")
        verifica(soma(ev, "saas.login", "exemplo.test", "senha") == 1, "login por senha detectado, no dominio do servico")
        verifica(soma(ev, "saas.login", "exemplo.test", "oauth") == 1, "redirecionamento OAuth (Google) detectado, atribuido ao servico")
        verifica(soma(ev, "saas.login", "exemplo.test", "sso") == 1, "redirecionamento Keycloak (OIDC) detectado como sso")
        fila = ciclo() and sw().js("chrome.storage.local.get('fila').then(r => r.fila || [])", espera=True)
        verifica(len(fila) == 0, "fila esvaziada apos confirmacao do host")
        # config do agente passou a valer: eventos novos trazem `aprovado`
        navegar(pg, f"{base}/", "location.pathname=='/'")
        navegar(pg, f"https://portal.prefeitura.gov.br:{PORTA}/", "location.pathname=='/'")
        antes = len(eventos_de(log_nm(log)))
        ciclo()
        novos = eventos_de(log_nm(log))[antes:]
        ap = {e["dados"]["dominio"]: e["dados"].get("aprovado") for e in novos if e["tipo"] == "saas.uso"}
        verifica(ap.get("exemplo.test") is True and ap.get("prefeitura.gov.br") is False, f"aprovado/nao aprovado pelo catalogo do agente {ap}")

        # ---- Fase C: politica gerenciada (storage.managed) com aviso ligado
        print("Fase C: politica gerenciada")
        os.makedirs(politica_dir, exist_ok=True)
        json.dump({"3rdparty": {"extensions": {eid: {"CatalogoAprovado": ["exemplo.test"], "AvisoNaoAprovado": True}}}}, open(politica, "w"))
        s = sw()
        ok = esperar(lambda: s.js("chrome.storage.managed.get(null).then(r => r.AvisoNaoAprovado === true)", espera=True), 30)
        verifica(bool(ok), "storage.managed entregou a politica da extensao (schema valido)")
        navegar(pg, f"https://portal.prefeitura.gov.br:{PORTA}/", "location.pathname=='/'")
        aviso = esperar(lambda: pg.js("!!document.getElementById('beta-aviso-saas')"), 10)
        verifica(bool(aviso), "aviso nao bloqueante aparece em dominio nao aprovado")
        pg.js("document.getElementById('beta-aviso-saas').remove()")
        navegar(pg, f"{base}/", "location.pathname=='/'")
        time.sleep(1)
        verifica(not pg.js("!!document.getElementById('beta-aviso-saas')"), "sem aviso em dominio aprovado")

        # ---- Fase D: coleta desligada por politica
        print("Fase D: ColetaSaas=false")
        json.dump({"3rdparty": {"extensions": {eid: {"ColetaSaas": False}}}}, open(politica, "w"))
        s = sw()
        esperar(lambda: s.js("chrome.storage.managed.get(null).then(r => r.ColetaSaas === false)", espera=True), 30)
        ciclo()
        antes = len(eventos_de(log_nm(log)))
        navegar(pg, f"https://www.novo.test:{PORTA}/", "location.pathname=='/'")
        ciclo()
        novos = eventos_de(log_nm(log))[antes:]
        verifica(not any(e["dados"]["dominio"] == "novo.test" for e in novos), "com coleta desligada nada de novo.test e enviado")

        # ---- Privacidade: nada sensivel em nenhuma mensagem enviada ao host
        print("Privacidade nas mensagens ao host")
        bruto = open(log, encoding="utf-8").read()
        for segredo in ["minhasenha-xyz", "maria.silva", "segredo-state-999", "Titulo Secreto", "/login", "/entrar", "/realms", "/o/oauth2",
                        "client_id", "https:", "?", "#"]:
            verifica(segredo not in bruto, f"log do host nao contem {segredo!r}")
        permitidas = {"dominio", "contagem", "janela_inicio", "janela_fim", "metodo", "aprovado"}
        todos = eventos_de(log_nm(log))
        verifica(all(set(e["dados"]) <= permitidas for e in todos) and len(todos) > 0, f"so campos do contrato em {len(todos)} eventos")
        verifica(all(e["tipo"] in ("saas.uso", "saas.login") for e in todos), "so tipos saas.uso e saas.login")
    finally:
        chromium.terminate()
        try:
            chromium.wait(10)
        except Exception:
            chromium.kill()
        if os.path.exists(politica):
            os.remove(politica)
        shutil.rmtree(tmp, ignore_errors=True)

    print(f"\n{ok_n} verificacoes ok, {len(falhas)} falhas")
    for f in falhas:
        print(" -", f)
    sys.exit(1 if falhas else 0)


main()
