#!/usr/bin/env python3
"""Testes do Chromium gerenciado, por edicao (lite, comum, escolar).

Roda dentro do conteiner (precisa gravar em /etc/chromium). Para cada edicao:
  1. renderiza as politicas (render.py) e confere unicidade entre arquivos;
  2. instala em /etc/chromium/policies/managed e abre o Chromium headless;
  3. le chrome://policy por CDP: toda politica renderizada precisa aparecer
     com status OK, sem erro e sem "Unknown policy";
  4. confere o valor lido contra o arquivo;
  5. comportamento: pagina restrita bloqueada, site fora da lista (Escolar),
     download de executavel bloqueado, tema instalado por politica,
     initial_preferences aplicado na primeira execucao.

Variaveis: POLITICAS_DIR (raiz de politicas/), CHROMIUM_BIN, CDP_PORTA.
Saida: uma linha OK/FALHA por verificacao; codigo de saida 1 se houver falha.
"""
import functools
import glob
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

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(AQUI, "lib"))
from cdp_chromium import Chromium  # noqa: E402

RAIZ = os.environ.get("POLITICAS_DIR", os.path.dirname(AQUI))
GERENCIADAS = "/etc/chromium/policies/managed"
PREFS = "/etc/chromium/initial_preferences"
falhas = []


def confere(ok, msg, detalhe=""):
    print(("OK    " if ok else "FALHA ") + msg + (f"  [{detalhe}]" if detalhe and not ok else ""), flush=True)
    if not ok:
        falhas.append(msg)


def servidor(pasta, porta):
    h = functools.partial(http.server.SimpleHTTPRequestHandler, directory=pasta)
    h.log_message = lambda *a, **k: None
    class Servidor(socketserver.ThreadingMixIn, socketserver.TCPServer):
        allow_reuse_address = True
        daemon_threads = True
    s = Servidor(("127.0.0.1", porta), h)
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s


def render(edicao, env, saida):
    arq = os.path.join(saida, "vars.env")
    with open(arq, "w") as f:
        f.write("".join(f"{k}={v}\n" for k, v in env.items()))
    r = subprocess.run([sys.executable, os.path.join(RAIZ, "chromium", "render.py"),
                        "--edicao", edicao, "--vars", arq, "--saida", os.path.join(saida, "render")],
                       capture_output=True, text=True)
    return r, os.path.join(saida, "render")


def instala(render_dir, sem=()):
    shutil.rmtree("/etc/chromium/policies", ignore_errors=True)
    for p in (PREFS, "/etc/chromium/master_preferences"):
        if os.path.exists(p):
            os.remove(p)
    shutil.copytree(os.path.join(render_dir, "managed"), GERENCIADAS)
    for arq in glob.glob(GERENCIADAS + "/*.json"):
        dados = json.load(open(arq))
        for k in sem:
            dados.pop(k, None)
        json.dump(dados, open(arq, "w"))
    shutil.copy(os.path.join(render_dir, "initial_preferences"), PREFS)
    for arq in glob.glob(GERENCIADAS + "/*.json"):
        os.chmod(arq, 0o644)


def normaliza(v):
    return json.dumps(v, sort_keys=True, separators=(",", ":"))


def valor_lido(texto):
    try:
        return json.loads(texto)
    except ValueError:
        return texto


def main():
    trabalho = tempfile.mkdtemp(prefix="beta-teste-chromium-")
    os.environ["HOME"] = os.path.join(trabalho, "home")
    os.makedirs(os.environ["HOME"])
    web = os.path.join(trabalho, "web")
    os.makedirs(web)
    # Servidor de teste: tema (update.xml + crx), paginas e arquivos para baixar.
    env_pack = dict(os.environ, CHROMIUM_BIN=os.environ.get("CHROMIUM_BIN", "/usr/lib/chromium/chromium"))
    r = subprocess.run(["bash", os.path.join(RAIZ, "chromium", "empacotar-tema.sh"), "-s", web,
                        "-u", "http://127.0.0.1:8000/tema.crx"], capture_output=True, text=True, env=env_pack)
    confere(r.returncode == 0, "empacotar-tema.sh gera tema.crx e update.xml", r.stderr[-300:])
    tema_id = open(os.path.join(web, "tema.id")).read().strip()
    confere(len(tema_id) == 32 and set(tema_id) <= set("abcdefghijklmnop"), "ID do tema tem 32 letras a-p", tema_id)
    with open(os.path.join(web, "index.html"), "w") as f:
        f.write("<html><title>pagina de teste</title><body>ok</body></html>")
    for nome, conteudo in {"a.exe": b"MZ\x90\x00fake", "b.sh": b"#!/bin/sh\necho x\n", "c.AppImage": b"\x7fELFfake",
                           "d.deb": b"!<arch>\nfake", "g.bin": b"x" * 10, "x.csv": b"a,b\n", "i.rpm": b"\xed\xab\xee\xdb", "k.jar": b"PK\x03\x04"}.items():
        with open(os.path.join(web, nome), "wb") as f:
            f.write(conteudo)
    srv = servidor(web, 8000)

    base_env = {
        "BETA_ORGAO_NOME": "Prefeitura de Teste",
        "BETA_HOME_URL": "http://127.0.0.1:8000/index.html",
        "BETA_NOVA_ABA_URL": "http://127.0.0.1:8000/index.html",
        "BETA_SUPORTE_URL": "https://suporte.exemplo.gov.br/",
        "BETA_TRANSPARENCIA_URL": "https://transparencia.exemplo.gov.br/",
        "BETA_PROXY_MODO": "system",
        "BETA_TEMA_ID": tema_id,
        "BETA_TEMA_UPDATE_URL": "http://127.0.0.1:8000/update.xml",
        "BETA_EXT_PERMITIDAS": "",
        "BETA_EXT_ESCOLAR": "",
        "BETA_SITES_ESCOLAR": "gov.br",
        "BETA_WEBAPPS": "",
    }

    # --- 1. determinismo e unicidade -----------------------------------------
    d1 = tempfile.mkdtemp(dir=trabalho)
    d2 = tempfile.mkdtemp(dir=trabalho)
    a, ra = render("comum", base_env, d1)
    b, rb = render("comum", base_env, d2)
    iguais = a.returncode == 0 and b.returncode == 0 and all(
        open(x, "rb").read() == open(x.replace(ra, rb), "rb").read()
        for x in glob.glob(ra + "/**/*.json", recursive=True) + [ra + "/initial_preferences"])
    confere(iguais, "render.py e deterministico (dois runs, mesmos bytes)")

    for ed in ("lite", "comum", "escolar"):
        chaves = {}
        d = tempfile.mkdtemp(dir=trabalho)
        r, rd = render(ed, base_env, d)
        confere(r.returncode == 0, f"[{ed}] render sem erro", r.stderr)
        for arq in sorted(glob.glob(rd + "/managed/*.json")):
            for k in json.load(open(arq)):
                if k in chaves:
                    confere(False, f"[{ed}] politica {k} repetida", f"{chaves[k]} e {arq}")
                chaves[k] = arq
        confere(True, f"[{ed}] {len(chaves)} politicas, cada uma em um unico arquivo")
    # politica duplicada plantada deve reprovar
    plantado = tempfile.mkdtemp(dir=trabalho)
    shutil.copytree(os.path.join(RAIZ, "chromium"), os.path.join(plantado, "m"))
    with open(os.path.join(plantado, "m", "edicoes", "comum", "20-erro.json"), "w") as f:
        json.dump({"DnsOverHttpsMode": "automatic"}, f)
    r = subprocess.run([sys.executable, os.path.join(RAIZ, "chromium", "render.py"), "--edicao", "comum",
                        "--modelos", os.path.join(plantado, "m"), "--saida", os.path.join(plantado, "o"),
                        "--vars", os.path.join(d1, "vars.env")], capture_output=True, text=True)
    # CA3 estacao/navegador-gerenciado [conteiner]
    confere(r.returncode != 0 and "repetida" in r.stderr, "politica duplicada plantada reprova o render")

    # --- 1b. extensao externa: instala sem politica, e bloqueada com a politica ---
    web2 = os.path.join(trabalho, "web2")
    r = subprocess.run(["bash", os.path.join(RAIZ, "chromium", "empacotar-tema.sh"), "-s", web2], capture_output=True,
                       text=True, env=env_pack)
    ext_id = open(os.path.join(web2, "tema.id")).read().strip()
    ext_dir = "/usr/share/chromium/extensions"
    os.makedirs(ext_dir, exist_ok=True)
    json.dump({"external_crx": os.path.join(web2, "tema.crx"), "external_version": "1.0.0"},
              open(os.path.join(ext_dir, ext_id + ".json"), "w"))

    def externa_instalada():
        perfil = tempfile.mkdtemp(prefix="beta-ext-")
        with Chromium(perfil=perfil):
            for _ in range(25):
                time.sleep(1)
                try:
                    cfg = json.load(open(os.path.join(perfil, "Default", "Preferences")))
                except (OSError, ValueError):
                    continue
                if ext_id in cfg.get("extensions", {}).get("settings", {}):
                    return True
            time.sleep(2)
        return False

    shutil.rmtree("/etc/chromium/policies", ignore_errors=True)
    confere(externa_instalada(), "controle: extensao externa instala sem politica (o teste de bloqueio tem sentido)")
    d = tempfile.mkdtemp(dir=trabalho)
    r, rd = render("comum", base_env, d)
    instala(rd, sem=("DeveloperToolsAvailability",))
    confere(not externa_instalada(), "extensao fora do catalogo (externa) nao instala com ExtensionInstallBlocklist=*")
    os.remove(os.path.join(ext_dir, ext_id + ".json"))

    # --- 2. por edicao: carga, valores, comportamento ---------------------------
    for ed in ("lite", "comum", "escolar"):
        print(f"--- edicao {ed}")
        env = dict(base_env)
        if ed == "escolar":
            env["BETA_SITES_ESCOLAR"] = "gov.br"
        d = tempfile.mkdtemp(dir=trabalho)
        r, rd = render(ed, env, d)
        # Passo A: com DeveloperToolsAvailability=2 o CDP nao anexa em paginas.
        # Isso prova que a politica vale (o proprio bloqueio e a evidencia).
        instala(rd)
        with Chromium() as c0:
            try:
                c0.abre("chrome://policy")
                confere(False, f"[{ed}] DevTools bloqueado por DeveloperToolsAvailability=2")
            except RuntimeError as e:
                confere("Not allowed" in str(e), f"[{ed}] DevTools bloqueado por DeveloperToolsAvailability=2", str(e))
        # Passo B: so para o teste, tira essa chave para o CDP poder ler chrome://policy.
        instala(rd, sem=("DeveloperToolsAvailability",))
        esperado = {}
        for arq in glob.glob(GERENCIADAS + "/*.json"):
            esperado.update(json.load(open(arq)))
        with Chromium() as c:
            lidas = c.politicas()
            for nome, val in sorted(esperado.items()):
                l = lidas.get(nome)
                if not l:
                    confere(False, f"[{ed}] {nome} aparece em chrome://policy")
                    continue
                ok = l["status"] == "OK" and not l["erro"]
                confere(ok, f"[{ed}] {nome} sem erro em chrome://policy", f"{l['status']} {l['erro']} {l['aviso']}")
                lido = valor_lido(l["valor"])
                if isinstance(val, (list, dict)):
                    # a interface mostra listas como texto; compara pelos itens
                    texto = l["valor"]
                    ok = lido == val or all((json.dumps(i, ensure_ascii=False) in texto or str(i) in texto) for i in
                                            (val if isinstance(val, list) else [val]))
                else:
                    ok = str(lido).lower() == str(val).lower()
                confere(ok, f"[{ed}] {nome} tem o valor do arquivo", f"lido={l['valor'][:120]!r}")
            # comportamento
            confere(c.navega("chrome://flags") == "net::ERR_BLOCKED_BY_ADMINISTRATOR",
                    f"[{ed}] chrome://flags bloqueada")
            confere(c.navega("chrome://inspect") == "net::ERR_BLOCKED_BY_ADMINISTRATOR",
                    f"[{ed}] chrome://inspect bloqueada")
            if ed == "escolar":
                confere(c.navega("http://localhost:8000/index.html") == "net::ERR_BLOCKED_BY_ADMINISTRATOR",
                        "[escolar] site fora da lista falha")
                confere(c.navega("http://127.0.0.1:8000/index.html") != "net::ERR_BLOCKED_BY_ADMINISTRATOR",
                        "[escolar] pagina inicial da prefeitura (na lista) abre")
            else:
                confere(c.navega("http://localhost:8000/index.html") != "net::ERR_BLOCKED_BY_ADMINISTRATOR",
                        f"[{ed}] o mesmo site fora da lista da Escolar abre")
            # downloads: sem Browser.setDownloadBehavior (ele ignora a politica)
            _, sess = c.abre("about:blank")
            baixados = os.path.join(os.environ["HOME"], "Downloads")
            shutil.rmtree(baixados, ignore_errors=True)
            os.makedirs(baixados)
            for nome in ("g.bin", "x.csv", "b.sh", "d.deb", "i.rpm", "k.jar", "a.exe", "c.AppImage"):
                c.dispara("Page.navigate", {"url": f"http://127.0.0.1:8000/{nome}"}, sess)
                time.sleep(2)
            time.sleep(2)
            gravados = sorted(x for x in os.listdir(baixados) if not x.endswith(".crdownload"))
            print(f"INFO  [{ed}] downloads gravados: {gravados}")
            if ed == "escolar":
                # so a pagina inicial esta na lista; os arquivos do mesmo servidor ficam bloqueados pelo URLBlocklist
                confere(not gravados, "[escolar] download fora da lista de sites nao acontece")
            else:
                confere("g.bin" in gravados and "x.csv" in gravados, f"[{ed}] download comum (bin e csv) funciona")
                for nome in ("b.sh", "d.deb", "i.rpm", "k.jar"):
                    confere(nome not in gravados, f"[{ed}] download de {nome} bloqueado (DownloadRestrictions=1)")
            # Limite medido: a politica nao pega .exe e AppImage no Linux. Quem fecha e noexec + fapolicyd.
            for extra in ("a.exe", "c.AppImage"):
                print(f"INFO  [{ed}] {extra} {'baixou (fica para noexec/fapolicyd)' if extra in gravados else 'bloqueado'}")
            # tema por politica
            time.sleep(6)
        # o perfil e apagado ao sair; o tema e conferido em uma segunda execucao
        perfil = tempfile.mkdtemp(prefix="beta-tema-")
        with Chromium(perfil=perfil) as c2:
            for _ in range(30):
                time.sleep(1)
                p = os.path.join(perfil, "Default", "Preferences")
                if os.path.exists(p):
                    try:
                        dados = json.load(open(p))
                    except ValueError:
                        continue
                    if tema_id in dados.get("extensions", {}).get("settings", {}):
                        break
            time.sleep(3)
            bruto = open(os.path.join(perfil, "Default", "Preferences")).read()
            home_pref = json.loads(bruto).get("homepage")
            tema_cfg = json.loads(bruto).get("extensions", {}).get("settings", {}).get(tema_id, {})
            confere(bool(tema_cfg), f"[{ed}] tema instalado por ExtensionInstallForcelist", "extensions.settings sem o ID")
            # ExtensionLocation 7 = EXTERNAL_POLICY_DOWNLOAD (instalada e mantida por politica)
            confere(tema_cfg.get("location") == 7, f"[{ed}] tema registrado com origem de politica (location=7)", str(tema_cfg.get("location")))
            confere(home_pref == base_env["BETA_HOME_URL"], f"[{ed}] pagina inicial aplicada (politica/initial_preferences)", str(home_pref))
        shutil.rmtree(perfil, ignore_errors=True)

    srv.shutdown()
    shutil.rmtree(trabalho, ignore_errors=True)
    print(f"\nResumo: {len(falhas)} falha(s)")
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
