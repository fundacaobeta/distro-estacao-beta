#!/usr/bin/env bash
# Prova em contêiner com systemd: Docker com Swarm, nftables com a regra da rede de gestão, SSH só por chave, auditd.
# Uso: ./provar.sh [debian|fedora-bootc]   Variáveis: IMAGEM (beta-servidor/<base>:base), MEM (4g), MANTER=1 (não para o contêiner no fim).
# Nomes: contêiner beta-servidor-p-<base>-<id da imagem> (uma imagem nova gera contêiner e volume novos), rede beta-servidor-rede. Nada é apagado:
# o servidor é PARADO no fim; os clientes usam --rm e somem ao parar. A saída vai para resultados/prova-<base>.txt.
set -uo pipefail
aqui=$(cd "$(dirname "$0")" && pwd)
base=${1:-debian}
IMAGEM=${IMAGEM:-beta-servidor/$base:base}
MEM=${MEM:-4g}
CLIENTE=${CLIENTE:-beta-servidor/debian:base}   # imagem dos clientes SSH (precisa do cliente ssh)
ID=$(docker image inspect -f '{{.Id}}' "$IMAGEM" | sed 's/^sha256://' | cut -c1-8)
S=beta-servidor-p2-$base-$ID; REDE=beta-servidor-rede; VOL=beta-servidor-docker-$base-$ID
saida="$aqui/resultados/prova-$base.txt"; mkdir -p "$aqui/resultados"
f=0
exec > >(tee "$saida") 2>&1
ok()   { echo "ok   $1"; }
erro() { echo "ERRO $1"; f=$((f+1)); }
dx()   { docker exec "$S" "$@"; }
dxi()  { docker exec -i "$S" "$@"; }

echo "# prova $base $(date -u +%FT%TZ) imagem=$IMAGEM"
docker network inspect "$REDE" >/dev/null 2>&1 || docker network create "$REDE" >/dev/null
docker volume inspect "$VOL" >/dev/null 2>&1 || docker volume create "$VOL" >/dev/null
docker volume inspect "$VOL-containerd" >/dev/null 2>&1 || docker volume create "$VOL-containerd" >/dev/null
if grep -qx "$S" <<<"$(docker ps -a --format '{{.Names}}')"; then docker start "$S" >/dev/null; else
  docker run -d --name "$S" --hostname "$S" --privileged --cgroupns=host --memory "$MEM" --tmpfs /run --tmpfs /run/lock \
    -v "$VOL":/var/lib/docker -v "$VOL-containerd":/var/lib/containerd --network "$REDE" "$IMAGEM" >/dev/null
fi
i=0; until grep -Eq 'running|degraded' <<<"$(dx systemctl is-system-running 2>/dev/null)"; do i=$((i+1)); [ $i -lt 60 ] || break; sleep 2; done
echo "systemd: $(dx systemctl is-system-running 2>&1)"
dx systemctl --failed --no-legend 2>&1 | sed 's/^/  falhou: /'

echo "== verificador no sistema em execução"
dx /usr/libexec/beta/verificar-servidor --vivo || f=$((f+1))

echo "== SSH e rede de gestão"
dx fail2ban-client unban --all >/dev/null 2>&1 || true   # a prova pode ser repetida no mesmo contêiner
for c in beta-servidor-cliente-gestao beta-servidor-cliente-fora; do
  grep -qx "$c" <<<"$(docker ps -a --format '{{.Names}}')" || docker run --rm -d --name "$c" --network "$REDE" --entrypoint sleep "$CLIENTE" 3000 >/dev/null
done
IPG=$(docker inspect -f "{{(index .NetworkSettings.Networks \"$REDE\").IPAddress}}" beta-servidor-cliente-gestao)
IPF=$(docker inspect -f "{{(index .NetworkSettings.Networks \"$REDE\").IPAddress}}" beta-servidor-cliente-fora)
echo "cliente da gestão $IPG, cliente de fora $IPF"
docker exec beta-servidor-cliente-gestao sh -c 'rm -f /tmp/k /tmp/k.pub; ssh-keygen -q -t ed25519 -N "" -f /tmp/k'
docker exec beta-servidor-cliente-fora sh -c 'rm -f /tmp/k /tmp/k.pub; ssh-keygen -q -t ed25519 -N "" -f /tmp/k'
docker exec beta-servidor-cliente-gestao cat /tmp/k.pub | dxi sh -c 'cat > /etc/ssh/authorized_keys.d/beta-admin; chmod 644 /etc/ssh/authorized_keys.d/beta-admin'
# o cliente de fora também recebe uma chave válida: a única barreira que o separa é o firewall
docker exec beta-servidor-cliente-fora cat /tmp/k.pub | dxi sh -c 'cat >> /etc/ssh/authorized_keys.d/beta-admin'
printf 'define REDE_GESTAO_V4 = { 127.0.0.0/8, %s }\ndefine REDE_GESTAO_V6 = { ::1 }\ndefine REDE_CLUSTER_V4 = { 127.0.0.0/8 }\n' "$IPG" | dxi sh -c 'cat > /etc/beta/rede-gestao.nft'
dx systemctl reload beta-nftables.service && ok "firewall recarregado com a rede de gestão = $IPG" || erro "reload do firewall"
SSHO="-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=6 -o LogLevel=ERROR"
G=beta-servidor-cliente-gestao; X=beta-servidor-cliente-fora; D=$(docker inspect -f "{{(index .NetworkSettings.Networks \"$REDE\").IPAddress}}" "$S")
r=$(docker exec $G ssh $SSHO -i /tmp/k beta-admin@$D 'id -un; sudo -n id -un' 2>&1 | tr '\n' ' ')
[ "$r" = "beta-admin root " ] && ok "chave pela rede de gestão entra e usa sudo ($r)" || erro "login pela gestão: $r"
r=$(docker exec $G ssh $SSHO -i /tmp/k root@$D true 2>&1 | tail -1)
grep -q 'Permission denied' <<<"$r" && ok "root recusado mesmo com chave ($r)" || erro "root não foi recusado: $r"
r=$(docker exec $G ssh $SSHO -o PreferredAuthentications=password -o PubkeyAuthentication=no beta-admin@$D true 2>&1 | tail -1)
grep -q 'Permission denied (publickey)' <<<"$r" && ok "senha recusada, só chave ($r)" || erro "senha não foi recusada: $r"
docker exec $G sh -c 'rm -f /tmp/k2; ssh-keygen -q -t ed25519 -N "" -f /tmp/k2'
r=$(docker exec $G ssh $SSHO -i /tmp/k2 beta-admin@$D true 2>&1 | tail -1)
grep -Eq 'Permission denied|refused|closed' <<<"$r" && ok "chave desconhecida recusada ($r)" || erro "chave desconhecida aceita: $r"
sleep 4
dx fail2ban-client status sshd 2>&1 | sed 's/^/  /'
grep -q "$IPG" <<<"$(dx fail2ban-client status sshd 2>&1)" && ok "fail2ban baniu $IPG depois das falhas seguidas (ban local, no nftables)" || erro "fail2ban não baniu $IPG"
dx fail2ban-client unban --all >/dev/null 2>&1 || true
r=$(docker exec $X ssh $SSHO -i /tmp/k beta-admin@$D true 2>&1 | tail -1)
grep -qi 'timed out\|refused' <<<"$r" && ok "chave válida, mas de fora da rede de gestão: bloqueada pelo firewall ($r)" || erro "cliente de fora não foi bloqueado: $r"
dx nft list table inet beta_servidor | grep -E 'dport 22|policy drop|counter' | sed 's/^/  /'

echo "== Docker e Swarm"
dx docker info --format 'docker {{.ServerVersion}} cgroup={{.CgroupVersion}} driver={{.Driver}}'
dx docker swarm init --advertise-addr "$D" >/dev/null 2>&1 || true
[ "$(dx docker info --format '{{.Swarm.LocalNodeState}} {{.Swarm.ControlAvailable}}')" = "active true" ] && ok "Swarm ativo como manager" || erro "Swarm não ativo"
dx docker network inspect beta-servidor-ov >/dev/null 2>&1 || dx docker network create -d overlay beta-servidor-ov >/dev/null
dx docker service inspect beta-servidor-teste >/dev/null 2>&1 || dx docker service create --name beta-servidor-teste --network beta-servidor-ov registry:2 >/dev/null
i=0; until grep -qx '1/1' <<<"$(dx docker service ls --format '{{.Replicas}}')"; do i=$((i+1)); [ $i -lt 40 ] || break; sleep 3; done
dx docker service ls --format 'serviço {{.Name}} réplicas {{.Replicas}}'
grep -qx '1/1' <<<"$(dx docker service ls --format '{{.Replicas}}')" && ok "serviço Swarm 1/1 em rede overlay" || erro "serviço Swarm não ficou 1/1"
dx nft list table inet beta_servidor >/dev/null && ok "tabela da Beta intacta depois do Docker criar as dele" || erro "tabela da Beta sumiu"

echo "== auditd"
echo "auditd não roda em contêiner (o kernel recusa auditoria fora do namespace de PID inicial). Veja varrer-auditd.sh."
dx augenrules --check 2>&1 | head -3 | sed 's/^/  /' || true
dx sh -c 'cat /etc/audit/rules.d/*.rules | grep -c "^-[aw]"' | sed 's/^/  regras de auditoria nos arquivos: /'

echo "== RAM do sistema parado (systemd, dockerd, containerd, sshd, fail2ban, chrony, Swarm de 1 nó e o serviço registry:2)"
sleep 30
for _ in 1 2 3; do
  echo "  amostra: $(docker stats --no-stream --format '{{.MemUsage}} (docker stats, usado menos cache)' "$S")"
  sleep 8
done
dx sh -c 'for p in dockerd containerd sshd chronyd fail2ban-server systemd-journald systemd; do pid=$(pgrep -o -x $p) || continue; echo "  PSS $p: $(awk "/^Pss:/{s+=\$2} END{print int(s/1024)}" /proc/$pid/smaps_rollup 2>/dev/null) MiB"; done'
echo "== resultado: $f falha(s)"
[ "${MANTER:-0}" = 1 ] || { docker stop -t 20 "$S" beta-servidor-cliente-gestao beta-servidor-cliente-fora >/dev/null 2>&1; echo "contêineres parados"; }
exit $f
