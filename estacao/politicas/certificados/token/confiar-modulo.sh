#!/bin/sh
# Coloca o modulo PKCS#11 de um fabricante no sistema de confianca do fapolicyd, para o
# Chromium poder carrega-lo (a regra 41-shared-obj so deixa abrir biblioteca com trust=1).
#
# Uso: confiar-modulo.sh --arquivo /caminho/libeToken.so [--sem-atualizar]
# Efeito: usa fapolicyd-cli --file add/update para gravar /etc/fapolicyd/trust.d/beta-token
#         (caminho, tamanho e sha256) e roda fapolicyd-cli --update. Rode so depois que a TI instalou o modulo em /usr ou /opt
#         (area que so root escreve). Modulo em /home continua negado, de proposito.
# A cada atualizacao do middleware o hash muda: rode de novo (o guia de suporte manda).
# Em Debian com trust = debdb, o arquivo de trust.d vale junto com o banco do dpkg
# somente se o fapolicyd.conf tiver "trust = debdb,file" (ver ESTUDO.md 2.5).
set -eu
ARQ=""; ATUALIZAR=1
while [ $# -gt 0 ]; do
  case $1 in
    --arquivo) ARQ=$2; shift 2 ;;
    --sem-atualizar) ATUALIZAR=0; shift ;;
    *) sed -n '2,12p' "$0"; exit 64 ;;
  esac
done
[ -f "$ARQ" ] || { echo "erro: arquivo nao existe: $ARQ" >&2; exit 66; }
case $(readlink -f "$ARQ") in
  /usr/*|/opt/*|/var/lib/flatpak/*) ;;
  *) echo "erro: o modulo deve estar em /usr, /opt ou /var/lib/flatpak (area de root)" >&2; exit 65 ;;
esac
REAL=$(readlink -f "$ARQ")
command -v fapolicyd-cli >/dev/null 2>&1 || { echo "erro: fapolicyd-cli ausente (pacote fapolicyd)" >&2; exit 69; }
ARQ_TRUST=beta-token
# add na primeira vez, update quando o caminho ja esta no arquivo (modulo atualizado).
if grep -q "^$REAL " "/etc/fapolicyd/trust.d/$ARQ_TRUST" 2>/dev/null; then
  fapolicyd-cli --file update "$REAL" --trust-file "$ARQ_TRUST"
else
  fapolicyd-cli --file add "$REAL" --trust-file "$ARQ_TRUST"
fi
echo "confiado: $REAL (sha256 $(sha256sum "$REAL" | cut -d' ' -f1))"
[ "$ATUALIZAR" = 0 ] || fapolicyd-cli --update
