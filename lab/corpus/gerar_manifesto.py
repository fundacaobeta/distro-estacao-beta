#!/usr/bin/env python3
"""Gera manifesto-pncp.csv e manifesto-poi.csv a partir de um corpus já baixado.

Uso:   gerar_manifesto.py <corpus> [saida]
         corpus  diretório com pncp/meta.jsonl, pncp/<ext>/, poi/<ext>/ e poi_<ext>.txt (listas de URL do POI)
         saida   diretório dos CSV (padrão: o diretório deste script)
Colunas: arquivo (relativo ao corpus, ex. pncp/docx/0001.docx), origem_url, nome_original, sha256, bytes, licenca_nota.
Arquivos do PNCP sem registro em meta.jsonl (os PDFs da rodada 1) entram com origem_url vazia: o sha256
identifica o arquivo, mas o baixar.py não consegue reconstruí-lo.
O POI usa poi_docx.txt, poi_pptx.txt e poi_xlsx.txt (uma URL por linha; o nome do arquivo é o fim da URL).
Os arquivos de documento não são versionados; só estes CSV."""
import csv, hashlib, json, os, sys

PNCP_LIC = "Ato oficial de licitacao publicado no PNCP (Lei 9.610/1998, art. 8o); nao redistribuir o arquivo, so URL e sha256"
PNCP_SEM = PNCP_LIC + "; origem nao registrada na coleta, nao reconstruivel"
POI_LIC = "Apache-2.0 (test-data do Apache POI; ref. trunk, o sha256 detecta mudanca)"
CAMPOS = ["arquivo", "origem_url", "nome_original", "sha256", "bytes", "licenca_nota"]


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def escreve(path, linhas):
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, CAMPOS, lineterminator="\n")
        w.writeheader()
        w.writerows(sorted(linhas, key=lambda r: r["arquivo"]))
    print(path, len(linhas), "linhas")


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    raiz = sys.argv[1]
    saida = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.abspath(__file__))
    # PNCP
    meta = {}
    for l in open(os.path.join(raiz, "pncp", "meta.jsonl"), encoding="utf-8"):
        m = json.loads(l)
        meta[m["arquivo"].split("/pncp/", 1)[-1] if "/pncp/" in m["arquivo"] else m["arquivo"]] = m
    linhas = []
    for ext in sorted(os.listdir(os.path.join(raiz, "pncp"))):
        d = os.path.join(raiz, "pncp", ext)
        if not os.path.isdir(d):
            continue
        for nome in sorted(os.listdir(d)):
            rel = f"{ext}/{nome}"
            p = os.path.join(d, nome)
            m = meta.get(rel)
            linhas.append({"arquivo": "pncp/" + rel, "origem_url": m["origem"] if m else "",
                           "nome_original": m["nome_original"] if m else "", "sha256": sha(p),
                           "bytes": os.path.getsize(p), "licenca_nota": PNCP_LIC if m else PNCP_SEM})
    escreve(os.path.join(saida, "manifesto-pncp.csv"), linhas)
    # POI
    linhas = []
    for ext in ("docx", "pptx", "xlsx"):
        for u in open(os.path.join(raiz, f"poi_{ext}.txt"), encoding="utf-8"):
            u = u.strip()
            if not u:
                continue
            nome = u.rsplit("/", 1)[-1]
            p = os.path.join(raiz, "poi", ext, nome)
            linhas.append({"arquivo": f"poi/{ext}/{nome}", "origem_url": u, "nome_original": nome, "sha256": sha(p),
                           "bytes": os.path.getsize(p), "licenca_nota": POI_LIC})
    escreve(os.path.join(saida, "manifesto-poi.csv"), linhas)


main()
