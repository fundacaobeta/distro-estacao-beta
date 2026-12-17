FROM debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
RUN apt-get update && apt-get install -y --no-install-recommends chromium python3 python3-websocket ca-certificates openssl \
 && rm -rf /var/lib/apt/lists/*
