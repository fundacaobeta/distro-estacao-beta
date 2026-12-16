#!/bin/sh
# Testes de certificados, token PKCS#11 e Kerberos (estacao/politicas/certificados).
# Padrao: validacao estatica e teste OFFLINE da cadeia ICP-Brasil com PKI de teste
#         (precisa de openssl, jq, unzip, curl, python3; sem rede e sem Docker).
# BETA_COM_DOCKER=1  roda token virtual (SoftHSM2), Chromium headless, PAdES, noexec,
#                    fapolicyd, KDC de teste e a instalacao em Debian. Imagem:
#                    BETA_IMAGEM_CERT (padrao beta-certificados-teste:debian13, cerca de 1,8 GB).
# BETA_COM_REDE=1    (com Docker) baixa tambem a cadeia OFICIAL do ITI.
# BETA_COM_FEDORA=1  (com Docker) repete a instalacao no Fedora 42 (update-ca-trust).
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
POL=$(dirname "$AQUI")
FALHAS=0
ok()    { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }

# --- estatico ---
for f in icp-brasil/manifesto.json token/modulos.json; do
  if command -v jq >/dev/null 2>&1; then jq -e . "$AQUI/$f" >/dev/null 2>&1 && ok "$f e JSON valido" || falha "$f invalido"
  else python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$AQUI/$f" && ok "$f e JSON valido" || falha "$f invalido"; fi
done
for f in icp-brasil/baixar-cadeia.sh icp-brasil/instalar-cadeia.sh token/registrar-modulo.sh token/confiar-modulo.sh \
         testes/pki-teste.sh testes/test_icp_offline.sh testar.sh; do
  sh -n "$AQUI/$f" 2>/dev/null && ok "sintaxe sh: $f" || falha "sintaxe sh: $f"
done
for f in testes/test_token.sh testes/test_kerberos.sh testes/test_icp_oficial.sh; do
  bash -n "$AQUI/$f" 2>/dev/null && ok "sintaxe bash: $f" || falha "sintaxe bash: $f"
done
python3 -m py_compile "$AQUI/chromium/gerar.py" "$AQUI/assinatura/pades_pkcs11.py" && ok "python: gerar.py e pades_pkcs11.py compilam" || falha "python"
find "$AQUI" -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null || true
# Manifesto: toda raiz com sha256 de 64 hex, URL https do ITI e finalidade conhecida; nenhum certificado versionado.
python3 - "$AQUI" <<'PY' && ok "manifesto: raizes com sha256, URL do ITI e finalidade" || falha "manifesto fora do formato"
import json, re, sys, os
d = sys.argv[1]; m = json.load(open(os.path.join(d, "icp-brasil/manifesto.json")))
assert m["zip"]["url"].startswith("https://acraiz.icpbrasil.gov.br/"), "zip fora do ITI"
for r in m["raizes"]:
    assert re.fullmatch(r"[0-9a-f]{64}", r["sha256_arquivo"]) and re.fullmatch(r"[0-9a-f]{64}", r["sha256_der"]), r["id"]
    assert r["url"].startswith("https://acraiz.icpbrasil.gov.br/credenciadas/RAIZ/"), r["id"]
    assert r["finalidade"] in ("identidade", "ssl", "assinatura-de-codigo"), r["id"]
bad = [f for _, _, fs in os.walk(d) for f in fs if f.endswith((".crt", ".pem", ".cer", ".p12", ".pfx", ".key", ".zip", ".so", ".bin"))]
assert not bad, "certificado ou chave versionado: %s" % bad
PY
grep -q 'allow with-interface equals { 0b:00:00 }' "$AQUI/token/usbguard/50-token.conf" && ok "regra USBGuard da classe 0b presente" || falha "regra USBGuard"
grep -q 'ENV{ID_USB_INTERFACES}=="\*:0b0000:\*"' "$AQUI/token/udev/70-beta-token-uaccess.rules" && ok "regra udev opcional presente" || falha "regra udev"
# gerar.py: recusa padrao amplo e raiz de TLS sem dominio; saida deterministica.
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
python3 "$AQUI/chromium/gerar.py" --urls "https://a.exemplo.gov.br,[*.]b.exemplo.gov.br" --emissor-cn "AC X" --saida "$T/a.json" >/dev/null
python3 "$AQUI/chromium/gerar.py" --urls "https://a.exemplo.gov.br,[*.]b.exemplo.gov.br" --emissor-cn "AC X" --saida "$T/b.json" >/dev/null
cmp -s "$T/a.json" "$T/b.json" && ok "gerar.py: mesma entrada, mesmos bytes" || falha "gerar.py nao deterministico"
python3 "$AQUI/chromium/gerar.py" --urls "*" --saida "$T/c.json" >/dev/null 2>&1 && falha "gerar.py aceitou '*'" || ok "gerar.py recusa URL '*'"
python3 "$AQUI/chromium/gerar.py" --urls "http://inseguro" --saida "$T/c.json" >/dev/null 2>&1 && falha "gerar.py aceitou http" || ok "gerar.py recusa URL sem https"
# Nao repete politica das camadas do render.py (arquivos disjuntos em /etc/chromium/policies/managed).
python3 - "$POL" "$T/a.json" <<'PY' && ok "politicas de gerar.py nao repetem as de chromium/camada-comum" || falha "politica repetida"
import glob, json, sys
usadas = set()
for f in glob.glob(sys.argv[1] + "/chromium/**/*.json", recursive=True):
    try: usadas |= set(json.load(open(f)).keys())
    except Exception: pass
novas = set(json.load(open(sys.argv[2])).keys())
assert not (usadas & novas), usadas & novas
PY

# --- offline com PKI de teste ---
sh "$AQUI/testes/test_icp_offline.sh" && ok "cadeia ICP-Brasil (PKI de teste): baixar e instalar" || falha "test_icp_offline"

# --- Docker ---
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  IMG=${BETA_IMAGEM_CERT:-beta-certificados-teste:debian13}
  docker image inspect "$IMG" >/dev/null 2>&1 || docker build -q -t "$IMG" -f "$AQUI/testes/Dockerfile.debian13" "$AQUI/testes"
  run() { docker run --rm "$@"; }
  run --privileged -v "$POL":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" bash /politicas/certificados/testes/test_token.sh && ok "conteiner: token SoftHSM2" || falha "conteiner: token"
  run -v "$POL":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" bash /politicas/certificados/testes/test_kerberos.sh && ok "conteiner: Kerberos" || falha "conteiner: kerberos"
  run -v "$POL":/politicas:ro -e BETA_TESTE_SISTEMA=1 "$IMG" sh /politicas/certificados/testes/test_icp_offline.sh && ok "conteiner Debian: escopo x global" || falha "conteiner: escopo"
  if [ "${BETA_COM_REDE:-0}" = 1 ]; then
    run -v "$POL":/politicas:ro -e POLITICAS_DIR=/politicas "$IMG" bash /politicas/certificados/testes/test_icp_oficial.sh && ok "conteiner: cadeia oficial do ITI" || falha "conteiner: cadeia oficial"
  fi
  if [ "${BETA_COM_FEDORA:-0}" = 1 ]; then
    run -v "$POL":/politicas:ro -e BETA_TESTE_SISTEMA=1 fedora:42 sh -c 'dnf -y -q install openssl ca-certificates curl jq unzip nss-tools python3 p11-kit-trust >/dev/null 2>&1; sh /politicas/certificados/testes/test_icp_offline.sh' && ok "conteiner Fedora 42: update-ca-trust" || falha "conteiner: fedora"
  fi
else
  echo "testes em conteiner pulados (BETA_COM_DOCKER=1 para rodar)"
fi
[ "$FALHAS" = 0 ] && echo "certificados: tudo OK" || { echo "certificados: $FALHAS falha(s)"; exit 1; }
