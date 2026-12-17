#!/usr/bin/env bash
# Aplica a camada comum e as politicas da Estacao Beta num Debian 13 recem-instalado (Xfce).
# Roda como root, DEPOIS do instalador oficial do Debian. Nao toca em disco, particao nem
# carregador de boot. Guia: lab/bancada-x86/GUIA-DANILO-8GB.md, secao 5.
#
# Uso:
#   sudo bash aplicar-beta.sh --edicao lite|comum|escolar [opcoes]      aplica (primeira rodada)
#   sudo bash aplicar-beta.sh --so-verificar                            so roda o verificador
#   sudo bash aplicar-beta.sh --endurecer-fapolicyd                     passa o fapolicyd para o modo que NEGA
#   sudo bash aplicar-beta.sh --desfazer                                volta ao estado anterior
# Opcoes de aplicar:
#   --usuario-ti NOME        usuario da TI a criar (padrao: ti-beta), no grupo beta-ti
#   --senha-ti-stdin         le a senha da TI da entrada padrao (uso em teste; no uso normal o passwd pergunta)
#   --remover-sudo USUARIO   tira USUARIO do grupo sudo (so depois de a TI entrar; pede confirmacao)
#   --sem-usbguard           instala a regra mas nao liga o USBGuard
#   --assumir-sim            responde "sim" a todas as confirmacoes (SO para teste em VM descartavel)
#   --minutos-usbguard N     minutos ate o USBGuard ser desligado sozinho se ninguem confirmar (padrao 10)
#
# O que fica registrado, em /var/lib/beta-instalacao/: registro.log (o que mudou, com data),
# criados.lst (arquivos e pastas novos), backup/ (copia dos arquivos que existiam e foram trocados),
# pacotes.lst, unidades.lst, usuarios.lst, grupos-sudo.lst e sysctl.lst.
set -euo pipefail

AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/../../.." && pwd)"
POL="$RAIZ/estacao/politicas"
COMUM="$RAIZ/estacao/imagens/comum/rootfs"
EST=/var/lib/beta-instalacao
REG="$EST/registro.log"

edicao=""; usuario_ti="ti-beta"; senha_stdin=0; remover_sudo=""; usbguard=1; assumir=0; minutos=10
modo=aplicar
while [ $# -gt 0 ]; do
  case "$1" in
    --edicao) edicao="${2:-}"; shift 2;;
    --usuario-ti) usuario_ti="${2:-}"; shift 2;;
    --senha-ti-stdin) senha_stdin=1; shift;;
    --remover-sudo) remover_sudo="${2:-}"; shift 2;;
    --sem-usbguard) usbguard=0; shift;;
    --assumir-sim) assumir=1; shift;;
    --minutos-usbguard) minutos="${2:-}"; shift 2;;
    --so-verificar) modo=verificar; shift;;
    --endurecer-fapolicyd) modo=endurecer; shift;;
    --desfazer) modo=desfazer; shift;;
    -h|--help) sed -n '2,25p' "$0"; exit 0;;
    *) echo "argumento desconhecido: $1" >&2; exit 2;;
  esac
done

die() { echo "ERRO: $*" >&2; exit 1; }
say() { echo "== $*"; }
log() { mkdir -p "$EST"; printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >> "$REG"; }
[ "$(id -u)" = 0 ] || die "rode como root (sudo bash $0 ...)"

# Nome de usuario/grupo seguro antes de ir a qualquer comando.
nome_ok() { case "$1" in ''|[!a-z_]*|*[!a-z0-9_-]*) return 1;; esac; [ "${#1}" -le 32 ]; }

# Confirmacao: exige digitar "sim". Sem terminal e sem --assumir-sim, recusa.
confirmar() {
  printf '\n!! %s\n' "$1"
  if [ "$assumir" = 1 ]; then log "confirmacao assumida (--assumir-sim): $1"; echo "   (assumido: sim)"; return 0; fi
  [ -t 0 ] || { echo "   sem terminal para confirmar; abortando esta etapa." >&2; return 1; }
  printf '   Digite "sim" para continuar: '
  read -r r || return 1
  if [ "$r" = sim ]; then log "confirmado pela pessoa: $1"; return 0; fi
  log "recusado pela pessoa: $1"; return 1
}

# ---------- registro de arquivos ----------
em_lista() { [ -f "$1" ] && grep -Fxq -- "$2" "$1"; }
anota() { mkdir -p "$EST"; em_lista "$EST/$1" "$2" || printf '%s\n' "$2" >> "$EST/$1"; }

# Copia ORIGEM (arquivo) para DESTINO absoluto, guardando o que havia antes.
instala_arquivo() {
  local origem="$1" destino="$2" modo_arq="$3" pai
  pai="$(dirname "$destino")"
  registra_pastas "$pai"
  if em_lista "$EST/criados.lst" "$destino"; then :
  elif [ -e "$destino" ] || [ -L "$destino" ]; then
    if [ ! -e "$EST/backup$destino" ] && [ ! -L "$EST/backup$destino" ]; then
      mkdir -p "$(dirname "$EST/backup$destino")"
      cp -a "$destino" "$EST/backup$destino"
      log "backup de $destino"
    fi
  else
    anota criados.lst "$destino"
  fi
  install -m "$modo_arq" "$origem" "$destino"
}
# Registra, de fora para dentro, as pastas que ainda nao existem.
registra_pastas() {
  local p="$1" falta=""
  while [ ! -d "$p" ] && [ "$p" != / ]; do falta="$p $falta"; p="$(dirname "$p")"; done
  for p in $falta; do mkdir -p "$p"; anota criados.lst "$p/"; done
}

habilita() { # unidade
  local u="$1"
  if ! systemctl is-enabled --quiet "$u" 2>/dev/null; then anota unidades.lst "$u"; fi
  systemctl enable "$u" >/dev/null 2>&1 || echo "aviso: nao consegui habilitar $u" >&2
  log "unidade habilitada: $u"
}

# ---------- verificacao ----------
verificar() {
  [ -x /usr/libexec/beta/verificar-instalado ] || die "verificador nao instalado; rode a aplicacao primeiro"
  /usr/libexec/beta/verificar-instalado
}

# ---------- fapolicyd ----------
conf_fapolicyd=/etc/fapolicyd/fapolicyd.conf
if [ "$modo" = endurecer ]; then
  [ -f "$conf_fapolicyd" ] || die "fapolicyd nao instalado"
  say "Negacoes que o fapolicyd registraria nos ultimos 7 dias (modo permissivo):"
  n=$(journalctl -u fapolicyd --since '-7d' --no-pager 2>/dev/null | grep -c 'dec=deny' || true)
  echo "   $n linhas dec=deny. Leia-as com: journalctl -u fapolicyd | grep dec=deny"
  confirmar "Passar o fapolicyd para o modo que NEGA (permissive = 0). Programa legitimo fora da lista da Beta deixa de abrir. Para voltar: edite $conf_fapolicyd (permissive = 1) e reinicie o servico, ou use --desfazer." || die "cancelado"
  sed -i 's/^permissive *=.*/permissive = 0/' "$conf_fapolicyd"
  systemctl restart fapolicyd
  log "fapolicyd em modo que nega (permissive = 0)"
  echo "fapolicyd agora NEGA. O verificador vai reclamar de fapolicyd-permissivo: e esperado."
  exit 0
fi

if [ "$modo" = verificar ]; then verificar; exit $?; fi

# ---------- desfazer ----------
if [ "$modo" = desfazer ]; then
  [ -f "$EST/registro.log" ] || die "nada registrado em $EST; nada a desfazer"
  say "Vai desfazer o que $EST registra:"
  echo "   arquivos/pastas novos: $(wc -l < "$EST/criados.lst" 2>/dev/null || echo 0)"
  echo "   arquivos restaurados do backup: $(cd "$EST/backup" 2>/dev/null && find . -type f -o -type l | wc -l || echo 0)"
  echo "   pacotes instalados por esta ferramenta: $(tr '\n' ' ' < "$EST/pacotes.lst" 2>/dev/null)"
  echo "   usuarios criados: $(tr '\n' ' ' < "$EST/usuarios.lst" 2>/dev/null) (a pasta pessoal fica; so a conta sai)"
  confirmar "Desfazer a aplicacao da Beta. A conta da TI sai e o sudo antigo volta. Dados de /home ficam." || die "cancelado"
  # 1. servicos e unidades
  systemctl stop beta-usbguard-reverter.timer >/dev/null 2>&1 || true
  for u in usbguard fapolicyd beta-noexec-home.service; do systemctl disable --now "$u" >/dev/null 2>&1 || true; done
  if [ -f "$EST/unidades.lst" ]; then
    while IFS= read -r u; do [ -n "$u" ] && { systemctl disable --now "$u" >/dev/null 2>&1 || systemctl disable "$u" >/dev/null 2>&1 || true; }; done < "$EST/unidades.lst"
  fi
  # a regra noexec de /home e /tmp e remontada abaixo, depois de remover os arquivos
  # 2. arquivos novos (arquivos primeiro, pastas depois, mais fundas antes)
  if [ -f "$EST/criados.lst" ]; then
    grep -v '/$' "$EST/criados.lst" | while IFS= read -r f; do [ -n "$f" ] && rm -f -- "$f"; done
    grep '/$' "$EST/criados.lst" | awk '{print length, $0}' | sort -rn | cut -d' ' -f2- | while IFS= read -r d; do
      rmdir -- "${d%/}" 2>/dev/null || true
    done
  fi
  # 3. arquivos trocados voltam do backup
  if [ -d "$EST/backup" ]; then
    (cd "$EST/backup" && find . \( -type f -o -type l \) | sed 's|^\.||') | while IFS= read -r f; do
      mkdir -p "$(dirname "$f")"; cp -a "$EST/backup$f" "$f"; log "restaurado $f"
    done
  fi
  # 4. sysctl
  if [ -f "$EST/sysctl.lst" ]; then
    while IFS='=' read -r k v; do [ -n "$k" ] && sysctl -w "$k=$v" >/dev/null 2>&1 || true; done < "$EST/sysctl.lst"
  fi
  # 5. grupos sudo devolvidos
  if [ -f "$EST/grupos-sudo.lst" ]; then
    while IFS= read -r u; do [ -n "$u" ] && id "$u" >/dev/null 2>&1 && adduser "$u" sudo >/dev/null 2>&1 || true; done < "$EST/grupos-sudo.lst"
  fi
  # 6. usuarios e grupo
  if [ -f "$EST/usuarios.lst" ]; then
    while IFS= read -r u; do [ -n "$u" ] && id "$u" >/dev/null 2>&1 && userdel "$u" 2>/dev/null || true; done < "$EST/usuarios.lst"
  fi
  if [ -f "$EST/grupos.lst" ]; then
    while IFS= read -r g; do [ -n "$g" ] && getent group "$g" >/dev/null && groupdel "$g" 2>/dev/null || true; done < "$EST/grupos.lst"
  fi
  # 7. recarrega e remonta /home, /tmp e /run/user sem as travas
  systemctl daemon-reload || true
  systemctl restart polkit >/dev/null 2>&1 || true
  udevadm control --reload >/dev/null 2>&1 || true
  # Tira so o noexec (o que a Beta acrescentou); nosuid e nodev de /tmp ja vinham do tmp.mount do Debian.
  for p in /home /tmp /var/tmp; do mountpoint -q "$p" && mount -o remount,bind,exec "$p" 2>/dev/null || true; done
  for p in /run/user/*; do [ -d "$p" ] && mountpoint -q "$p" && mount -o remount,exec "$p" 2>/dev/null || true; done
  # /home so e desmontado se foi a Beta que criou o bind (nunca uma particao que ja existia)
  if [ -f "$EST/home-bind-nosso" ]; then mountpoint -q /home && { umount /home 2>/dev/null || umount -l /home 2>/dev/null; } || true; fi
  # 8. pacotes
  if [ -s "$EST/pacotes.lst" ]; then
    # shellcheck disable=SC2046
    DEBIAN_FRONTEND=noninteractive apt-get purge -y $(tr '\n' ' ' < "$EST/pacotes.lst") || echo "aviso: purge de pacotes falhou" >&2
  fi
  if [ -s "$EST/flatpak-removido" ]; then
    DEBIAN_FRONTEND=noninteractive apt-get install -y flatpak || echo "aviso: nao reinstalei flatpak" >&2
  fi
  d="$EST.desfeito-$(date -u +%Y%m%dT%H%M%SZ)"
  mv "$EST" "$d"
  mkdir -p "$EST"; printf '%s desfeito; registro anterior em %s\n' "$(date -u +%FT%TZ)" "$d" >> "$EST/registro.log"
  say "Desfeito. Registro antigo guardado em $d. Reinicie para limpar o estado dos montes e servicos."
  exit 0
fi

# ---------- aplicar ----------
case "$edicao" in lite|comum|escolar) ;; *) die "informe --edicao lite|comum|escolar";; esac
nome_ok "$usuario_ti" || die "nome de usuario da TI invalido: $usuario_ti"
case "$minutos" in ''|*[!0-9]*) die "--minutos-usbguard precisa ser numero";; esac
[ -z "$remover_sudo" ] || nome_ok "$remover_sudo" || die "nome invalido em --remover-sudo"
[ -d "$POL" ] && [ -d "$COMUM" ] || die "nao achei estacao/politicas e estacao/imagens/comum a partir de $RAIZ (rode de dentro do repositorio)"
. /etc/os-release
[ "${ID:-}" = debian ] && [ "${VERSION_ID:-}" = 13 ] || die "esta ferramenta e para Debian 13 (achei ${PRETTY_NAME:-desconhecido})"
[ -d /run/systemd/system ] || die "systemd nao esta rodando (nao use em conteiner simples)"
command -v python3 >/dev/null || die "python3 faltando (instalar.sh precisa dele)"

mkdir -p "$EST"; chmod 0700 "$EST"
log "inicio: aplicar edicao=$edicao usuario_ti=$usuario_ti"
cat <<EOF
== Estacao Beta sobre Debian 13 (edicao $edicao)
   Esta ferramenta instala pacotes, grava arquivos em /etc e /usr/libexec, cria o usuario "$usuario_ti"
   e muda travas de execucao em /home e /tmp. Nao mexe em disco, partição nem boot.
   Registro: $EST   (desfazer: sudo bash $0 --desfazer)
EOF
confirmar "Instalar os pacotes da camada comum e gravar as politicas da edicao $edicao?" || die "cancelado"

# 1. Pacotes. Lista de estacao/imagens/debian/Containerfile (sem a parte de desktop, que o Xfce do instalador ja traz),
#    mais dconf-cli (compila o perfil dconf da Beta).
PACOTES="chromium chromium-sandbox fapolicyd usbguard sssd-dbus pcscd libccid opensc fonts-crosextra-carlito fonts-crosextra-caladea fonts-liberation fontconfig dconf-cli sudo polkitd"
say "Instalando pacotes"
nao_instalados=""
for p in $PACOTES; do dpkg -s "$p" >/dev/null 2>&1 || nao_instalados="$nao_instalados $p"; done
export DEBIAN_FRONTEND=noninteractive
# Evita que o pos-instalacao do fapolicyd/usbguard suba antes das nossas regras.
[ -e /usr/sbin/policy-rc.d ] && die "ja existe /usr/sbin/policy-rc.d; remova-o ou confira antes de continuar"
printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d; chmod 0755 /usr/sbin/policy-rc.d
trap 'rm -f /usr/sbin/policy-rc.d' EXIT
apt-get update -qq
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends $PACOTES
for p in $nao_instalados; do anota pacotes.lst "$p"; done
log "pacotes novos:$nao_instalados"
if dpkg -s flatpak >/dev/null 2>&1; then
  if confirmar "O Flatpak esta instalado e a camada comum exige que nao esteja. Remover (pode ser reinstalado pelo --desfazer)?"; then
    apt-get purge -y flatpak; echo flatpak >> "$EST/flatpak-removido"; log "flatpak removido"
  fi
fi

# 2. Camada comum (rootfs) e verificador.
say "Gravando a camada comum"
( cd "$COMUM" && find . -type f ) | sed 's|^\./||' | while IFS= read -r f; do
  m=0644; [ -x "$COMUM/$f" ] && m=0755
  instala_arquivo "$COMUM/$f" "/$f" "$m"
done
instala_arquivo "$AQUI/verificar-instalado.sh" /usr/libexec/beta/verificar-instalado 0755

# 3. Politicas da edicao: instalar.sh numa raiz temporaria, depois copia com backup e registro.
say "Montando as politicas da edicao $edicao"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"; rm -f /usr/sbin/policy-rc.d' EXIT
mkdir -p "$STAGE/etc/fapolicyd"
cp -a "$conf_fapolicyd" "$STAGE/etc/fapolicyd/fapolicyd.conf"
bash "$POL/instalar.sh" --edicao "$edicao" --destino "$STAGE" --desktop xfce --userns bloquear
# Primeira rodada: fapolicyd so registra, nao nega (o instalar.sh grava permissive = 0).
sed -i 's/^permissive *=.*/permissive = 1/' "$STAGE/etc/fapolicyd/fapolicyd.conf"
visudo -cf "$STAGE/etc/sudoers.d/10-beta-ti" >/dev/null || die "sudoers da Beta invalido; nada foi aplicado ao sudo"
# rules.conf do USBGuard e um arquivo vazio criado pelo instalar.sh: nao troca um que ja tenha conteudo.
if [ -s /etc/usbguard/rules.conf ]; then rm -f "$STAGE/etc/usbguard/rules.conf"; fi
( cd "$STAGE" && find . -type f ) | sed 's|^\./||' | while IFS= read -r f; do
  m=$(stat -c %a "$STAGE/$f")
  instala_arquivo "$STAGE/$f" "/$f" "$m"
done
registra_pastas /etc/beta/usb-escrita.d
# Dono e modo das regras do USBGuard e do sudoers (instalar.sh ja deu os modos; aqui so garante o dono).
chown root:root /etc/sudoers.d/10-beta-ti; chmod 0440 /etc/sudoers.d/10-beta-ti
chmod 0600 /etc/usbguard/usbguard-daemon.conf /etc/usbguard/rules.conf 2>/dev/null || true
log "politicas gravadas"

# perfil dconf
if command -v dconf >/dev/null; then
  dconf update
  [ -e /etc/dconf/db/beta ] && anota criados.lst /etc/dconf/db/beta
fi

# 4. sysctl: guarda o valor anterior antes de aplicar.
if [ -e /proc/sys/kernel/unprivileged_userns_clone ] && ! [ -f "$EST/sysctl.lst" ]; then
  echo "kernel.unprivileged_userns_clone=$(cat /proc/sys/kernel/unprivileged_userns_clone)" > "$EST/sysctl.lst"
fi
sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/50-beta-userns.conf >/dev/null 2>&1 || echo "aviso: sysctl nao aplicado agora (vale no proximo boot)" >&2
log "sysctl userns aplicado"

# 5. Montagens sem execucao.
systemctl daemon-reload
if ! systemctl is-enabled --quiet tmp.mount 2>/dev/null && ! mountpoint -q /tmp; then
  habilita tmp.mount
  systemctl start tmp.mount || true
fi
mountpoint -q "$(realpath /home)" || echo 1 > "$EST/home-bind-nosso"
habilita beta-noexec-home.service
mountpoint -q /tmp && mount -o remount,noexec,nosuid,nodev /tmp
systemctl restart beta-noexec-home.service
habilita pcscd.socket
udevadm control --reload >/dev/null 2>&1 || true
systemctl restart polkit >/dev/null 2>&1 || true

# 6. Usuario da TI e sudo (so o grupo beta-ti tem sudo, via /etc/sudoers.d/10-beta-ti).
say "Usuario da TI"
if ! getent group beta-ti >/dev/null; then groupadd --system beta-ti; anota grupos.lst beta-ti; fi
if id "$usuario_ti" >/dev/null 2>&1; then
  echo "usuario $usuario_ti ja existe; so entra no grupo beta-ti"
  adduser "$usuario_ti" beta-ti >/dev/null
else
  confirmar "Criar o usuario da TI \"$usuario_ti\" (grupo beta-ti, com sudo pelo grupo). Voce vai definir a senha agora; anote-a no cofre da TI." || die "cancelado"
  useradd -m -s /bin/bash -G beta-ti "$usuario_ti"
  anota usuarios.lst "$usuario_ti"
  if [ "$senha_stdin" = 1 ]; then
    IFS= read -r senha; printf '%s:%s\n' "$usuario_ti" "$senha" | chpasswd; unset senha
  else
    passwd "$usuario_ti"
  fi
  log "usuario da TI criado: $usuario_ti"
fi
estado_senha=$(passwd -S "$usuario_ti" 2>/dev/null | awk '{print $2}')
[ "$estado_senha" = P ] || echo "AVISO: $usuario_ti sem senha definida (estado $estado_senha). Nao tire o sudo de ninguem ate definir (sudo passwd $usuario_ti)."
if [ -n "$remover_sudo" ]; then
  if [ "$estado_senha" != P ]; then
    echo "pulei --remover-sudo: a conta da TI ainda nao tem senha."
  elif grupos_do_usuario=" $(id -nG "$remover_sudo" 2>/dev/null) "; case "$grupos_do_usuario" in *" sudo "*) true;; *) false;; esac; then
    confirmar "Tirar \"$remover_sudo\" do grupo sudo. Depois so \"$usuario_ti\" administra a maquina. Antes, entre como $usuario_ti e teste 'sudo -v'." && {
      deluser "$remover_sudo" sudo >/dev/null; anota grupos-sudo.lst "$remover_sudo"; log "$remover_sudo saiu do grupo sudo"; } || true
  else
    echo "$remover_sudo nao esta no grupo sudo"
  fi
fi

# 7. fapolicyd (permissivo na primeira rodada).
say "fapolicyd em modo permissivo"
habilita fapolicyd.service
systemctl restart fapolicyd.service || echo "aviso: fapolicyd nao subiu; veja journalctl -u fapolicyd" >&2

# 8. USBGuard: pode bloquear teclado e mouse USB. Rede de seguranca: desliga sozinho se ninguem confirmar.
if [ "$usbguard" = 1 ]; then
  say "USBGuard"
  echo "   Dispositivos USB agora (classe, produto):"
  for d in /sys/bus/usb/devices/[0-9]*-[0-9]*; do
    [ -f "$d/product" ] || continue
    printf '     %s  classe %s  %s\n' "$(basename "$d")" "$(cat "$d/bInterfaceClass" 2>/dev/null || cat "$d/bDeviceClass" 2>/dev/null)" "$(cat "$d/product")"
  done
  echo "   A regra deixa passar teclado, mouse e hub (classe 03 e 09). Camera, Bluetooth e Wi-Fi USB internos podem ser bloqueados."
  echo "   O teclado e o touchpad do notebook (PS/2 e I2C) nao passam pelo USB e nao sao afetados."
  if confirmar "Ligar o USBGuard agora. Se um teclado ou mouse USB for bloqueado, o USBGuard desliga sozinho em $minutos minutos e libera os dispositivos."; then
    systemd-run --unit beta-usbguard-reverter --on-active="${minutos}m" /bin/sh -c 'systemctl disable --now usbguard; for a in /sys/bus/usb/devices/*/authorized; do echo 1 > "$a"; done' >/dev/null
    habilita usbguard.service
    systemctl restart usbguard.service || echo "aviso: usbguard nao subiu" >&2
    if confirmar "O teclado e o mouse ainda respondem? Digite sim para manter o USBGuard ligado e cancelar o desligamento automatico."; then
      systemctl stop beta-usbguard-reverter.timer >/dev/null 2>&1 || true
      log "USBGuard confirmado ligado"
    else
      echo "   USBGuard sera desligado em ate $minutos minutos (ou: systemctl disable --now usbguard)."
      log "USBGuard nao confirmado; reversao automatica agendada"
    fi
  else
    echo "   USBGuard instalado mas desligado. Para ligar depois: systemctl enable --now usbguard"
  fi
fi

# 9. pcscd e verificacao.
say "Verificador da camada comum"
rc=0; verificar || rc=$?
log "fim: verificador saiu com $rc"
if [ "$rc" = 0 ]; then
  echo
  echo "Pronto. Proximos passos: entre como \"$usuario_ti\" e rode 'sudo -v'; reinicie e rode de novo --so-verificar;"
  echo "depois de alguns dias de uso, leia as negacoes e use --endurecer-fapolicyd."
fi
exit "$rc"
