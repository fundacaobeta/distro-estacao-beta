#!/bin/bash
# Gera amostras REAIS de log (sudo, pkexec, polkitd, kernel/nftables) com as politicas da Beta aplicadas.
# Roda em conteiner PRIVILEGIADO da imagem de ferramentas, com a pasta politicas/ montada em /politicas (somente leitura)
# e a pasta de saida em /amostras. fapolicyd e USBGuard nao geram evento util em conteiner (fanotify e
# dispositivo USB indisponiveis): suas amostras vem do codigo-fonte, ver README.
# Troca so o que e do ambiente: nome da maquina (estacao-01) e data fixa nao sao reescritas; o horario e o do teste.
set -u
SAIDA=/amostras; HOST=estacao-01
getent group beta-ti >/dev/null || groupadd beta-ti
id comum >/dev/null 2>&1 || useradd -m -u 2001 comum
id ti >/dev/null 2>&1 || useradd -m -u 2002 -G beta-ti ti
echo 'ti:senha-de-teste' | chpasswd
# Captura do syslog, como no test_sistema.sh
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
# sudo: TI (permitido) e comum (negado)
runuser -u comum -- bash -c 'echo errada | sudo -S -p "" /usr/bin/id' >/dev/null 2>&1
runuser -u comum -- bash -c 'echo errada | sudo -S -p "" /usr/bin/apt update' >/dev/null 2>&1
runuser -u ti -- bash -c 'echo senha-de-teste | sudo -S -p "" /usr/bin/id' >/dev/null 2>&1
# pkexec e polkit: comum (negado pela regra da Beta)
runuser -u comum -- pkexec /bin/true >/dev/null 2>&1
runuser -u comum -- bash -c 'pkcheck --action-id org.estacaobeta.rede.configurar --process $$' >/dev/null 2>&1
runuser -u ti -- bash -c 'pkcheck --action-id org.estacaobeta.rede.configurar --process $$' >/dev/null 2>&1
sleep 1
# nftables: aplica o firewall da Beta com log do kernel (se o kernel logar em netns de conteiner)
sysctl -qw net.netfilter.nf_log_all_netns=1 2>/dev/null
cp /proc/sys/net/netfilter/nf_log_all_netns /tmp/nf_log_flag 2>/dev/null
sh /politicas/rede/renderizar.sh --edicao comum --vars /politicas/rede/exemplo.env --saida /tmp/r >/dev/null
nft -f /tmp/r/beta.nft && nft -f /tmp/r/doh-sets.nft
ip route add 203.0.113.9/32 dev lo 2>/dev/null
for i in 1 2 3; do python3 -c "
import socket
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.sendto(b'x',('8.8.8.8',53))" 2>/dev/null; done
python3 -c "
import socket
s=socket.socket(); s.settimeout(1)
try: s.connect(('1.1.1.1',443))
except Exception: pass"
python3 -c "
import socket
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.sendto(b'x',('203.0.113.50',51820))" 2>/dev/null
sleep 1
dmesg 2>/dev/null | grep 'beta-nft:' | tail -8 > /tmp/kernel.raw
# Converte "<PRI>Mon DD HH:MM:SS prog[pid]: msg" em "Mon DD HH:MM:SS HOST prog[pid]: msg" (formato que o journald entrega ao Wazuh)
conv() { sed -E "s/^<[0-9]+>//; s/^([A-Z][a-z]{2} +[0-9]+ [0-9:]{8}) /\1 $HOST /" "$1"; }
conv /tmp/syslog.raw | tr -d '\000' > "$SAIDA/syslog-bruto.log"
grep -a ' sudo' "$SAIDA/syslog-bruto.log" | grep -a -v 'pam_' > "$SAIDA/sudo.log"
grep -a ' pkexec' "$SAIDA/syslog-bruto.log" > "$SAIDA/pkexec.log"
# polkit.log() das regras vai para a SAIDA PADRAO do polkitd (nao para o syslog). No systemd a saida padrao do
# servico vai ao journal com identificador "polkitd"; aqui montamos a linha no formato que o journald entrega.
PID=$(pgrep -x polkitd | head -1)
grep -a '^beta-trava' /tmp/polkitd.out | while read -r l; do echo "$(date '+%b %e %H:%M:%S') $HOST polkitd[$PID]: $l"; done > "$SAIDA/polkit.log"
cp /tmp/polkitd.out "$SAIDA/polkitd.stdout.txt"
cp /tmp/kernel.raw "$SAIDA/kernel-nft.bruto.txt"
echo "nf_log_all_netns=$(cat /tmp/nf_log_flag 2>/dev/null)" > "$SAIDA/kernel-nft.info.txt"
wc -l "$SAIDA"/*.log "$SAIDA"/kernel-nft.bruto.txt
