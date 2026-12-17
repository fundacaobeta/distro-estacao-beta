FROM debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      samba samba-ad-dc samba-dsdb-modules samba-ad-provision krb5-user krb5-config smbclient winbind ldb-tools ldap-utils \
      bind9-dnsutils openssl procps ca-certificates acl attr \
    && rm -rf /var/lib/apt/lists/*
COPY entrada.sh /usr/local/bin/entrada.sh
ENTRYPOINT ["/usr/local/bin/entrada.sh"]
