#!/bin/bash
# Uso:  bench_de_lxqt.sh <sessao> [navegador]     (dentro do contêiner beta-lab:de; saída: um objeto JSON na saída padrão)
#   sessao:    xfce | lxqt | mate | plasma | nenhum
#   (variante com sessão lxqt iniciada à mão: lxqtm = openbox + componentes do LXQt sem o startlxqt)
#   navegador: firefox | chromium | nenhum (padrão)
# Env:  ESPERA  segundos até a sessão estabilizar (padrão 60); WORK  diretório de trabalho (padrão: temporário)
# Exemplo (repetir 3 vezes e acrescentar o campo rep):
#   for r in 1 2 3; do docker run --rm beta-lab:de /bench_de.sh xfce chromium | sed "s/}\$/,\"rep\":$r}/"; done >> de.jsonl
# Mede a soma de PSS (smaps_rollup) dos processos do usuário beta, separando o Xvfb (root).
set -u
WORK=${WORK:-$(mktemp -d)}; chmod 755 "$WORK"
SESSAO=$1; NAV=${2:-nenhum}; ESPERA=${ESPERA:-60}
export DISPLAY=:1
Xvfb :1 -screen 0 1366x768x24 -nolisten tcp >/dev/null 2>&1 &
sleep 2
case $SESSAO in
  xfce)   CMD="startxfce4" ;;
  lxqt)   CMD="startlxqt" ;;
  lxqtm)  CMD="sh -c 'openbox & lxqt-panel & pcmanfm-qt --desktop & lxqt-notificationd & lxqt-globalkeysd & lxqt-runner & lxqt-powermanagement & sleep infinity'" ;;
  mate)   CMD="mate-session" ;;
  plasma) CMD="startplasma-x11" ;;
  nenhum) CMD="sleep infinity" ;;
esac
su beta -c "export DISPLAY=:1 XDG_RUNTIME_DIR=$WORK/xdg-beta; mkdir -p $WORK/xdg-beta; chmod 700 $WORK/xdg-beta; dbus-launch --exit-with-session $CMD" >$WORK/sessao.log 2>&1 &
sleep "$ESPERA"
if [ "$NAV" != "nenhum" ]; then
  SITES="https://www.gov.br/pt-br https://pncp.gov.br/app/ https://www.betim.mg.gov.br/"
  if [ "$NAV" = firefox ]; then
    su beta -c "export DISPLAY=:1; firefox-esr --new-instance $SITES" >$WORK/nav.log 2>&1 &
  else
    su beta -c "export DISPLAY=:1; chromium --no-first-run --disable-gpu --no-sandbox $SITES" >$WORK/nav.log 2>&1 &
  fi
  sleep 60
fi
pss_uid(){ # soma PSS (KiB) de processos do uid
  local uid=$1 s=0
  for d in /proc/[0-9]*; do
    [ "$(stat -c %u $d 2>/dev/null)" = "$uid" ] || continue
    v=$(awk '/^Pss:/{print $2}' $d/smaps_rollup 2>/dev/null); s=$((s + ${v:-0}))
  done; echo $s; }
UIDB=$(id -u beta)
TOTAL=$(pss_uid $UIDB)
XVFB=$(for p in $(pgrep -x Xvfb); do awk '/^Pss:/{print $2}' /proc/$p/smaps_rollup; done | awk '{s+=$1}END{print s+0}')
NPROC=$(pgrep -u beta | wc -l)
TOP=$(for p in $(pgrep -u beta); do echo "$(awk '/^Pss:/{print $2}' /proc/$p/smaps_rollup 2>/dev/null) $(cat /proc/$p/comm)"; done | sort -rn | head -6 | awk '{printf "%s:%d ", $2, $1/1024}')
LOG=$(tail -c 300 $WORK/sessao.log | tr '\n"\\' '   ')
echo "{\"sessao\":\"$SESSAO\",\"navegador\":\"$NAV\",\"pss_usuario_kib\":$TOTAL,\"pss_xvfb_kib\":$XVFB,\"processos\":$NPROC,\"top_mib\":\"$TOP\",\"log\":\"$( [ $NPROC -lt 6 ] && echo "$LOG")\"}"
