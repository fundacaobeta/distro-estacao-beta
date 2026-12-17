#!/bin/sh
# Aplica na estação os arquivos de config/renderizadores/identidade.py (sssd.conf, krb5.conf, sudoers, pam-config) e valida.
set -eu; . "$(dirname "$0")/lib.sh"
PY=${PY:-$RAIZ/.venv/bin/python}; [ -x "$PY" ] || PY=python3
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
"$PY" "$RAIZ/config/renderizadores/renderizar.py" --tenant "$RAIZ/config/tenants/exemplo-betim" --saida "$T" --so identidade >/dev/null
docker cp "$T/etc/." "$EST:/etc/"
docker cp "$T/usr/." "$EST:/usr/"
sest chown -R root:root /etc/sudoers.d /etc/sssd /etc/krb5.conf /etc/beta
sest chmod 755 /etc/sudoers.d
sest chmod 600 /etc/sssd/sssd.conf; sest chmod 440 /etc/sudoers.d/beta
sest chown root:root /etc/sssd/sssd.conf
sest visudo -cf /etc/sudoers.d/beta
sest sssctl config-check
sest pam-auth-update --enable beta-mkhomedir --force >/dev/null
sest sh -c 'sss_cache -E; systemctl stop sssd; rm -rf /var/lib/sss/db/* /var/lib/sss/mc/*; systemctl start sssd'
sleep 3; sest systemctl is-active sssd
