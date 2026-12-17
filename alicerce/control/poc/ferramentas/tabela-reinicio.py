#!/usr/bin/env python3
"""Junta resultados/reinicio-*.txt numa tabela única em Markdown (ESTUDO.md §16.4).
Uso: tabela-reinicio.py [rótulo ...]   (sem argumentos, usa a lista fixa abaixo, na ordem de leitura; ignora rótulo sem arquivo)
Colunas: tempo até 100% dos agentes vistos (e dos detalhes), pico de CPU (% de um núcleo) e de RAM do servidor e do MySQL na janela do evento,
latência máxima de /hosts?per_page=50 na janela, erros vistos pelos agentes (5xx, 429, sem resposta), agentes de fora (de N, no fim)."""
import re, sys, os

ORDEM = ["base-2000-segunda2", "base-2000-semchaves", "base-2000-semchaves-repeticao", "base-2000-servidor",
         "jitter60-2000-segunda", "jitter60-2000-semchaves", "jitter300-2000-segunda", "jitter300-2000-semchaves",
         "mysql60-2000-semchaves", "mysql30-2000-semchaves", "mysql30-2000-segunda",
         "cpu1-2000-semchaves", "pool20-2000-semchaves", "mem512-2000-semchaves",
         "base-5000-segunda", "base-5000-semchaves", "jitter300-5000-semchaves"]
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

def le(rot):
    p = os.path.join(RAIZ, "resultados", f"reinicio-{rot}.txt")
    if not os.path.exists(p): return None
    t = open(p).read(); d = {"rot": rot}
    d["cenario"] = re.search(r"cenário (\w+)", t).group(1)
    d["n"] = int(re.search(r"(\d+) agentes osquery-perf", t).group(1))
    d["partida"] = re.search(r"partida dos agentes (\d+) s", t).group(1)
    d["chaves"] = "não" if "NÃO guardadas" in t else "sim"
    d["maxconn"] = re.search(r"max_connections (\d+)", t).group(1)
    bloco = t.split("Tempo até a atualização")[0]
    m = re.search(r"  100%: (.*)", bloco); d["t100"] = m.group(1).strip() if m else "?"
    m = re.search(r"atualização dos detalhes.*?\n(?:.*\n){3}  100%: (.*)", t); d["d100"] = m.group(1).strip() if m else "-"
    m = re.search(r"Vistos no fim: (\d+) de (\d+) \(faltaram (\d+)\); detalhes atualizados: (\d+)", t)
    if m: d["fora"] = int(m.group(3)); d["det"] = int(m.group(4))
    else:
        m = re.search(r"Vistos no fim: (\d+) de (\d+) \(faltaram (\d+)\)", t); d["fora"] = int(m.group(3)); d["det"] = None
    j = t.split("Janela do evento")[1].split("Depois (regime)")[0]
    m = re.search(r"servidor Fleet: CPU média \d+% \(pico (\d+)%.*RAM média \d+ MiB \(pico (\d+)\)", j); d["srv"] = (m.group(1), m.group(2)) if m else ("?", "?")
    m = re.search(r"MySQL: CPU média \d+% \(pico (\d+)%.*RAM média \d+ MiB \(pico (\d+)\)", j); d["db"] = (m.group(1), m.group(2)) if m else ("?", "?")
    m = re.search(r"máx (\d+) ms \((\d+) chamadas, (\d+) sem resposta", j); d["lat"] = (m.group(1), m.group(3)) if m else ("?", "?")
    er = t.split("Erros vistos pelos agentes")[1].split("Erros (nível error)")[0]
    sem = http = 0
    for m in re.finditer(r"^  (sem resposta \(.*?\)|\d{3}) (?:depois|durante a queda): (\d+) ", er, re.M):
        if m.group(1).startswith("sem resposta"): sem += int(m.group(2))
        else: http += int(m.group(2))
    partes = []
    if sem: partes.append(f"{sem} sem resposta")
    if http: partes.append(f"{http} HTTP 401/4xx")
    d["erros"] = "; ".join(partes) or "0"
    m = re.search(r"total 5xx: (\d+); total 429: (\d+)", er)
    if m and (m.group(1) != "0" or m.group(2) != "0"): d["erros"] += f"; 5xx {m.group(1)}, 429 {m.group(2)}"
    return d

def main():
    rots = sys.argv[1:] or ORDEM
    print("| Caso | Agentes | Partida | Chaves | Todos vistos em | Detalhes 100% em | Servidor pico CPU / RAM | MySQL pico CPU / RAM | API máx (sem resposta) | Erros dos agentes | Agentes de fora |")
    print("|---|---|---|---|---|---|---|---|---|---|---|")
    for r in rots:
        d = le(r)
        if not d: continue
        det = d["d100"] if d["cenario"] == "segunda" else "-"
        if d["cenario"] == "segunda" and "NÃO" in det and d["det"] is not None: det += f" ({d['det']} de {d['n']})"
        fora = f"{d['fora']} vistos" + (f"; detalhes {d['n'] - d['det']}" if d["det"] is not None and d["det"] < d["n"] else "")
        print(f"| {r} | {d['n']} | {d['partida']} s | {d['chaves']} | {d['t100']} | {det} | {d['srv'][0]}% / {d['srv'][1]} MiB | {d['db'][0]}% / {d['db'][1]} MiB | "
              f"{int(d['lat'][0])/1000:.1f} s ({d['lat'][1]}) | {d['erros']} | {fora} |")

main()
