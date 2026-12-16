# Ambiente do teste de integracao: Debian 13 com Chromium do repositorio oficial.
FROM debian:trixie-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends chromium python3 python3-websocket openssl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
