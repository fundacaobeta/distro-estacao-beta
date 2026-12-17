#!/bin/bash
# Parte que roda DENTRO do conteiner com systemd (ver test_sessao_descartavel.sh).
#   fase1: instala a edicao Escolar (perfil aluno) e prova o reset no logout, com duas sessoes e com o professor.
#   fase2: depois de reiniciar o conteiner (boot), prova que nada do aluno voltou e que o professor persiste.
set -u
POL=${POLITICAS_DIR:-/politicas}
FALHAS=0
ok() { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS + 1)); }
T() { if "$@"; then :; else return 1; fi; }
espera() { # espera "comando" segundos
  local n=$(( $2 * 5 )); while [ "$n" -gt 0 ]; do eval "$1" && return 0; sleep 0.2; n=$((n - 1)); done; return 1; }
montado() { mountpoint -q "/home/$1"; }
tmpfs_em() { findmnt -no FSTYPE "/home/$1" 2>/dev/null | grep -qx tmpfs; }
SYNC=/run/beta-teste; mkdir -p "$SYNC"; chmod 1777 "$SYNC"

# sessao NOME USUARIO "comando inicial": abre uma sessao de login real (pam_systemd, logind) e a mantem aberta
# ate existir $SYNC/sai-NOME. Pronta quando existir $SYNC/pronto-NOME.
sessao() {
  local n=$1 u=$2 cmd=${3:-true}
  rm -f "$SYNC/pronto-$n" "$SYNC/sai-$n"
  su -l "$u" -c "$cmd; touch $SYNC/pronto-$n; while [ ! -e $SYNC/sai-$n ]; do sleep 0.2; done" >/dev/null 2>&1 &
  eval "PID_$n=$!"
  espera "[ -e $SYNC/pronto-$n ]" 20
}
fim_sessao() { touch "$SYNC/sai-$1"; local v="PID_$1"; wait "${!v}" 2>/dev/null; }
como() { su -l "$1" -c "$2" 2>/dev/null; }   # sessao curta

preparar() {
  [ "$(systemctl is-system-running 2>/dev/null)" != offline ] || { echo "systemd nao e o PID 1"; exit 2; }
  bash "$POL/instalar.sh" --edicao escolar --perfil escola --sem-chromium --userns permitir --destino / >/dev/null || { echo "instalar.sh falhou"; exit 2; }
  systemd-sysusers
  for u in aluno convidado; do id "$u" >/dev/null 2>&1 || useradd -m -s /bin/bash "$u"; usermod -aG beta-aluno "$u"; done
  id professor >/dev/null 2>&1 || useradd -m -s /bin/bash professor
  id -nG professor | tr ' ' '\n' | grep -qx beta-aluno && gpasswd -d professor beta-aluno >/dev/null
  systemctl daemon-reload
  systemctl restart systemd-logind
  # estado de uma execucao anterior neste mesmo conteiner (so arquivos de teste, dentro do conteiner)
  for u in aluno convidado; do while mountpoint -q "/home/$u"; do umount "/home/$u" || break; done; done
  rm -f /home/aluno/segredo-do-aluno /home/aluno/some-no-boot /home/convidado/rascunho /tmp/aluno-tmp /var/tmp/aluno-vartmp /tmp/arquivo-do-professor
}
# arquivos que a sessao cria (nunca podem aparecer no disco)
RASTRO="segredo-do-aluno some-no-boot rascunho"
sem_rastro() { local f; for f in $RASTRO; do [ ! -e "/home/$1/$f" ] || return 1; done; }

case "${1:-}" in
fase1)
  preparar
  echo "# instalacao"
  [ "$(stat -c %a /usr/libexec/beta/aluno-home)" = 755 ] && ok "aluno-home instalado (0755)" || falha "aluno-home nao instalado"
  grep -q 'aluno-home abrir' /etc/systemd/system/user-runtime-dir@.service.d/20-beta-aluno-home.conf && ok "drop-in de user-runtime-dir@ instalado" || falha "drop-in ausente"
  sem_rastro aluno && ok "disco: /home/aluno sem arquivo de sessao antes do teste" || falha "/home/aluno ja tem arquivo de sessao no disco"

  echo "# aluno: arquivo some no logout"
  sessao A aluno 'touch ~/segredo-do-aluno; echo x > /tmp/aluno-tmp; echo x > /var/tmp/aluno-vartmp'
  systemctl is-active -q home.mount && ok "/home da Beta (home.mount, noexec) ativo antes do home do aluno (RequiresMountsFor)" || falha "home.mount inativo"
  tmpfs_em aluno && ok "durante a sessao /home/aluno e tmpfs (RAM)" || falha "home do aluno nao e tmpfs"
  [ -e /home/aluno/segredo-do-aluno ] && ok "arquivo criado na sessao existe durante a sessao" || falha "arquivo da sessao nao existe"
  [ -e /home/aluno/.profile ] && ok "home nasce de /etc/skel" || falha "skel nao copiado"
  [ "$(stat -c %U:%a /home/aluno)" = aluno:700 ] && ok "home do aluno: dono aluno, modo 0700" || falha "dono ou modo do home do aluno: $(stat -c %U:%a /home/aluno)"
  findmnt -no OPTIONS /home/aluno | tr ',' '\n' | grep -qx noexec && ok "home do aluno montado noexec,nosuid,nodev" || falha "home do aluno sem noexec"
  echo "# duas sessoes do mesmo aluno dividem o home"
  sessao B aluno 'test -e ~/segredo-do-aluno && touch '"$SYNC"'/viu-o-arquivo'
  [ -e "$SYNC/viu-o-arquivo" ] && ok "segunda sessao do aluno ve o mesmo home" || falha "segunda sessao nao viu o arquivo"
  fim_sessao A; sleep 1.5
  [ -e /home/aluno/segredo-do-aluno ] && montado aluno && ok "fim da primeira sessao: home segue ate a ultima sessao" || falha "home sumiu com uma sessao ainda aberta"
  fim_sessao B
  espera '! mountpoint -q /home/aluno' 20 && ok "fim da ultima sessao: tmpfs desmontado" || falha "tmpfs continuou montado depois do logout"
  sem_rastro aluno && ok "disco: nenhum arquivo da sessao em /home/aluno depois do logout" || falha "sobrou arquivo da sessao em /home/aluno no disco: $(ls -A /home/aluno | tr '\n' ' ')"
  [ ! -e /tmp/aluno-tmp ] && [ ! -e /var/tmp/aluno-vartmp ] && ok "arquivos do aluno em /tmp e /var/tmp removidos no logout" || falha "sobrou arquivo do aluno em /tmp ou /var/tmp"
  echo "# login duplo (CA4): o segundo login nao ve nada do primeiro"
  out=$(como aluno 'ls -A ~ | tr "\n" " "; test -e ~/segredo-do-aluno && echo VAZOU')
  case "$out" in *VAZOU*) falha "segundo login do aluno ve o arquivo do primeiro";; *.profile*) ok "segundo login do aluno nao ve o arquivo do primeiro";; *) falha "segundo login sem home: '$out'";; esac
  espera '! mountpoint -q /home/aluno' 20 || falha "tmpfs do aluno nao desmontou no segundo logout"

  echo "# convidado de laboratorio (mesmo grupo)"
  sessao C convidado 'touch ~/rascunho'
  tmpfs_em convidado && ok "convidado: home em tmpfs" || falha "convidado sem tmpfs"
  fim_sessao C; espera '! mountpoint -q /home/convidado' 20 && sem_rastro convidado && ok "convidado: nada sobra no logout" || falha "convidado deixou rastro"

  echo "# professor: sessao persiste"
  su professor -c 'echo x > /tmp/arquivo-do-professor' 
  sessao P professor 'echo tese > ~/trabalho.txt'
  montado professor && falha "home do professor em mount proprio (tmpfs)" || ok "professor: home segue no disco, sem tmpfs"
  fim_sessao P; sleep 2
  out=$(como professor 'cat ~/trabalho.txt')
  [ "$out" = tese ] && ok "professor: arquivo persiste depois do logout e de novo login" || falha "arquivo do professor sumiu"
  [ -e /tmp/arquivo-do-professor ] && ok "logout do aluno nao apaga arquivo de outro usuario em /tmp" || falha "arquivo do professor em /tmp foi apagado"

  echo "# falha fechada e alcance do script"
  groupadd -f beta-aluno
  id mau >/dev/null 2>&1 || useradd -M -d /srv/mau -s /bin/bash -G beta-aluno mau
  mau=$(id -u mau)
  /usr/libexec/beta/aluno-home abrir "$mau" 2>/dev/null && falha "aluno com home fora de /home foi aceito" || ok "aluno com home fora de /home: abrir falha (a sessao nao abre)"
  mountpoint -q /srv/mau && falha "montou fora de /home" || ok "nada foi montado fora de /home"
  /usr/libexec/beta/aluno-home abrir "$(id -u professor)" && ! montado professor && ok "professor: abrir sai 0 sem montar" || falha "script mexeu no professor"
  /usr/libexec/beta/aluno-home abrir 0 && ok "root: abrir sai 0 sem montar" || falha "script falhou para root"
  /usr/libexec/beta/aluno-home abrir 59999 && ok "UID sem conta: sai 0" || falha "UID sem conta deu erro"
  /usr/libexec/beta/aluno-home abrir 'x;id' 2>/dev/null && falha "UID invalido aceito" || ok "UID invalido recusado"

  echo "# prepara o reinicio: sessao do aluno aberta quando o conteiner reinicia (queda de energia)"
  rm -f /tmp/professor-persiste; echo vive > /home/professor/persiste-no-boot; chown professor /home/professor/persiste-no-boot
  sessao R aluno 'touch ~/some-no-boot'
  [ -e /home/aluno/some-no-boot ] && ok "arquivo do aluno criado, sessao aberta, pronto para reiniciar" || falha "sessao de reinicio nao abriu"
  ;;
fase2)
  systemctl is-system-running --wait >/dev/null 2>&1 || true
  echo "# depois do boot"
  mountpoint -q /home/aluno && falha "/home/aluno montado logo apos o boot" || ok "boot: sem tmpfs do aluno montado"
  sem_rastro aluno && ok "boot: o arquivo da sessao do aluno nao esta no disco" || falha "boot: sobrou arquivo do aluno: $(ls -A /home/aluno | tr '\n' ' ')"
  out=$(como aluno 'test -e ~/some-no-boot && echo VAZOU || echo limpo')
  [ "$out" = limpo ] && ok "novo login depois do boot: home limpo" || falha "arquivo do aluno voltou depois do boot"
  espera '! mountpoint -q /home/aluno' 20 || true
  [ "$(cat /home/professor/persiste-no-boot 2>/dev/null)" = vive ] && ok "boot: arquivo do professor persiste" || falha "arquivo do professor sumiu no boot"
  ;;
*) echo "uso: $0 fase1|fase2" >&2; exit 2;;
esac
echo; [ "$FALHAS" -eq 0 ] && echo "sessao descartavel (${1}): ok" || { echo "sessao descartavel (${1}): $FALHAS falha(s)"; exit 1; }
