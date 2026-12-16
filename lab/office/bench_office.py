#!/usr/bin/env python3
"""Benchmark de compatibilidade dos apps de escritório do ArtCraft (roda dentro do contêiner beta-lab).

Uso:   bench_office.py [word|grid|deck|pdf|tudo]      (padrão: tudo)
Env:   CORPUS  diretório do corpus (padrão /corpus; contém pncp/<ext>/ e poi/<ext>/, ver lab/corpus/baixar.py)
       OUT     diretório de saída do office.jsonl (padrão /out)
       TIMEOUT tempo limite por comando, em segundos (padrão 90)
Exemplo (a partir de lab/office, com a imagem beta-lab:<tag> construída):
  docker run --rm -v "$PWD/../corpus/dados:/corpus:ro" -v "$PWD/saida:/out" -v "$PWD:/lab:ro" \
      beta-lab:<tag> python3 /lab/bench_office.py word
Saída: $OUT/office.jsonl, um objeto por documento (contrato em docs/specs/laboratorio/laboratorio-e-benchmarks/plan.md)."""
import json, os, re, subprocess, sys, glob, difflib, tempfile, time

CORPUS = os.environ.get("CORPUS", "/corpus")
OUT = os.environ.get("OUT", "/out")
os.makedirs(OUT, exist_ok=True)
TMP = tempfile.mkdtemp()
TIMEOUT = int(os.environ.get("TIMEOUT", "90"))


def run(cmd):
    """Executa com /usr/bin/time; devolve (exit, segundos, maxrss_kb, stdout, stderr)."""
    tf = os.path.join(TMP, "time.txt")
    full = ["timeout", str(TIMEOUT), "/usr/bin/time", "-f", "%e %M", "-o", tf] + cmd
    p = subprocess.run(full, capture_output=True, text=True, errors="replace")
    seg, rss = None, None
    try:
        a = open(tf).read().strip().split()[-2:]
        seg, rss = float(a[0]), int(a[1])
    except Exception:
        pass
    return p.returncode, seg, rss, p.stdout, p.stderr[-600:]


def norm_words(t):
    return re.findall(r"\w+", (t or "").lower())


def sim(a, b):
    wa, wb = norm_words(a), norm_words(b)
    if not wa and not wb:
        return 1.0
    if not wa or not wb:
        return 0.0
    return difflib.SequenceMatcher(None, wa, wb, autojunk=False).ratio()


def docx_text(path):
    try:
        import docx
        d = docx.Document(path)
        parts = [p.text for p in d.paragraphs]
        for t in d.tables:
            for row in t.rows:
                for c in row.cells:
                    parts.append(c.text)
        return "\n".join(parts)
    except Exception:
        return None


res = open(f"{OUT}/office.jsonl", "w")


def word(path, grupo):
    ext = path.rsplit(".", 1)[-1].lower()
    r = {"app": "wordcraft", "grupo": grupo, "arquivo": path, "ext": ext, "bytes": os.path.getsize(path)}
    code, seg, rss, out, err = run(["wordcraft-nightly-cli", "text", path])
    r.update(abre_exit=code, abre_s=seg, abre_rss_kb=rss)
    texto_wc = out if code == 0 else ""
    pdf = os.path.join(TMP, "o.pdf")
    code, seg, rss, out, err = run(["wordcraft-nightly-cli", "convert", path, pdf, "--strict"])
    r.update(pdf_exit=code, pdf_s=seg, pdf_rss_kb=rss, pdf_err=err[-300:] if code else "")
    if code == 3:
        m = re.search(r"\{.*\}\s*$", err.strip())
        if m:
            try:
                j = json.loads(m.group(0))
                r.update(faltam_glifos=j.get("total_missing_glyphs"), faltam_imagens=j.get("total_missing_pictures"))
            except Exception:
                pass
        code2, _, _, _, _ = run(["wordcraft-nightly-cli", "convert", path, pdf])
        r["pdf_sem_strict_exit"] = code2
    if ext == "docx":
        ref = docx_text(path)
        r["ref_ok"] = ref is not None
        if ref is not None and texto_wc:
            r["texto_sim"] = round(sim(ref, texto_wc), 4)
        rt = os.path.join(TMP, "rt.docx")
        code, seg, rss, out, err = run(["wordcraft-nightly-cli", "convert", path, rt])
        r["rt_exit"] = code
        if code == 0 and ref is not None:
            t2 = docx_text(rt)
            r["rt_sim"] = round(sim(ref, t2), 4) if t2 is not None else 0.0
            r["rt_python_docx_abre"] = t2 is not None
    res.write(json.dumps(r, ensure_ascii=False) + "\n"); res.flush()


def grid(path, grupo):
    r = {"app": "gridcraft", "grupo": grupo, "arquivo": path, "ext": path.rsplit(".", 1)[-1].lower(), "bytes": os.path.getsize(path)}
    code, seg, rss, out, err = run(["gridcraft-nightly-cli", "info", path, "--json"])
    r.update(abre_exit=code, abre_s=seg, abre_rss_kb=rss)
    code, seg, rss, out, err = run(["gridcraft-nightly-cli", "check", path, "--json"])
    r.update(check_exit=code, check_s=seg, check_rss_kb=rss)
    try:
        j = json.loads(out)
        r["check_resumo"] = {k: j[k] for k in list(j)[:8]} if isinstance(j, dict) else str(j)[:300]
    except Exception:
        r["check_saida"] = (out or err)[-300:]
    pdf = os.path.join(TMP, "g.pdf")
    code, seg, rss, out, err = run(["gridcraft-nightly-cli", "convert", path, pdf])
    r.update(pdf_exit=code, pdf_s=seg, pdf_rss_kb=rss)
    res.write(json.dumps(r, ensure_ascii=False) + "\n"); res.flush()


def deck(path, grupo):
    r = {"app": "deckcraft", "grupo": grupo, "arquivo": path, "ext": "pptx", "bytes": os.path.getsize(path)}
    code, seg, rss, out, err = run(["deckcraft-nightly-cli", "info", path])
    r.update(abre_exit=code, abre_s=seg, abre_rss_kb=rss)
    pdf = os.path.join(TMP, "d.pdf")
    code, seg, rss, out, err = run(["deckcraft-nightly-cli", "convert", path, pdf])
    r.update(pdf_exit=code, pdf_s=seg, pdf_rss_kb=rss, pdf_err=err[-200:] if code else "")
    rt = os.path.join(TMP, "rt.pptx")
    code, seg, rss, out, err = run(["deckcraft-nightly-cli", "convert", path, rt])
    r["rt_exit"] = code
    res.write(json.dumps(r, ensure_ascii=False) + "\n"); res.flush()


def pdfc(path, grupo):
    r = {"app": "pdfcraft", "grupo": grupo, "arquivo": path, "ext": "pdf", "bytes": os.path.getsize(path)}
    code, seg, rss, out, err = run(["pdfcraft-nightly-cli", "info", path])
    r.update(abre_exit=code, abre_s=seg, abre_rss_kb=rss)
    code, seg, rss, out, err = run(["pdfcraft-nightly-cli", "text", path])
    r.update(texto_exit=code, texto_s=seg, texto_rss_kb=rss, texto_chars=len(out or ""))
    png = os.path.join(TMP, "p.png")
    code, seg, rss, out, err = run(["pdfcraft-nightly-cli", "render", path, "--page", "1", "--dpi", "96", "--out", png])
    r.update(render_exit=code, render_s=seg, render_rss_kb=rss)
    res.write(json.dumps(r, ensure_ascii=False) + "\n"); res.flush()


alvo = sys.argv[1] if len(sys.argv) > 1 else "tudo"
for grupo in ("pncp", "poi"):
    for ext in ("docx", "doc", "odt", "rtf"):
        if alvo in ("tudo", "word"):
            for f in sorted(glob.glob(f"{CORPUS}/{grupo}/{ext}/*")):
                word(f, grupo)
    if alvo in ("tudo", "grid"):
        for ext in ("xlsx", "xls", "ods"):
            for f in sorted(glob.glob(f"{CORPUS}/{grupo}/{ext}/*")):
                grid(f, grupo)
    if alvo in ("tudo", "deck"):
        for f in sorted(glob.glob(f"{CORPUS}/{grupo}/pptx/*")):
            deck(f, grupo)
    if alvo in ("tudo", "pdf"):
        for f in sorted(glob.glob(f"{CORPUS}/{grupo}/pdf/*")):
            pdfc(f, grupo)
print("fim", flush=True)
