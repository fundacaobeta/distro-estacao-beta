# Imagem de teste da LOGICA dos modulos da bancada (nao prova hardware). Debian 13 slim.
# Nao e a imagem da distro. Nome: beta-bancada-teste. Construir e rodar: ver RESULTADOS-DO-MAC.md.
FROM debian:trixie-slim
ENV DEBIAN_FRONTEND=noninteractive
RUN printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d && chmod +x /usr/sbin/policy-rc.d \
 && apt-get update -qq && apt-get install -y --no-install-recommends \
      nftables iproute2 util-linux bind9-dnsutils curl dnsmasq-base dnsdist stunnel4 openssl python3 \
      iputils-ping procps pciutils ca-certificates tar gawk mtools dosfstools \
 && rm -rf /var/lib/apt/lists/*
