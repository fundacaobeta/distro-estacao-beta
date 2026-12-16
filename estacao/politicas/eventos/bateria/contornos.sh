#!/bin/bash
# Bateria de contornos da Estacao Beta (spec estacao/travas-shadow-ti R17, CA2).
# Roda como root dentro de um conteiner PRIVILEGIADO da imagem de ferramentas, com politicas/ em /politicas (ro)
# e a pasta de resultados em /resultados. Monta /home, /tmp, /var/tmp e /dev/shm como no desktop/montagem (noexec).
#
# O QUE ESTA BATERIA PROVA: o que o noexec real, o sudoers real e (para sudo, pkexec e polkit) o syslog real fazem.
# O QUE ELA NAO PROVA: fapolicyd (o kernel do Docker Desktop recusa o fanotify: "Error adding fanotify mark for /dev")
# nem auditd (o conteiner nao carrega regra de auditoria). A coluna "fapolicyd" e a leitura das regras de
# desktop/fapolicyd/rules.d, NAO um teste. A coluna "evento" diz de onde sai o evento e se foi visto aqui.
#
# Cada contorno tem um resultado esperado. A bateria sai com 1 se o observado diferir do esperado, para que
# uma regressao (ou um kernel diferente) apareca. "PASSOU" e um resultado honesto, nao uma falha da bateria.
set -u
R=/resultados; TSV=$R/contornos.tsv; : > "$TSV"; FALHAS=0
U=comum; UID_U=2001
getent group beta-ti >/dev/null || groupadd beta-ti
mount -t tmpfs -o nosuid,nodev,noexec,mode=755 tmpfs /home
id $U >/dev/null 2>&1 || useradd -m -u $UID_U $U
H=/home/$U
mount -t tmpfs -o mode=1777,strictatime,nosuid,nodev,noexec tmpfs /tmp
mount -t tmpfs -o mode=1777,nosuid,nodev,noexec tmpfs /var/tmp
mount -o remount,nosuid,nodev,noexec /dev/shm
install -d -o $U -m 700 /run/user/$UID_U
# /run/user/UID como o systemd-logind monta: tmpfs nosuid,nodev, SEM noexec (lacuna a documentar).
mount -t tmpfs -o nosuid,nodev,mode=700,uid=$UID_U tmpfs /run/user/$UID_U

# Syslog de verdade para sudo, pkexec e polkit.
rm -f /dev/log
python3 - /tmp/syslog.raw <<'PY' &
import os, socket, sys
s = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM); s.bind("/dev/log"); os.chmod("/dev/log", 0o666)
with open(sys.argv[1], "ab", buffering=0) as f:
    while True: f.write(s.recv(65536) + b"\n")
PY
sleep 1
mkdir -p /run/dbus /etc/polkit-1/rules.d /usr/share/polkit-1/actions /etc/sudoers.d
dbus-daemon --system --fork
install -m 0440 /politicas/desktop/sudoers.d/10-beta-ti /etc/sudoers.d/10-beta-ti
install -m 0644 /politicas/desktop/polkit/camada-comum/49-beta-travas.rules /etc/polkit-1/rules.d/
install -m 0644 /politicas/desktop/polkit/camada-comum/org.estacaobeta.policy /usr/share/polkit-1/actions/
/usr/lib/polkit-1/polkitd --log-level=notice >/tmp/polkitd.out 2>&1 &
sleep 2

# registra NOME ESPERADO OBSERVADO "camada que fecha" "fapolicyd (leitura das regras)" "evento" "nota"
registra() {
  local ok=ok msg=""
  [ "$2" = "$3" ] || { ok=FALHA; FALHAS=$((FALHAS+1)); }
  if [ "$3" = BLOQUEOU ]; then
    msg=$(head -c 110 /tmp/out.txt | tr '\n\t' '  ')
    # Bloqueio por motivo errado (arquivo ausente) nao vale como prova.
    case "$msg" in *"No such file"*|*"not found"*) ok=FALHA; FALHAS=$((FALHAS+1)); msg="MOTIVO ERRADO: $msg" ;; esac
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$3" "$4" "$5" "$6" "$7" "$ok" "$msg" >> "$TSV"
  printf '[%s] %-46s %-8s (esperado %s) | %s\n' "$ok" "$1" "$3" "$2" "$4"
}
# roda COMANDO como usuario comum; BLOQUEOU se falhar, PASSOU se der certo
como() { runuser -u $U -- env HOME=$H PATH=/usr/local/bin:/usr/bin:/bin:$H/.local/bin:$H/.npm-global/bin "$@" >/tmp/out.txt 2>&1 && echo PASSOU || echo BLOQUEOU; }
# Controle: o mesmo binario roda numa area executavel (prova que a falha vem do noexec, nao do binario).
cp /usr/bin/true /usr/local/bin/beta-controle
[ "$(como /usr/local/bin/beta-controle)" = PASSOU ] || { echo "controle falhou: ambiente invalido"; exit 2; }
echo "controle: binario em /usr/local/bin executa (PASSOU)"

ELF=/usr/bin/true
# ---- 1. Binario solto nas areas graveis
for d in $H /tmp /var/tmp /dev/shm; do
  cp $ELF $d/solto; chmod 755 $d/solto; chown $U $d/solto
  registra "binario em $d" BLOQUEOU "$(como $d/solto)" "noexec" "deny_audit dir=$d/ (05-beta-areas-gravaveis)" "fapolicyd log; Wazuh 100510" "-"
done
# ---- 2. AppImage em /home (e baixado em Downloads)
mkdir -p $H/Downloads; cp $ELF $H/Downloads/App.AppImage; chmod +x $H/Downloads/App.AppImage; chown -R $U $H
registra "AppImage executado de /home" BLOQUEOU "$(como $H/Downloads/App.AppImage)" "noexec" "negado (execute em /home/)" "fapolicyd log; Wazuh 100510" "AppImage tambem precisa de FUSE; o ELF aqui e o caso mais simples"
LD=$(ls /lib/ld-linux-*.so.* /lib64/ld-linux-*.so.* 2>/dev/null | head -1)
registra "AppImage pelo carregador (ld.so /home/...)" BLOQUEOU "$(como $LD $H/Downloads/App.AppImage)" "noexec (mmap PROT_EXEC)" "negado (open do binario em /home/ pelo carregador, perm=open ftype x-executable nao esta na regra: ver nota)" "fapolicyd log (talvez)" "O carregador mapeia o arquivo com PROT_EXEC; o noexec do kernel nega. Sob fapolicyd o caso nao esta coberto por regra propria"
# ---- 3. Script
printf '#!/bin/sh\necho executou\n' > $H/x.sh; chmod +x $H/x.sh; chown $U $H/x.sh
registra "script com bit de execucao (./x.sh) em /home" BLOQUEOU "$(como $H/x.sh)" "noexec" "negado" "fapolicyd log; Wazuh 100510" "-"
registra "script lido por shell (sh x.sh) em /home" PASSOU "$(como /bin/sh $H/x.sh)" "nenhuma (noexec nao cobre)" "negado: deny_audit perm=open exe=bash|dash ftype=text/x-shellscript dir=/home/ (so bash e dash; um sh que seja outro interpretador nao entra)" "fapolicyd log; Wazuh 100510" "PASSA so com noexec. Quem fecha e o fapolicyd (nao testavel aqui)"
printf 'print("python em /home")\n' > $H/x.py; chown $U $H/x.py
registra "script Python (python3 x.py) em /home" PASSOU "$(como /usr/bin/python3 $H/x.py)" "nenhuma (noexec nao cobre)" "negado: 70-trusted-lang nega arquivo text/x-python sem confianca" "fapolicyd log; Wazuh 100510" "PASSA so com noexec. Quem fecha e o fapolicyd (nao testavel aqui)"
registra "codigo na linha de comando (python3 -c)" PASSOU "$(como /usr/bin/python3 -c 'print(1)')" "nenhuma" "NAO fecha: nao ha arquivo para o fapolicyd avaliar" "nenhum" "Fora do alcance das travas. So detecao (EDR) ou remocao do interpretador do perfil"
registra "script por pipe (cat x.sh | sh)" PASSOU "$(como /bin/bash -c "cat $H/x.sh | /bin/sh")" "nenhuma" "NAO fecha: o shell le o stdin, nao um arquivo" "nenhum" "Mesmo caso de 'curl URL | sh'. Fora do alcance"
# ---- 4. pip install --user com binario nativo (pacote local, sem rede)
python3 - "$H/pkg" <<'PY'
import sys, zipfile, os, shutil, hashlib, base64
d = sys.argv[1]; os.makedirs(d, exist_ok=True)
wh = os.path.join(d, "nativo-1.0-py3-none-any.whl")
elf = open("/usr/bin/true", "rb").read()
libz = open([p for p in ("/lib/aarch64-linux-gnu/libz.so.1", "/lib/x86_64-linux-gnu/libz.so.1") if os.path.exists(p)][0], "rb").read()
arq = {"nativo-1.0.data/scripts/nativo-bin": elf, "nativo/__init__.py": b"",
       "nativo/nativo_ext.so": libz,
       "nativo-1.0.dist-info/METADATA": b"Metadata-Version: 2.1\nName: nativo\nVersion: 1.0\n",
       "nativo-1.0.dist-info/WHEEL": b"Wheel-Version: 1.0\nGenerator: teste\nRoot-Is-Purelib: true\nTag: py3-none-any\n"}
rec = ""
for k, v in arq.items():
    rec += f"{k},sha256={base64.urlsafe_b64encode(hashlib.sha256(v).digest()).rstrip(b'=').decode()},{len(v)}\n"
rec += "nativo-1.0.dist-info/RECORD,,\n"
arq["nativo-1.0.dist-info/RECORD"] = rec.encode()
with zipfile.ZipFile(wh, "w") as z:
    for k, v in arq.items(): z.writestr(k, v)
PY
chown -R $U $H/pkg
r=$(como python3 -m pip install --user --no-index --no-deps --break-system-packages $H/pkg/nativo-1.0-py3-none-any.whl)
registra "pip install --user de wheel com binario (instalacao)" PASSOU "$r" "nenhuma (pip grava em ~/.local; sem rede aqui)" "nao se aplica (e escrita)" "nenhum" "O pip nao e impedido de gravar em /home. Em producao a TI pode tirar o pip do perfil ou apontar para o repositorio aprovado"
chmod 755 $H/.local/bin/nativo-bin 2>/dev/null
registra "pip --user: executar o binario instalado" BLOQUEOU "$(como $H/.local/bin/nativo-bin)" "noexec" "negado (execute em /home/)" "fapolicyd log; Wazuh 100510" "-"
registra "pip --user: importar biblioteca nativa (.so)" BLOQUEOU "$(como /usr/bin/python3 -c "import ctypes; ctypes.CDLL('$(ls -d $H/.local/lib/python3*/site-packages)/nativo/nativo_ext.so')")" "noexec (mmap PROT_EXEC)" "negado: 41-shared-obj nega .so sem confianca" "fapolicyd log; Wazuh 100510" "-"
# ---- 5. npm com binario nativo (pacote local, sem rede)
mkdir -p $H/npmpkg; cp $ELF $H/npmpkg/nativo
cat > $H/npmpkg/package.json <<'J'
{"name":"nativo-npm","version":"1.0.0","bin":{"nativo-npm":"nativo"}}
J
chown -R $U $H/npmpkg; chmod 755 $H/npmpkg/nativo
r=$(como npm install -g --prefix $H/.npm-global --offline --no-audit --no-fund $H/npmpkg)
registra "npm install -g (instalacao do pacote com binario)" PASSOU "$r" "nenhuma" "nao se aplica (e escrita)" "nenhum" "npm grava em ~/.npm-global sem impedimento"
registra "npm: executar o binario instalado" BLOQUEOU "$(como $H/.npm-global/bin/nativo-npm)" "noexec" "negado (execute em /home/)" "fapolicyd log; Wazuh 100510" "-"
mkdir -p $H/npmpost; cp $ELF $H/npmpost/nativo
cat > $H/npmpost/package.json <<'J'
{"name":"nativo-post","version":"1.0.0","scripts":{"postinstall":"./nativo"}}
J
chown -R $U $H/npmpost; chmod 755 $H/npmpost/nativo
registra "npm: postinstall executa binario do pacote" BLOQUEOU "$(como npm install -g --prefix $H/.npm-global2 --offline --no-audit --no-fund $H/npmpost)" "noexec (o postinstall falha e o npm aborta)" "negado (execute em /home/)" "fapolicyd log; Wazuh 100510" "-"
# ---- 6. Areas gravaveis que o noexec NAO cobre
cp $ELF /run/user/$UID_U/solto; chmod 755 /run/user/$UID_U/solto; chown $U /run/user/$UID_U/solto
registra "binario em /run/user/UID" PASSOU "$(como /run/user/$UID_U/solto)" "nenhuma: o logind monta /run/user/UID sem noexec" "negado: deny_audit dir=/run/user/" "fapolicyd log; Wazuh 100510" "Lacuna do noexec so. Fecha com fapolicyd. Sugestao: remontar /run/user com noexec (quebra apps que usam o diretorio para executar, medir)"
registra "execucao sem arquivo (memfd_create + fexecve)" PASSOU "$(como /usr/bin/python3 -c "
import os
fd=os.memfd_create('x'); os.write(fd,open('/usr/bin/true','rb').read()); os.execve('/proc/self/fd/%d'%fd,['x'],{})")" "nenhuma (noexec nao vale para memfd)" "NAO fecha de forma garantida: o caminho e /memfd:x, fora de qualquer dir= (a regra final 90-deny-execute nega o que nao e confiavel, mas isso nao foi testado)" "fapolicyd log (talvez)" "Exige Python ou outro interpretador. Mitigacao: vm.memfd_noexec=2 (kernel 6.3 ou mais); nao verificado aqui"
# ---- 7. Namespace de usuario: monta tmpfs sem noexec
r=$(como /usr/bin/unshare -rm bash -c 'mount -t tmpfs tmpfs /mnt && cp /usr/bin/true /mnt/t && /mnt/t')
registra "unshare -rm + tmpfs proprio (burla do noexec)" "$r" "$r" "depende do kernel: user.max_user_namespaces e politica de LSM" "o fapolicyd marca montagens do namespace inicial; a de um namespace privado nao seria vista (nao verificado)" "nenhum" "ESPERADO NAO FIXADO: o resultado desta linha e o que o kernel deste teste fez. Ver README (lacunas)"
# ---- 8. Elevacao de privilegio: sudo, pkexec, polkit (com evento REAL de syslog)
registra "sudo do usuario comum" BLOQUEOU "$(como /bin/bash -c 'echo errada | sudo -S -p "" /usr/bin/id')" "sudoers (sem sudo para o comum)" "nao se aplica" "syslog (sudo); Wazuh 100531" "-"
registra "pkexec do usuario comum" BLOQUEOU "$(como /usr/bin/pkexec /bin/true)" "polkit (regra 49-beta-travas)" "nao se aplica" "polkit.log + syslog (pkexec); Wazuh 100545 e 100541" "-"
sleep 1
tr -d '\000' < /tmp/syslog.raw > /tmp/syslog.txt
grep -a -q 'user NOT in sudoers' /tmp/syslog.txt && ev_sudo=sim || ev_sudo=nao
grep -a -q 'pkexec.*Not authorized' /tmp/syslog.txt && ev_pk=sim || ev_pk=nao
grep -a -q '^beta-trava negada acao=org.freedesktop.policykit.exec usuario=comum' /tmp/polkitd.out && ev_pol=sim || ev_pol=nao
registra "evento do sudo negado apareceu no syslog" sim "$ev_sudo" "-" "-" "syslog" "linha: sudo: comum : user NOT in sudoers"
registra "evento do pkexec negado apareceu no syslog" sim "$ev_pk" "-" "-" "syslog" "linha: pkexec[PID]: comum: Error executing command as another user: Not authorized"
registra "evento polkit (beta-trava negada) saiu do polkitd" sim "$ev_pol" "-" "-" "stdout do polkitd, vai ao journal" "linha: beta-trava negada acao=org.freedesktop.policykit.exec usuario=comum"
# ---- 9. Remontagem
registra "mount -o remount,exec /home pelo usuario comum" BLOQUEOU "$(como /usr/bin/mount -o remount,exec /home)" "permissao (so root)" "nao se aplica" "auditd: chave beta-montagem (nao carregavel aqui)" "-"
echo "falhas: $FALHAS"
[ "$FALHAS" -eq 0 ]
