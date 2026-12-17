# Imagem beta-lab:<tag>: Debian 13 com Xvfb, ferramentas de medição e os .deb do ArtCraft.
# Uso (contexto = lab/office): coloque wordcraft.deb, gridcraft.deb, deckcraft.deb e pdfcraft.deb em ./pkgs/
#   (baixados pelo SHA-256 registrado em execucao.json; os .deb não são versionados) e rode
#   docker build -t beta-lab:artcraft -f Dockerfile .
FROM debian:trixie@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      xvfb xauth dbus-x11 mesa-vulkan-drivers libgl1-mesa-dri libegl1 libvulkan1 libxkbcommon0 libxkbcommon-x11-0 \
      libasound2t64 fonts-dejavu fonts-liberation2 fonts-noto-core \
      python3 python3-pip python3-docx python3-openpyxl python3-lxml \
      time procps smem psmisc ca-certificates curl poppler-utils \
    && rm -rf /var/lib/apt/lists/*
COPY pkgs/*.deb /tmp/pkgs/
RUN apt-get update && apt-get install -y /tmp/pkgs/*.deb && rm -rf /var/lib/apt/lists/* /tmp/pkgs
