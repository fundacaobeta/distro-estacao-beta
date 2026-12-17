#!/bin/sh
# Testes curtos, sem rede e sem Docker. Uso: sh alicerce/senhas/testar.sh
# Provas com Docker (BETA_COM_DOCKER=1): lab/provar-servidor.sh, lab/provar-sso.sh, lab/medir-ram-desktop.sh.
set -eu
cd "$(dirname "$0")"
for f in lab/*.sh; do sh -n "$f"; done
echo "sintaxe sh: ok"
command -v node >/dev/null 2>&1 && { node --check lab/api.mjs && node --check lab/sso.mjs && echo "sintaxe node: ok"; }
python3 - <<'PY'
import json, sys
sys.path.insert(0, "politica")
from gerar import gerar, ID_BITWARDEN, CHAVES
p = gerar("https://senhas.exemplo.gov.br/", bloquear_demais=True)
assert p["ExtensionInstallForcelist"] == [f"{ID_BITWARDEN};https://clients2.google.com/service/update2/crx"]
assert p["ExtensionInstallBlocklist"] == ["*"]
assert p["3rdparty"]["extensions"][ID_BITWARDEN]["environment"] == {"base": "https://senhas.exemplo.gov.br"}
assert json.dumps(gerar("https://a.b"), sort_keys=True) == json.dumps(gerar("https://a.b"), sort_keys=True)
for ruim in ("http://a.b",):
    try: gerar(ruim); sys.exit("aceitou http")
    except ValueError: pass
try: gerar("https://a.b", extra={"foo": "x"}); sys.exit("aceitou chave fora do esquema")
except ValueError: pass
esq = json.load(open("fontes/managed_schema.bitwarden.json"))["properties"]["environment"]["properties"]
assert set(CHAVES) == set(esq), "CHAVES difere do managed_schema da extensao"
print("politica/gerar.py: ok")
PY
