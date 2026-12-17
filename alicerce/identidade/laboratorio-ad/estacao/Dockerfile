FROM debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      systemd systemd-sysv dbus realmd sssd sssd-ad sssd-dbus sssd-tools adcli libnss-sss libpam-sss libpam-modules krb5-user \
      samba-common-bin packagekit-tools sudo pamtester smem iproute2 bind9-dnsutils iputils-ping procps ca-certificates ldap-utils \
    && rm -rf /var/lib/apt/lists/* \
    && systemctl mask systemd-logind.service getty.target console-getty.service systemd-udev-trigger.service systemd-udevd.service 2>/dev/null; true
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
