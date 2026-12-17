# Imagem de teste da LOGICA dos modulos da bancada (nao prova hardware). Debian 13 slim.
# Nao e a imagem da distro. Nome: beta-bancada-teste. Construir e rodar: ver RESULTADOS-DO-MAC.md.
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
ENV DEBIAN_FRONTEND=noninteractive
RUN printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d && chmod +x /usr/sbin/policy-rc.d \
 && apt-get update -qq && apt-get install -y --no-install-recommends \
      nftables iproute2 util-linux bind9-dnsutils curl dnsmasq-base dnsdist stunnel4 openssl python3 \
      iputils-ping procps pciutils ca-certificates tar gawk mtools dosfstools \
 && rm -rf /var/lib/apt/lists/*
