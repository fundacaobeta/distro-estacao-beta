#!/usr/bin/env python3
"""T3, reinício coletivo: mede o que acontece quando todos os agentes voltam ao mesmo tempo.
Uso: medir-reinicio.py <cenario> N <rotulo> [--partida SEG] [--sem-chaves] [--perf-extra "--flag x"] [--queda SEG] [--limite SEG]
Cenários:
  segunda    "segunda-feira 8h": os agentes estão parados (hosts offline, detalhes com 2 dias), e todos sobem juntos
             (osquery-perf --start_period = --partida, padrão 5 s). Com chaves guardadas (node_key_file), como o osquery real.
             --sem-chaves: pior caso, todos se inscrevem de novo (estado perdido).
  servidor   o servidor sai do ar por --queda segundos (padrão 30) com todos os agentes conectados, e volta.
Mede: tempo até 50/90/99/100% dos agentes terem sido vistos de novo, CPU e RAM do servidor e do MySQL, conexões no MySQL,
erros por código HTTP vistos pelos agentes (5xx, 429 etc.), erros no log do servidor, latência da API de leitura.
Dados brutos em resultados/bruto/reinicio-<rotulo>-*, resumo em resultados/reinicio-<rotulo>.txt. O servidor é o contêiner
beta-control-fleet-semee* que estiver no ar. A senha do MySQL vem de fleet/.env (laboratório)."""
import argparse, collections, json, os, re, signal, statistics as st, subprocess, sys, time, urllib.request, datetime

ap = argparse.ArgumentParser()
ap.add_argument("cenario", choices=["segunda", "servidor"]); ap.add_argument("n", type=int); ap.add_argument("rotulo")
ap.add_argument("--partida", type=int, default=5); ap.add_argument("--sem-chaves", action="store_true")
ap.add_argument("--perf-extra", default=""); ap.add_argument("--queda", type=int, default=30)
ap.add_argument("--limite", type=int, default=900); ap.add_argument("--depois", type=int, default=60)
a = ap.parse_args()
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); os.chdir(RAIZ)
N = a.n; REAIS = (1, 2, 3)  # ids dos 3 hosts reais (estações de teste)
DB = "beta-control-fleet-mysql"
senha = re.search(r"=(\S+)", open("fleet/.env").read()).group(1)
srv = subprocess.run(["docker", "ps", "--format", "{{.Names}}", "--filter", "name=beta-control-fleet-semee"], capture_output=True, text=True).stdout.split()
if len(srv) != 1: sys.exit(f"esperava 1 servidor beta-control-fleet-semee* no ar, achei {srv}")
SRV = srv[0]
U = "http://localhost:8412/api/latest/fleet"
tok = re.search(r"token:\s*(\S+)", open("segredos/fleetctl.yml").read()).group(1)
segredo = open("segredos/fleet-enroll-secret").read().strip()
KEYS = f"segredos/perf-keys-{N}.txt"
os.makedirs("resultados/bruto", exist_ok=True)
pref = f"resultados/bruto/reinicio-{a.rotulo}"

def my(sql):
    # Com max_connections abaixo do pool do Fleet (teste mysql30), o servidor ocupa todas as vagas e só sobra a vaga extra do root,
    # disputada com o healthcheck do contêiner: tenta de novo em vez de perder a amostra.
    for _ in range(20):
        r = subprocess.run(["docker", "exec", "-e", "MYSQL_PWD=" + senha, DB, "mysql", "-uroot", "-N", "-B", "fleet", "-e", sql], capture_output=True, text=True, timeout=120)
        if "Too many connections" not in r.stderr: break
        time.sleep(1)
    return "\n".join(l for l in r.stdout.splitlines()), r.stderr
def api(p, timeout=20):
    t0 = time.time(); r = urllib.request.Request(U + p, headers={"Authorization": "Bearer " + tok})
    try: c = json.loads(urllib.request.urlopen(r, timeout=timeout).read() or b"{}"); ok = True
    except Exception: c = {}; ok = False
    return time.time() - t0, ok, c
def mem(s):
    v, u = re.match(r"([\d.]+)(\w+)", s.split("/")[0].strip()).groups()
    return float(v) * {"B": 1/1048576, "KiB": 1/1024, "MiB": 1, "GiB": 1024}[u]
def stats():
    o = subprocess.run(["docker", "stats", "--no-stream", "--format", "{{.Name}};{{.CPUPerc}};{{.MemUsage}}", SRV, DB], capture_output=True, text=True).stdout
    return {l.split(";")[0]: (float(l.split(";")[1].rstrip("%")), mem(l.split(";")[2])) for l in o.strip().splitlines() if ";" in l}
def utc(): return my("SELECT DATE_FORMAT(UTC_TIMESTAMP(6),'%Y-%m-%d %H:%i:%s.%f')")[0]
def perf(partida, log, keys=True, extra=""):
    cmd = ["segredos/osquery-perf", "--server_url", "http://localhost:8412", "--enroll_secret", segredo, "--host_count", str(N),
           "--start_period", f"{partida}s", "--os_templates", "ubuntu_22.04,rhel_9", "--seed", "42", "--http_message_signature_prob", "0", "--orbit_prob", "0"]
    if keys: cmd += ["--node_key_file", KEYS]
    cmd += extra.split()
    return subprocess.Popen(cmd, stdout=open(log, "w"), stderr=subprocess.STDOUT, start_new_session=True)
def matar(p):
    try: os.killpg(p.pid, signal.SIGKILL)
    except ProcessLookupError: pass
    p.wait()
def contar_vistos(desde):
    o, _ = my(f"SELECT COUNT(*) FROM host_seen_times WHERE seen_time >= '{desde}' AND host_id > 3")
    return int(o or 0)
def n_chaves():
    try: return sum(1 for _ in open(KEYS))
    except FileNotFoundError: return 0

# --- preparo: chaves guardadas e agentes aquecidos ---
if not a.sem_chaves and n_chaves() < N:
    print(f"gerando {N} chaves de nó em {KEYS} (inscrição espalhada em 180 s)", flush=True)
    p = perf(180, f"{pref}-aquecer.log", keys=True); t = time.time()
    while time.time() - t < 900 and n_chaves() < N: time.sleep(5)
    time.sleep(30); matar(p); print("chaves:", n_chaves(), flush=True)
if a.sem_chaves and os.path.exists(KEYS) and a.cenario == "segunda":
    pass  # --sem-chaves ignora o arquivo (não passa --node_key_file)
keys = not a.sem_chaves

if a.cenario == "servidor":
    print("aquecendo: agentes conectados (partida 120 s)", flush=True)
    log = f"{pref}-agentes.log"; p = perf(120, log, keys=keys, extra=a.perf_extra); t = time.time()
    my("UPDATE host_seen_times SET seen_time='2000-01-01 00:00:00' WHERE host_id > 3")
    t_w = utc()
    while time.time() - t < 600 and contar_vistos(t_w) < 0.99 * N: time.sleep(5)
    print("aquecido, vistos:", contar_vistos(t_w), "; segurando 90 s", flush=True); time.sleep(90)
else:  # segunda: tudo parado, hosts offline, detalhes velhos
    my("UPDATE host_seen_times SET seen_time='2000-01-01 00:00:00' WHERE host_id > 3")
    my("UPDATE hosts SET detail_updated_at='2000-01-01 00:00:00', label_updated_at='2000-01-01 00:00:00', policy_updated_at='2000-01-01 00:00:00' WHERE id > 3")
    time.sleep(20)

# --- evento ---
my("FLUSH STATUS")
n_hosts0 = int(my("SELECT COUNT(*) FROM hosts")[0])
if a.cenario == "servidor":
    subprocess.run(["docker", "stop", SRV], capture_output=True)
    my("UPDATE host_seen_times SET seen_time='2000-01-01 00:00:00' WHERE host_id > 3")
    t_queda = time.time(); time.sleep(a.queda)
    T0 = utc(); t_ev = time.time(); subprocess.run(["docker", "start", SRV], capture_output=True)
    t_up = t_ev
else:
    T0 = utc(); t_ev = time.time(); t_up = t_ev
    log = f"{pref}-agentes.log"; p = perf(a.partida, log, keys=keys, extra=a.perf_extra)
t_wall0 = datetime.datetime.now()  # hora local do evento (as linhas do log do osquery-perf usam a hora local)

amostras = []; marcos = {}; fim = None
while time.time() - t_ev < a.limite + a.depois:
    t = time.time() - t_ev; s = stats(); lat = {}
    d, ok, _ = api("/hosts?per_page=50&order_key=hostname", 15); lat["hosts50"] = d if ok else None
    out, _ = my(f"SELECT COUNT(*) FROM host_seen_times WHERE seen_time >= '{T0}' AND host_id > 3;"
                f"SELECT COUNT(*) FROM hosts WHERE detail_updated_at >= '{T0}' AND id > 3;"
                f"SELECT VARIABLE_NAME, VARIABLE_VALUE FROM performance_schema.global_status WHERE VARIABLE_NAME IN "
                f"('Threads_connected','Threads_running','Max_used_connections','Connection_errors_max_connections','Aborted_connects','Connections');")
    ls = out.splitlines()
    try: vistos = int(ls[0]); det = int(ls[1]); g = dict(l.split("\t") for l in ls[2:])
    except Exception: vistos, det, g = None, None, {}
    cpu = subprocess.run(["ps", "-o", "%cpu=,rss=", "-p", str(p.pid)], capture_output=True, text=True).stdout.split()
    amostras.append({"t": t, "srv": s.get(SRV), "db": s.get(DB), "lat": lat, "vistos": vistos, "detalhes": det, "mysql": g, "gerador": [float(x) for x in cpu] if cpu else None})
    if vistos is not None:
        for pc in (50, 90, 99, 100):
            if pc not in marcos and vistos >= pc * N / 100: marcos[pc] = t
    if det is not None:
        for pc in (50, 90, 99, 100):
            if ("d", pc) not in marcos and det >= pc * N / 100: marcos[("d", pc)] = t
    if 100 in marcos and fim is None and (a.cenario == "servidor" or ("d", 100) in marcos): fim = t
    if fim is not None and t - fim >= a.depois: break
    time.sleep(max(0, 3 - (time.time() - t_ev - t)))
_, _, on = api("/hosts/count?status=online"); _, _, tot = api("/hosts/count")
n_hosts1 = int(my("SELECT COUNT(*) FROM hosts")[0])
vistos_fim = contar_vistos(T0)
logs = subprocess.run(["docker", "logs", "--since", f"{int(time.time()-t_ev)+10}s", SRV], capture_output=True, text=True)
matar(p)
json.dump(amostras, open(f"{pref}-amostras.json", "w"))

# erros vistos pelos agentes, por fase (antes/depois do servidor voltar) e código
cont = collections.Counter(); amostra_msg = {}
rx = re.compile(r"^(\d{4})/(\d\d)/(\d\d) (\d\d):(\d\d):(\d\d) (.*)$")
for l in open(log, errors="replace"):
    m = rx.match(l)
    if not m or "deviceClient" in l: continue
    msg = m.group(7)
    cod = re.search(r"(?:request failed|enroll status|status code)[: ]+(\d{3})", msg)
    if cod: k = cod.group(1)
    elif "failed to run request" in msg:
        k = "sem resposta (" + ("conexão recusada" if "refused" in msg else "tempo esgotado" if "timeout" in msg or "deadline" in msg else "reset/EOF" if ("reset" in msg or "EOF" in msg) else "outro") + ")"
    else: continue
    dt = datetime.datetime(*map(int, m.groups()[:6]))
    fase = "durante a queda" if (a.cenario == "servidor" and dt < t_wall0.replace(microsecond=0)) else "depois"
    cont[(fase, k)] += 1; amostra_msg.setdefault(k, msg[:160])
erros_srv = collections.Counter(); ex_srv = {}
for l in (logs.stdout + logs.stderr).splitlines():
    try: j = json.loads(l)
    except Exception: continue
    if j.get("level") in ("error", "ERROR"):
        k = (j.get("msg") or j.get("message") or j.get("err") or "?")[:90]; erros_srv[k] += 1
        ex_srv.setdefault(k, str(j.get("err") or j.get("error") or "")[:160])

def resumo(f, ini, fim_):
    s = [x for x in amostras if ini <= x["t"] < fim_ and x["srv"] and x["db"]]
    if not s: return
    for nome, k in (("servidor Fleet", "srv"), ("MySQL", "db")):
        c = [x[k][0] for x in s]; m = [x[k][1] for x in s]
        f.write(f"  {nome}: CPU média {st.mean(c):.0f}% (pico {max(c):.0f}%, de um núcleo), RAM média {st.mean(m):.0f} MiB (pico {max(m):.0f})\n")
    g = [x["gerador"] for x in s if x["gerador"]]
    if g: f.write(f"  gerador osquery-perf (Mac): CPU média {st.mean(x[0] for x in g):.0f}%, RSS {max(x[1] for x in g)/1024:.0f} MiB\n")
    l = sorted(x["lat"]["hosts50"] for x in s if x["lat"].get("hosts50") is not None)
    falhas = sum(1 for x in s if x["lat"].get("hosts50") is None)
    if l: f.write(f"  API /hosts?per_page=50: mediana {st.median(l)*1000:.0f} ms, máx {l[-1]*1000:.0f} ms ({len(l)} chamadas, {falhas} sem resposta)\n")
    th = [int(x["mysql"]["Threads_connected"]) for x in s if x["mysql"].get("Threads_connected")]
    tr = [int(x["mysql"]["Threads_running"]) for x in s if x["mysql"].get("Threads_running")]
    if th: f.write(f"  MySQL: conexões abertas pico {max(th)}, consultas em execução pico {max(tr)}\n")

tmax = max((x["t"] for x in amostras), default=0)
with open(f"resultados/reinicio-{a.rotulo}.txt", "w") as f:
    f.write(f"REINÍCIO COLETIVO [{a.rotulo}]: cenário {a.cenario}, {N} agentes osquery-perf (ubuntu_22.04 e rhel_9, seed 42, http_message_signature_prob 0, orbit_prob 0: o fleetd real guarda a chave do orbit em arquivo, então o reinício só reinscreve se o estado se perdeu), "
            f"servidor {SRV}, MySQL max_connections {my('SELECT @@max_connections')[0]}, buffer pool {int(my('SELECT @@innodb_buffer_pool_size')[0])//2**20} MiB.\n")
    f.write(f"Parâmetros: partida dos agentes {a.partida if a.cenario=='segunda' else 120} s; chaves de nó {'guardadas (node_key_file)' if keys else 'NÃO guardadas (reinscrição total)'}; "
            f"{('queda do servidor de %d s; ' % a.queda) if a.cenario=='servidor' else ''}extras do gerador: '{a.perf_extra}'.\n")
    f.write("Tempo até os agentes serem vistos de novo (host_seen_times; resolução de cerca de 3 s mais o intervalo de gravação do Fleet), contado a partir de "
            + ("a volta do servidor" if a.cenario == "servidor" else "a partida do gerador") + ":\n")
    for pc in (50, 90, 99, 100):
        f.write(f"  {pc}%: " + (f"{marcos[pc]:.0f} s" if pc in marcos else f"NÃO chegou em {a.limite} s") + "\n")
    if a.cenario == "segunda":
        f.write("Tempo até a atualização dos detalhes do host (inventário, software, rótulos; é o trabalho pesado do servidor depois da volta):\n")
        for pc in (50, 90, 99, 100):
            f.write(f"  {pc}%: " + (f"{marcos[('d', pc)]:.0f} s" if ("d", pc) in marcos else f"NÃO chegou em {a.limite} s") + "\n")
    f.write(f"Vistos no fim: {vistos_fim} de {N} (faltaram {max(0, N - vistos_fim)}); detalhes atualizados: {int(my(f"SELECT COUNT(*) FROM hosts WHERE detail_updated_at >= '{T0}' AND id > 3")[0])}. API: online {on.get('count')} (3 são estações reais), total de hosts {tot.get('count')} "
            f"(hosts criados pelo teste: {n_hosts1 - n_hosts0}).\n")
    mx = {k: max((int(x['mysql'][k]) for x in amostras if x['mysql'].get(k)), default=None) for k in ("Max_used_connections", "Connection_errors_max_connections", "Aborted_connects")}
    f.write(f"MySQL no período: Max_used_connections {mx['Max_used_connections']}, Connection_errors_max_connections {mx['Connection_errors_max_connections']}, Aborted_connects {mx['Aborted_connects']}.\n")
    f.write("Janela do evento até 100% dos detalhes (ou até o fim):\n"); resumo(f, 0, (marcos.get(("d", 100)) or marcos.get(100) or tmax) + 3)
    f.write("Depois (regime):\n"); resumo(f, (marcos.get(("d", 100)) or marcos.get(100) or tmax) + 3, 1e9)
    f.write("Erros vistos pelos agentes (log do osquery-perf; o servidor não devolve 429 nas rotas de agente, só nas de login e SSO):\n")
    if not cont: f.write("  nenhum\n")
    for (fase, k), v in sorted(cont.items()): f.write(f"  {k} {fase}: {v}   ({amostra_msg[k]})\n")
    t5 = sum(v for (fa, k), v in cont.items() if k.startswith("5")); t4 = cont_429 = sum(v for (fa, k), v in cont.items() if k == "429")
    f.write(f"  total 5xx: {t5}; total 429: {cont_429}\n")
    bloco = open(log, errors="replace").read().split("osquery-perf stats")[-1]
    for chave in ("error rate", "osquery enrolls", "distributed", "config requests"):
        m = re.search(r"^\s*" + chave + r":\s*(.*)$", bloco, re.M)
        if m: f.write(f"  contadores finais do gerador, {chave}: {m.group(1).strip()}\n")
    f.write("Erros (nível error) no log do servidor durante o teste:\n")
    if not erros_srv: f.write("  nenhum\n")
    for k, v in erros_srv.most_common(8): f.write(f"  {v}x {k} | {ex_srv[k]}\n")
print(open(f"resultados/reinicio-{a.rotulo}.txt").read())
