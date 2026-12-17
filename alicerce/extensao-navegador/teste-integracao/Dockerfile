# Ambiente do teste de integracao: Debian 13 com Chromium do repositorio oficial.
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
RUN apt-get update \
 && apt-get install -y --no-install-recommends chromium python3 python3-websocket openssl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
