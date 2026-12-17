#!/bin/sh
# Uso: sh ci/cadeia/reproduzir-deb.sh FONTES_BAIXADAS [SAIDA]
#
# T6 da spec seguranca/cadeia-de-software-segura: o .deb de
# estacao/pacotes/fontes (nfpm.yaml) é gerado por dois "builders" diferentes
# (contêineres separados, com fuso, umask, hora do relógio e ordem de cópia
# diferentes) e os sha256 são comparados. Roda duas rodadas:
#   sem-epoch: como o nfpm.yaml está hoje;
#   com-epoch: SOURCE_DATE_EPOCH = data do último commit de estacao/pacotes/fontes.
# FONTES_BAIXADAS é a saída de
#   python3 estacao/pacotes/fontes/scripts/baixar_fontes.py --dest DIR
# (rede, conferida contra SHA256SUMS). Este script não usa rede.
# Código de saída: 0 se a rodada com-epoch é idêntica; 1 se difere; 2 erro.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
PACOTE=$RAIZ/estacao/pacotes/fontes
. "$AQUI/versoes.env"
IMG_FERR=beta-cadeia-ferramentas:1
FONTES=${1:?informe o diretorio com as fontes baixadas}
FONTES=$(cd "$FONTES" && pwd)
SAIDA=${2:-$(mktemp -d "${TMPDIR:-/tmp}/beta-cadeia-deb.XXXXXX")}
mkdir -p "$SAIDA"; SAIDA=$(cd "$SAIDA" && pwd)
docker image inspect "$IMG_FERR" >/dev/null 2>&1 ||
  docker build -q -t "$IMG_FERR" -f "$AQUI/Containerfile.ferramentas" "$AQUI" >/dev/null
EPOCH=$(git -C "$RAIZ" log -1 --format=%ct -- estacao/pacotes/fontes 2>/dev/null || echo 1700000000)

# construir NOME TZ UMASK INVERTER EPOCH
construir() {
  nome=$1; tz=$2; um=$3; inv=$4; ep=$5
  w="$SAIDA/$nome"; rm -rf "$w"; mkdir -p "$w/build/fontes"
  cp -R "$PACOTE/empacotamento" "$PACOTE/conf.d" "$PACOTE/SHA256SUMS" "$w/"
  # Ordem de cópia diferente gera ordem de diretório e mtimes diferentes.
  lista=$(ls "$FONTES"); [ "$inv" = 1 ] && lista=$(ls "$FONTES" | sort -r)
  for f in $lista; do cp -R "$FONTES/$f" "$w/build/fontes/"; sleep 1; done
  # Correção local do nfpm.yaml (proposta para estacao/pacotes/fontes): os globs
  # build/fontes/*/LICENSE* colidem no destino (vários LICENSE.txt) e o nfpm
  # aborta. Aqui cada fonte ganha entradas próprias em licencas/<fonte>/.
  # (Uma entrada "type: tree" também resolve a colisão, mas mantém o mtime do
  # disco e quebra a reprodução; entradas de arquivo seguem o SOURCE_DATE_EPOCH.)
  # shellcheck disable=SC2046
  python3 - "$w/empacotamento/nfpm.yaml" $(ls "$w/build/fontes") <<'PY'
import glob, os, sys
p, fontes = sys.argv[1], sys.argv[2:]
base = os.path.dirname(os.path.dirname(p))
s = open(p).read()
for g in ("LICENSE*", "OFL*.txt"):
    s = s.replace(f"  - src: build/fontes/*/{g}\n    dst: /usr/share/doc/beta-fontes-metricas/licencas/\n", "")
novo = ""
for f in sorted(fontes):
    for g in ("LICENSE*", "OFL*.txt"):
        if not glob.glob(os.path.join(base, "build/fontes", f, g)):
            continue
        novo += f"  - src: build/fontes/{f}/{g}\n    dst: /usr/share/doc/beta-fontes-metricas/licencas/{f}/\n"
s = s.replace("  - src: SHA256SUMS\n", novo + "  - src: SHA256SUMS\n")
open(p, "w").write(s)
PY
  (umask "$um"; chmod -R u+rwX "$w")
  env_ep=; [ -n "$ep" ] && env_ep="-e SOURCE_DATE_EPOCH=$ep"
  # shellcheck disable=SC2086
  docker run --rm --name "beta-cadeia-nfpm-$nome-$$" --network none --cap-drop ALL \
    --security-opt no-new-privileges -e TZ="$tz" -e VERSAO=0.1.0 $env_ep \
    -v "$w:/w" -w /w "$IMG_NFPM" package -f empacotamento/nfpm.yaml -p deb -t /w/pacote.deb >/dev/null
  shasum -a 256 "$w/pacote.deb" | cut -d' ' -f1
}

listar() {  # conteúdo do .deb, para explicar diferenças
  docker run --rm --network none -v "$1:/p:ro" "$IMG_FERR" sh -c \
    'dpkg-deb -I /p/pacote.deb control; dpkg-deb -c /p/pacote.deb; ar tv /p/pacote.deb' 2>/dev/null
}

st_final=1
for rodada in sem-epoch com-epoch; do
  ep=; [ "$rodada" = com-epoch ] && ep=$EPOCH
  a=$(construir "$rodada-a" UTC 022 0 "$ep")
  sleep 2
  b=$(construir "$rodada-b" America/Sao_Paulo 002 1 "$ep")
  if [ "$a" = "$b" ]; then
    echo "$rodada: IDENTICO $a"
    [ "$rodada" = com-epoch ] && st_final=0
  else
    echo "$rodada: DIFERENTE a=$a b=$b"
    listar "$SAIDA/$rodada-a" > "$SAIDA/$rodada-a.lista"
    listar "$SAIDA/$rodada-b" > "$SAIDA/$rodada-b.lista"
    diff "$SAIDA/$rodada-a.lista" "$SAIDA/$rodada-b.lista" | head -12 | sed 's/^/  /' || true
  fi
done
echo "saida: $SAIDA (SOURCE_DATE_EPOCH=$EPOCH)"
exit $st_final
