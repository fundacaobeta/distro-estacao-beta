#!/bin/sh
# Uso: sh ci/cadeia/sbom.sh [-s SAIDA] [DIRETORIO_RUST]   (padrão: alicerce/agente)
#
# Release de teste do item T3 (spec seguranca/cadeia-de-software-segura):
#  1. SBOM do diretório com Syft (SPDX JSON e CycloneDX JSON), sem rede.
#  2. cargo-audit e cargo-deny (deny.toml desta pasta) no Cargo.lock, se
#     estiverem no PATH ou em ~/.cargo/bin. Baixam a base RustSec (rede) num
#     diretório temporário, fora do CARGO_HOME.
#  3. Assinatura minisign com chave EFÊMERA gerada na hora (sem senha, só para
#     teste) e verificação num contêiner sem rede que só recebe a chave pública,
#     o SBOM e a assinatura. A chave secreta é apagada no fim.
# Código de saída: 0 tudo ok; 1 achado (cargo-deny/audit) ou verificação falhou; 2 erro.
# Requer Docker e a imagem beta-cadeia-ferramentas:1 (Containerfile.ferramentas;
# é construída se faltar). Nada é escrito no repositório.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
# shellcheck source=versoes.env
. "$AQUI/versoes.env"
IMG_FERR=beta-cadeia-ferramentas:1

SAIDA=
while getopts "s:" o; do
  case $o in s) SAIDA=$OPTARG ;; *) sed -n '2,3p' "$0" >&2; exit 2 ;; esac
done
shift $((OPTIND - 1))
ALVO=${1:-$RAIZ/alicerce/agente}
ALVO=$(cd "$ALVO" && pwd)
[ -f "$ALVO/Cargo.lock" ] || { echo "sem Cargo.lock em $ALVO" >&2; exit 2; }
[ -n "$SAIDA" ] || SAIDA=$(mktemp -d "${TMPDIR:-/tmp}/beta-cadeia-sbom.XXXXXX")
mkdir -p "$SAIDA"; SAIDA=$(cd "$SAIDA" && pwd)
CHAVES=$(mktemp -d "${TMPDIR:-/tmp}/beta-cadeia-chave.XXXXXX")
trap 'rm -rf "$CHAVES"' EXIT INT TERM
ACHADOS=0

docker image inspect "$IMG_FERR" >/dev/null 2>&1 ||
  docker build -q -t "$IMG_FERR" -f "$AQUI/Containerfile.ferramentas" "$AQUI" >/dev/null

# 1. SBOM. Só os arquivos de manifesto entram no contêiner (sem target/).
mkdir -p "$CHAVES/src"
(cd "$ALVO" && find . -name Cargo.toml -o -name Cargo.lock | grep -v '/target/' | tar -c -T - -f -) | tar -x -C "$CHAVES/src"
docker run --rm --name "beta-cadeia-syft-$$" --network none --read-only --tmpfs /tmp \
  --cap-drop ALL --security-opt no-new-privileges -e SYFT_CHECK_FOR_APP_UPDATE=false \
  -v "$CHAVES/src:/src:ro" "$IMG_SYFT" scan dir:/src -q \
  --source-name "$(basename "$ALVO")" \
  -o "spdx-json=/dev/stdout" > "$SAIDA/sbom.spdx.json"
docker run --rm --name "beta-cadeia-syft-cdx-$$" --network none --read-only --tmpfs /tmp \
  --cap-drop ALL --security-opt no-new-privileges -e SYFT_CHECK_FOR_APP_UPDATE=false \
  -v "$CHAVES/src:/src:ro" "$IMG_SYFT" scan dir:/src -q \
  --source-name "$(basename "$ALVO")" \
  -o "cyclonedx-json=/dev/stdout" > "$SAIDA/sbom.cdx.json"
npac=$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1])).get("packages",[])))' "$SAIDA/sbom.spdx.json")
ncdx=$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1])).get("components",[])))' "$SAIDA/sbom.cdx.json")
echo "sbom: $npac pacotes (SPDX), $ncdx componentes (CycloneDX)"

# 2. RustSec e política de licenças.
achar() { command -v "$1" 2>/dev/null || { [ -x "$HOME/.cargo/bin/$1" ] && echo "$HOME/.cargo/bin/$1"; } || true; }
AUDIT=$(achar cargo-audit); DENY=$(achar cargo-deny)
if [ -n "$AUDIT" ]; then
  st=0; "$AUDIT" audit --db "$CHAVES/advisory-db" -f "$ALVO/Cargo.lock" --json > "$SAIDA/cargo-audit.json" 2>"$SAIDA/cargo-audit.log" || st=$?
  nv=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["vulnerabilities"]["count"])' "$SAIDA/cargo-audit.json" 2>/dev/null || echo "?")
  echo "cargo-audit ($("$AUDIT" --version)): status $st, vulnerabilidades $nv"
  [ "$st" = 0 ] || ACHADOS=$((ACHADOS + 1))
else
  echo "cargo-audit: ausente (não rodou)"
fi
if [ -n "$DENY" ]; then
  sed "s|^db-path = .*|db-path = \"$CHAVES/advisory-dbs\"|" "$AQUI/deny.toml" > "$CHAVES/deny.toml"
  st=0; "$DENY" --manifest-path "$ALVO/Cargo.toml" --config "$CHAVES/deny.toml" check -s \
    > "$SAIDA/cargo-deny.log" 2>&1 || st=$?
  echo "cargo-deny ($("$DENY" --version)): status $st"
  grep -E '(ok|FAILED):' "$SAIDA/cargo-deny.log" | sed 's/^ */  /'
  [ "$st" = 0 ] || ACHADOS=$((ACHADOS + 1))
else
  echo "cargo-deny: ausente (não rodou)"
fi

# 3. Assinatura com chave efêmera e verificação offline.
chmod 0777 "$CHAVES"; mkdir -p "$CHAVES/pub"; chmod 0777 "$CHAVES/pub"
cp "$SAIDA/sbom.spdx.json" "$SAIDA/sbom.cdx.json" "$CHAVES/"
chmod 0666 "$CHAVES"/sbom.*.json
docker run --rm --name "beta-cadeia-minisign-$$" --network none --cap-drop ALL \
  --security-opt no-new-privileges -v "$CHAVES:/w" "$IMG_FERR" sh -c '
    set -e
    minisign -G -W -p /w/pub/beta-teste.pub -s /w/beta-teste.key >/dev/null
    for f in sbom.spdx.json sbom.cdx.json; do
      minisign -S -s /w/beta-teste.key -m /w/$f -x /w/pub/$f.minisig \
        -t "release de teste ci/cadeia; chave efemera" >/dev/null
    done'
cp "$SAIDA/sbom.spdx.json" "$SAIDA/sbom.cdx.json" "$CHAVES/pub/"
# Verificador: sem rede, só a pasta pub/ (sem a chave secreta), somente leitura.
verificar() {
  docker run --rm --name "beta-cadeia-verifica-$$" --network none --read-only --cap-drop ALL \
    --security-opt no-new-privileges -v "$CHAVES/pub:/v:ro" "$IMG_FERR" sh -c "$1"
}
if verificar 'set -e; test ! -e /v/beta-teste.key
     for f in sbom.spdx.json sbom.cdx.json; do minisign -V -q -p /v/beta-teste.pub -m /v/$f -x /v/$f.minisig; done'; then
  echo "minisign: assinatura verificada sem rede"
else
  echo "FALHA: verificação minisign" >&2; ACHADOS=$((ACHADOS + 1))
fi
# Prova negativa: um byte alterado no SBOM precisa falhar.
printf ' ' >> "$CHAVES/pub/sbom.spdx.json"
if verificar 'minisign -V -q -p /v/beta-teste.pub -m /v/sbom.spdx.json -x /v/sbom.spdx.json.minisig' 2>/dev/null; then
  echo "FALHA: SBOM alterado foi aceito" >&2; ACHADOS=$((ACHADOS + 1))
else
  echo "minisign: SBOM alterado rejeitado"
fi
cp "$CHAVES/pub/beta-teste.pub" "$CHAVES/pub/"*.minisig "$SAIDA/"
echo "saida: $SAIDA (chave secreta descartada)"
[ "$ACHADOS" = 0 ] || exit 1
