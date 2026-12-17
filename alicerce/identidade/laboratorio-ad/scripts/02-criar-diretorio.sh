#!/bin/sh
# Cria grupos, usuários, a OU de máquinas e a conta delegada svc-ingresso (MachineAccountQuota=0). Idempotente.
set -eu; . "$(dirname "$0")/lib.sh"
gerar() { openssl rand -base64 18 | tr -d '/+=' | sed 's/$/aA1!/'; }
grupo() { sdc samba-tool group show "$1" >/dev/null 2>&1 || sdc samba-tool group add "$1" >/dev/null; }
usuario() { # nome nome sobrenome [grupos...]
  u=$1; gn=$2; sn=$3; shift 3
  if ! sdc samba-tool user show "$u" >/dev/null 2>&1; then
    p=$(gerar); printf '%s' "$p" > "$ESTADO/senha-$u"; chmod 600 "$ESTADO/senha-$u"
    sdc samba-tool user create "$u" "$p" --given-name="$gn" --surname="$sn" --mail-address="$u@$DOMINIO" >/dev/null
    sdc samba-tool user setexpiry "$u" --noexpiry >/dev/null
  fi
  for g in "$@"; do sdc samba-tool group addmembers "$g" "$u" >/dev/null 2>&1 || true; done
}
for g in beta-admin-tenant beta-auditor beta-estagiario beta-gestor beta-servidor beta-suporte beta-ti \
         sec-administracao sec-atendimento sec-educacao sec-saude org-gabinete TI-Prefeitura Servidores; do grupo "$g"; done
usuario ana.ti Ana Tecnica beta-ti TI-Prefeitura beta-servidor sec-administracao
usuario bruno.suporte Bruno Suporte beta-suporte beta-servidor sec-atendimento
usuario carla.saude Carla Saude beta-servidor Servidores sec-saude
usuario diego.gabinete Diego Gabinete beta-gestor org-gabinete sec-administracao
usuario eva.estagio Eva Estagio beta-estagiario sec-educacao
usuario tipref.so Tiago Prefeitura TI-Prefeitura
usuario revoga.on Rita Online beta-servidor sec-saude
usuario revoga.off Ravi Offline beta-servidor sec-saude
usuario novo.offline Nina Nova beta-servidor sec-saude
usuario svc-keycloak Servico Keycloak
# Máquinas: OU própria; a cota de ingresso do domínio vai a zero (CA9)
sdc samba-tool ou list | grep -qx "OU=Estacoes" || sdc samba-tool ou create "OU=Estacoes" >/dev/null
usuario svc-ingresso Servico Ingresso
sdc sh -c "printf 'dn: $BASE_DN\nchangetype: modify\nreplace: ms-DS-MachineAccountQuota\nms-DS-MachineAccountQuota: 0\n' | ldbmodify -H /var/lib/samba/private/sam.ldb --option='dsdb:schema update allowed=true' /dev/stdin" >/dev/null
SID=$(sdc samba-tool user show svc-ingresso --attributes=objectSid | sed -n 's/^objectSid: //p')
COMPUTER=bf967a86-0de6-11d0-a285-00aa003049e2
# CreateChild de computer na OU; mais leitura/escrita nas propriedades e redefinição de senha só nos computadores filhos
sdc samba-tool dsacl set --objectdn="OU=Estacoes,$BASE_DN" \
  --sddl="(OA;CI;CC;$COMPUTER;;$SID)(OA;CIIO;RPWPCR;;$COMPUTER;$SID)" >/dev/null
echo "diretório criado; MachineAccountQuota=$(sdc samba-tool domain passwordsettings show >/dev/null; sdc ldbsearch -H /var/lib/samba/private/sam.ldb -b "$BASE_DN" -s base ms-DS-MachineAccountQuota | sed -n 's/^ms-DS-MachineAccountQuota: //p')"
# Zona reversa com PTR do DC: o adcli resolve o IP do DC para um nome antes do Kerberos (AD real tem a zona)
PW=$(senha administrator)
sdc samba-tool dns zonecreate dc1 77.29.172.in-addr.arpa -U "administrator%$PW" >/dev/null 2>&1 || true
sdc samba-tool dns add dc1 77.29.172.in-addr.arpa 10 PTR "$FQDN" -U "administrator%$PW" >/dev/null 2>&1 || true
