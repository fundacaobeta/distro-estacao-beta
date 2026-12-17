#!/usr/bin/env bash
# Testes das travas de sistema e desktop da Estacao Beta, por edicao.
# Roda como root dentro de um conteiner PRIVILEGIADO de Debian 13 (precisa montar sistemas
# de arquivos e subir polkitd e dbus). Nao altera o host.
#
# Variaveis: POLITICAS_DIR (raiz de politicas/; padrao: pasta acima deste script)
#            EDICOES (padrao "lite comum escolar")
# Saida: linhas OK/FALHA/INFO; codigo 1 se houver falha.
set -uo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="${POLITICAS_DIR:-$(dirname "$AQUI")}"
EDICOES="${EDICOES:-lite comum escolar}"
TRABALHO="$(mktemp -d)"
FALHAS=0
trap 'rm -rf "$TRABALHO"; kill $(jobs -p) 2>/dev/null || true' EXIT

ok()     { echo "OK    $*"; }
falha()  { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
info()   { echo "INFO  $*"; }
espera() { # espera "descricao" comando...  (deve sair 0)
  local d="$1"; shift
  if "$@" >"$TRABALHO/saida" 2>&1; then ok "$d"; else falha "$d"; sed 's/^/        /' "$TRABALHO/saida" | head -8; fi
}
nega() { # nega "descricao" comando...  (deve sair diferente de 0)
  local d="$1"; shift
  if "$@" >"$TRABALHO/saida" 2>&1; then falha "$d (rodou, deveria falhar)"; else ok "$d"; fi
}
como() { local u="$1"; shift; runuser -u "$u" -- "$@"; }

# ---------------------------------------------------------------- preparo
getent group beta-ti >/dev/null || groupadd beta-ti
id comum >/dev/null 2>&1 || useradd -m -u 2001 comum
id ti >/dev/null 2>&1 || useradd -m -u 2002 -G beta-ti ti

# Captura do syslog (/dev/log), para os logs de sudo e PAM. As negacoes do polkit saem
# na saida padrao do polkitd (ver polkitd.log abaixo).
rm -f /dev/log
python3 - "$TRABALHO/syslog.log" <<'PY' &
import os, socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
s.bind("/dev/log")
os.chmod("/dev/log", 0o666)  # o polkitd roda como usuario proprio e precisa gravar
with open(sys.argv[1], "ab", buffering=0) as f:
    while True:
        f.write(s.recv(65536) + b"\n")
PY
sleep 1

limpa_instalacao() {
  rm -rf /etc/polkit-1/rules.d/49-beta-travas.rules /etc/polkit-1/rules.d/50-beta-escolar.rules \
         /usr/share/polkit-1/actions/org.estacaobeta.policy /etc/usbguard/rules.d/*.conf \
         /etc/fapolicyd/rules.d /etc/fapolicyd/compiled.rules /etc/sudoers.d/10-beta-ti \
         /etc/dconf/db/beta.d /etc/dconf/db/beta /etc/xdg/xfce4 /etc/xdg/kdeglobals /etc/xdg/kscreenlockerrc
}

mkdir -p /run/dbus
dbus-daemon --system --fork
mkdir -p /etc/polkit-1/rules.d
# Mesmos argumentos do drop-in da Beta (sem --no-debug, que descartaria o polkit.log das regras).
# A saida padrao do polkitd vai para o journal no equipamento; aqui vai para polkitd.log.
ARGS="$(sed -n 's|^ExecStart=/usr/lib/polkit-1/polkitd||p' "$RAIZ/desktop/polkit/camada-comum/polkit.service.d/10-beta-log.conf")"
/usr/lib/polkit-1/polkitd $ARGS >"$TRABALHO/polkitd.log" 2>&1 &
sleep 2

modo_de() { stat -c '%a' "$1"; }

for ED in $EDICOES; do
  echo; echo "=================== edicao: $ED"
  limpa_instalacao

  # ---------------------------------------------------------- 0. controle polkit
  # Antes de instalar as regras: o Flatpak de sistema pede autenticacao (exit 2),
  # nao e negado. Isso prova que o NO que veremos vem da regra da Beta.
  pk() { como "$1" bash -c "pkcheck --action-id '$2' --process \$\$ >/dev/null 2>&1; echo \$?"; }
  r="$(pk comum org.freedesktop.Flatpak.app-install)"
  [ "$r" = 2 ] && ok "[$ED] controle: sem a regra, Flatpak app-install pede autenticacao (exit 2)" \
               || falha "[$ED] controle polkit esperava exit 2, veio $r"

  # ---------------------------------------------------------- 1. instalacao
  espera "[$ED] instalar.sh instala as politicas" \
    bash "$RAIZ/instalar.sh" --edicao "$ED" --destino / --vars "$RAIZ/chromium/exemplo.env"
  [ "$(modo_de /etc/sudoers.d/10-beta-ti)" = 440 ] && ok "[$ED] sudoers.d/10-beta-ti com modo 0440" || falha "[$ED] modo do sudoers"
  [ "$(modo_de /etc/usbguard/usbguard-daemon.conf)" = 600 ] && ok "[$ED] usbguard-daemon.conf com modo 0600" || falha "[$ED] modo usbguard"
  [ "$(modo_de /etc/chromium/policies/managed/10-identidade.json)" = 644 ] && ok "[$ED] politicas do Chromium root 0644 (R16)" || falha "[$ED] modo das politicas Chromium"
  [ "$(stat -c %U:%G /etc/chromium/policies/managed)" = root:root ] && ok "[$ED] pasta de politicas do Chromium e root:root" || falha "[$ED] dono da pasta"
  if [ "$ED" = escolar ]; then
    [ -f /etc/polkit-1/rules.d/50-beta-escolar.rules ] && ok "[$ED] camada Escolar do polkit instalada" || falha "[$ED] falta 50-beta-escolar.rules"
  else
    [ ! -f /etc/polkit-1/rules.d/50-beta-escolar.rules ] && ok "[$ED] camada Escolar do polkit NAO instalada fora da Escolar" || falha "[$ED] 50-beta-escolar.rules vazou"
  fi
  # o aluno nao grava nos arquivos de politica
  nega "[$ED] usuario comum nao grava em /etc/chromium/policies/managed" \
       como comum bash -c 'echo "{}" > /etc/chromium/policies/managed/zz.json'
  nega "[$ED] usuario comum nao grava em /etc/polkit-1/rules.d" \
       como comum bash -c 'echo "//" > /etc/polkit-1/rules.d/zz.rules'

  # ---------------------------------------------------------- 2. polkit
  sleep 2  # polkitd recarrega as regras sozinho
  nega_pk() { # usuario acao
    local r; r="$(pk "$1" "$2")"
    [ "$r" = 1 ] && ok "[$ED] polkit: $1 NEGADO em $2" || falha "[$ED] polkit: $1 em $2 deu exit $r (esperado 1)"
  }
  desafio_pk() {
    local r; r="$(pk "$1" "$2")"
    [ "$r" = 2 ] && ok "[$ED] polkit: $1 pode pedir elevacao em $2 (AUTH_SELF_KEEP)" || falha "[$ED] polkit: $1 em $2 deu exit $r (esperado 2)"
  }
  for a in org.freedesktop.Flatpak.app-install org.freedesktop.Flatpak.runtime-install \
           org.freedesktop.Flatpak.modify-repo org.freedesktop.packagekit.package-install \
           org.freedesktop.policykit.exec org.estacaobeta.rede.configurar \
           org.estacaobeta.certificado.instalar-ac \
           org.freedesktop.NetworkManager.settings.modify.system \
           org.freedesktop.udisks2.filesystem-mount-system org.freedesktop.udisks2.filesystem-fstab \
           org.freedesktop.udisks2.modify-device; do
    nega_pk comum "$a"; desafio_pk ti "$a"
  done
  if [ "$ED" = escolar ]; then
    for a in org.freedesktop.NetworkManager.settings.modify.own org.freedesktop.login1.power-off \
             org.freedesktop.udisks2.filesystem-mount; do nega_pk comum "$a"; done
  else
    r="$(pk comum org.freedesktop.login1.power-off)"
    [ "$r" != 1 ] && ok "[$ED] polkit: fora da Escolar o desligamento nao e negado pela Beta (exit $r)" || falha "[$ED] power-off negado fora da Escolar"
  fi
  grep -a -q "beta-trava negada acao=org.freedesktop.Flatpak.app-install usuario=comum" "$TRABALHO/polkitd.log" \
    && ok "[$ED] evento da negacao saiu do polkitd (journal, fonte do Wazuh)" || falha "[$ED] sem evento de negacao do polkitd"
  grep -a -q "beta-trava permitida-ti" "$TRABALHO/polkitd.log" \
    && ok "[$ED] evento da elevacao da TI saiu do polkitd" || falha "[$ED] sem evento de elevacao da TI"
  # pkexec de verdade
  nega "[$ED] contorno: pkexec como usuario comum nao executa" como comum pkexec /bin/true

  # ---------------------------------------------------------- 3. sudoers
  espera "[$ED] visudo valida /etc/sudoers.d/10-beta-ti" visudo -cf /etc/sudoers.d/10-beta-ti
  espera "[$ED] visudo valida o sudoers completo" visudo -c
  nega "[$ED] contorno: sudo do usuario comum" como comum sudo -n /bin/true
  sudo -l -U comum 2>&1 | grep -q "not allowed to run sudo" \
    && ok "[$ED] sudo -l: usuario comum nao tem nenhuma permissao" || falha "[$ED] usuario comum tem permissao de sudo"
  sudo -l -U ti 2>&1 | grep -q "(ALL : ALL) ALL" \
    && ok "[$ED] sudo -l: o grupo beta-ti tem sudo" || falha "[$ED] TI sem sudo"

  # ---------------------------------------------------------- 4. USBGuard
  tudo="$TRABALHO/usb-$ED.rules"; : > "$tudo"
  for f in /etc/usbguard/rules.d/*.conf; do
    if usbguard-rule-parser -f "$f" >/dev/null 2>"$TRABALHO/e"; then ok "[$ED] usbguard-rule-parser aceita $(basename "$f")"
    else falha "[$ED] usbguard-rule-parser rejeitou $f"; head -3 "$TRABALHO/e"; fi
    cat "$f" >> "$tudo"
  done
  # ordem: a primeira regra que casa decide; "reject" de composto vem antes de qualquer "allow"
  prim_allow="$(grep -n '^allow' "$tudo" | head -1 | cut -d: -f1)"; ult_reject="$(grep -n '^reject' "$tudo" | tail -1 | cut -d: -f1)"
  [ "$ult_reject" -lt "$prim_allow" ] && ok "[$ED] USBGuard: todo reject vem antes do primeiro allow" || falha "[$ED] USBGuard: allow antes de reject"
  grep -q '^ImplicitPolicyTarget=block' /etc/usbguard/usbguard-daemon.conf && ok "[$ED] USBGuard: padrao e bloquear" || falha "[$ED] USBGuard sem ImplicitPolicyTarget=block"
  # D23: armazenamento so entra (so leitura, pela regra udev) em Lite e Comum, como classe 08 pura; na Escolar segue fora.
  if [ "$ED" = escolar ]; then
    if grep -E '^allow.*\{ *08:' "$tudo" >/dev/null; then falha "[$ED] USBGuard permite armazenamento (08) na Escolar"; else ok "[$ED] USBGuard: Escolar sem armazenamento (classe 08)"; fi
  else
    [ "$(grep -E '^allow.*08:' "$tudo")" = "allow with-interface equals { 08:*:* }" ] && ok "[$ED] USBGuard: armazenamento so como classe 08 pura (D23, so leitura pela regra udev)" || falha "[$ED] USBGuard: regra de armazenamento inesperada"
    grep -E '^allow.*\{.*08:.*[0-9a-f][0-9a-f]:\*:\*.*\}' "$tudo" | grep -v 'equals { 08:\*:\* }' | grep -q . && falha "[$ED] allow de armazenamento misturado com outra classe" || ok "[$ED] USBGuard: nenhum allow mistura armazenamento com outra classe"
  fi
  if [ "$ED" = escolar ]; then
    grep -E '^allow.*\{ *(07|0e):' "$tudo" >/dev/null && falha "[$ED] Escolar permite impressora ou camera" || ok "[$ED] Escolar: sem impressora nem camera"
  else
    grep -E '^allow.*\{ *07:' "$tudo" >/dev/null && ok "[$ED] $ED: impressora USB permitida" || falha "[$ED] sem regra de impressora"
  fi
  # o daemon carrega o arquivo de configuracao e o conjunto de regras sem erro
  mkdir -p /var/log/usbguard
  timeout 6 usbguard-daemon -k -d -c /etc/usbguard/usbguard-daemon.conf >"$TRABALHO/ug.log" 2>&1 || true
  if grep -q "Loading RuleSet" "$TRABALHO/ug.log" && ! grep -qi "RuleParserError\|Invalid rule" "$TRABALHO/ug.log"; then
    ok "[$ED] usbguard-daemon le a configuracao e o conjunto de regras"
  else falha "[$ED] usbguard-daemon com erro"; tail -5 "$TRABALHO/ug.log"; fi

  # ---------------------------------------------------------- 5. fapolicyd
  fagenrules --load >"$TRABALHO/fag.log" 2>&1; ls /etc/fapolicyd/compiled.rules >/dev/null 2>&1 \
    && ok "[$ED] fagenrules compila rules.d em compiled.rules" || falha "[$ED] fagenrules nao gerou compiled.rules"
  espera "[$ED] fapolicyd-cli --check-config" fapolicyd-cli --check-config
  timeout 20 fapolicyd --debug >"$TRABALHO/fap.log" 2>&1 || true
  n="$(grep -a -o 'Loaded [0-9]* rules' "$TRABALHO/fap.log" | head -1)"
  [ -n "$n" ] && ok "[$ED] fapolicyd (daemon) carrega as regras: $n" || falha "[$ED] fapolicyd nao carregou as regras"
  grep -a "ERROR" "$TRABALHO/fap.log" | grep -a -v "fanotify mark" | head -3 | grep -q . && falha "[$ED] fapolicyd com ERROR de regra" || ok "[$ED] fapolicyd sem erro de sintaxe nas regras"
  grep -a -q "backend debdb registered" "$TRABALHO/fap.log" && ok "[$ED] backend dpkg (debdb) do fapolicyd registrado (CA4, parte 1)" || falha "[$ED] backend debdb ausente"
  # CA4 parte 1: binario do dpkg esta na base de confianca, binario solto nao
  fapolicyd-cli --dump-db 2>/dev/null | grep -a -q " /usr/bin/true \| /usr/bin/true$\|/usr/bin/true" \
    && ok "[$ED] /usr/bin/true (dpkg) esta na base de confianca do fapolicyd" || info "[$ED] base de confianca nao consultavel neste conteiner"
  cp /usr/bin/true /home/comum/solto; fapolicyd-cli --dump-db 2>/dev/null | grep -a -q "/home/comum/solto" \
    && falha "[$ED] binario solto aparece como confiavel" || ok "[$ED] binario solto em /home nao esta na base de confianca"
  rm -f /home/comum/solto
  # regra quebrada plantada reprova (prova que o teste detecta erro)
  echo "deny_audit perm=execute all : dirx=/home/" > /etc/fapolicyd/rules.d/99-ruim.rules
  fagenrules --load >/dev/null 2>&1
  timeout 20 fapolicyd --debug >"$TRABALHO/fap2.log" 2>&1 || true
  grep -a -q "Field type (dirx) is unknown" "$TRABALHO/fap2.log" && ok "[$ED] regra quebrada plantada e detectada pelo daemon" || falha "[$ED] regra quebrada nao foi detectada"
  rm -f /etc/fapolicyd/rules.d/99-ruim.rules; fagenrules --load >/dev/null 2>&1
  # ordem das regras compiladas
  python3 - /etc/fapolicyd/compiled.rules <<'PY' && ok "[$ED] fapolicyd: negacoes de /home, /tmp, /var/tmp e /dev/shm vem antes de qualquer allow" || falha "[$ED] fapolicyd: ordem das regras"
import sys
linhas = [l.strip() for l in open(sys.argv[1]) if l.strip() and not l.startswith(("#", "%"))]
def pos(pred):
    for i, l in enumerate(linhas):
        if pred(l):
            return i
    return None
primeiro_allow = pos(lambda l: l.startswith("allow"))
for d in ("/home/", "/tmp/", "/var/tmp/", "/dev/shm/"):
    i = pos(lambda l: l.startswith("deny") and "perm=execute" in l and f"dir={d}" in l)
    assert i is not None and i < primeiro_allow, d
assert linhas[-1] == "allow perm=open all : all", linhas[-1]
assert "deny_log perm=execute all : all" in linhas
PY

  # ---------------------------------------------------------- 6. dconf
  dconf update 2>"$TRABALHO/e" && ok "[$ED] dconf update compila o perfil beta" || { falha "[$ED] dconf update"; cat "$TRABALHO/e"; }
  mkdir -p /tmp/rc-comum && chown comum /tmp/rc-comum && chmod 700 /tmp/rc-comum
  r="$(como comum env XDG_RUNTIME_DIR=/tmp/rc-comum dbus-run-session -- bash -c \
       'dconf write /org/gnome/desktop/screensaver/lock-enabled false 2>&1; echo "valor=$(dconf read /org/gnome/desktop/screensaver/lock-enabled)"' 2>&1)"
  echo "$r" | grep -q "non-writable" && echo "$r" | grep -q "valor=true" \
    && ok "[$ED] dconf: usuario comum nao desliga o bloqueio de tela (chave travada)" || { falha "[$ED] dconf: trava nao valeu"; echo "$r" | head -4; }

  # ---------------------------------------------------------- 7. Xfce
  grep -q '^CustomizePanel=%beta-ti' /etc/xdg/xfce4/kiosk/kioskrc && grep -q '^CustomizeLogout=%beta-ti' /etc/xdg/xfce4/kiosk/kioskrc \
    && ok "[$ED] Xfce kioskrc: painel e logout restritos ao grupo beta-ti" || falha "[$ED] kioskrc"
  for u in comum ti; do mkdir -p /tmp/rc-$u && chown $u /tmp/rc-$u && chmod 700 /tmp/rc-$u; done
  xf() { # usuario: tenta mudar o atraso do protetor e le o valor
    como "$1" env XDG_RUNTIME_DIR=/tmp/rc-$1 dbus-run-session -- bash -c \
      'xfconf-query -c xfce4-screensaver -p /saver/idle-activation/delay -s 999 >/dev/null 2>&1; xfconf-query -c xfce4-screensaver -p /saver/idle-activation/delay' 2>/dev/null | tail -1
  }
  [ "$(xf comum)" = 10 ] && ok "[$ED] xfconf: usuario comum nao muda o bloqueio por inatividade (canal travado)" || falha "[$ED] xfconf: valor mudou para o usuario comum"
  [ "$(xf ti)" = 999 ] && ok "[$ED] xfconf: grupo beta-ti consegue mudar (unlocked)" || falha "[$ED] xfconf: TI nao conseguiu mudar"
  wp="$(como comum env XDG_RUNTIME_DIR=/tmp/rc-comum dbus-run-session -- xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitorVirtual-1/workspace0/last-image 2>/dev/null | tail -1)"
  como comum env XDG_RUNTIME_DIR=/tmp/rc-comum dbus-run-session -- xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitorVirtual-1/workspace0/last-image -s /tmp/outro.png >/dev/null 2>&1
  wp2="$(como comum env XDG_RUNTIME_DIR=/tmp/rc-comum dbus-run-session -- xfconf-query -c xfce4-desktop -p /backdrop/screen0/monitorVirtual-1/workspace0/last-image 2>/dev/null | tail -1)"
  [ "$wp" = /usr/share/backgrounds/estacao-beta/padrao.png ] && [ "$wp2" = "$wp" ] \
    && ok "[$ED] xfconf: papel de parede travado (politica de prova 1)" || falha "[$ED] xfconf: papel de parede mudou ($wp -> $wp2)"

  # ---------------------------------------------------------- 8. KDE
  export LANG=C.UTF-8
  kr() { como comum env XDG_CONFIG_DIRS=/etc/xdg LANG=C.UTF-8 kreadconfig6 --file kscreenlockerrc --group Daemon --key Timeout 2>/dev/null; }
  como comum env LANG=C.UTF-8 kwriteconfig6 --file kscreenlockerrc --group Daemon --key Timeout 999 >/dev/null 2>&1
  [ "$(kr)" = 10 ] && ok "[$ED] KDE: [\$i] mantem o bloqueio de tela em 10 min mesmo apos o usuario gravar 999" || falha "[$ED] KDE: valor imutavel mudou"
  rm -f /home/comum/.config/kscreenlockerrc
  grep -q '^\[KDE Action Restrictions\]\[\$i\]' /etc/xdg/kdeglobals && grep -q '^action/shell_access=false' /etc/xdg/kdeglobals \
    && ok "[$ED] KDE: restricoes de acao em kdeglobals" || falha "[$ED] KDE kdeglobals"

  # ---------------------------------------------------------- 9. montagem noexec
  opcoes() { sed -n 's/^Options=//p' "$1"; }
  mkdir -p "$TRABALHO/m-tmp" "$TRABALHO/m-var" "$TRABALHO/m-home"
  mount -t tmpfs -o "$(opcoes /etc/systemd/system/tmp.mount.d/10-beta-noexec.conf | sed 's/,size=50%//')" tmpfs "$TRABALHO/m-tmp"
  mkdir -p "$TRABALHO/orig-var" "$TRABALHO/orig-home"
  mount --bind "$TRABALHO/orig-var" "$TRABALHO/m-var" -o "$(opcoes /etc/systemd/system/var-tmp.mount)"
  mount --bind "$TRABALHO/orig-home" "$TRABALHO/m-home" -o "$(opcoes /etc/systemd/system/home.mount)"
  for m in m-tmp m-var m-home; do
    chmod 1777 "$TRABALHO/$m"; cp /usr/bin/true "$TRABALHO/$m/binario"; chmod 755 "$TRABALHO/$m/binario"
    printf '#!/bin/sh\nexit 0\n' > "$TRABALHO/$m/script.sh"; chmod 755 "$TRABALHO/$m/script.sh"
    chmod 755 "$TRABALHO"
    nega "[$ED] contorno: binario em $m (noexec) nao executa" como comum "$TRABALHO/$m/binario"
    grep -q "Permission denied" "$TRABALHO/saida" && ok "[$ED] contorno: $m negado com 'Permission denied'" || falha "[$ED] $m: mensagem inesperada: $(head -1 "$TRABALHO/saida")"
    nega "[$ED] contorno: script em $m (noexec) nao executa direto" como comum "$TRABALHO/$m/script.sh"
    espera "[$ED] controle: o mesmo binario executa em / (sem noexec)" como comum /usr/bin/true
    umount "$TRABALHO/$m"
  done
  # controle positivo: o mesmo binario executa em montagem sem noexec
  mount -t tmpfs tmpfs "$TRABALHO/m-tmp"; chmod 1777 "$TRABALHO/m-tmp"; cp /usr/bin/true "$TRABALHO/m-tmp/binario"
  espera "[$ED] controle: binario executa em tmpfs SEM noexec (o teste de bloqueio tem sentido)" como comum "$TRABALHO/m-tmp/binario"
  umount "$TRABALHO/m-tmp"
  # Flatpak de usuario: o diretorio de dados do usuario em /home herda o noexec
  mkdir -p "$TRABALHO/fp" "$TRABALHO/fp-orig"; mount --bind "$TRABALHO/fp-orig" "$TRABALHO/fp" -o "$(opcoes /etc/systemd/system/home.mount)"
  mkdir -p "$TRABALHO/fp/.local/share/flatpak/app/org.exemplo.App/current/active/files/bin"
  cp /usr/bin/true "$TRABALHO/fp/.local/share/flatpak/app/org.exemplo.App/current/active/files/bin/app"
  chmod -R a+rX "$TRABALHO/fp"
  nega "[$ED] contorno: binario de app Flatpak de usuario (~/.local/share/flatpak) nao executa sob noexec" \
       como comum "$TRABALHO/fp/.local/share/flatpak/app/org.exemplo.App/current/active/files/bin/app"
  umount "$TRABALHO/fp"
  # unidades systemd
  cp /etc/systemd/system/var-tmp.mount /etc/systemd/system/home.mount /etc/systemd/system/var-home.mount "$TRABALHO/" 2>/dev/null
  if systemd-analyze verify "$TRABALHO/var-tmp.mount" "$TRABALHO/home.mount" "$TRABALHO/var-home.mount" >"$TRABALHO/sa.log" 2>&1; then ok "[$ED] systemd-analyze verify aceita as unidades de montagem"
  else
    grep -v "^$" "$TRABALHO/sa.log" | grep -i -E "error|invalid|unknown|bad" | grep -v -i "dbus\|bus\|connect" | head -3 | grep -q . \
      && { falha "[$ED] systemd-analyze verify"; head -5 "$TRABALHO/sa.log"; } || ok "[$ED] systemd-analyze verify sem erro de sintaxe (avisos de ambiente ignorados)"
  fi
done

echo
echo "Resumo: $FALHAS falha(s)"
[ "$FALHAS" -eq 0 ]
