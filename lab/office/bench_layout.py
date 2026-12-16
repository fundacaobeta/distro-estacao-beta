#!/usr/bin/env python3
"""Fidelidade de layout: PDF do WordCraft contra PDF do LibreOffice (régua de laboratório, #58 decisão 20b).
Uso: bench_layout.py <condicao>   (A = fontes da imagem; B = A + Carlito, Caladea e Tahoma do Wine)
Env: CORPUS (padrão /corpus), OUT (padrão /out; grava layout_<cond>.jsonl),
     METRICAS (padrão /opt/metricas: .ttf das fontes métricas, ver Dockerfile.layout)
Exemplo: docker run --rm -v "$PWD/../corpus/dados:/corpus:ro" -v "$PWD/saida:/out" -v "$PWD:/lab:ro" \
             beta-lab:layout python3 /lab/bench_layout.py B
Métricas por documento:
  - paginas_lo / paginas_wc: número de páginas de cada lado;
  - alinhamento palavra a palavra (sequência comum via difflib) usando as caixas do `pdftotext -bbox`;
  - desloc_mm_mediana / p90: deslocamento da palavra entre os dois PDFs, em mm (posição absoluta, página + y);
  - frac_2mm / frac_5mm: fração das palavras comuns deslocadas no máximo 2 mm / 5 mm;
  - mesma_pagina: fração das palavras comuns que caem na mesma página."""
import difflib, glob, html, json, os, re, shutil, subprocess, sys, tempfile

if len(sys.argv) != 2 or sys.argv[1] not in ("A", "B"):
    sys.exit("uso: bench_layout.py <A|B>")
COND = sys.argv[1]
CORPUS = os.environ.get("CORPUS", "/corpus")
OUT_DIR = os.environ.get("OUT", "/out")
METRICAS = os.environ.get("METRICAS", "/opt/metricas")
os.makedirs(OUT_DIR, exist_ok=True)
if COND == "B":
    os.makedirs("/usr/local/share/fonts/metricas", exist_ok=True)
    for f in glob.glob(f"{METRICAS}/*.ttf"):
        shutil.copy(f, "/usr/local/share/fonts/metricas/")
    subprocess.run(["fc-cache", "-f"], capture_output=True)
OUT = open(f"{OUT_DIR}/layout_{COND}.jsonl", "w")
T = tempfile.mkdtemp()
PT_MM = 25.4 / 72


def palavras(pdf):
    p = subprocess.run(["pdftotext", "-bbox", pdf, "-"], capture_output=True, text=True, errors="replace")
    out, pag, alt = [], -1, 0.0
    for l in p.stdout.splitlines():
        m = re.search(r'<page width="([\d.]+)" height="([\d.]+)"', l)
        if m:
            pag += 1; alt = float(m.group(2)); continue
        m = re.search(r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="[\d.]+" yMax="[\d.]+">(.*?)</word>', l)
        if m:
            w = html.unescape(m.group(3)).lower()
            if re.search(r"\w", w):
                out.append((w, pag, float(m.group(1)), float(m.group(2)), alt))
    return out


def paginas(pdf):
    p = subprocess.run(["pdfinfo", pdf], capture_output=True, text=True)
    for l in p.stdout.splitlines():
        if l.startswith("Pages:"):
            return int(l.split()[1])
    return 0


arquivos = sorted(glob.glob(f"{CORPUS}/pncp/docx/*.docx") + glob.glob(f"{CORPUS}/pncp/doc/*.doc") +
                  glob.glob(f"{CORPUS}/pncp/odt/*.odt") + glob.glob(f"{CORPUS}/pncp/rtf/*.rtf"))
for f in arquivos:
    base = os.path.basename(f)
    d = tempfile.mkdtemp(dir=T)
    r = {"arquivo": base, "ext": base.rsplit(".", 1)[-1], "cond": COND}
    subprocess.run(["timeout", "120", "soffice", "--headless", "--convert-to", "pdf", "--outdir", d, f], capture_output=True)
    lo_pdf = os.path.join(d, base.rsplit(".", 1)[0] + ".pdf")
    wc_pdf = os.path.join(d, "wc.pdf")
    subprocess.run(["timeout", "120", "wordcraft-nightly-cli", "convert", f, wc_pdf], capture_output=True)
    if not os.path.exists(lo_pdf) or not os.path.exists(wc_pdf):
        r["erro"] = "lo" if not os.path.exists(lo_pdf) else "wc"
        OUT.write(json.dumps(r) + "\n"); OUT.flush(); shutil.rmtree(d, ignore_errors=True); continue
    r.update(paginas_lo=paginas(lo_pdf), paginas_wc=paginas(wc_pdf))
    a, b = palavras(lo_pdf), palavras(wc_pdf)
    sm = difflib.SequenceMatcher(None, [x[0] for x in a], [x[0] for x in b], autojunk=False)
    desl, mesma = [], 0
    for blk in sm.get_matching_blocks():
        for k in range(blk.size):
            wa, wb = a[blk.a + k], b[blk.b + k]
            if wa[1] == wb[1]:
                mesma += 1
                dx, dy = (wa[2] - wb[2]) * PT_MM, (wa[3] - wb[3]) * PT_MM
                desl.append((dx * dx + dy * dy) ** 0.5)
    comuns = sum(blk.size for blk in sm.get_matching_blocks())
    r.update(palavras_lo=len(a), palavras_wc=len(b), palavras_comuns=comuns,
             mesma_pagina=round(mesma / comuns, 3) if comuns else None)
    if desl:
        desl.sort()
        r.update(desloc_mm_mediana=round(desl[len(desl) // 2], 2), desloc_mm_p90=round(desl[int(len(desl) * .9) - 1], 2),
                 frac_2mm=round(sum(x <= 2 for x in desl) / len(desl), 3), frac_5mm=round(sum(x <= 5 for x in desl) / len(desl), 3))
    OUT.write(json.dumps(r) + "\n"); OUT.flush()
    shutil.rmtree(d, ignore_errors=True)
print("fim", COND)
