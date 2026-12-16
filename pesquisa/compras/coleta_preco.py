#!/usr/bin/env python3
"""Coleta registros do módulo pesquisa-preço (Compras.gov.br) para PDMs de computadores.

Uso:   coleta_preco.py
Env:   PNCP_OUT  diretório de saída (padrão ./dados); grava preco.jsonl (sobrescreve)
       PDMS      lista "codigo:tipo,codigo:tipo" para trocar os PDMs (padrão: os 8 do dicionário abaixo)
Dados brutos (dezenas de MB) ficam fora do git."""
import json, os, time, urllib.request, sys

PDMS = {"6661": "desktop", "6484": "all-in-one", "13156": "notebook", "9726": "notebook",
        "8435": "notebook", "17186": "computador", "5521": "computador", "19246": "tablet"}
URL = "https://dadosabertos.compras.gov.br/modulo-pesquisa-preco/1_consultarMaterial?pagina={p}&tamanhoPagina=500&tipo=codigoPdm&codigo={c}"


def get(url):
    for i in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "estacao-beta-pesquisa"}), timeout=180) as r:
                return json.loads(r.read())
        except Exception as e:
            print("retry", i, e, file=sys.stderr)
            time.sleep(3 * (i + 1))
    return None


if os.environ.get("PDMS"):
    PDMS = dict(x.split(":") for x in os.environ["PDMS"].split(","))
OUT = os.environ.get("PNCP_OUT", "dados")
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "preco.jsonl"), "w") as f:
    for c, tipo in PDMS.items():
        p = 1
        while True:
            d = get(URL.format(p=p, c=c))
            if not d:
                print("falhou", c, p, flush=True); break
            for r in d.get("resultado", []):
                r["_tipo"] = tipo; r["_pdm"] = c
                r.pop("objetoCompra", None)
                f.write(json.dumps(r, ensure_ascii=False) + "\n")
            print(c, tipo, p, d.get("totalPaginas"), d.get("totalRegistros"), flush=True)
            if p >= (d.get("totalPaginas") or 0):
                break
            p += 1
            time.sleep(0.5)
