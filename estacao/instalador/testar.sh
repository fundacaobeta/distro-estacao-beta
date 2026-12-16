#!/bin/sh
# Testes do instalador para `make test-estacao`. Sem rede e sem Docker por padrao.
#   BETA_COM_DOCKER=1            confere no bootc de um conteiner que NAO existe --dry-run e que
#                                --via-loopback existe (usa a imagem local BETA_IMAGEM_BOOTC; nao baixa nada).
#   BETA_LOOPBACK_COMPLETO=1     alem disso, instala de verdade num arquivo de imagem (minutos, GBs).
#                                Exige BETA_ARQUIVO_IMAGEM=<docker save da imagem>, no diretorio de BETA_SAIDA_LOOPBACK.
# Requer PyYAML e jsonschema (config/ferramentas/requirements.txt). Se PY nao for informado, usa .venv/.
set -eu
RAIZ=$(cd "$(dirname "$0")/../.." && pwd)
PY=${PY:-}
if [ -z "$PY" ]; then
  if [ -x "$RAIZ/.venv/bin/python" ]; then PY="$RAIZ/.venv/bin/python"; else PY=python3; fi
fi
if ! "$PY" -c 'import yaml, jsonschema' 2>/dev/null; then
  echo "instalador: faltam dependencias. Rode: python3 -m venv .venv && .venv/bin/pip install -r config/ferramentas/requirements.txt" >&2
  exit 1
fi
export PY
cd "$RAIZ/estacao/instalador"

sh -n motor/instalar.sh
sh -n testar.sh
(cd decisao && "$PY" -m unittest discover -s testes -q)
"$PY" decisao/beta_plan.py validar decisao/exemplos/manifesto-exemplo.json

if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  IMG=${BETA_IMAGEM_BOOTC:-quay.io/fedora/fedora-bootc:43}
  AJUDA=$(docker run --rm "$IMG" sh -c 'bootc install to-filesystem --help; bootc install to-disk --help')
  if echo "$AJUDA" | grep -q -- '--dry-run'; then echo "FALHA: este bootc passou a ter --dry-run; atualize o ESTUDO.md e o motor" >&2; exit 1; fi
  echo "$AJUDA" | grep -q -- '--via-loopback' || { echo "FALHA: bootc sem --via-loopback" >&2; exit 1; }
  echo "docker: bootc sem --dry-run e com --via-loopback (como o ESTUDO.md registra)"
  if [ "${BETA_LOOPBACK_COMPLETO:-0}" = 1 ]; then
    : "${BETA_ARQUIVO_IMAGEM:?informe BETA_ARQUIVO_IMAGEM}" "${BETA_SAIDA_LOOPBACK:?informe BETA_SAIDA_LOOPBACK}"
    sh motor/instalar.sh --manifesto decisao/exemplos/manifesto-exemplo.json --aceitar-sem-assinatura \
      --imagem "$IMG" --loopback "$BETA_SAIDA_LOOPBACK/disco.img" --origem-arquivo "$BETA_ARQUIVO_IMAGEM" --tamanho 8G
  fi
fi
echo "instalador: ok"
