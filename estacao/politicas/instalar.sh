#!/usr/bin/env bash
# Instala os arquivos de politica da Estacao Beta numa raiz (DESTDIR), por edicao.
# Em producao o agente do tenant faz isto na construcao da imagem. Nos testes, a raiz
# e um diretorio temporario ou o proprio conteiner.
#
# Uso: instalar.sh --edicao lite|comum|escolar|workstation [--destino RAIZ] [--vars arquivo.env]
#                  [--desktop xfce|kde|ambos] [--sem-chromium] [--base debian|fedora]
#                  [--userns bloquear|permitir] [--perfil ID]
# Padroes: destino=/ , desktop=ambos, vars=chromium/exemplo.env, base=lida de DESTINO/etc/os-release
# (Fedora, RHEL e derivados = fedora; o resto = debian). A base escolhe o sysctl de namespace de usuario.
# --userns bloquear (padrao, D25) instala o sysctl. permitir so existe na Workstation com --perfil desenvolvimento (em
# qualquer outro caso e erro, codigo 2): a Workstation desenvolvimento instala o sysctl proprio, a auditoria e /srv/dev.
# --perfil so vale nas edicoes Escolar e Workstation.
# Workstation (spec estacao/edicao-workstation): exige --perfil (por exemplo engenharia-cad). Namespace de usuario, area
# com execucao (/srv/dev) e auditoria so com --perfil desenvolvimento; --userns permitir fora disso e erro. O teto de
# prazo da escrita em USB vem de desktop/workstation/usb/prazo-max-por-perfil.conf.
# --perfil na Escolar (so vale na edicao Escolar, D24 e D33): a Escolar e rotulo de politica mais perfil, sem imagem propria.
# `escola` (aluno, o padrao: falha fechada) recebe as travas de aluno (navegador com lista de sites, polkit sem
# rede propria/disco/desligamento, USBGuard sem armazenamento nem impressora, home em RAM por sessao).
# `escola-professor` e `escola-secretaria` recebem o conjunto da Comum, como o filtro de DNS e a saida de rede.
set -euo pipefail
aqui="$(cd "$(dirname "$0")" && pwd)"
edicao=""; destino="/"; vars="$aqui/chromium/exemplo.env"; desktop="ambos"; chromium=1; base=""; userns="bloquear"; perfil=""; userns_dado=0
while [ $# -gt 0 ]; do
  case "$1" in
    --edicao) edicao="$2"; shift 2;;
    --destino) destino="$2"; shift 2;;
    --vars) vars="$2"; shift 2;;
    --desktop) desktop="$2"; shift 2;;
    --sem-chromium) chromium=0; shift;;
    --base) base="$2"; shift 2;;
    --userns) userns="$2"; userns_dado=1; shift 2;;
    --perfil) perfil="$2"; shift 2;;
    *) echo "argumento desconhecido: $1" >&2; exit 2;;
  esac
done
case "$edicao" in lite|comum|escolar|workstation) ;; *) echo "informe --edicao lite|comum|escolar|workstation" >&2; exit 2;; esac
if [ "$edicao" = workstation ]; then
  case "$perfil" in ''|*[!a-z0-9-]*) echo "a edicao workstation exige --perfil ID (minusculas, digitos e hifen)" >&2; exit 2;; esac
  # Invariante: so o perfil desenvolvimento abre namespaces de usuario (ADR estacao/workstation-excecoes-as-travas).
  if [ "$perfil" = desenvolvimento ]; then
    [ "$userns_dado" = 1 ] || userns="permitir"
  fi
fi
case "$userns" in bloquear|permitir) ;; *) echo "--userns: bloquear|permitir" >&2; exit 2;; esac
# Invariante: --userns permitir so existe na Workstation com o perfil desenvolvimento. Em qualquer outra edicao
# (lite, comum, escolar) ou perfil e erro, mesmo que o perfil seja dado (ADR estacao/workstation-excecoes-as-travas).
if [ "$userns" = permitir ]; then
  [ "$edicao" = workstation ] || { echo "--userns permitir so vale na edicao workstation com --perfil desenvolvimento (edicao: $edicao)" >&2; exit 2; }
  [ "$perfil" = desenvolvimento ] || { echo "--userns permitir so vale na edicao workstation com --perfil desenvolvimento (perfil: ${perfil:-nenhum})" >&2; exit 2; }
fi
case "$perfil" in *[!a-z0-9-]*) echo "perfil invalido: $perfil" >&2; exit 2;; esac
# Rotulo efetivo das travas: professor e secretaria na Escolar saem como a Comum (D24); o resto, como veio.
efetiva="$edicao"
if [ "$edicao" = escolar ]; then
  case "$perfil" in escola-professor|escola-secretaria) efetiva=comum;; esac
fi
D="${destino%/}"
if [ -z "$base" ]; then
  base=debian
  if [ -f "$D/etc/os-release" ] && grep -qiE '^ID(_LIKE)?=.*(fedora|rhel|centos|almalinux|rocky)' "$D/etc/os-release"; then base=fedora; fi
fi
case "$base" in debian|fedora) ;; *) echo "base invalida: $base (debian|fedora)" >&2; exit 2;; esac
# mkdir + install em vez de "install -D": funciona tambem no macOS (BSD) ao testar
inst() { mkdir -p "$(dirname "$D$3")"; install -m "$1" "$2" "$D$3"; }
d="$aqui/desktop"

if [ "$chromium" = 1 ]; then
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  python3 "$aqui/chromium/render.py" --edicao "$efetiva" --vars "$vars" --saida "$tmp"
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
if [ "$efetiva" = escolar ]; then
  inst 0644 "$d/polkit/edicoes/escolar/50-beta-escolar.rules" /etc/polkit-1/rules.d/50-beta-escolar.rules
fi

inst 0600 "$d/usbguard/usbguard-daemon.conf" /etc/usbguard/usbguard-daemon.conf
mkdir -p "$D/etc/usbguard"; install -m 0600 /dev/null "$D/etc/usbguard/rules.conf"
for f in "$d"/usbguard/camada-comum/*.conf "$d/usbguard/edicoes/$efetiva"/*.conf; do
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

# D23: armazenamento USB so leitura. Excecao de escrita: arquivos do tenant em /etc/beta/usb-escrita.d/.
inst 0644 "$d/armazenamento/udev/70-beta-usb-somente-leitura.rules" /etc/udev/rules.d/70-beta-usb-somente-leitura.rules
inst 0755 "$d/armazenamento/libexec/usb-escrita-permitida" /usr/libexec/beta/usb-escrita-permitida
inst 0644 "$d/armazenamento/systemd/beta-usb-escrita-expirar.service" /etc/systemd/system/beta-usb-escrita-expirar.service
inst 0644 "$d/armazenamento/systemd/beta-usb-escrita-expirar.timer" /etc/systemd/system/beta-usb-escrita-expirar.timer
mkdir -p "$D/etc/beta/usb-escrita.d"
# D25: sem namespace de usuario para o usuario comum e /run/user sem execucao.
if [ "$userns" = bloquear ]; then
  inst 0644 "$d/sysctl/50-beta-userns.$base.conf" /etc/sysctl.d/50-beta-userns.conf
elif [ "$edicao" = workstation ]; then
  # Liberado so para o perfil desenvolvimento (checado acima), com auditoria e area de execucao propria.
  inst 0644 "$d/workstation/sysctl/50-beta-userns-desenvolvimento.$base.conf" /etc/sysctl.d/50-beta-userns.conf
  inst 0640 "$d/workstation/audit/50-beta-userns.rules" /etc/audit/rules.d/50-beta-userns.rules
  inst 0644 "$d/workstation/montagem/systemd/srv-dev.mount" /etc/systemd/system/srv-dev.mount
  inst 0644 "$d/workstation/tmpfiles/beta-dev.conf" /etc/tmpfiles.d/beta-dev.conf
  inst 0644 "$d/workstation/profile.d/beta-dev.sh" /etc/profile.d/beta-dev.sh
  inst 0644 "$d/workstation/fapolicyd/rules.d/30-beta-workstation-dev.rules" /etc/fapolicyd/rules.d/30-beta-workstation-dev.rules
fi
if [ "$edicao" = workstation ]; then
  # Teto de prazo da excecao de escrita em USB, por perfil (lido por usb-escrita-permitida)
  dias="$(awk -v p="$perfil" '$1 == p { print $2; exit } $1 == "padrao" { d = $2 } END { if (d != "") print d }' "$d/workstation/usb/prazo-max-por-perfil.conf" | head -n 1)"
  case "$dias" in ''|*[!0-9]*) echo "prazo de USB invalido para o perfil $perfil" >&2; exit 1;; esac
  mkdir -p "$D/etc/beta" "$D/etc/estacao-beta"
  printf '%s\n' "$dias" > "$D/etc/beta/usb-escrita-prazo-max"; chmod 0644 "$D/etc/beta/usb-escrita-prazo-max"
  printf '%s\n' "$perfil" > "$D/etc/estacao-beta/perfil"; chmod 0644 "$D/etc/estacao-beta/perfil"
fi
inst 0644 "$d/run-user/10-beta-noexec.conf" /etc/systemd/system/user-runtime-dir@.service.d/10-beta-noexec.conf

# Sessao descartavel do aluno (R5): home em tmpfs por sessao. So na Escolar com travas de aluno.
if [ "$efetiva" = escolar ]; then
  inst 0755 "$d/sessao-descartavel/libexec/aluno-home" /usr/libexec/beta/aluno-home
  inst 0644 "$d/sessao-descartavel/systemd/user-runtime-dir@.service.d/20-beta-aluno-home.conf" /etc/systemd/system/user-runtime-dir@.service.d/20-beta-aluno-home.conf
  inst 0644 "$d/sessao-descartavel/systemd/logind.conf.d/50-beta-sessao-aluno.conf" /etc/systemd/logind.conf.d/50-beta-sessao-aluno.conf
  inst 0644 "$d/sessao-descartavel/sysusers/beta-aluno.conf" /usr/lib/sysusers.d/beta-aluno.conf
fi

inst 0440 "$d/sudoers.d/10-beta-ti" /etc/sudoers.d/10-beta-ti
echo "politicas instaladas em ${D:-/} (edicao=$edicao${perfil:+, perfil=$perfil}, travas=$efetiva)"
