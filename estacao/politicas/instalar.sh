#!/usr/bin/env bash
# Instala os arquivos de politica da Estacao Beta numa raiz (DESTDIR), por edicao.
# Em producao o agente do tenant faz isto na construcao da imagem. Nos testes, a raiz
# e um diretorio temporario ou o proprio conteiner.
#
# Uso: instalar.sh --edicao lite|comum|escolar [--destino RAIZ] [--vars arquivo.env]
#                  [--desktop xfce|kde|ambos] [--sem-chromium]
# Padroes: destino=/ , desktop=ambos, vars=chromium/exemplo.env
set -euo pipefail
aqui="$(cd "$(dirname "$0")" && pwd)"
edicao=""; destino="/"; vars="$aqui/chromium/exemplo.env"; desktop="ambos"; chromium=1
while [ $# -gt 0 ]; do
  case "$1" in
    --edicao) edicao="$2"; shift 2;;
    --destino) destino="$2"; shift 2;;
    --vars) vars="$2"; shift 2;;
    --desktop) desktop="$2"; shift 2;;
    --sem-chromium) chromium=0; shift;;
    *) echo "argumento desconhecido: $1" >&2; exit 2;;
  esac
done
case "$edicao" in lite|comum|escolar) ;; *) echo "informe --edicao lite|comum|escolar" >&2; exit 2;; esac
D="${destino%/}"
# mkdir + install em vez de "install -D": funciona tambem no macOS (BSD) ao testar
inst() { mkdir -p "$(dirname "$D$3")"; install -m "$1" "$2" "$D$3"; }
d="$aqui/desktop"

if [ "$chromium" = 1 ]; then
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  python3 "$aqui/chromium/render.py" --edicao "$edicao" --vars "$vars" --saida "$tmp"
  for f in "$tmp"/managed/*.json; do inst 0644 "$f" "/etc/chromium/policies/managed/$(basename "$f")"; done
  inst 0644 "$tmp/initial_preferences" /etc/chromium/initial_preferences
  inst 0644 "$tmp/navegador.origem.json" /etc/estacao-beta/navegador.origem.json
fi

if [ "$desktop" = xfce ] || [ "$desktop" = ambos ]; then
  inst 0644 "$d/xfce/kioskrc" /etc/xdg/xfce4/kiosk/kioskrc
  for f in "$d"/xfce/xfconf/*.xml; do
    inst 0644 "$f" "/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/$(basename "$f")"
  done
fi
if [ "$desktop" = kde ] || [ "$desktop" = ambos ]; then
  inst 0644 "$d/kde/kdeglobals" /etc/xdg/kdeglobals
  inst 0644 "$d/kde/kscreenlockerrc" /etc/xdg/kscreenlockerrc
fi
inst 0644 "$d/dconf/profile/user" /etc/dconf/profile/user
inst 0644 "$d/dconf/db/beta.d/00-travas" /etc/dconf/db/beta.d/00-travas
inst 0644 "$d/dconf/db/beta.d/locks/00-travas" /etc/dconf/db/beta.d/locks/00-travas

inst 0644 "$d/polkit/camada-comum/49-beta-travas.rules" /etc/polkit-1/rules.d/49-beta-travas.rules
inst 0644 "$d/polkit/camada-comum/org.estacaobeta.policy" /usr/share/polkit-1/actions/org.estacaobeta.policy
inst 0644 "$d/polkit/camada-comum/polkit.service.d/10-beta-log.conf" /etc/systemd/system/polkit.service.d/10-beta-log.conf
if [ "$edicao" = escolar ]; then
  inst 0644 "$d/polkit/edicoes/escolar/50-beta-escolar.rules" /etc/polkit-1/rules.d/50-beta-escolar.rules
fi

inst 0600 "$d/usbguard/usbguard-daemon.conf" /etc/usbguard/usbguard-daemon.conf
mkdir -p "$D/etc/usbguard"; install -m 0600 /dev/null "$D/etc/usbguard/rules.conf"
for f in "$d"/usbguard/camada-comum/*.conf "$d/usbguard/edicoes/$edicao"/*.conf; do
  inst 0600 "$f" "/etc/usbguard/rules.d/$(basename "$f")"
done

for f in "$d"/fapolicyd/rules.d/*.rules; do
  inst 0644 "$f" "/etc/fapolicyd/rules.d/$(basename "$f")"
done
if [ -f "$D/etc/fapolicyd/fapolicyd.conf" ]; then
  # troca so as chaves que a Beta define; o resto do arquivo do pacote fica como esta
  while IFS='=' read -r k v; do
    k="$(echo "$k" | tr -d ' ')"; v="$(echo "$v" | sed 's/^ *//')"
    case "$k" in ''|\#*) continue;; esac
    if grep -q "^$k *=" "$D/etc/fapolicyd/fapolicyd.conf"; then
      sed -i "s|^$k *=.*|$k = $v|" "$D/etc/fapolicyd/fapolicyd.conf"
    else
      echo "$k = $v" >> "$D/etc/fapolicyd/fapolicyd.conf"
    fi
  done < "$d/fapolicyd/fapolicyd.conf.parte"
fi

inst 0644 "$d/montagem/systemd/tmp.mount.d/10-beta-noexec.conf" /etc/systemd/system/tmp.mount.d/10-beta-noexec.conf
inst 0644 "$d/montagem/systemd/dev-shm.mount.d/10-beta-noexec.conf" /etc/systemd/system/dev-shm.mount.d/10-beta-noexec.conf
inst 0644 "$d/montagem/systemd/var-tmp.mount" /etc/systemd/system/var-tmp.mount
inst 0644 "$d/montagem/systemd/home.mount" /etc/systemd/system/home.mount
inst 0644 "$d/montagem/systemd/var-home.mount" /etc/systemd/system/var-home.mount

inst 0440 "$d/sudoers.d/10-beta-ti" /etc/sudoers.d/10-beta-ti
echo "politicas instaladas em ${D:-/} (edicao=$edicao)"
