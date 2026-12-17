# Laboratório de antivírus: Debian 13 arm64 com ClamAV do repositório oficial.
FROM debian:13
RUN apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
    clamav clamav-daemon clamav-freshclam clamdscan bc yara python3-pip python3-venv curl ca-certificates \
    nginx-light procps zip unzip util-linux e2fsprogs mount samba smbclient rkhunter chkrootkit time \
    && pip install --break-system-packages -q cvdupdate \
    && rm -rf /var/lib/apt/lists/*
