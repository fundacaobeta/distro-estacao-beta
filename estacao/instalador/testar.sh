#!/bin/sh
# Testes do instalador para `make test-estacao`. Sem rede e sem Docker por padrao.
#   BETA_COM_DOCKER=1            usa Docker (imagem LOCAL BETA_IMAGEM_BOOTC, padrao quay.io/fedora/fedora-bootc:43; nao baixa nada):
#                                 - confere no bootc que NAO existe --dry-run, que existem --via-loopback e `install mount`;
#                                 - constroi a imagem de teste beta-instalador-teste:fedora43 (base + firstboot, Containerfile.trecho);
#                                 - roda a beta-firstboot.service sob um systemd de verdade (3 casos), em conteiner.
#   BETA_LOOPBACK_COMPLETO=1     alem disso instala de verdade num arquivo de imagem (minutos, ~3 GB de disco em
#                                 BETA_SAIDA_LOOPBACK, padrao uma pasta nova em /tmp) e prova o disco gravado.
#                                 Remove so o que criou (pasta, conteineres, imagem de teste).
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

for f in motor/instalar.sh motor/entregar.sh motor/testes/prova-disco.sh firstboot/testes/prova-systemd.sh testar.sh; do sh -n "$f"; done
"$PY" -c "import ast,sys; [ast.parse(open(f).read(), f) for f in ('firstboot/beta-firstboot', 'motor/preseed.py')]"
(cd decisao && "$PY" -m unittest discover -s testes -q)
(cd firstboot/testes && "$PY" -m unittest discover -s . -q)
(cd motor/testes && "$PY" -m unittest discover -s . -q)
"$PY" decisao/beta_plan.py validar decisao/exemplos/manifesto-exemplo.json

if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  IMG=${BETA_IMAGEM_BOOTC:-quay.io/fedora/fedora-bootc:43}
  TESTE=beta-instalador-teste:fedora43
  AJUDA=$(docker run --rm --name beta-instalador-ajuda "$IMG" sh -c 'bootc install to-filesystem --help; bootc install to-disk --help; bootc install mount --help')
  if echo "$AJUDA" | grep -q -- '--dry-run'; then echo "FALHA: este bootc passou a ter --dry-run; atualize o ESTUDO.md e o motor" >&2; exit 1; fi
  echo "$AJUDA" | grep -q -- '--via-loopback' || { echo "FALHA: bootc sem --via-loopback" >&2; exit 1; }
  echo "$AJUDA" | grep -q -- '--sysroot' || { echo "FALHA: bootc sem install mount --sysroot" >&2; exit 1; }
  echo "docker: bootc sem --dry-run, com --via-loopback e com install mount (como o ESTUDO.md registra)"

  CRIOU_IMAGEM=0
  docker image inspect "$TESTE" >/dev/null 2>&1 || CRIOU_IMAGEM=1
  TMPLOOP=""; CTX=""
  limpar() {
    [ -n "$CTX" ] && rm -rf "$CTX"
    [ -n "$TMPLOOP" ] && rm -rf "$TMPLOOP"
    [ "$CRIOU_IMAGEM" = 1 ] && docker rmi "$TESTE" >/dev/null 2>&1 || true
  }
  trap limpar EXIT
  # imagem de teste = base + o trecho que a imagem real recebe (firstboot, esquema, catalogo, politicas)
  # contexto minimo (so o que o trecho copia), para nao mandar .venv e target/ ao Docker
  CTX=$(mktemp -d "${TMPDIR:-/tmp}/beta-instalador-ctx-XXXXXX")
  tar -C "$RAIZ" -cf - estacao/instalador/firstboot/beta-firstboot estacao/instalador/firstboot/beta-firstboot.service \
    estacao/instalador/decisao/esquema/beta.instalacao.v1.schema.json config/nucleo/perfis.yaml estacao/politicas | tar -C "$CTX" -xf -
  { echo "FROM $IMG"; cat firstboot/Containerfile.trecho; echo "RUN bootc container lint"; } > "$CTX/Containerfile"
  docker build -q -t "$TESTE" -f "$CTX/Containerfile" "$CTX" >/dev/null
  rm -rf "$CTX"
  sh firstboot/testes/prova-systemd.sh "$TESTE"

  if [ "${BETA_LOOPBACK_COMPLETO:-0}" = 1 ]; then
    TMPLOOP=${BETA_SAIDA_LOOPBACK:-$(mktemp -d "${TMPDIR:-/tmp}/beta-instalador-loop-XXXXXX")}
    mkdir -p "$TMPLOOP"
    docker save "$TESTE" -o "$TMPLOOP/imagem.tar"
    sh motor/instalar.sh --manifesto decisao/exemplos/manifesto-exemplo.json --aceitar-sem-assinatura \
      --tenant "$RAIZ/config/tenants/exemplo-betim" --maquina-id bt-edu-0001 \
      --imagem "$TESTE" --loopback "$TMPLOOP/disco.img" --origem-arquivo "$TMPLOOP/imagem.tar" --tamanho 8G
    SHA=$("$PY" -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" decisao/exemplos/manifesto-exemplo.json)
    docker run --rm --privileged --name beta-instalador-prova -v /dev:/dev -v "$TMPLOOP:/out" \
      -v "$RAIZ/estacao/instalador/motor/testes/prova-disco.sh:/prova.sh:ro" "$TESTE" sh /prova.sh /out/disco.img "$SHA"
  fi
fi
echo "instalador: ok"
