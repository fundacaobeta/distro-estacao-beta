#!/usr/bin/env python3
"""Consulta o CATMAT (Compras.gov.br, dados abertos) e gera itens-catmat.csv.

Uso: coletar_catmat.py [--pdm 6661 --pdm 8435 ...] [--saida itens-catmat.csv]
Pega todas as paginas de cada PDM e grava os itens ativos cuja descricao traz
"SISTEMA OPERACIONAL: OPEN SOURCE". Tambem imprime, por PDM, quantos itens
existem por tipo de sistema operacional. Nao precisa de chave de acesso.
"""
import argparse, csv, json, re, sys, time, urllib.request

URL = "https://dadosabertos.compras.gov.br/modulo-material/4_consultarItemMaterial"


def pagina(pdm, n, tam):
    u = f"{URL}?codigoPdm={pdm}&pagina={n}&tamanhoPagina={tam}"
    for tentativa in range(4):
        try:
            with urllib.request.urlopen(u, timeout=60) as r:
                return json.load(r)
        except Exception as e:
            if tentativa == 3:
                raise
            time.sleep(2 * (tentativa + 1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pdm", action="append", type=int)
    ap.add_argument("--saida", default="itens-catmat.csv")
    ap.add_argument("--tamanho", type=int, default=500)
    a = ap.parse_args()
    pdms = a.pdm or [6661, 8435, 6484, 13156, 9726]
    campos = ["codigoPdm", "nomePdm", "codigoItem", "statusItem", "so", "ram", "armazenamento_ssd", "garantia", "codigo_ncm", "aplica_margem_preferencia", "descricaoItem", "dataHoraAtualizacao"]
    linhas = []
    for pdm in pdms:
        n, total, itens = 1, None, []
        while True:
            j = pagina(pdm, n, a.tamanho)
            itens += j["resultado"]
            if n >= j.get("totalPaginas", 1):
                break
            n += 1
        cont = {}
        for it in itens:
            d = it["descricaoItem"]
            m = re.search(r"SISTEMA OPERACIONAL: ([^,]+)", d)
            so = m.group(1).strip() if m else "(sem informacao)"
            cont[(so, it["statusItem"])] = cont.get((so, it["statusItem"]), 0) + 1
            if so == "OPEN SOURCE" and it["statusItem"]:
                g = lambda k: (re.search(k + r": ([^,]+)", d) or [None, ""])[1].strip()
                linhas.append({"codigoPdm": pdm, "nomePdm": it["nomePdm"].strip('"'), "codigoItem": it["codigoItem"],
                               "statusItem": "ativo", "so": so, "ram": g("MEMÓRIA RAM"), "armazenamento_ssd": g("ARMAZENAMENTO SSD"),
                               "garantia": g("GARANTIA ON SITE"), "codigo_ncm": it.get("codigo_ncm"), "aplica_margem_preferencia": it.get("aplica_margem_preferencia"), "descricaoItem": d.strip(), "dataHoraAtualizacao": it["dataHoraAtualizacao"]})
        print(f"PDM {pdm}: {len(itens)} itens", file=sys.stderr)
        for (so, st), c in sorted(cont.items()):
            print(f"   {so} ativo={st}: {c}", file=sys.stderr)
    linhas.sort(key=lambda r: (r["codigoPdm"], r["codigoItem"]))
    with open(a.saida, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=campos)
        w.writeheader(); w.writerows(linhas)
    print(f"{len(linhas)} itens OPEN SOURCE ativos gravados em {a.saida}", file=sys.stderr)


main()
