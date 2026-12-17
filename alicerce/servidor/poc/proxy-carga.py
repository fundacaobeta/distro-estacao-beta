#!/usr/bin/env python3
"""Gera carga autenticada no oauth2-proxy (roda dentro da rede do dind). Uso: proxy-carga.py URL USUARIO SENHA N"""
import http.cookiejar, re, sys, urllib.parse, urllib.request
P, U, S, N = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
b = op.open(P + "/").read().decode()
act = re.search(r'action="([^"]+)"', b).group(1).replace("&amp;", "&")
op.open(urllib.request.Request(act, urllib.parse.urlencode({"username": U, "password": S}).encode())).read()
ok = 0
for _ in range(N):
    ok += op.open(P + "/").status == 200
print("RESULTADO carga", ok, "de", N, "respostas 200")
