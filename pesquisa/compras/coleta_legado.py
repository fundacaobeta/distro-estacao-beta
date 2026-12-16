#!/usr/bin/env python3
"""Itens de pregão (Decreto 7.174, TI) do SIASG legado, 2015-2021, filtrando computadores.

Uso:   coleta_legado.py
Env:   PNCP_OUT   diretório de saída (padrão ./dados); grava legado.jsonl (sobrescreve)
       ANO_INI, ANO_FIM  intervalo de anos (padrão 2015 e 2021)
Dados brutos ficam fora do git."""
import json, os, time, urllib.request, sys, re, calendar

URL = ("https://dadosabertos.compras.gov.br/modulo-legado/4_consultarItensPregoes?pagina={p}&tamanhoPagina=500"
       "&decreto_7174=true&dt_hom_inicial={a}&dt_hom_final={b}")
PAT = re.compile(r"MICRO ?COMPUTADOR|NOTEBOOK|COMPUTADOR PORT|ESTA[CÇ][AÃ]O (DE )?TRABALHO|ALL IN ONE|THIN CLIENT|CHROMEBOOK|LAPTOP|COMPUTADOR", re.I)
EXCL = re.compile(r"SERVIDOR|MANUTEN|CARTUCHO|TONER|MOUSE|TECLADO|MONITOR\b(?!.*COMPUTADOR)|ESTABILIZADOR|NOBREAK|CABO|MEM[OÓ]RIA|SOFTWARE|LOCA[CÇ][AÃ]O", re.I)


def get(url):
    for i in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "estacao-beta-pesquisa"}), timeout=240) as r:
                return json.loads(r.read())
        except Exception as e:
            print("retry", i, e, file=sys.stderr); time.sleep(4 * (i + 1))
    return None


OUT = os.environ.get("PNCP_OUT", "dados")
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "legado.jsonl"), "w") as f:
    for y in range(int(os.environ.get("ANO_INI", "2015")), int(os.environ.get("ANO_FIM", "2021")) + 1):
        for m in range(1, 13):
            a = f"{y}-{m:02d}-01"; b = f"{y}-{m:02d}-{calendar.monthrange(y, m)[1]}"
            p, n = 1, 0
            while True:
                d = get(URL.format(p=p, a=a, b=b))
                if not d:
                    print("falhou", a, p, flush=True); break
                for r in d.get("resultado", []):
                    txt = (r.get("descricao_item") or "") + " " + (r.get("descricao_detalhada_item") or "")
                    if PAT.search(r.get("descricao_item") or "") and not EXCL.search(r.get("descricao_item") or ""):
                        r["_mes"] = a[:7]; f.write(json.dumps(r, ensure_ascii=False) + "\n"); n += 1
                if p >= (d.get("totalPaginas") or 0):
                    break
                p += 1; time.sleep(0.3)
            f.flush(); print(a[:7], "paginas", p, "computadores", n, flush=True)
