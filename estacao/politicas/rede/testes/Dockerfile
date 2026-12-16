# Imagem de teste do firewall da Estacao Beta (Debian 13, base finalista).
# Nao e a imagem da distro. Faz dois papeis: estacao (cliente) e "internet" (pares falsos).
FROM debian:13
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update -qq && apt-get install -y --no-install-recommends \
      nftables iproute2 bind9-dnsutils curl dnsmasq dnsdist stunnel4 openssl python3 ca-certificates procps iputils-ping \
    && rm -rf /var/lib/apt/lists/*
