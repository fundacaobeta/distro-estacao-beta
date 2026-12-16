#!/bin/sh
# Verificação curta do pacote de fontes (sem rede, sem Docker) para `make test-estacao`.
set -eu
cd "$(dirname "$0")"
python3 - <<'PY'
import json, re, xml.dom.minidom
f = json.load(open("fontes.json", encoding="utf-8"))
itens = f if isinstance(f, list) else f.get("fontes", f)
assert itens, "fontes.json vazio"
for l in open("SHA256SUMS", encoding="utf-8"):
    if l.strip():
        assert re.match(r"^[0-9a-f]{64}  \S", l), f"linha invalida em SHA256SUMS: {l!r}"
xml.dom.minidom.parse("conf.d/30-beta-metric-aliases.conf")
print("fontes: ok")
PY
