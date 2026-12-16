#!/bin/sh
# Instala a cadeia ICP-Brasil baixada por baixar-cadeia.sh.
#
# Uso: instalar-cadeia.sh ORIGEM --modo MODO [--nssdb DIR] [--manifesto ARQ]
#   ORIGEM  pasta de saida do baixar-cadeia.sh (raizes/ e intermediarias/)
#   --modo  nss-usuario    banco NSS do usuario ($HOME/.pki/nssdb): o que o Chromium usa
#           nss-sistema    banco NSS compartilhado (padrao /etc/pki/nssdb); precisa de root
#           sistema-escopo cadeia em /usr/share/beta/icp-brasil + CApath dedicado; em
#                          Fedora/Alma tambem ancora com finalidade restrita (cliente e
#                          e-mail), sem confianca para servidor TLS. Precisa de root
#           sistema-global ancora de TLS no armazem do sistema (update-ca-certificates ou
#                          update-ca-trust). NAO e o padrao: ver ESTUDO.md 1.4. Precisa de root
# Ambiente: BETA_RAIZ_FS=/dir  prefixa os caminhos do sistema (teste, sem root)
#           BETA_SEM_ATUALIZAR=1  nao roda update-ca-* nem openssl rehash (teste)
# Politica de confianca (manifesto.json, confianca.padrao):
#   raiz de identidade   NSS "T,,"  confiavel so para certificado de cliente
#   raiz SSL (v10)       nao instalada aqui: entra no Chromium por CACertificatesWithConstraints
#   raiz de codigo (v11) nao instalada
#   intermediarias       NSS ",,"   so para montar a cadeia, sem confianca propria
# Idempotente: reexecutar nao duplica. Requer certutil (libnss3-tools) nos modos nss-*.
set -eu

AQUI=$(cd "$(dirname "$0")" && pwd)
MANIFESTO="$AQUI/manifesto.json"
MODO=""; NSSDB=""; ORIGEM=""
FS="${BETA_RAIZ_FS:-}"
while [ $# -gt 0 ]; do
  case $1 in
    --modo) MODO=$2; shift 2 ;;
    --nssdb) NSSDB=$2; shift 2 ;;
    --manifesto) MANIFESTO=$2; shift 2 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    -*) echo "opcao desconhecida: $1" >&2; exit 64 ;;
    *) ORIGEM=$1; shift ;;
  esac
done
[ -n "$ORIGEM" ] && [ -n "$MODO" ] || { sed -n '2,6p' "$0" >&2; exit 64; }
[ -d "$ORIGEM/raizes" ] || { echo "erro: $ORIGEM/raizes nao existe (rode baixar-cadeia.sh)" >&2; exit 66; }
command -v jq >/dev/null 2>&1 || { echo "erro: falta jq" >&2; exit 69; }

# Raizes com finalidade "identidade" (ids do manifesto), como nomes de arquivo.
raizes_identidade() {
  for id in $(jq -r '.raizes[]|select(.finalidade=="identidade")|.id' "$MANIFESTO"); do
    [ -f "$ORIGEM/raizes/icp-brasil-$id.crt" ] && echo "$ORIGEM/raizes/icp-brasil-$id.crt"
  done
}
# Nao deixa uma raiz de TLS ou de codigo entrar por engano: so as de identidade passam.
cadeia_identidade() { raizes_identidade; ls "$ORIGEM"/intermediarias/*.crt 2>/dev/null || true; }

atualizar() { [ "${BETA_SEM_ATUALIZAR:-0}" = 1 ] || "$@"; }

nss() { # nss DIR
  db=$1
  command -v certutil >/dev/null 2>&1 || { echo "erro: falta certutil (libnss3-tools / nss-tools)" >&2; exit 69; }
  mkdir -p "$db"
  [ -f "$db/cert9.db" ] || certutil -N -d "sql:$db" --empty-password
  novos=0; ignoradas=0
  for f in $(raizes_identidade); do
    nome="ICP-Brasil $(basename "$f" .crt | sed 's/^icp-brasil-//')"
    if certutil -L -d "sql:$db" -n "$nome" >/dev/null 2>&1; then continue; fi
    # O NSS recusa raiz ECDSA com curva brainpool (v4, v6, v7, v13); so avisa e segue (ESTUDO.md 1.6).
    if certutil -A -d "sql:$db" -n "$nome" -t "T,," -i "$f" 2>"$db/.erro"; then novos=$((novos+1))
    else echo "aviso: raiz $nome nao importada no NSS ($(tr -d '\n' < "$db/.erro" | cut -c1-70))" >&2; ignoradas=$((ignoradas+1)); fi
  done
  for f in "$ORIGEM"/intermediarias/*.crt; do
    [ -f "$f" ] || continue
    nome="ICP-Brasil AC $(basename "$f" .crt)"
    if certutil -L -d "sql:$db" -n "$nome" >/dev/null 2>&1; then continue; fi
    if certutil -A -d "sql:$db" -n "$nome" -t ",," -i "$f" 2>"$db/.erro"; then novos=$((novos+1))
    else echo "aviso: $nome nao importada ($(tr -d '\n' < "$db/.erro" | cut -c1-80))" >&2; ignoradas=$((ignoradas+1)); fi
  done
  rm -f "$db/.erro"
  echo "nss: $db ($novos certificados novos, $ignoradas ignorados)"
}

escopo() {
  base="$FS/usr/share/beta/icp-brasil"
  mkdir -p "$base/raizes" "$base/intermediarias" "$FS/etc/ssl/beta-icp-brasil"
  for f in $(raizes_identidade); do cp "$f" "$base/raizes/"; done
  cp "$ORIGEM"/intermediarias/*.crt "$base/intermediarias/" 2>/dev/null || true
  # Pacote unico (PEM) para validadores de assinatura (pyHanko, openssl -CAfile) e para o
  # SSSD com cartao (ca_db). So raizes de identidade + intermediarias.
  cat "$base"/raizes/*.crt "$base"/intermediarias/*.crt > "$base/cadeia-icp-brasil.pem"
  # CApath dedicado: so quem aponta para ele (-CApath, SSL_CERT_DIR) confia.
  rm -f "$FS/etc/ssl/beta-icp-brasil"/*.crt
  cp "$base"/raizes/*.crt "$base"/intermediarias/*.crt "$FS/etc/ssl/beta-icp-brasil/"
  atualizar openssl rehash "$FS/etc/ssl/beta-icp-brasil" >/dev/null
  # Fedora/Alma: ancora restrita a cliente e e-mail. O TLS de servidor nao confia nela.
  if command -v update-ca-trust >/dev/null 2>&1 || [ -n "$FS" ]; then
    anc="$FS/etc/pki/ca-trust/source/anchors"
    if [ -d "$anc" ] || command -v update-ca-trust >/dev/null 2>&1; then
      mkdir -p "$anc"
      for f in $(raizes_identidade); do
        id=$(basename "$f" .crt)
        openssl x509 -in "$f" -trustout -addtrust clientAuth -addtrust emailProtection \
          -setalias "$id" -out "$anc/beta-$id.pem"
      done
      atualizar update-ca-trust extract
    fi
  fi
  echo "escopo: $base e $FS/etc/ssl/beta-icp-brasil (TLS de servidor nao confia)"
}

global() {
  echo "AVISO: sistema-global torna estas ACs confiaveis para TLS de servidor em todo o sistema." >&2
  if [ -d "$FS/etc/pki/ca-trust/source/anchors" ] || { [ -z "$FS" ] && command -v update-ca-trust >/dev/null 2>&1; }; then
    d="$FS/etc/pki/ca-trust/source/anchors"; mkdir -p "$d"
    for f in $(cadeia_identidade); do cp "$f" "$d/beta-$(basename "$f" .crt).pem"; done
    atualizar update-ca-trust extract
  else
    d="$FS/usr/local/share/ca-certificates/beta-icp-brasil"; mkdir -p "$d"
    for f in $(cadeia_identidade); do cp "$f" "$d/$(basename "$f" .crt).crt"; done
    atualizar update-ca-certificates
  fi
  echo "global: $d"
}

case $MODO in
  nss-usuario) nss "${NSSDB:-$HOME/.pki/nssdb}" ;;
  nss-sistema) nss "${NSSDB:-/etc/pki/nssdb}" ;;
  sistema-escopo) escopo ;;
  sistema-global) global ;;
  *) echo "modo invalido: $MODO" >&2; exit 64 ;;
esac
