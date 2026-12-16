#!/usr/bin/env python3
"""Coleta compras de computadores no PNCP (busca + itens) para análise de parque e obsolescência.

Uso:   coleta.py [busca|itens|tudo]        (padrão: tudo)
Env:   PNCP_OUT  diretório de saída (padrão ./dados); grava busca.jsonl e itens.jsonl
       POR_ANO   compras sorteadas por ano para baixar os itens (padrão 400; semente fixa 42)
Retoma de onde parou: compras já gravadas são puladas. Páginas que falham após as retentativas
são avisadas no stderr; repita o comando para completá-las. Dados brutos ficam fora do git."""
import json, time, random, sys, urllib.request, urllib.parse, os

BASE = "https://pncp.gov.br/api"
OUT = os.environ.get("PNCP_OUT", "dados")
os.makedirs(OUT, exist_ok=True)
QUERIES = ["microcomputador", "notebook", "computador desktop", "chromebook", "thin client"]
ANOS = range(2021, 2027)


def get(url, tries=6):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "estacao-beta-pesquisa/0.1"})
            with urllib.request.urlopen(req, timeout=60) as r:
                body = r.read()
                if not body:
                    raise ValueError("vazio")
                return json.loads(body)
        except Exception as e:  # noqa
            time.sleep(1.5 * (i + 1))
    return None


def busca():
    path = f"{OUT}/busca.jsonl"
    seen = set()
    if os.path.exists(path):
        for l in open(path):
            seen.add(json.loads(l)["numero_controle_pncp"])
    f = open(path, "a")
    for q in QUERIES:
        for ano in ANOS:
            pag = 1
            while True:
                qs = urllib.parse.urlencode({"q": q, "tipos_documento": "edital", "anos": ano,
                                             "pagina": pag, "tam_pagina": 100})
                d = get(f"{BASE}/search/?{qs}")
                if d is None:
                    print("falhou", q, ano, pag, file=sys.stderr); break
                items = d.get("items", [])
                for it in items:
                    k = it["numero_controle_pncp"]
                    if k in seen:
                        continue
                    seen.add(k)
                    keep = {x: it.get(x) for x in ["numero_controle_pncp", "orgao_cnpj", "orgao_nome", "ano",
                            "numero_sequencial", "esfera_id", "uf", "municipio_nome", "description",
                            "data_publicacao_pncp", "valor_total_estimado", "valor_total_homologado",
                            "modalidade_licitacao_nome", "srp", "unidade_nome"]}
                    keep["query"] = q
                    f.write(json.dumps(keep, ensure_ascii=False) + "\n")
                print(q, ano, pag, len(items), d.get("total"), flush=True)
                if len(items) < 100 or pag * 100 >= d.get("total", 0) or pag >= 100:
                    break
                pag += 1
                time.sleep(0.3)
    f.close()


def itens(por_ano=400):
    rows = [json.loads(l) for l in open(f"{OUT}/busca.jsonl")]
    random.seed(42)
    by = {}
    for r in rows:
        by.setdefault(str(r["ano"]), []).append(r)
    path = f"{OUT}/itens.jsonl"
    done = set()
    if os.path.exists(path):
        for l in open(path):
            done.add(json.loads(l)["_compra"])
    f = open(path, "a")
    for ano, lst in sorted(by.items()):
        random.shuffle(lst)
        for r in lst[:por_ano]:
            k = r["numero_controle_pncp"]
            if k in done:
                continue
            url = f"{BASE}/pncp/v1/orgaos/{r['orgao_cnpj']}/compras/{r['ano']}/{r['numero_sequencial']}/itens?pagina=1&tamanhoPagina=500"
            d = get(url, tries=3)
            if not isinstance(d, list):
                continue
            for it in d:
                it2 = {x: it.get(x) for x in ["numeroItem", "descricao", "informacaoComplementar", "quantidade",
                       "valorUnitarioEstimado", "valorTotal", "situacaoCompraItemNome", "unidadeMedida"]}
                it2.update(_compra=k, _ano=r["ano"], _esfera=r["esfera_id"], _uf=r["uf"])
                f.write(json.dumps(it2, ensure_ascii=False) + "\n")
            f.flush()
            time.sleep(0.2)
        print("itens ano", ano, "ok", flush=True)
    f.close()


if __name__ == "__main__":
    etapa = sys.argv[1] if len(sys.argv) > 1 else "tudo"
    if etapa in ("busca", "tudo"):
        busca()
    if etapa in ("itens", "tudo"):
        itens(int(os.environ.get("POR_ANO", "400")))
