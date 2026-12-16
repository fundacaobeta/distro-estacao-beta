#!/bin/sh
# Registra um modulo PKCS#11 (token ou cartao) no banco NSS que o Chromium usa.
#
# Uso: registrar-modulo.sh [--nome NOME] (--modulo CAMINHO.so | --proxy | --opensc)
#                          [--nssdb DIR] [--remover] [--listar]
#   --modulo  biblioteca PKCS#11 (ex.: libeToken.so do fabricante)
#   --proxy   p11-kit-proxy.so: um unico registro no NSS expoe todos os modulos que a TI
#             declarou em /etc/pkcs11/modules/*.module (recomendado: ver ESTUDO.md 2.2)
#   --opensc  opensc-pkcs11.so
#   --nssdb   padrao $HOME/.pki/nssdb (usuario). Para o sistema: /etc/pki/nssdb (root)
# Idempotente: se ja houver modulo com o mesmo nome e o mesmo caminho, nao faz nada.
# O PIN nunca passa por este script: o Chromium pede o PIN em dialogo proprio.
# Requer: modutil e certutil (libnss3-tools / nss-tools).
set -eu
NOME=""; MOD=""; DB="${HOME:-}/.pki/nssdb"; ACAO=add
while [ $# -gt 0 ]; do
  case $1 in
    --nome) NOME=$2; shift 2 ;;
    --modulo) MOD=$2; shift 2 ;;
    --proxy) MOD=PROXY; shift ;;
    --opensc) MOD=OPENSC; shift ;;
    --nssdb) DB=$2; shift 2 ;;
    --remover) ACAO=del; shift ;;
    --listar) ACAO=list; shift ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    *) echo "opcao desconhecida: $1" >&2; exit 64 ;;
  esac
done
command -v modutil >/dev/null 2>&1 || { echo "erro: falta modutil (libnss3-tools / nss-tools)" >&2; exit 69; }

# Procura uma biblioteca nos caminhos de Debian (multiarch) e de Fedora/Alma (lib64).
achar() { # achar nome.so
  for d in /usr/lib/*-linux-gnu /usr/lib64 /usr/lib /usr/lib64/pkcs11 /usr/lib/*-linux-gnu/pkcs11 /usr/local/lib; do
    [ -f "$d/$1" ] && { echo "$d/$1"; return 0; }
  done
  return 1
}
case $MOD in
  PROXY) MOD=$(achar p11-kit-proxy.so) || { echo "erro: p11-kit-proxy.so nao encontrado (pacote p11-kit)" >&2; exit 69; }
         [ -n "$NOME" ] || NOME="Beta PKCS11 (p11-kit)" ;;
  OPENSC) MOD=$(achar opensc-pkcs11.so) || { echo "erro: opensc-pkcs11.so nao encontrado (pacote opensc)" >&2; exit 69; }
          [ -n "$NOME" ] || NOME="Beta OpenSC" ;;
esac
[ "$ACAO" = list ] || [ -n "$NOME" ] || { echo "erro: informe --nome" >&2; exit 64; }

mkdir -p "$DB"
[ -f "$DB/cert9.db" ] || certutil -N -d "sql:$DB" --empty-password

lista=$(modutil -dbdir "sql:$DB" -list 2>/dev/null || true)
# Formato do modutil -list: "  2. NOME" e, duas linhas abaixo, "library name: CAMINHO".
existe() { echo "$lista" | grep -Eq "^ *[0-9]+\. $NOME\$"; }
mesmo_caminho() { echo "$lista" | grep -A2 -E "^ *[0-9]+\. $NOME\$" | grep -q "library name: $MOD\$"; }
case $ACAO in
  list) echo "$lista"; exit 0 ;;
  del)
    existe || { echo "modulo '$NOME' nao esta registrado"; exit 0; }
    modutil -dbdir "sql:$DB" -delete "$NOME" -force >/dev/null; echo "removido: $NOME"; exit 0 ;;
esac
[ -r "${MOD:-/nao}" ] || { echo "erro: modulo nao legivel: $MOD" >&2; exit 66; }
if existe; then
  if mesmo_caminho; then echo "ja registrado: $NOME ($MOD)"; exit 0; fi
  modutil -dbdir "sql:$DB" -delete "$NOME" -force >/dev/null
fi
modutil -dbdir "sql:$DB" -add "$NOME" -libfile "$MOD" -force >/dev/null
echo "registrado: $NOME ($MOD) em $DB"
