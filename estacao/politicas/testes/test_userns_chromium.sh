#!/usr/bin/env bash
# D25 / CA14: com namespace de usuario negado, o Chromium continua abrindo (sandbox setuid) e o
# "unshare" do usuario comum falha. Roda no Debian 13 de teste, como usuario comum, num conteiner com
# seccomp que nega clone/unshare com CLONE_NEWUSER (modela user.max_user_namespaces=0 e
# kernel.unprivileged_userns_clone=0 sem mexer no kernel da VM) e com CAP_SYS_ADMIN, que o helper
# setuid tem de verdade numa maquina (ele roda como root).
# CONTROLE=1 roda com o seccomp que permite userns: prova que o teste distingue os dois mundos.
set -uo pipefail
FALHAS=0
ok() { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
id comum >/dev/null 2>&1 || useradd -m -u 2001 comum
SB=/usr/lib/chromium/chrome-sandbox
abre() { # [args extras]: abre o Chromium COM sandbox e devolve o HTML
  runuser -u comum -- sh -c 'cd ~; timeout 90 chromium --headless=new --disable-gpu --user-data-dir=$HOME/p$$ --dump-dom about:blank 2>&1' "$@"
}
if [ "${CONTROLE:-0}" = 1 ]; then
  runuser -u comum -- unshare -U true 2>/dev/null && ok "controle: com o seccomp permissivo, unshare -U funciona" || falha "controle: unshare -U negado"
  chmod u-s "$SB"
  abre | grep -q '<html' && ok "controle: sem o helper setuid, o Chromium abre pelo sandbox de userns" || falha "controle: Chromium nao abriu"
  echo; echo "Resumo: $FALHAS falha(s)"; [ "$FALHAS" -eq 0 ]; exit
fi
runuser -u comum -- unshare -U true 2>/dev/null && falha "unshare -U do usuario comum funciona" || ok "unshare -U do usuario comum falha"
runuser -u comum -- unshare -rm true 2>/dev/null && falha "unshare -rm do usuario comum funciona" || ok "unshare -rm do usuario comum falha (contorno do noexec fechado)"
[ -u "$SB" ] && ok "chrome-sandbox e setuid root ($(stat -c '%U:%a' "$SB"))" || falha "chrome-sandbox sem setuid"
S="$(abre)"
echo "$S" | grep -q '<html' && ! echo "$S" | grep -q 'No usable sandbox' && ok "Chromium abre COM sandbox (setuid) com userns negado" || { falha "Chromium nao abriu com userns negado"; echo "$S" | head -3; }
chmod u-s "$SB"
S2="$(abre)"
! echo "$S2" | grep -q '<html' && echo "$S2" | grep -qE 'No usable sandbox|SUID sandbox helper binary was found, but is not configured correctly' && ok "sem o helper setuid o Chromium NAO abre (a excecao e o chrome-sandbox, nao outra coisa)" || falha "Chromium abriu sem o helper: a excecao nao esta sendo medida"
chmod u+s "$SB"
TMPE=$(mktemp)
# bwrap (Flatpak): com userns negado, so funciona com bwrap setuid. Medicao, nao exigencia.
runuser -u comum -- bwrap --ro-bind / / true 2>/dev/null && echo "INFO  bwrap sem setuid funciona (userns liberado?)" || echo "INFO  bwrap NAO roda com userns negado (Flatpak de sistema precisa de bwrap setuid ou excecao)"
cp /usr/bin/bwrap /tmp/bwrap-suid && chown root /tmp/bwrap-suid && chmod u+s /tmp/bwrap-suid
runuser -u comum -- /tmp/bwrap-suid --ro-bind / / true 2>"$TMPE" && echo "INFO  bwrap setuid roda com userns negado" || echo "INFO  bwrap setuid tambem falha com userns negado ($(head -1 "$TMPE"))"
echo; echo "Resumo: $FALHAS falha(s)"; [ "$FALHAS" -eq 0 ]
