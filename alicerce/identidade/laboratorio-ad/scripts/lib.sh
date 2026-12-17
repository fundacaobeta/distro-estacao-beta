# Variáveis comuns do laboratório. Sem segredos: as senhas são geradas e ficam em $ESTADO (fora do repositório).
AQUI=$(cd "$(dirname "$0")/.." && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
ESTADO=${BETA_IDENT_ESTADO:-/tmp/beta-ident-estado}
REDE=beta-ident-rede
SUBREDE=172.29.77.0/24
IP_DC=172.29.77.10
IP_EST=172.29.77.20
IP_KC=172.29.77.30
REINO=AD.BETIM-EXEMPLO.MG.GOV.BR
DOMINIO=ad.betim-exemplo.mg.gov.br
DOMINIO_NB=BETIMEX
FQDN=dc1.$DOMINIO
BASE_DN="DC=ad,DC=betim-exemplo,DC=mg,DC=gov,DC=br"
DC=beta-ident-dc
EST=beta-ident-estacao
KC=beta-ident-keycloak
mkdir -p "$ESTADO"; chmod 700 "$ESTADO"
sdc() { docker exec "$DC" "$@"; }
sest() { docker exec "$EST" "$@"; }
senha() { cat "$ESTADO/senha-$1"; }
