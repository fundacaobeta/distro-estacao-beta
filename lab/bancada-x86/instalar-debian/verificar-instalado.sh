#!/bin/sh
# Verificador da camada comum adaptado a um Debian 13 INSTALADO (nao a uma imagem de conteiner).
# Instalado em /usr/libexec/beta/verificar-instalado por aplicar-beta.sh. Sai com 1 se algo faltar.
# Parte 1: o verificar-camada-comum do repositorio (itens estaticos), sem mudar nenhuma linha dele.
# Parte 2: o que so existe numa maquina em funcionamento: montagens, sysctl e servicos.
falhou=0
ok() { echo "ok   $1"; }
nok() { echo "FALHA $1"; falhou=1; }

if [ -x /usr/libexec/beta/verificar-camada-comum ]; then
  /usr/libexec/beta/verificar-camada-comum || falhou=1
else
  nok verificar-camada-comum-ausente
fi

echo "-- estado em execucao"
opts() { findmnt -no OPTIONS "$1" 2>/dev/null; }
home=$(realpath /home)
case ",$(opts "$home")," in *,noexec,*) ok "home-noexec-montado ($home)";; *) nok "home-noexec-montado ($home)";; esac
case ",$(opts /tmp)," in *,noexec,*) ok tmp-noexec-montado;; *) nok tmp-noexec-montado;; esac
if [ -e /proc/sys/kernel/unprivileged_userns_clone ]; then
  [ "$(cat /proc/sys/kernel/unprivileged_userns_clone)" = 0 ] && ok userns-bloqueado || nok userns-bloqueado
else
  echo "info kernel sem unprivileged_userns_clone (o sysctl da Beta nao tem efeito neste kernel)"
fi
systemctl is-active --quiet fapolicyd && ok fapolicyd-ativo || nok fapolicyd-ativo
if [ ! -d /sys/bus/usb ]; then
  echo "info kernel sem USB (VM sem controladora): o USBGuard nao tem o que vigiar aqui"
elif systemctl is-enabled --quiet usbguard 2>/dev/null; then
  systemctl is-active --quiet usbguard && ok usbguard-ativo || nok usbguard-ativo
else
  echo "info usbguard nao esta habilitado (ligado so apos confirmacao)"
fi
getent group beta-ti >/dev/null && ok grupo-beta-ti || nok grupo-beta-ti
visudo -cf /etc/sudoers.d/10-beta-ti >/dev/null 2>&1 && ok sudoers-beta-valido || nok sudoers-beta-valido
ls /etc/chromium/policies/managed/*.json >/dev/null 2>&1 && ok chromium-politicas || nok chromium-politicas
[ -f /etc/xdg/xfce4/kiosk/kioskrc ] && ok xfce-kiosk || nok xfce-kiosk
exit $falhou
