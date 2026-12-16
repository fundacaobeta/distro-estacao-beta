#!/bin/sh
# Testes de alicerce/infra para `make test-infra`.
# Padrão: sem rede e sem Docker. Valida o contrato do tfvars (JSON Schema) e a estrutura dos módulos.
# Com BETA_COM_DOCKER=1: também roda tofu fmt -check, validate e test pela imagem oficial do OpenTofu.
# Requer jsonschema (config/ferramentas/requirements.txt). Sem PY, usa .venv/ na raiz do repositório.
set -eu
RAIZ=$(cd "$(dirname "$0")/../.." && pwd)
INFRA="$RAIZ/alicerce/infra"
PY=${PY:-}
if [ -z "$PY" ]; then
  if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
fi
if ! "$PY" -c 'import jsonschema' 2>/dev/null; then
  echo "infra: falta jsonschema. Rode: python3 -m venv .venv && .venv/bin/pip install -r config/ferramentas/requirements.txt" >&2
  exit 1
fi
cd "$INFRA"

echo "== contrato tfvars (JSON Schema)"
"$PY" validar_tfvars.py tenants/exemplo-betim/tenant.auto.tfvars.json ambientes/laboratorio/tenant.auto.tfvars.json
"$PY" validar_tfvars.py --invalidos testes/invalido-*.json

echo "== estrutura dos módulos"
erros=0
for m in modulos/*/; do
  for f in main.tf variables.tf outputs.tf versions.tf; do
    # tenant-base não tem recursos nem versão de provedor, mas tem os quatro arquivos.
    [ -f "$m$f" ] || { echo "FALHA $m falta $f"; erros=$((erros + 1)); }
  done
  ls "$m"tests/*.tftest.hcl >/dev/null 2>&1 || { echo "FALHA $m sem teste tofu"; erros=$((erros + 1)); }
done
for r in tenants/exemplo-betim ambientes/laboratorio; do
  for f in main.tf variables.tf versions.tf tenant.auto.tfvars.json; do
    [ -f "$r/$f" ] || { echo "FALHA $r falta $f"; erros=$((erros + 1)); }
  done
done
for f in README.md ESTUDO.md CONTRATO-TFVARS.md tfvars.schema.json tofu.sh; do
  [ -f "$f" ] || { echo "FALHA falta $f"; erros=$((erros + 1)); }
done

echo "== segredos no código"
# Nenhum valor secreto literal em .tf nem em tfvars (referências sops:// e geração por random são permitidas).
if grep -rEn --include='*.tf' --include='*.tfvars.json' --include='*.hcl' \
     -e '(^|[^a-z_])(password|senha|secret|client_secret|bind_credential|passphrase)[[:space:]]*[=:][[:space:]]*"[^"$]{6,}"' \
     modulos tenants ambientes 2>/dev/null | grep -v -e 'sops://' -e 'tests/' -e 'valor-de-teste' -e 'senha-de-teste' | grep .; then
  echo "FALHA possível segredo literal"; erros=$((erros + 1))
fi
if [ -n "$(find . -name '*.tfstate*' -not -path '*/.terraform/*' -not -path '*/.estado/*' 2>/dev/null)" ]; then
  echo "AVISO há arquivo de estado fora de .estado/ (não pode ir ao Git)"
fi
[ "$erros" -eq 0 ] || { echo "$erros erro(s)"; exit 1; }
echo "ok    estrutura e segredos"

if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  echo "== OpenTofu em contêiner (BETA_COM_DOCKER=1)"
  ./tofu.sh . fmt -check -recursive
  for d in modulos/*/ tenants/exemplo-betim ambientes/laboratorio; do
    d=${d%/}
    echo "-- $d"
    ./tofu.sh "$d" init -backend=false -input=false >/dev/null
    ./tofu.sh "$d" validate -no-color
    if ls "$d"/tests/*.tftest.hcl >/dev/null 2>&1; then
      ./tofu.sh "$d" test -no-color | tail -3
    fi
  done
else
  echo "(fmt, validate e test do OpenTofu: BETA_COM_DOCKER=1)"
fi
echo "infra: ok"
