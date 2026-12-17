#!/bin/sh
# Sobe o Samba AD DC (arm64) com DNS interno e espera o LDAP responder.
set -eu; . "$(dirname "$0")/lib.sh"
docker network inspect $REDE >/dev/null 2>&1 || docker network create --subnet $SUBREDE $REDE >/dev/null
docker build -q -t beta-ident-dc:lab "$AQUI/dc" >/dev/null
docker volume create beta-ident-dc-dados >/dev/null
docker rm -f $DC >/dev/null 2>&1 || true
docker run -d --name $DC --hostname dc1 --network $REDE --ip $IP_DC -v beta-ident-dc-dados:/var/lib/samba \
  -e REINO=$REINO -e DOMINIO_NB=$DOMINIO_NB -e FQDN=$FQDN beta-ident-dc:lab >/dev/null
i=0; until docker exec $DC smbclient -L localhost -N >/dev/null 2>&1; do i=$((i+1)); [ $i -gt 90 ] && { docker logs $DC | tail; echo "DC não subiu"; exit 1; }; sleep 2; done
docker exec $DC cat /var/lib/samba/.senha-admin > "$ESTADO/senha-administrator"; chmod 600 "$ESTADO/senha-administrator"
docker exec $DC cat /var/lib/samba/private/tls/ca.pem > "$ESTADO/ca-dc.pem"
echo "DC no ar em $IP_DC ($FQDN)"
