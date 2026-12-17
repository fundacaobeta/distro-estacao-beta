#!/usr/bin/env bash
# Testes de sistema do armazenamento USB so leitura (D23) e do /run/user e userns (D25).
# Roda como root em conteiner PRIVILEGIADO de Debian 13 ou de Fedora. Nao altera o host:
# a restricao de userns e provada num namespace de usuario descartavel (o sysctl user.* e por
# namespace), nunca no kernel da maquina.
#
# Variaveis: POLITICAS_DIR (raiz de politicas/; padrao: pasta acima deste script)
# Saida: linhas OK/FALHA/INFO; codigo 1 se houver falha.
set -uo pipefail
AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="${POLITICAS_DIR:-$(dirname "$AQUI")}"
T="$(mktemp -d)"
FALHAS=0
LOOP=""
# o loop e da VM inteira: so o nosso e devolvido (rw e desanexado); nunca "losetup -D"
trap 'umount "$T"/mnt* 2>/dev/null; [ -n "$LOOP" ] && { blockdev --setrw "$LOOP"; losetup -d "$LOOP"; } 2>/dev/null; rm -rf "$T"' EXIT
ok() { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
info() { echo "INFO  $*"; }
. /etc/os-release
BASE=debian; case "${ID:-}${ID_LIKE:-}" in *fedora*|*rhel*) BASE=fedora;; esac
echo "== base de teste: $PRETTY_NAME (instalar.sh vai usar --base $BASE)"

# ---------------------------------------------------------------- instala numa raiz de prova
R="$T/raiz"; mkdir -p "$R/etc"
cp /etc/os-release "$R/etc/os-release"
bash "$RAIZ/instalar.sh" --edicao comum --sem-chromium --destino "$R" >/dev/null 2>"$T/inst.err" \
  && ok "instalar.sh instala as politicas em raiz de prova" || { falha "instalar.sh: $(head -2 "$T/inst.err")"; exit 1; }
[ "$(grep -v '^#' "$R/etc/sysctl.d/50-beta-userns.conf" | tr -d ' \n')" = "$([ $BASE = debian ] && echo kernel.unprivileged_userns_clone=0 || echo user.max_user_namespaces=0)" ] \
  && ok "o sysctl instalado e o da base detectada ($BASE), sem --base" || falha "sysctl da base errado"

# ---------------------------------------------------------------- D23: regra udev e auxiliar
REGRA="$R/etc/udev/rules.d/70-beta-usb-somente-leitura.rules"
if command -v udevadm >/dev/null 2>&1 && udevadm verify --help >/dev/null 2>&1; then
  udevadm verify "$REGRA" >"$T/v.log" 2>&1 && ok "udevadm verify aceita a regra udev" || { falha "udevadm verify rejeitou a regra"; sed 's/^/        /' "$T/v.log" | head -8; }
  cp "$REGRA" "$T/mau.rules"; echo 'ENV{X}="a" RUN+="/b" lixo' >> "$T/mau.rules"
  udevadm verify "$T/mau.rules" >/dev/null 2>&1 && falha "udevadm verify aceitou regra quebrada (o teste nao detecta erro)" || ok "udevadm verify rejeita regra quebrada plantada (o teste detecta erro)"
else info "udevadm verify indisponivel nesta versao"; fi
H="$R/usr/libexec/beta/usb-escrita-permitida"; E="$T/exc"; mkdir -p "$E"
printf 'id=a\nvendor=0951\nproduct=1666\nate=2026-12-31\n' > "$E/a.conf"
printf 'id=b\nvendor=0bda\nproduct=0316\nate=2026-06-30\n' > "$E/b.conf"
printf 'id=c\nvendor=aaaa\nproduct=0001\n' > "$E/c.conf"
h() { BETA_USB_DIR="$E" BETA_HOJE="$1" sh "$H" "${@:2}"; }
[ "$(h 2026-12-31 0951 1666)" = BETA_USB_ESCRITA=1 ] && ok "auxiliar ($(readlink -f /bin/sh | xargs basename)): excecao valida libera a escrita" || falha "auxiliar: excecao valida"
[ -z "$(h 2027-01-01 0951 1666)" ] && ok "auxiliar: no dia seguinte ao prazo volta a so leitura" || falha "auxiliar: excecao vencida ainda vale"
[ -z "$(h 2026-12-31 0bda 0316)" ] && ok "auxiliar: excecao vencida nao vale" || falha "auxiliar: excecao vencida vale"
[ -z "$(h 2026-12-31 aaaa 0001)" ] && ok "auxiliar: excecao sem prazo e ignorada" || falha "auxiliar: excecao sem prazo vale"
[ -z "$(h 2026-12-31 1234 5678)" ] && ok "auxiliar: dispositivo sem excecao fica so leitura" || falha "auxiliar: dispositivo sem excecao"

# ---------------------------------------------------------------- D23: efeito no kernel (disco de bloco so leitura)
SETRO="$(sed -n 's/.*RUN+="\([^"]*--setro\) \$devnode".*/\1/p' "$REGRA" | head -1)"
SETRW="$(sed -n 's/.*RUN+="\([^"]*--setrw\) \$devnode".*/\1/p' "$REGRA" | head -1)"
[ -x "${SETRO%% *}" ] && ok "o comando da regra existe nesta base: $SETRO" || falha "comando da regra ausente: $SETRO"
IMG="$T/pen.img"; truncate -s 16M "$IMG"
if command -v mkfs.ext4 >/dev/null 2>&1 && mkfs.ext4 -q -F "$IMG" 2>/dev/null; then
  LOOP="$(losetup -f --show "$IMG" 2>/dev/null || true)"
  if [ -n "$LOOP" ] && [ -b "$LOOP" ]; then
    mkdir -p "$T/mnt-rw" "$T/mnt-ro"
    # a marca "ro" do kernel sobrevive ao losetup -d e o loop e da VM inteira: parte de rw explicito
    $SETRW "$LOOP"
    mount "$LOOP" "$T/mnt-rw" && echo ok > "$T/mnt-rw/controle" && ok "controle: sem a regra, o bloco monta e grava" || falha "controle: bloco nao montou"
    umount "$T/mnt-rw"
    $SETRO "$LOOP"
    [ "$(blockdev --getro "$LOOP")" = 1 ] && ok "blockdev --setro (comando da regra) marca o bloco como somente leitura" || falha "blockdev --setro nao marcou"
    # o mount do util-linux cai para somente leitura (aviso) ou recusa; nos dois casos nao grava
    if mount -o rw "$LOOP" "$T/mnt-rw" 2>"$T/m.err"; then
      if ( echo x > "$T/mnt-rw/novo" ) 2>/dev/null; then falha "mount -o rw gravou num bloco ro"; else ok "mount -o rw num bloco ro monta so leitura e nao grava (mesmo que o usuario peca rw ao udisks)"; fi
      umount "$T/mnt-rw"
    else ok "mount -o rw e recusado num bloco ro"; fi
    mount -o ro,nodev,nosuid,noexec "$LOOP" "$T/mnt-ro" && ok "mount -o ro,nodev,nosuid,noexec (opcoes da regra) funciona e le o conteudo" || falha "mount ro falhou"
    [ "$(cat "$T/mnt-ro/controle" 2>/dev/null)" = ok ] && ok "o conteudo do pendrive continua legivel" || falha "conteudo ilegivel"
    ( echo x > "$T/mnt-ro/novo" ) 2>/dev/null && falha "gravou em pendrive montado ro" || ok "gravar no pendrive montado e negado"
    cp /usr/bin/true "$T/mnt-ro/b" 2>/dev/null; umount "$T/mnt-ro"
    $SETRW "$LOOP"
    [ "$(blockdev --getro "$LOOP")" = 0 ] && mount "$LOOP" "$T/mnt-rw" && echo ok2 > "$T/mnt-rw/novo" && ok "excecao: blockdev --setrw (comando da regra) volta a permitir a escrita" || falha "--setrw nao liberou"
    umount "$T/mnt-rw" 2>/dev/null
    $SETRW "$LOOP"; losetup -d "$LOOP"
  else info "sem dispositivo loop neste conteiner: efeito no kernel nao medido"; fi
else info "mkfs.ext4 indisponivel: efeito no kernel nao medido"; fi

# ---------------------------------------------------------------- D25: /run/user sem execucao
if grep -q '^ExecStartPost=' "$R/etc/systemd/system/user-runtime-dir@.service.d/10-beta-noexec.conf"; then
  CMD="$(sed -n 's/^ExecStartPost=//p' "$R/etc/systemd/system/user-runtime-dir@.service.d/10-beta-noexec.conf" | sed 's|%i|2099|g')"
  id comum >/dev/null 2>&1 || useradd -m -u 2001 comum
  mkdir -p /run/user/2099; mount -t tmpfs -o nosuid,nodev,mode=0700,uid=2001 tmpfs /run/user/2099
  cp /usr/bin/true /run/user/2099/bin; chmod 755 /run/user/2099/bin; chown 2001 /run/user/2099/bin
  runuser -u comum -- /run/user/2099/bin && ok "controle: o logind monta /run/user/UID sem noexec e o binario executa" || falha "controle de /run/user"
  $CMD >"$T/ru.log" 2>&1 && ok "o ExecStartPost do drop-in (comando real) remonta /run/user/UID" || { falha "ExecStartPost falhou"; head -3 "$T/ru.log"; }
  grep -q ' /run/user/2099 .*noexec' /proc/mounts && ok "/run/user/UID ficou com noexec" || falha "sem noexec em /run/user/UID"
  runuser -u comum -- /run/user/2099/bin 2>"$T/ru2.log" && falha "binario em /run/user/UID ainda executa" || { grep -q "Permission denied" "$T/ru2.log" && ok "binario em /run/user/UID nao executa (Permission denied)" || falha "erro inesperado: $(head -1 "$T/ru2.log")"; }
  runuser -u comum -- sh -c 'echo ok > /run/user/2099/socket-teste && cat /run/user/2099/socket-teste' >/dev/null 2>&1 && ok "o usuario segue gravando e lendo em /run/user/UID (sockets, sem execucao)" || falha "usuario nao grava mais em /run/user/UID"
  umount /run/user/2099
fi

# ---------------------------------------------------------------- D25: namespace de usuario (prova em namespace descartavel)
VALOR="$(sed -n 's/^user.max_user_namespaces *= *//p' "$RAIZ/desktop/sysctl/50-beta-userns.fedora.conf")"
id comum >/dev/null 2>&1 || useradd -m -u 2001 comum
if unshare -Urpf --mount-proc true 2>/dev/null; then
  # dentro do namespace descartavel o "root" escreve o limite que a Beta instala; o comum cria namespace antes e depois
  RES="$(unshare -Urpf --mount-proc sh -c "
    unshare -U true 2>/dev/null && echo antes=ok || echo antes=negado
    echo $VALOR > /proc/sys/user/max_user_namespaces
    unshare -U true 2>/dev/null && echo depois=ok || echo depois=negado
    unshare -rm sh -c 'mount -t tmpfs tmpfs /mnt && cp /usr/bin/true /mnt/t && /mnt/t' 2>/dev/null && echo contorno=passou || echo contorno=negado" 2>&1)"
  echo "$RES" | grep -q "antes=ok" && ok "controle: antes do limite, unshare -U funciona" || falha "controle de userns: $RES"
  echo "$RES" | grep -q "depois=negado" && ok "com user.max_user_namespaces=$VALOR (valor instalado na base Fedora), unshare -U falha" || falha "userns ainda aberto: $RES"
  echo "$RES" | grep -q "contorno=negado" && ok "contorno 'unshare -rm + tmpfs proprio + executar' fechado" || falha "contorno de userns passou: $RES"
else info "este conteiner nao cria namespace de usuario descartavel: efeito de user.max_user_namespaces nao medido"; fi
if [ "$BASE" = debian ]; then
  [ -e /proc/sys/kernel/unprivileged_userns_clone ] && info "o kernel deste conteiner tem kernel.unprivileged_userns_clone; nao e alternado aqui (vale para a VM inteira). Efeito do interruptor Debian: so maquina real" \
    || info "este kernel nao tem kernel.unprivileged_userns_clone (kernel do Docker Desktop); so maquina real prova o interruptor Debian"
fi

echo; echo "Resumo: $FALHAS falha(s)"
[ "$FALHAS" -eq 0 ]
