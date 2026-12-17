"""Carga curta no Nextcloud: N clientes WebDAV simultâneos (PUT 100 KB, PROPFIND, GET) por T segundos.
Mede vazão e deixa a RAM do Apache/PHP crescer para a amostra de docker stats. Não é teste de capacidade."""
import os, sys, threading, time, requests
requests.packages.urllib3.disable_warnings()
N = int(sys.argv[1]); T = int(sys.argv[2]); au = ("ana", os.environ["NC_APP_PASS"])
base = "https://nextcloud.teste.beta.test/remote.php/dav/files/ana/"
cont = {"ok": 0, "erro": 0}; trava = threading.Lock(); fim = time.time() + T
def cli(i):
    s = requests.Session(); s.auth = au; s.verify = False; k = 0
    while time.time() < fim:
        try:
            r1 = s.put(base + "carga-%d-%d.bin" % (i, k % 5), data=os.urandom(100_000), timeout=60)
            r2 = s.request("PROPFIND", base, headers={"Depth": "1"}, timeout=60)
            r3 = s.get(base + "carga-%d-%d.bin" % (i, k % 5), timeout=60)
            ok = r1.status_code in (201, 204) and r2.status_code == 207 and r3.status_code == 200
        except Exception:
            ok = False
        with trava: cont["ok" if ok else "erro"] += 1
        k += 1
ts = [threading.Thread(target=cli, args=(i,)) for i in range(N)]
[t.start() for t in ts]; [t.join() for t in ts]
print("clientes=%d duração=%ds ciclos(PUT+PROPFIND+GET) ok=%d erro=%d (%.1f ciclos/s)" % (N, T, cont["ok"], cont["erro"], cont["ok"] / T))
