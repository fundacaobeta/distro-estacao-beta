# ClamAV para o Workspace: Debian 13 arm64 (mesma base de lab/antivirus). A imagem oficial clamav/clamav é só amd64.
# Um único clamd atende o milter do Stalwart (porta 7357) e o files_antivirus do Nextcloud (porta 3310).
FROM debian:13
RUN apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
    clamav clamav-daemon clamav-freshclam clamav-milter ca-certificates procps \
    && rm -rf /var/lib/apt/lists/*
COPY entrypoint.sh /entrypoint.sh
RUN chmod 0755 /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
