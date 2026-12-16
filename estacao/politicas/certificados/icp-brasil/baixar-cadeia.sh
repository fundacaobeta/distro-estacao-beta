#!/bin/sh
# Baixa a cadeia ICP-Brasil das fontes oficiais do ITI e confere a integridade.
# Nada baixado e versionado: o manifesto (manifesto.json) guarda so URL e hash.
#
# Uso: baixar-cadeia.sh [-m MANIFESTO] [-o DESTINO]
#   -m  manifesto (padrao: manifesto.json ao lado deste script)
#   -o  pasta de saida (padrao: ./icp-brasil-baixado)
# Ambiente:
#   BETA_ICP_PROTO=file   permite URL file:// (so para teste; padrao: apenas https)
#   BETA_ICP_ZIP_ESTRITO=1  falha se o ZIP do ITI for diferente do conferido no manifesto
#
# Modelo de confianca (ver ESTUDO.md 1.2; BETA_ICP_HASH_OBRIGATORIO=1 exige o SHA-512 do ITI):
#   1. Cada RAIZ baixada precisa ter o sha256 fixado no manifesto. Raiz diferente = erro.
#   2. O ZIP precisa bater com o SHA-512 que o ITI publica (pega corrupcao e cache velho).
#   3. Cada AC do ZIP so e aceita se a assinatura levar a uma raiz fixada e ainda estiver
#      valida. Assim um ZIP adulterado nao injeta AC estranha, e o manifesto nao precisa
#      mudar a cada AC nova do ITI.
# Saida: DESTINO/raizes, DESTINO/intermediarias, DESTINO/relatorio.txt, DESTINO/ORIGEM.txt
# Requer: curl, openssl, unzip, jq.
set -eu

AQUI=$(cd "$(dirname "$0")" && pwd)
MANIFESTO="$AQUI/manifesto.json"
DESTINO="./icp-brasil-baixado"
PROTO="${BETA_ICP_PROTO:-https}"
while getopts "m:o:h" o; do
  case $o in
    m) MANIFESTO=$OPTARG ;;
    o) DESTINO=$OPTARG ;;
    *) sed -n '2,22p' "$0"; exit 64 ;;
  esac
done
for c in curl openssl unzip jq; do
  command -v "$c" >/dev/null 2>&1 || { echo "erro: falta o comando $c" >&2; exit 69; }
done

sha256_de() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  else shasum -a 256 "$1" | cut -d' ' -f1; fi
}
sha512_de() {
  if command -v sha512sum >/dev/null 2>&1; then sha512sum "$1" | cut -d' ' -f1
  else shasum -a 512 "$1" | cut -d' ' -f1; fi
}
baixar() { # baixar URL ARQUIVO (sem -L: o ITI redireciona para pagina HTML quando limita)
  curl -fsS --proto "=$PROTO" --max-time 120 --retry 2 -o "$2" "$1"
}
# Normaliza um certificado (PEM ou DER) para PEM; falha se nao for X.509.
para_pem() { # para_pem ENTRADA SAIDA
  openssl x509 -in "$1" -out "$2" 2>/dev/null || openssl x509 -inform DER -in "$1" -out "$2" 2>/dev/null
}
sha256_der() { openssl x509 -in "$1" -outform DER 2>/dev/null | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT INT TERM
mkdir -p "$DESTINO/raizes" "$DESTINO/intermediarias" "$TMP/zip" "$TMP/ok"
: > "$TMP/raizes.pem"
REL="$DESTINO/relatorio.txt"
: > "$REL"

# 0. ZIP e SHA-512 publicado pelo ITI. O hash vem PRIMEIRO: o servidor do ITI limita rajadas
# e passa a responder 302 no arquivo de hash depois de varias requisicoes seguidas.
zurl=$(jq -r '.zip.url' "$MANIFESTO"); hurl=$(jq -r '.zip.sha512_url' "$MANIFESTO")
# O servidor do ITI passa a responder 302 (pagina HTML) no arquivo de hash depois de poucas
# requisicoes seguidas e fica assim por minutos (medido: 2 respostas 200 e depois so 302 durante
# 50 s de insistencia). Por isso o hash do ITI e um conferidor de corrupcao "se disponivel":
# a autenticidade nao depende dele (raizes fixadas + verificacao de cada AC). Com
# BETA_ICP_HASH_OBRIGATORIO=1 a falta do hash e erro.
tent=0
while :; do
  baixar "$hurl" "$TMP/ac.sha512" 2>/dev/null || true
  grep -Eiq '^[0-9a-f]{128}' "$TMP/ac.sha512" 2>/dev/null && break
  tent=$((tent+1)); [ "$tent" -lt "${BETA_ICP_TENTATIVAS:-3}" ] || break
  sleep "${BETA_ICP_ESPERA:-5}"
done
baixar "$zurl" "$TMP/ac.zip"
pub=$(grep -Eio '^[0-9a-f]{128}' "$TMP/ac.sha512" 2>/dev/null | head -n 1 | tr 'A-F' 'a-f' || true)
if [ -n "$pub" ]; then
  [ "$(sha512_de "$TMP/ac.zip")" = "$pub" ] || { echo "erro: ZIP nao confere com o SHA-512 do ITI" >&2; exit 2; }
  echo "zip: sha512 confere com o publicado pelo ITI" >> "$REL"
elif [ "${BETA_ICP_HASH_OBRIGATORIO:-0}" = 1 ]; then
  echo "erro: SHA-512 do ITI indisponivel e BETA_ICP_HASH_OBRIGATORIO=1" >&2; exit 2
else
  echo "zip: AVISO: SHA-512 do ITI indisponivel (o servidor limita requisicoes). Valem so as raizes fixadas e a verificacao de cada AC." >> "$REL"
  echo "aviso: SHA-512 do ITI indisponivel; seguindo pela cadeia das raizes fixadas" >&2
fi
# 1. Raizes: sha256 fixado no manifesto.
for id in $(jq -r '.raizes[].id' "$MANIFESTO"); do
  url=$(jq -r --arg i "$id" '.raizes[]|select(.id==$i)|.url' "$MANIFESTO")
  esp=$(jq -r --arg i "$id" '.raizes[]|select(.id==$i)|.sha256_arquivo' "$MANIFESTO")
  espder=$(jq -r --arg i "$id" '.raizes[]|select(.id==$i)|.sha256_der' "$MANIFESTO")
  baixar "$url" "$TMP/raiz-$id.crt"
  obt=$(sha256_de "$TMP/raiz-$id.crt")
  if [ "$obt" != "$esp" ]; then
    echo "erro: a raiz $id mudou. esperado=$esp obtido=$obt" >&2
    echo "      Nao instale. Confirme no ITI e abra uma issue antes de atualizar o manifesto." >&2
    exit 2
  fi
  para_pem "$TMP/raiz-$id.crt" "$TMP/raiz-$id.pem" || { echo "erro: raiz $id nao e X.509" >&2; exit 2; }
  [ "$(sha256_der "$TMP/raiz-$id.pem")" = "$espder" ] || { echo "erro: impressao digital DER da raiz $id difere" >&2; exit 2; }
  cp "$TMP/raiz-$id.pem" "$DESTINO/raizes/icp-brasil-$id.crt"
  cat "$TMP/raiz-$id.pem" >> "$TMP/raizes.pem"
  echo "raiz $id: sha256 confere com o manifesto" >> "$REL"
done

zref=$(jq -r '.zip.sha256_conferido' "$MANIFESTO")
if [ "$(sha256_de "$TMP/ac.zip")" != "$zref" ]; then
  echo "zip: diferente do conferido no manifesto (o ITI publicou versao nova). Seguindo pela cadeia das raizes." >> "$REL"
  [ "${BETA_ICP_ZIP_ESTRITO:-0}" != 1 ] || { echo "erro: ZIP difere do manifesto (modo estrito)" >&2; exit 2; }
fi

# 3. Cada AC do ZIP: so entra se verificar contra as raizes fixadas e estiver valida.
unzip -q -j -o "$TMP/ac.zip" -d "$TMP/zip"
n=0
for f in "$TMP"/zip/*; do
  n=$((n+1)); base=$(basename "$f"); pem="$TMP/ok/$n.pem"
  para_pem "$f" "$pem" || { echo "ignorada (nao e X.509): $base" >> "$REL"; rm -f "$pem"; continue; }
done
cat "$TMP"/ok/*.pem > "$TMP/todas.pem"
aceitas=0; recusadas=0
n=0
for f in "$TMP"/zip/*; do
  n=$((n+1)); pem="$TMP/ok/$n.pem"; [ -f "$pem" ] || continue; base=$(basename "$f")
  fp=$(sha256_der "$pem")
  if jq -e --arg h "$fp" '.raizes[]|select(.sha256_der==$h)' "$MANIFESTO" >/dev/null; then continue; fi  # raiz fixada, ja copiada
  if saida=$(openssl verify -CAfile "$TMP/raizes.pem" -untrusted "$TMP/todas.pem" "$pem" 2>&1); then
    cp "$pem" "$DESTINO/intermediarias/$(echo "$base" | tr 'A-Z' 'a-z' | sed 's/\.[a-z]*$//').crt"
    aceitas=$((aceitas+1))
  else
    recusadas=$((recusadas+1))
    echo "recusada: $base ($(echo "$saida" | grep -i 'error' | head -n 1 | sed 's/.*error [0-9]* at [0-9]* depth lookup: //'))" >> "$REL"
  fi
done
echo "intermediarias aceitas: $aceitas; recusadas (expiradas, revogadas por raiz antiga ou sem raiz fixada): $recusadas" >> "$REL"
{
  echo "manifesto: $MANIFESTO"
  echo "zip: $zurl"
  echo "zip_sha256: $(sha256_de "$TMP/ac.zip")"
  echo "data: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$DESTINO/ORIGEM.txt"
cat "$REL" | tail -n 3
echo "ok: $DESTINO (raizes: $(ls "$DESTINO/raizes" | wc -l | tr -d ' '), intermediarias: $aceitas)"
