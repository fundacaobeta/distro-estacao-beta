#!/bin/sh
# Lista fechada de verdade (seguranca/deteccao-e-resposta, CA6). Roda no manager.
# O manager recria etc/shared/ar.conf a cada inicio com respostas internas (restart-wazuh0, restart-ossec0) que nao
# estao no ossec.conf. Este script deixa no arquivo so as linhas cujo comando esta em acoes-resposta.yaml.
# Uso: fechar-ar.sh           (uma passada)
#      fechar-ar.sh vigiar    (repete a cada segundo; no manager de producao vira uma unidade systemd .path)
set -eu
LISTA=${BETA_LISTA_ACOES:-/lab/acoes/acoes-resposta.yaml}
AR=${BETA_AR_CONF:-/var/ossec/etc/shared/ar.conf}
passada() {
  [ -f "$AR" ] || return 0
  PERM=$(sed -n 's/^ *comando_wazuh: *\([A-Za-z0-9._-]*\).*/\1/p' "$LISTA")
  [ -n "$PERM" ] || { echo "lista de acoes vazia: nada a fazer" >&2; return 1; }
  NOVO=$(awk -v perm="$PERM" 'BEGIN{n=split(perm,a,"\n"); for(i=1;i<=n;i++) ok[a[i]]=1} $2=="-" && ($3 in ok) {print}' "$AR")
  ATUAL=$(cat "$AR")
  if [ "$NOVO" != "$ATUAL" ]; then
    # mesmo inode, dono e modo preservados
    printf '%s\n' "$NOVO" > "$AR"
    echo "ar.conf fechado: $(printf '%s\n' "$ATUAL" | wc -l) -> $(printf '%s\n' "$NOVO" | wc -l) linhas"
  fi
}
if [ "${1:-}" = vigiar ]; then
  while :; do passada || true; sleep 1; done
else
  passada
fi
