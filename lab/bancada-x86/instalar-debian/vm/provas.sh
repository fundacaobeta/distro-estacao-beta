#!/bin/sh
# Provas dentro da VM Debian 13 depois do aplicar-beta.sh (rodar como root). Saida: "PROVA ok|FALHA nome" e detalhes.
r=0
p() { if [ "$1" = 0 ]; then echo "PROVA ok    $2"; else echo "PROVA FALHA $2"; r=1; fi; }
id comum >/dev/null 2>&1 || useradd -m -s /bin/bash comum
usr() { su -s /bin/sh comum -c "$1"; }

echo "--- pacotes"
for pk in chromium chromium-sandbox fapolicyd usbguard sssd-dbus pcscd opensc fonts-liberation; do dpkg -s $pk >/dev/null 2>&1; p $? "pacote $pk"; done

echo "--- politicas gravadas"
for f in /etc/chromium/policies/managed/*.json /etc/polkit-1/rules.d/49-beta-travas.rules /etc/usbguard/rules.d/00-rejeita-compostos.conf \
         /etc/fapolicyd/rules.d/05-beta-areas-gravaveis.rules /etc/sysctl.d/50-beta-userns.conf /etc/sudoers.d/10-beta-ti /etc/dconf/db/beta; do
  if [ -e "$f" ]; then p 0 "existe $f"; else p 1 "existe $f"; fi
done
grep -Eq '^permissive *= *1' /etc/fapolicyd/fapolicyd.conf; p $? "fapolicyd permissivo na primeira rodada"
grep -Eq '^trust *= *debdb' /etc/fapolicyd/fapolicyd.conf; p $? "fapolicyd trust=debdb (chave da Beta aplicada)"
visudo -cf /etc/sudoers.d/10-beta-ti >/dev/null; p $? "sudoers valido"

echo "--- verificador"
/usr/libexec/beta/verificar-instalado > /tmp/verif.txt 2>&1; v=$?; cat /tmp/verif.txt
[ -z "$BETA_ESPERA_SEM_DESKTOP" ] && p $v "verificador sai 0" || { grep -c '^FALHA' /tmp/verif.txt | grep -q '^1$' && grep -q '^FALHA desktop' /tmp/verif.txt; p $? "verificador: unica falha e desktop (Xfce ainda nao instalado nesta VM)"; }

echo "--- noexec e userns como usuario comum"
usr 'cp /usr/bin/true $HOME/prog && chmod +x $HOME/prog && $HOME/prog' 2>&1 | tail -1; usr '$HOME/prog' 2>/dev/null && p 1 "binario em /home nao executa" || p 0 "binario em /home nao executa"
usr 'cp /usr/bin/true /tmp/prog-comum && chmod +x /tmp/prog-comum && /tmp/prog-comum' 2>&1 | tail -1; usr '/tmp/prog-comum' 2>/dev/null && p 1 "binario em /tmp nao executa" || p 0 "binario em /tmp nao executa"
usr 'cp /usr/bin/true /var/tmp/prog-comum && chmod +x /var/tmp/prog-comum && /var/tmp/prog-comum' 2>&1 | tail -1; echo "(info: /var/tmp so e fechado pelo fapolicyd quando ele nega; ver ESTUDO.md)"
usr 'unshare -U true' 2>&1 | tail -1; usr 'unshare -U true' 2>/dev/null && p 1 "usuario comum nao cria user namespace" || p 0 "usuario comum nao cria user namespace"
unshare -U true 2>/dev/null; p $? "root ainda cria namespace (o sysctl so barra quem nao e root)"
usr 'sudo -n true' 2>/dev/null && p 1 "usuario comum nao tem sudo" || p 0 "usuario comum nao tem sudo"
su -s /bin/sh ti-beta -c 'echo $SENHA | true' >/dev/null 2>&1
sudo -l -U ti-beta 2>/dev/null | grep -q 'ALL' ; p $? "grupo beta-ti tem sudo (sudo -l -U ti-beta)"

echo "--- Chromium com sandbox setuid, sem user namespace (sem --no-sandbox)"
# Em TCG o --dump-dom nao termina (renderer instavel na emulacao). Prova por DevTools: o navegador sobe, abre pagina,
# e os filhos usam namespaces de pid/rede criados pelo helper setuid, com o user namespace do init.
ls -l /usr/lib/chromium/chrome-sandbox
cat > /tmp/chr-prova.sh <<'EOS'
#!/bin/sh
cd /tmp
exec timeout 300 chromium --headless=new --disable-gpu --use-gl=disabled --user-data-dir="$HOME/cr-prova" --remote-debugging-port=9222 about:blank
EOS
chmod 755 /tmp/chr-prova.sh
su -s /bin/sh comum -c 'sh /tmp/chr-prova.sh' >/tmp/chromium.txt 2>&1 &
ok=1
for _ in $(seq 1 60); do sleep 5; curl -s -m 5 http://127.0.0.1:9222/json/version | grep -q Chrome && { ok=0; break; }; done
p $ok "chromium sobe como usuario comum e responde no DevTools"
curl -s -m 30 -X PUT "http://127.0.0.1:9222/json/new?about:blank" | grep -q '"url": "about:blank"'; p $? "chromium abre uma pagina"
sleep 10
uns=$(readlink /proc/1/ns/user); setuid=1
for pid in $(pgrep -u comum -f 'chromium --type='); do
  [ "$(readlink /proc/$pid/ns/user)" = "$uns" ] || { echo "filho $pid em outro user namespace"; setuid=2; }
  [ "$(readlink /proc/$pid/ns/pid)" != "$(readlink /proc/1/ns/pid)" ] && [ "$setuid" = 1 ] && setuid=0
done
[ "$setuid" = 0 ]; p $? "filhos do chromium em pid namespace proprio e no user namespace do init (sandbox setuid)"
grep -qiE 'No usable sandbox|running without the SUID sandbox' /tmp/chromium.txt && p 1 "sem aviso de sandbox ausente" || p 0 "sem aviso de sandbox ausente"
pkill -u comum -f chromium
exit $r
