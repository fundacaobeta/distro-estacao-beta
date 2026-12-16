#!/usr/bin/env python3
"""Gera linhas de log de DNS sinteticas (formato JSON, campos tipicos de um filtro).
Uso: gen-logs.py QUERIES_TXT N SAIDA_NDJSON  (QUERIES_TXT = queries/queries.txt do laboratorio)"""
import sys, json, random, datetime
random.seed(7)
q = [l.split()[0] for l in open(sys.argv[1]) if l.strip()]
n = int(sys.argv[2]); out = open(sys.argv[3], "w")
base = datetime.datetime(2026, 12, 15, 8, 0, 0)
clients = [f"10.{i//250}.{i%250}.{random.randint(2,250)}" for i in range(2000)]
for i in range(n):
    t = base + datetime.timedelta(seconds=i * 0.01)
    d = q[i % len(q)]
    blocked = random.random() < 0.15
    out.write(json.dumps({
        "_time": t.strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z",
        "_msg": f"{d} A",
        "client": random.choice(clients), "qname": d, "qtype": "A",
        "rcode": "NXDOMAIN" if blocked else "NOERROR",
        "action": "blocked" if blocked else "allowed",
        "cached": random.random() < 0.8,
        "elapsed_ms": round(random.expovariate(1 / 3), 2),
        "site": "betim-01", "group": random.choice(["adm", "saude", "educacao"]),
    }, separators=(",", ":")) + "\n")
