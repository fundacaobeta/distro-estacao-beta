#!/usr/bin/env python3
"""Mede perda real de texto: palavras do DOCX (lidas direto do XML, inclusive cabeçalho, rodapé, notas
e caixas de texto) que não aparecem na saída de texto do WordCraft.

Uso:   perda_pdf.py
Env:   CORPUS  diretório do corpus (padrão /corpus)
       OUT     diretório de saída (padrão /out); grava perda_texto_pdf.json
Atenção: o campo exemplo_faltam traz palavras dos documentos. Antes de versionar um resultado,
passe-o por lab/resultados/sanear.py, que remove esse campo.
"""
import zipfile, re, subprocess, glob, json, collections, os, tempfile

CORPUS = os.environ.get("CORPUS", "/corpus")
OUT = os.environ.get("OUT", "/out")
TMP = tempfile.mkdtemp()

def palavras_xml(path):
    z = zipfile.ZipFile(path)
    txt = []
    for n in z.namelist():
        if re.match(r"word/(document|header\d*|footer\d*|footnotes|endnotes)\.xml$", n):
            x = z.read(n).decode("utf8", "replace")
            # junta runs do mesmo parágrafo
            for p in re.findall(r"<w:p[ >].*?</w:p>", x, flags=re.S):
                t = "".join(re.findall(r"<w:t[^>]*>([^<]*)</w:t>", p))
                txt.append(t)
    return collections.Counter(re.findall(r"\w+", " ".join(txt).lower()))

XPDF = os.path.join(TMP, "x.pdf")
os.makedirs(OUT, exist_ok=True)
out = []
for grupo in ("pncp", "poi"):
    for f in sorted(glob.glob(f"{CORPUS}/{grupo}/docx/*.docx")):
        try:
            ref = palavras_xml(f)
        except Exception:
            continue
        subprocess.run(["timeout","60","wordcraft-nightly-cli","convert",f,XPDF],capture_output=True); p = subprocess.run(["pdftotext","-layout",XPDF,"-"], capture_output=True, text=True, errors="replace")
        if p.returncode != 0:
            continue
        wc = collections.Counter(re.findall(r"\w+", p.stdout.lower()))
        total = sum(ref.values())
        if total == 0:
            continue
        faltam = sum((ref - wc).values())
        sobram = sum((wc - ref).values())
        out.append({"grupo": grupo, "arquivo": f, "palavras": total, "faltam": faltam, "sobram": sobram,
                    "perda": round(faltam / total, 4), "exemplo_faltam": [w for w, _ in (ref - wc).most_common(8)]})
json.dump(out, open(os.path.join(OUT, "perda_texto_pdf.json"), "w"), ensure_ascii=False, indent=1)
for g in ("pncp", "poi"):
    rs = [r for r in out if r["grupo"] == g]
    if not rs:
        continue
    perdas = sorted(r["perda"] for r in rs)
    tot = sum(r["palavras"] for r in rs); fal = sum(r["faltam"] for r in rs)
    print(g, "n", len(rs), "perda total de palavras %.2f%%" % (100 * fal / tot),
          "arquivos sem perda (<0,5%)", sum(p < 0.005 for p in perdas), "com perda >5%", sum(p > 0.05 for p in perdas),
          "mediana %.4f" % perdas[len(perdas) // 2])
