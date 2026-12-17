#!/bin/sh
# Foto do estado de um Debian para comparar antes e depois do aplicar-beta.sh (e do --desfazer).
# Uso (como root, na VM): sh estado.sh > estado-ROTULO.txt
# Cobre: arquivos de /etc (com hash), /usr/libexec/beta, pacotes da Beta, usuarios, grupos, sudo,
# unidades habilitadas, opcoes de montagem e o sysctl de namespace de usuario.
# Fora da foto, de proposito: /var (logs, cache do apt), /root, dependencias que o apt trouxe.
echo "## etc"; find /etc -type f ! -name 'ld.so.cache' ! -path '/etc/ssl/certs/*' ! -name 'machine-id' ! -name '.updated' ! -name 'resolv.conf' ! -path '/etc/alternatives/*' -exec sha256sum {} + 2>/dev/null | sort -k2
echo "## etc-pastas"; find /etc -type d | sort
echo "## libexec-beta"; ls -la /usr/libexec/beta 2>&1 | sed 's/^total.*//' | awk '{print $1,$3,$4,$NF}'
echo "## usr-lib-systemd-beta"; find /usr/lib/systemd/system -name '*beta*' | sort
echo "## pacotes-beta"; for p in chromium chromium-sandbox fapolicyd usbguard sssd-dbus pcscd libccid opensc fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation fontconfig dconf-cli; do printf '%s %s\n' "$p" "$(dpkg-query -W -f='${db:Status-Status}' "$p" 2>/dev/null | sed 's/^not-installed$/ausente/' | grep . || echo ausente)"; done
echo "## usuarios"; cut -d: -f1,3,4,6,7 /etc/passwd | sort
echo "## grupos"; sort /etc/group
echo "## unidades-habilitadas"; systemctl list-unit-files --state=enabled --no-legend --no-pager | awk '{print $1}' | sort
echo "## montagem"; for p in /home /tmp /var/tmp; do printf '%s %s\n' "$p" "$(findmnt -no OPTIONS "$p" 2>/dev/null | tr ',' '\n' | grep -E '^(rw|ro|noexec|nosuid|nodev)$' | sort | tr '\n' ',')"; done
echo "## sysctl"; cat /proc/sys/kernel/unprivileged_userns_clone 2>/dev/null
echo "## fapolicyd-conf"; grep -E '^(permissive|trust|integrity)' /etc/fapolicyd/fapolicyd.conf 2>/dev/null
