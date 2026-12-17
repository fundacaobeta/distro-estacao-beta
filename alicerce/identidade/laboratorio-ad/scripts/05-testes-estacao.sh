#!/bin/sh
# T3 (login offline) e T4 (tempo de revogação online e offline). Imprime uma linha por medida; tempos em segundos.
set -eu; . "$(dirname "$0")/lib.sh"
agora() { python3 -c 'import time;print("%.3f"%time.time())'; }
dif() { python3 -c "print('%.1f'%($2-$1))"; }
# autentica pela pilha PAM (login) da estação; saída 0 = aceito
auth() { sest sh -c "printf '%s\n' '$(senha "$1")' | timeout 90 pamtester login '$1' authenticate acct_mgmt >/dev/null 2>&1"; }
authsenha() { sest sh -c "printf '%s\n' '$2' | timeout 90 pamtester login '$1' authenticate acct_mgmt >/dev/null 2>&1"; }
espera_dc() { i=0; until sdc smbclient -L localhost -N >/dev/null 2>&1; do i=$((i+1)); [ $i -gt 60 ] && return 1; sleep 1; done; }
res() { printf '%-58s %s\n' "$1" "$2"; }
sdc samba-tool user enable revoga.on >/dev/null; sdc samba-tool user enable revoga.off >/dev/null
# cache do SSSD zerado: ninguém é "conhecido" até logar online
sest sh -c 'systemctl stop sssd; rm -rf /var/lib/sss/db/* /var/lib/sss/mc/*; systemctl start sssd; sleep 2'

echo "## T3: login offline"
auth carla.saude && res "online: carla.saude (grava credencial no cache)" ok
auth ana.ti && res "online: ana.ti (grava credencial no cache)" ok
auth revoga.off && res "online: revoga.off (grava credencial no cache)" ok
docker stop -t 2 $DC >/dev/null
t=$(agora); if auth carla.saude; then res "offline 1ª tentativa, conhecido (carla.saude), senha certa" "aceito em $(dif $t $(agora))s"; else res "offline 1ª tentativa, conhecido" "RECUSADO em $(dif $t $(agora))s"; fi
t=$(agora); if auth carla.saude; then res "offline 2ª tentativa, conhecido" "aceito em $(dif $t $(agora))s"; else res "offline 2ª tentativa, conhecido" "RECUSADO"; fi
t=$(agora); if authsenha carla.saude 'SenhaErrada1!x'; then res "offline, conhecido, senha ERRADA" "ACEITO (falha)"; else res "offline, conhecido, senha errada" "recusado em $(dif $t $(agora))s"; fi
t=$(agora); if auth novo.offline; then res "offline, usuário novo (novo.offline), senha certa" "ACEITO (falha)"; else res "offline, usuário novo, senha certa" "recusado em $(dif $t $(agora))s"; fi
sest id carla.saude >/dev/null 2>&1 && res "offline: id carla.saude (cache de identidade)" ok || res "offline: id carla.saude" falhou
sest id novo.offline >/dev/null 2>&1 && res "offline: id novo.offline" "resolvido (falha)" || res "offline: id novo.offline" "não existe no cache"
sest sh -c "printf '%s\n' '$(senha ana.ti)' | su -s /bin/sh ana.ti -c 'sudo -S -k -l 2>&1' | grep -q 'ALL : ALL'" && res "offline: sudo de ana.ti (beta-ti)" ok || res "offline: sudo de ana.ti" falhou
docker start $DC >/dev/null; t0=$(agora); espera_dc; res "DC voltou a responder LDAP" "$(dif $t0 $(agora))s"
t1=$(agora); n=0; until auth novo.offline; do n=$((n+1)); [ $n -gt 60 ] && break; sleep 1; done
res "DC de volta: usuário novo passa a logar após" "$(dif $t1 $(agora))s ($n recusas)"

echo "## T4: revogação"
auth revoga.on || res "online: revoga.on antes da revogação" "RECUSADO (falha)"
t0=$(agora); sdc samba-tool user disable revoga.on >/dev/null; n=0
while auth revoga.on; do n=$((n+1)); [ $n -gt 120 ] && break; sleep 1; done
res "ONLINE: da desativação até a recusa (inclui a tentativa)" "$(dif $t0 $(agora))s ($n aceites antes)"
sest id revoga.on >/dev/null 2>&1 && res "online: id revoga.on após desativar" "ainda resolve (identidade em cache)" || res "online: id revoga.on" "não resolve"
auth revoga.off || res "online: revoga.off antes" "RECUSADO (falha)"
docker network disconnect $REDE $EST >/dev/null
sdc samba-tool user disable revoga.off >/dev/null
t=$(agora); if auth revoga.off; then res "OFFLINE: revoga.off já desativada no DC, estação isolada" "aceita em $(dif $t $(agora))s (cache)"; else res "OFFLINE: revoga.off isolada" "recusada"; fi
docker network connect --ip $IP_EST $REDE $EST >/dev/null
sest sh -c "printf 'search $DOMINIO\nnameserver $IP_DC\n' > /etc/resolv.conf"
t0=$(agora); n=0
while auth revoga.off; do n=$((n+1)); [ $n -gt 90 ] && break; sleep 2; done
res "OFFLINE: da volta da rede até a recusa" "$(dif $t0 $(agora))s ($n aceites, sondagem a cada ~2s)"
sdc samba-tool user enable revoga.on >/dev/null; sdc samba-tool user enable revoga.off >/dev/null
