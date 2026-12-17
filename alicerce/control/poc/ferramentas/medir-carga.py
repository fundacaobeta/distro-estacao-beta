#!/usr/bin/env python3
"""T3: sobe N agentes simulados (osquery-perf) contra o Fleet sem ee/ da PoC e mede servidor e MySQL.
Uso: medir-carga.py N [segundos_de_partida=120] [segundos_de_janela=180]
Amostra a cada ~5 s `docker stats` do servidor e do MySQL e três chamadas da API; ao fim, resume a partida
(do início até partida+90 s) e o regime (janela final) e agrega o campo "took" do log do servidor por rota."""
import json, os, re, statistics as st, subprocess, sys, time, urllib.request
N = int(sys.argv[1]); PART = int(sys.argv[2]) if len(sys.argv) > 2 else 120; JAN = int(sys.argv[3]) if len(sys.argv) > 3 else 180
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); os.chdir(RAIZ)
SRV, DB = "beta-control-fleet-semee", "beta-control-fleet-mysql"
U = "http://localhost:8412/api/latest/fleet"
tok = re.search(r"token:\s*(\S+)", open("segredos/fleetctl.yml").read()).group(1)
segredo = open("segredos/fleet-enroll-secret").read().strip()
def api(p):
    t0 = time.time(); r = urllib.request.Request(U + p, headers={"Authorization": "Bearer " + tok})
    try: c = urllib.request.urlopen(r, timeout=60).read(); ok = True
    except Exception as e: c = b"{}"; ok = False
    return time.time() - t0, ok, json.loads(c or b"{}")
def mem(s):
    v, u = re.match(r"([\d.]+)(\w+)", s.split("/")[0].strip()).groups()
    return float(v) * {"B": 1/1048576, "KiB": 1/1024, "MiB": 1, "GiB": 1024}[u]
def stats():
    o = subprocess.run(["docker", "stats", "--no-stream", "--format", "{{.Name}};{{.CPUPerc}};{{.MemUsage}}", SRV, DB], capture_output=True, text=True).stdout
    return {l.split(";")[0]: (float(l.split(";")[1].rstrip("%")), mem(l.split(";")[2])) for l in o.strip().splitlines()}
os.makedirs("resultados/bruto", exist_ok=True)
perf = subprocess.Popen(["segredos/osquery-perf", "--server_url", "http://localhost:8412", "--enroll_secret", segredo, "--host_count", str(N),
    "--start_period", f"{PART}s", "--os_templates", "ubuntu_22.04,rhel_9", "--seed", "42", "--http_message_signature_prob", "0"],
    stdout=open(f"resultados/bruto/carga-{N}.log", "w"), stderr=subprocess.STDOUT)
t_ini = time.time(); amostras = []
try:
    while time.time() - t_ini < PART + 90 + JAN:
        t = time.time() - t_ini; s = stats()
        lat = {}
        for nome, p in (("hosts50", "/hosts?per_page=50&order_key=hostname"), ("contagem", "/hosts/count"), ("me", "/me")):
            d, ok, _ = api(p); lat[nome] = d if ok else None
        cpu = subprocess.run(["ps", "-o", "%cpu=,rss=", "-p", str(perf.pid)], capture_output=True, text=True).stdout.split()
        amostras.append({"t": t, "srv": s.get(SRV), "db": s.get(DB), "lat": lat, "gerador": [float(x) for x in cpu] if cpu else None})
        time.sleep(max(0, 5 - (time.time() - t_ini - t)))
    _, _, on = api("/hosts/count?status=online"); _, _, tot = api("/hosts/count")
    # consultas de inventário pesadas, com o perf ainda ligado (critério proposto: até 5 s com 7.000 dispositivos)
    pesadas = []
    for pp in (100, 500, 5000):
        d, ok, r = api(f"/hosts?per_page={pp}&order_key=hostname"); pesadas.append((pp, d, ok, len(r.get("hosts", []))))
finally:
    perf.terminate(); perf.wait(timeout=30)
json.dump(amostras, open(f"resultados/bruto/carga-{N}-amostras.json", "w"))
def resumo(f, ini, fim):
    a = [x for x in amostras if ini <= x["t"] < fim and x["srv"] and x["db"]]
    def serie(k, i): return [x[k][i] for x in a]
    def lat(n): return [x["lat"][n] for x in a if x["lat"].get(n) is not None]
    f.write(f"  amostras {len(a)}\n")
    for nome, k in (("servidor Fleet", "srv"), ("MySQL", "db")):
        c, m = serie(k, 0), serie(k, 1)
        f.write(f"  {nome}: CPU média {st.mean(c):.0f}% (máx {max(c):.0f}%), RAM média {st.mean(m):.0f} MiB (máx {max(m):.0f})\n")
    g = [x["gerador"] for x in a if x["gerador"]]
    if g: f.write(f"  gerador osquery-perf (Mac): CPU média {st.mean(x[0] for x in g):.0f}% de um núcleo, RSS {max(x[1] for x in g)/1024:.0f} MiB\n")
    for n in ("hosts50", "contagem", "me"):
        l = sorted(lat(n))
        if l: f.write(f"  API {n}: mediana {st.median(l)*1000:.0f} ms, p95 {l[int(len(l)*0.95)-1]*1000:.0f} ms, máx {l[-1]*1000:.0f} ms ({len(l)} chamadas)\n")
def dur(s):
    m = re.fullmatch(r"([\d.]+)(µs|ms|s|m)", s)
    return float(m.group(1)) * {"µs": 1e-3, "ms": 1, "s": 1000, "m": 60000}[m.group(2)] if m else None
logs = subprocess.run(["docker", "logs", "--since", f"{int(JAN)+10}s", SRV], capture_output=True, text=True)
por = {}
for l in (logs.stdout + logs.stderr).splitlines():
    try: j = json.loads(l)
    except Exception: continue
    if j.get("component") == "http" and j.get("took") and dur(j["took"]) is not None:
        u = re.sub(r"/\d+", "/N", j["uri"]); por.setdefault(j["method"] + " " + u, []).append(dur(j["took"]))
with open(f"resultados/carga-{N}.txt", "w") as f:
    f.write(f"T3: {N} agentes simulados (osquery-perf, modelos ubuntu_22.04 e rhel_9, seed 42), servidor sem ee/ arm64 nativo, MySQL 8.0 (buffer pool 1 GiB), Valkey 8.1.13.\n")
    f.write(f"Hosts no Fleet: {tot.get('count')} (online {on.get('count')}). Partida {PART} s; janelas: partida = 0 a {PART+90} s; regime = últimos {JAN} s.\n")
    for pp, d, ok, n in pesadas: f.write(f"Inventário pela API, /hosts?per_page={pp}: {d*1000:.0f} ms, {n} hosts devolvidos{'' if ok else ' (FALHOU)'}\n")
    f.write("PARTIDA\n"); resumo(f, 0, PART + 90)
    f.write("REGIME\n"); resumo(f, PART + 90, 1e9)
    f.write("Latência no servidor por rota, no regime (campo took do log; só rotas com 20 ou mais chamadas), em ms:\n")
    for k, v in sorted(por.items(), key=lambda kv: -len(kv[1])):
        if len(v) >= 20:
            v = sorted(v); f.write(f"  {k}: n={len(v)}, mediana {st.median(v):.1f}, p95 {v[int(len(v)*0.95)-1]:.1f}, máx {v[-1]:.1f}\n")
print(open(f"resultados/carga-{N}.txt").read())
