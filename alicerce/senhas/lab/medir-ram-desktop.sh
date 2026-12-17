#!/bin/sh
# Mede a RAM do app desktop Bitwarden (Electron) parado, em Debian 13 arm64 com Xvfb.
# Baixa o tar.gz arm64 da build `oss-` (so GPL) da versao fixada e confere o sha256 do campo `digest` do ativo
# no GitHub (o oss-latest-linux.yml so lista amd64/x86_64). Integridade contra o GitHub, nao assinatura do autor.
# Metrica: soma de PSS (/proc/<pid>/smaps_rollup) de todos os processos do app, depois de 40 s no login.
# Precisa de Docker, rede e `gh`. Uso: BETA_COM_DOCKER=1 sh medir-ram-desktop.sh
set -eu
[ "${BETA_COM_DOCKER:-}" = 1 ] || { echo "defina BETA_COM_DOCKER=1"; exit 0; }
VER=${BW_DESKTOP_VERSAO:-2026.11.1}
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
gh release download "desktop-v$VER" -R bitwarden/clients -D "$TMP" \
  -p "oss-bitwarden_${VER}_arm64.tar.gz" >/dev/null
ESPERADO=$(gh release view "desktop-v$VER" -R bitwarden/clients --json assets \
  --jq ".assets[]|select(.name==\"oss-bitwarden_${VER}_arm64.tar.gz\")|.digest" | sed 's/^sha256://')
OBTIDO=$(shasum -a 256 "$TMP/oss-bitwarden_${VER}_arm64.tar.gz" | cut -d' ' -f1)
[ -n "$ESPERADO" ] && [ "$ESPERADO" = "$OBTIDO" ] || { echo "sha256 nao confere: $OBTIDO != $ESPERADO"; exit 1; }
echo "sha256 ok: $OBTIDO"
cat > "$TMP/medir.sh" <<'E'
set -eu
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null
apt-get install -y -qq --no-install-recommends xvfb xauth libgtk-3-0t64 libnss3 libasound2t64 libgbm1 \
  libxss1 libsecret-1-0 libnotify4 libxtst6 libxkbfile1 libdrm2 libx11-xcb1 dbus procps >/dev/null 2>&1
mkdir /opt/bw && tar -xzf /in/oss-bitwarden_*_arm64.tar.gz -C /opt/bw
BIN=$(find /opt/bw -maxdepth 2 -type f -name bitwarden | head -1)
echo "binario: $BIN"; "$BIN" --version 2>/dev/null | head -1 || true
Xvfb :99 -screen 0 1280x800x24 >/dev/null 2>&1 &
sleep 2
export DISPLAY=:99
dbus-run-session -- sh -c "
  '$BIN' --no-sandbox --disable-gpu >/tmp/bw.log 2>&1 &
  sleep 40
  for rodada in 1 2 3; do
    tot=0; rss=0; n=0
    for p in \$(pgrep -f /opt/bw); do
      kb=\$(awk '/^Pss:/{print \$2}' /proc/\$p/smaps_rollup 2>/dev/null || echo 0); tot=\$((tot+\${kb:-0}))
      r=\$(awk '/^VmRSS:/{print \$2}' /proc/\$p/status 2>/dev/null || echo 0); rss=\$((rss+\${r:-0})); n=\$((n+1))
    done
    echo \"rodada=\$rodada processos=\$n PSS_total_MiB=\$((tot/1024)) RSS_soma_MiB=\$((rss/1024))\"
    sleep 10
  done
  free -m | sed -n 2p
  tail -3 /tmp/bw.log
"
E
docker run --rm --name beta-senhas-ram --platform linux/arm64 -v "$TMP:/in:ro" debian:13 sh /in/medir.sh
