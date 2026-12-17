# Imagem de teste do firewall da Estacao Beta (Debian 13, base finalista).
# Nao e a imagem da distro. Faz dois papeis: estacao (cliente) e "internet" (pares falsos).
FROM debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update -qq && apt-get install -y --no-install-recommends \
      nftables iproute2 bind9-dnsutils curl dnsmasq dnsdist stunnel4 openssl python3 ca-certificates procps iputils-ping \
    && rm -rf /var/lib/apt/lists/*
