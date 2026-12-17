#!/usr/bin/env python3
"""Prova a instalacao FORCADA da extensao do BETA Agente por politica do Chromium (lacuna do RESULTADOS.md da extensao).

O que faz (precisa ser root; escreve /etc/chromium/policies/managed/90-bancada-extensao.json e o remove no fim):
  1. gera um par de chaves de TESTE, grava a chave publica no manifest de uma COPIA da extensao (o original nao muda),
     empacota o CRX com `chromium --pack-extension` e calcula o ID;
  2. serve o CRX e o atualizacoes.xml em http://127.0.0.1:PORTA (o update_url da politica);
  3. grava a politica ExtensionSettings (force_installed) e 3rdparty, abre o Chromium com perfil novo e
     espera o service worker da extensao aparecer;
  4. le chrome://policy por CDP e confere ExtensionSettings com status OK.
Saida: linhas "OK mensagem" ou "FALHA mensagem [detalhe]". Codigo 1 se houve FALHA.
Variaveis: CHROMIUM_BIN, BETA_EXT_DIR (extensao), POLITICAS_DIR (estacao/politicas), CDP_PORTA.
"""
import base64
import functools
import hashlib
import http.server
import json
import os
import shutil
import socketserver
import subprocess
import sys
import tempfile
import threading
import time
import urllib.request

POLITICAS = os.environ["POLITICAS_DIR"]
sys.path.insert(0, os.path.join(POLITICAS, "testes", "lib"))
from cdp_chromium import Chromium  # noqa: E402

EXT = os.environ["BETA_EXT_DIR"]
BIN = os.environ.get("CHROMIUM_BIN", "chromium")
GER = "/etc/chromium/policies/managed"
ARQ_POL = os.path.join(GER, "90-bancada-extensao.json")
PORTA = int(os.environ.get("BETA_BANCADA_PORTA_EXT", "8765"))
falhas = []


def confere(ok, msg, detalhe=""):
    print(("OK    " if ok else "FALHA ") + msg + (f"  [{detalhe}]" if detalhe and not ok else ""), flush=True)
    if not ok:
        falhas.append(msg)


def main():
    if os.geteuid() != 0:
        print("FALHA precisa ser root (grava em /etc/chromium)")
        return 1
    tmp = tempfile.mkdtemp(prefix="beta-bancada-ext-")
    try:
        chave = os.path.join(tmp, "chave.pem")
        subprocess.run(["openssl", "genrsa", "-out", chave, "2048"], check=True, capture_output=True)
        der = subprocess.run(["openssl", "rsa", "-in", chave, "-pubout", "-outform", "DER"], check=True, capture_output=True).stdout
        eid = "".join(chr(ord("a") + int(c, 16)) for c in hashlib.sha256(der).hexdigest()[:32])
        copia = os.path.join(tmp, "ext")
        shutil.copytree(EXT, copia, ignore=shutil.ignore_patterns("node_modules", "test", "teste-integracao", "politicas", ".git"))
        man = json.load(open(os.path.join(copia, "manifest.json")))
        man["key"] = base64.b64encode(der).decode()
        json.dump(man, open(os.path.join(copia, "manifest.json"), "w"))
        r = subprocess.run([BIN, "--headless=new", "--no-sandbox", "--disable-gpu", f"--user-data-dir={tmp}/perfil-pack",
                            f"--pack-extension={copia}", f"--pack-extension-key={chave}"], capture_output=True, text=True)
        crx = os.path.join(tmp, "ext.crx")
        confere(os.path.exists(crx), "chromium --pack-extension gera o CRX da extensao com chave de teste", (r.stdout + r.stderr)[-200:])
        if not os.path.exists(crx):
            return 1
        web = os.path.join(tmp, "web")
        os.makedirs(web)
        shutil.copy(crx, os.path.join(web, "beta-saas.crx"))
        open(os.path.join(web, "atualizacoes.xml"), "w").write(
            "<?xml version='1.0' encoding='UTF-8'?>\n<gupdate xmlns='http://www.google.com/update2/response' protocol='2.0'>\n"
            f"  <app appid='{eid}'><updatecheck codebase='http://127.0.0.1:{PORTA}/beta-saas.crx' version='{man['version']}'/></app>\n</gupdate>\n")
        h = functools.partial(http.server.SimpleHTTPRequestHandler, directory=web)
        h.log_message = lambda *a, **k: None

        class S(socketserver.ThreadingMixIn, socketserver.TCPServer):
            allow_reuse_address = True
            daemon_threads = True
        srv = S(("127.0.0.1", PORTA), h)
        threading.Thread(target=srv.serve_forever, daemon=True).start()

        os.makedirs(GER, exist_ok=True)
        pol = {"ExtensionSettings": {eid: {"installation_mode": "force_installed",
                                           "update_url": f"http://127.0.0.1:{PORTA}/atualizacoes.xml", "toolbar_pin": "force_pinned"}},
               "3rdparty": {"extensions": {eid: {"CatalogoAprovado": ["gov.br"], "ColetaSaas": True, "AvisoNaoAprovado": False}}}}
        json.dump(pol, open(ARQ_POL, "w"))
        os.chmod(ARQ_POL, 0o644)
        try:
            with Chromium(binario=BIN, args=["--no-first-run"]) as c:
                ok = False
                for _ in range(90):
                    try:
                        alvos = json.load(urllib.request.urlopen(f"http://127.0.0.1:{c.porta}/json/list"))
                        if any(f"chrome-extension://{eid}/" in a.get("url", "") for a in alvos):
                            ok = True
                            break
                    except Exception:
                        pass
                    time.sleep(1)
                confere(ok, "extensao instalada por politica (force_installed) aparece como service worker no Chromium real",
                        "sem service worker em 90 s; a politica ExtensionSettings foi aceita?")
                pols = c.politicas()
                es = pols.get("ExtensionSettings", {})
                confere(es.get("status", "").strip().upper() == "OK" and not es.get("erro"),
                        "chrome://policy mostra ExtensionSettings com status OK", json.dumps(es, ensure_ascii=False)[:200])
        finally:
            os.remove(ARQ_POL)
            srv.shutdown()
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
