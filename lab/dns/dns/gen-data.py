#!/usr/bin/env python3
"""Gera listas e consultas do laboratório a partir das listas HaGeZi (tif + ultimate)."""
import random, bisect, itertools, sys
random.seed(51)
dom=set()
for f in ("listas/tif-onlydomains.txt","listas/ultimate-onlydomains.txt"):
    for l in open(f):
        l=l.strip().lower()
        if l and not l.startswith("#"): dom.add(l)
dom=sorted(dom)
print("dominios unicos:",len(dom))
open("listas/blocklist.txt","w").write("\n".join(dom)+"\n")
open("listas/blocklist-adblock.txt","w").write("\n".join(f"||{d}^" for d in dom)+"\n")
with open("listas/rpz.lab.zone","w") as z:
    z.write("$TTL 300\n$ORIGIN rpz.lab.\n@ IN SOA ns.rpz.lab. admin.rpz.lab. 1 3600 600 86400 300\n@ IN NS ns.rpz.lab.\n")
    for d in dom:
        z.write(f"{d} CNAME .\n*.{d} CNAME .\n")
# consultas: 15% bloqueadas, 85% permitidas (pool 150k, distribuição Zipf)
pool=[f"www{i}.site{i%9973}.exemplo{i%7}.com.br" for i in range(150000)]
w=[1/((i+1)**0.9) for i in range(len(pool))]
cum=list(itertools.accumulate(w))
N=1_000_000
out=[]
allowed=random.choices(pool,cum_weights=cum,k=int(N*0.85))
blocked=random.choices(dom,k=N-len(allowed))
q=allowed+blocked; random.shuffle(q)
open("queries/queries.txt","w").write("\n".join(f"{n} A" for n in q)+"\n")
open("queries/probe-blocked.txt","w").write(dom[1000]+"\n")
print("consultas:",len(q),"bloqueaveis:",len(blocked))
print("exemplo bloqueado:",dom[1000])
