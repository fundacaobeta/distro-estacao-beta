#!/usr/bin/env python3
"""Normaliza preco.jsonl e legado.jsonl e imprime as tabelas da issue #36 (RAM, disco, SO, núcleos, preço, esferas).

Uso:   analise.py
Env:   PNCP_OUT  diretório com preco.jsonl e legado.jsonl (padrão ./dados); grava registros_normalizados.json
       RESUMO    CSV agregado pequeno (padrão: resumo-anual.csv ao lado deste script), este sim versionado
Colunas do CSV: indicador, ano, categoria, valor, n_registros, quantidade, onde valor é % da quantidade (ram, disco,
so, nuc; o campo "desconhecido" é a % sem informação), preço mediano em R$ (preco_mediano_*) ou unidades (qtd_esfera_*).
A saída de texto é a mesma da rodada 1 (analise-rodada-1.txt)."""
import csv, json, os, re, collections, statistics, unicodedata

OUT = os.environ.get("PNCP_OUT", "dados")
RESUMO = os.environ.get("RESUMO", os.path.join(os.path.dirname(os.path.abspath(__file__)), "resumo-anual.csv"))
CSV = []  # (indicador, ano, categoria, valor, n_registros, quantidade)

def norm(s):
    s = unicodedata.normalize("NFKD", s or "").encode("ascii", "ignore").decode().upper()
    return re.sub(r"\s+", " ", s)

def campo(t, nome):
    m = re.search(nome + r"[: ]+([^,]+)", t)
    return m.group(1).strip() if m else ""

def ram(t):
    v = campo(t, "MEMORIA RAM")
    if not v: return "?"
    if "SUPERIOR A 8" in v: return ">8"
    if "5 A 8" in v: return "5-8"
    if "ATE 4" in v: return "<=4"
    m = re.search(r"(\d+)\s*(GB|MB)?", v)
    if m:
        n = int(m.group(1)); n = n / 1024 if (m.group(2) == "MB" or n >= 256) else n
        return "<=4" if n <= 4 else "5-8" if n <= 8 else ">8"
    return "?"

def disco(t):
    s = campo(t, "ARMAZENAMENTO SSD"); h = campo(t, "ARMAZENAMENTO HDD")
    has_s = bool(s) and "SEM" not in s; has_h = bool(h) and "SEM" not in h
    if not s and not h:
        has_s = "SSD" in t; has_h = bool(re.search(r"DISCO RIGIDO|HDD|HD ", t))
    return "SSD+HDD" if has_s and has_h else "SSD" if has_s else "HDD" if has_h else "?"

def so(t):
    v = campo(t, "SISTEMA OPERACIONAL")
    if "PROPRIET" in v: return "proprietario"
    if "OPEN" in v or "LIVRE" in v or "LINUX" in v: return "livre"
    if "SEM" in v: return "sem"
    if "WINDOWS" in t: return "proprietario"
    if "LINUX" in t: return "livre"
    return "?"

def nucleos(t):
    v = campo(t, "NUCLEOS POR PROCESSADOR")
    if "SUPERIOR A 8" in v: return ">8"
    if "4 A 8" in v: return "4-8"
    if "ATE 4" in v: return "<=4"
    return "?"

EXC = re.compile(r"ACESSORIO|GABINETE|MONITOR COMPUTADOR|BATERIA|CONJUNTO ATUALIZA|LICENCIAMENTO|COMPONENTE|MEMORIA ADICIONAL")
reg = []
for l in open(os.path.join(OUT, "preco.jsonl")):
    r = json.loads(l)
    if r["_tipo"] not in ("desktop", "notebook", "all-in-one"): continue
    t = norm(r["descricaoItem"]); a = (r.get("dataCompra") or "")[:4]
    if not a: continue
    reg.append(dict(ano=int(a), tipo=r["_tipo"], esf=r["esfera"], q=r.get("quantidade") or 0, p=r.get("precoUnitario") or 0,
                    t=t, fonte="pesquisa-preco", marca=norm(r.get("marca"))))
for l in open(os.path.join(OUT, "legado.jsonl")):
    r = json.loads(l)
    d = norm(r["descricao_item"])
    if EXC.search(d): continue
    a = int(r["_mes"][:4])
    if a >= 2021: continue  # 2021+ vem da pesquisa de preço
    t = norm(r.get("descricao_detalhada_item")) or d
    tipo = "notebook" if "NOTEBOOK" in d or "PORTATIL" in d or "LAPTOP" in d else "desktop"
    try: q = float(r.get("quantidade_item") or 0)
    except: q = 0
    try: p = float(r.get("valor_homologado_item") or 0)
    except: p = 0
    if r.get("situacao_item") != "homologado": continue
    reg.append(dict(ano=a, tipo=tipo, esf="F", q=q, p=p, t=t, fonte="siasg-legado", marca=""))

for r in reg:
    r.update(ram=ram(r["t"]), disco=disco(r["t"]), so=so(r["t"]), nuc=nucleos(r["t"]))

def tab(chave, cats):
    print(f"\n== {chave} (% da quantidade comprada, desconhecido excluído) ==")
    print("ano  n_reg  qtd     " + "  ".join(f"{c:>8}" for c in cats) + "   %desconh")
    for a in sorted(set(r["ano"] for r in reg)):
        rs = [r for r in reg if r["ano"] == a and r["q"] > 0 and r["q"] < 100000]
        tot = sum(r["q"] for r in rs); known = sum(r["q"] for r in rs if r[chave] != "?")
        if not known: continue
        print(f"{a} {len(rs):6d} {int(tot):7d} " + "  ".join(f"{100*sum(r['q'] for r in rs if r[chave]==c)/known:8.1f}" for c in cats) + f"   {100*(1-known/tot):6.1f}")
        for c in cats:
            CSV.append((chave, a, c, round(100*sum(r['q'] for r in rs if r[chave]==c)/known, 1), len(rs), int(tot)))
        CSV.append((chave, a, "desconhecido", round(100*(1-known/tot), 1), len(rs), int(tot)))

tab("ram", ["<=4", "5-8", ">8"])
tab("disco", ["HDD", "SSD", "SSD+HDD"])
tab("so", ["proprietario", "livre", "sem"])
tab("nuc", ["<=4", "4-8", ">8"])

print("\n== preço unitário mediano (R$) desktop / notebook, registros com preço>300 ==")
for a in sorted(set(r["ano"] for r in reg)):
    out = []
    for tp in ("desktop", "notebook"):
        ps = [r["p"] for r in reg if r["ano"] == a and r["tipo"] == tp and 300 < r["p"] < 100000]
        out.append(f"{tp}: {statistics.median(ps):8.0f} (n={len(ps)})" if ps else f"{tp}: -")
        if ps: CSV.append(("preco_mediano_" + tp, a, "", round(statistics.median(ps)), len(ps), ""))
    print(a, " | ".join(out))

print("\n== quantidade por esfera (pesquisa de preço, 2021+) ==")
c = collections.Counter()
for r in reg:
    if r["fonte"] == "pesquisa-preco" and r["q"] < 100000: c[(r["ano"], r["esf"])] += r["q"]
for a in sorted(set(k[0] for k in c)):
    print(a, {e: int(c[(a, e)]) for e in "MEF"})
    for e in "MEF": CSV.append(("qtd_esfera_" + e, a, "", int(c[(a, e)]), "", ""))
print("\n== marcas mais frequentes (2021+, por quantidade) ==")
m = collections.Counter()
for r in reg:
    if r["marca"] and r["q"] < 100000: m[r["marca"][:20]] += r["q"]
print(m.most_common(12))
json.dump([{k: v for k, v in r.items() if k != "t"} for r in reg], open(os.path.join(OUT, "registros_normalizados.json"), "w"))
with open(RESUMO, "w", newline="") as f:
    w = csv.writer(f, lineterminator="\n")
    w.writerow(["indicador", "ano", "categoria", "valor", "n_registros", "quantidade"])
    w.writerows(CSV)
