#!/var/ossec/framework/python/bin/python3
"""Roda no manager. Uso: alerta-apos.py T0 ID[,ID...] [espera_s]
Espera ate achar alerta (rule.id em ID) com timestamp > T0 e escreve 'id nivel segundos descricao' (segundos desde T0)."""
import json, sys, time
from datetime import datetime
t0 = float(sys.argv[1]); ids = set(sys.argv[2].split(',')); espera = float(sys.argv[3]) if len(sys.argv) > 3 else 20
fim = time.time() + espera; vistos = {}
def ler():
    for l in open('/var/ossec/logs/alerts/alerts.json'):
        try: a = json.loads(l)
        except ValueError: continue
        r = a['rule']['id']
        if r not in ids or r in vistos: continue
        ts = datetime.strptime(a['timestamp'][:23], '%Y-%m-%dT%H:%M:%S.%f').astimezone().timestamp() if False else datetime.strptime(a['timestamp'], '%Y-%m-%dT%H:%M:%S.%f%z').timestamp()
        if ts > t0: vistos[r] = (a['rule']['level'], ts - t0, a['rule']['description'][:90], a.get('agent', {}).get('name', ''))
while True:
    ler()
    if len(vistos) == len(ids) or time.time() > fim: break
    time.sleep(0.25)
for r in sorted(ids):
    if r in vistos: n, s, d, ag = vistos[r]; print(f'{r}\t{n}\t{s:.2f}\t{ag}\t{d}')
    else: print(f'{r}\t-\tSEM ALERTA em {espera:.0f}s\t-\t-')
