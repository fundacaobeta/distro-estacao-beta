#!/usr/bin/env python3
"""Envia o NDJSON ao Loki (tenant via X-Scope-OrgID). Uso: push-loki.py URL TENANT ARQUIVO"""
import sys, json, urllib.request, datetime
url, tenant, f = sys.argv[1:4]
batch=[]; 
def flush():
    global batch
    if not batch: return
    body=json.dumps({"streams":[{"stream":{"site":"betim-01","job":"dns"},"values":batch}]}).encode()
    r=urllib.request.Request(url+"/loki/api/v1/push",body,{"Content-Type":"application/json","X-Scope-OrgID":tenant})
    urllib.request.urlopen(r).read(); batch=[]
for i,l in enumerate(open(f)):
    t=datetime.datetime.strptime(json.loads(l)["_time"],"%Y-%m-%dT%H:%M:%S.%fZ").replace(tzinfo=datetime.timezone.utc)
    batch.append([str(int(t.timestamp()*1e9)),l.rstrip("\n")])
    if len(batch)>=5000: flush()
flush()
