#!/bin/sh
# Entrada do contêiner do Samba AD DC de laboratório. Provisiona uma vez (volume) e roda o samba em primeiro plano.
set -eu
: "${REINO:?}" "${DOMINIO_NB:?}" "${FQDN:?}"
SENHA_ARQ=/var/lib/samba/.senha-admin
if [ ! -f /var/lib/samba/etc/smb.conf ]; then
  rm -f /etc/samba/smb.conf; rm -rf /var/lib/samba/private/* /var/lib/samba/sysvol/*
  openssl rand -base64 18 | tr -d '/+=' | sed 's/$/aA1!/' > "$SENHA_ARQ"; chmod 600 "$SENHA_ARQ"
  samba-tool domain provision --realm="$REINO" --domain="$DOMINIO_NB" --server-role=dc \
    --dns-backend=SAMBA_INTERNAL --use-rfc2307 --adminpass="$(cat "$SENHA_ARQ")" \
    --option="dns forwarder=none" --option="posix:eadb=/var/lib/samba/eadb.tdb" >/var/log/provision.log 2>&1
  # (security.NTACL não é gravável em contêiner no Docker Desktop: o ACL vai para eadb.tdb no volume)
  # Certificado LDAPS com SAN do domínio e do host (o Keycloak confere o nome)
  d=/var/lib/samba/private/tls; mkdir -p "$d"
  openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout "$d/key.pem" -out "$d/cert.pem" \
    -subj "/CN=$FQDN" -addext "subjectAltName=DNS:$FQDN,DNS:$(echo "$REINO" | tr 'A-Z' 'a-z')" 2>/dev/null
  cp "$d/cert.pem" "$d/ca.pem"; chmod 600 "$d/key.pem"
  sed -i "/^\[global\]/a\\
\ttls enabled = yes\\
\ttls keyfile = $d/key.pem\\
\ttls certfile = $d/cert.pem\\
\ttls cafile = $d/ca.pem\\
\tldap server require strong auth = no" /etc/samba/smb.conf
  # a pasta de estado fica no volume para sobreviver a restart
  mkdir -p /var/lib/samba/etc && cp /etc/samba/smb.conf /var/lib/samba/etc/smb.conf
else
  cp /var/lib/samba/etc/smb.conf /etc/samba/smb.conf
fi
cp /var/lib/samba/private/krb5.conf /etc/krb5.conf
exec samba -i --debug-stdout
