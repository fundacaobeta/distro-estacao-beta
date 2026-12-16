#!/usr/bin/env bash
# Empacota a extensao de tema em CRX3 e gera o update.xml e o ID.
# A chave privada NAO fica no repositorio: quem publica guarda (decisao [humano]).
# Uso: empacotar-tema.sh [-k chave.pem] [-s saida] [-u URL_DO_CRX]
#   -k  chave privada PEM (se ausente, gera uma de TESTE na pasta de saida)
#   -s  diretorio de saida (padrao: ./saida-tema)
#   -u  URL publica do .crx, gravada no update.xml (padrao: http://127.0.0.1:8000/tema.crx)
# Variavel: CHROMIUM_BIN (padrao: chromium)
set -euo pipefail
aqui="$(cd "$(dirname "$0")" && pwd)"
chave=""; saida="./saida-tema"; url="http://127.0.0.1:8000/tema.crx"
while getopts "k:s:u:" o; do case $o in k) chave=$OPTARG;; s) saida=$OPTARG;; u) url=$OPTARG;; *) exit 2;; esac; done
bin="${CHROMIUM_BIN:-chromium}"
mkdir -p "$saida"
trabalho="$(mktemp -d)"; trap 'rm -rf "$trabalho"' EXIT
cp -R "$aqui/tema" "$trabalho/tema"
rm -f "$trabalho/tema/gerar_imagens.py"
if [ -z "$chave" ]; then
  chave="$saida/chave-de-teste.pem"
  [ -f "$chave" ] || openssl genrsa -out "$chave" 2048 2>/dev/null
  echo "AVISO: usando chave de TESTE ($chave). Nao publicar com ela." >&2
fi
"$bin" --headless=new --no-sandbox --disable-gpu --user-data-dir="$trabalho/perfil" \
  --pack-extension="$trabalho/tema" --pack-extension-key="$chave" >/dev/null 2>&1 || true
[ -f "$trabalho/tema.crx" ] || { echo "falha ao empacotar" >&2; exit 1; }
cp "$trabalho/tema.crx" "$saida/tema.crx"
id="$(openssl rsa -in "$chave" -pubout -outform DER 2>/dev/null | python3 -c '
import hashlib,sys
h=hashlib.sha256(sys.stdin.buffer.read()).hexdigest()[:32]
print("".join(chr(ord("a")+int(c,16)) for c in h))')"
versao="$(python3 -c "import json,sys;print(json.load(open(sys.argv[1]))['version'])" "$aqui/tema/manifest.json")"
cat > "$saida/update.xml" <<XML
<?xml version='1.0' encoding='UTF-8'?>
<gupdate xmlns='http://www.google.com/update2/response' protocol='2.0'>
  <app appid='$id'>
    <updatecheck codebase='$url' version='$versao' />
  </app>
</gupdate>
XML
echo "$id" > "$saida/tema.id"
echo "ID=$id"
