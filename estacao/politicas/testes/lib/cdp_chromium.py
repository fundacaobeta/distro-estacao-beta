#!/usr/bin/env python3
"""Pequeno cliente do protocolo DevTools (CDP) para testar o Chromium gerenciado.

Por que existe: `chromium --headless --dump-dom chrome://policy` nao funciona
(paginas chrome:// nao entram no dump). O metodo que funciona e abrir
chrome://policy como alvo CDP, ler a arvore DOM (com shadow DOM) e extrair
cada linha de politica com valor, origem, status e erro.

Dependencia: python3-websocket (websocket-client).
"""
import json
import os
import shutil
import subprocess
import tempfile
import time
import urllib.request

import websocket

JS_POLITICAS = r"""(() => {
  const saida = [];
  function texto(r, sel) { const e = r.querySelector(sel); return e ? e.textContent.trim() : ''; }
  function percorre(n) {
    if (n.localName === 'policy-row') {
      const r = n.shadowRoot;
      const nome = texto(r, '#name');
      if (nome) saida.push({
        nome: nome,
        valor: texto(r, '.value.row .value'),
        origem: texto(r, '.policy.row .source'),
        escopo: texto(r, '.scope.row .value'),
        nivel: texto(r, '.level.row .value'),
        status: texto(r, '.messages.row .value'),
        erro: texto(r, '.errors.row .value'),
        aviso: texto(r, '.warnings.row .value'),
      });
    }
    if (n.shadowRoot) percorre(n.shadowRoot);
    for (const c of (n.children || [])) percorre(c);
  }
  percorre(document.body);
  return JSON.stringify(saida);
})()"""


class Chromium:
    def __init__(self, binario=None, porta=9222, args=None, perfil=None):
        self.binario = binario or os.environ.get("CHROMIUM_BIN", "/usr/lib/chromium/chromium")
        self.porta = int(os.environ.get("CDP_PORTA", porta))
        self.args = list(args or [])
        self.perfil = perfil or tempfile.mkdtemp(prefix="beta-perfil-")
        self.proc = None
        self.ws = None
        self._id = 0

    # ciclo de vida -------------------------------------------------------
    def __enter__(self):
        cmd = [self.binario, "--headless=new", "--no-sandbox", "--disable-gpu",
               "--force-first-run", f"--user-data-dir={self.perfil}",
               f"--remote-debugging-port={self.porta}", *self.args, "about:blank"]
        self.proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(120):
            try:
                v = json.load(urllib.request.urlopen(f"http://127.0.0.1:{self.porta}/json/version"))
                self.ws = websocket.create_connection(v["webSocketDebuggerUrl"], timeout=60)
                return self
            except Exception:
                time.sleep(0.5)
        raise RuntimeError("Chromium nao abriu a porta de depuracao")

    def __exit__(self, *a):
        try:
            if self.ws:
                self.ws.close()
        finally:
            if self.proc:
                self.proc.terminate()
                try:
                    self.proc.wait(10)
                except subprocess.TimeoutExpired:
                    self.proc.kill()
            shutil.rmtree(self.perfil, ignore_errors=True)

    # CDP -----------------------------------------------------------------
    def chama(self, metodo, params=None, sessao=None, espera=None):
        self._id += 1
        msg = {"id": self._id, "method": metodo, "params": params or {}}
        if sessao:
            msg["sessionId"] = sessao
        self.ws.send(json.dumps(msg))
        while True:
            r = json.loads(self.ws.recv())
            if r.get("id") == self._id:
                if "error" in r:
                    raise RuntimeError(f"{metodo}: {r['error']}")
                return r["result"]
            if espera is not None:
                espera.append(r)

    def dispara(self, metodo, params=None, sessao=None):
        """Envia sem esperar resposta (download nao devolve resposta de navegacao)."""
        self._id += 1
        msg = {"id": self._id, "method": metodo, "params": params or {}}
        if sessao:
            msg["sessionId"] = sessao
        self.ws.send(json.dumps(msg))

    def abre(self, url):
        t = self.chama("Target.createTarget", {"url": "about:blank"})["targetId"]
        s = self.chama("Target.attachToTarget", {"targetId": t, "flatten": True})["sessionId"]
        self.chama("Page.enable", sessao=s)
        return t, s

    def navega(self, url, espera_s=3):
        """Devolve o texto de erro de rede (ex.: net::ERR_BLOCKED_BY_ADMINISTRATOR) ou ''."""
        _, s = self.abre(url)
        r = self.chama("Page.navigate", {"url": url}, s)
        time.sleep(espera_s)
        return r.get("errorText", "")

    def politicas(self, espera_s=4):
        """Le chrome://policy e devolve {nome: {valor, origem, status, erro, ...}}."""
        _, s = self.abre("chrome://policy")
        self.chama("Page.navigate", {"url": "chrome://policy"}, s)
        for _ in range(20):
            time.sleep(espera_s / 4)
            r = self.chama("Runtime.evaluate", {"expression": JS_POLITICAS, "returnByValue": True}, s)
            linhas = json.loads(r["result"].get("value") or "[]")
            if linhas:
                break
        return {l["nome"]: l for l in linhas}


def main():
    import argparse
    ap = argparse.ArgumentParser(description="Imprime o estado de chrome://policy em JSON")
    ap.add_argument("--so-com-valor", action="store_true", help="omite politicas sem valor")
    a = ap.parse_args()
    with Chromium() as c:
        pol = c.politicas()
    if a.so_com_valor:
        pol = {k: v for k, v in pol.items() if v["valor"] != "" or v["erro"]}
    print(json.dumps(pol, indent=2, ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    main()
