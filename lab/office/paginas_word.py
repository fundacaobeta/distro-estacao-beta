#!/usr/bin/env python3
"""Compara o nº de páginas do WordCraft com o nº que o próprio aplicativo de origem gravou em docProps/app.xml.
Roda na condição B (fontes métricas). Registra só documentos cujo app.xml declara Microsoft Word.
Uso: paginas_word.py
Env: CORPUS (padrão /corpus), OUT (padrão /out; grava paginas_word.json), METRICAS (padrão /opt/metricas)
Exemplo: docker run --rm -v "$PWD/../corpus/dados:/corpus:ro" -v "$PWD/saida:/out" -v "$PWD:/lab:ro" \
             beta-lab:layout python3 /lab/paginas_word.py"""
import glob, json, os, re, shutil, subprocess, zipfile

CORPUS = os.environ.get("CORPUS", "/corpus")
OUT = os.environ.get("OUT", "/out")
METRICAS = os.environ.get("METRICAS", "/opt/metricas")
os.makedirs(OUT, exist_ok=True)

os.makedirs("/usr/local/share/fonts/metricas", exist_ok=True)
for f in glob.glob(f"{METRICAS}/*.ttf"):
    shutil.copy(f, "/usr/local/share/fonts/metricas/")
subprocess.run(["fc-cache", "-f"], capture_output=True)
out = []
for f in sorted(glob.glob(f"{CORPUS}/pncp/docx/*.docx")):
    try:
        z = zipfile.ZipFile(f)
        app = z.read("docProps/app.xml").decode("utf8", "replace")
    except Exception:
        continue
    m_app = re.search(r"<Application>([^<]*)</Application>", app)
    m_ver = re.search(r"<AppVersion>([^<]*)</AppVersion>", app)
    m_pg = re.search(r"<Pages>(\d+)</Pages>", app)
    if not m_pg:
        continue
    fontes = set()
    for n in z.namelist():
        if re.match(r"word/(document|styles)\.xml$", n):
            fontes |= set(re.findall(r'w:ascii="([^"]+)"', z.read(n).decode("utf8", "replace")))
    p = subprocess.run(["timeout", "120", "wordcraft-nightly-cli", "info", f], capture_output=True, text=True)
    try:
        wc = json.loads(p.stdout).get("pages")
    except Exception:
        wc = None
    out.append({"arquivo": os.path.basename(f), "app": m_app.group(1) if m_app else "", "versao": m_ver.group(1) if m_ver else "",
                "paginas_app": int(m_pg.group(1)), "paginas_wc": wc, "fontes": sorted(fontes)})
json.dump(out, open(os.path.join(OUT, "paginas_word.json"), "w"), ensure_ascii=False, indent=1)
word = [r for r in out if "Microsoft" in r["app"] and r["paginas_wc"]]
igual = [r for r in word if r["paginas_wc"] == r["paginas_app"]]
print("docx com app.xml:", len(out), "| gravados pelo Microsoft Word:", len(word), "| mesmo nº de páginas:", len(igual),
      "| diferença <=1:", sum(abs(r["paginas_wc"] - r["paginas_app"]) <= 1 for r in word))
