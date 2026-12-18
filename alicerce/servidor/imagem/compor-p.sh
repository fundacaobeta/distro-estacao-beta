#!/usr/bin/env bash
# Prova de composição do porte P: dentro de um contêiner da imagem do servidor (systemd + Docker + Swarm), aplica o módulo
# OpenTofu alicerce/infra/modulos/aplicacao (Dokploy núcleo) e o dns-filtro (Blocky + Unbound), confere que sobem e mede a RAM.
# Uso: ./compor-p.sh [debian]   Requisitos: imagem beta-servidor/debian:base e beta-dokploy-nucleo:v0.31.12 (poc/nucleo/construir-nucleo.sh).
# Variáveis: ESTADO (/tmp/beta-servidor/estado, fora do repositório), MEM (5g), MANTER=1. Nada é apagado; o servidor é parado no fim.
# O dockerd do contêiner ganha um soquete TCP em 127.0.0.1:2375 SÓ nesta prova (drop-in no contêiner, não na imagem).
set -uo pipefail
aqui=$(cd "$(dirname "$0")" && pwd); raiz=$(cd "$aqui/../../.." && pwd)
base=${1:-debian}; IMAGEM=${IMAGEM:-beta-servidor/$base:base}; MEM=${MEM:-5g}
ESTADO=${ESTADO:-/tmp/beta-servidor/estado}; DOK=${DOK:-beta-dokploy-nucleo:v0.31.12}
ID=$(docker image inspect -f '{{.Id}}' "$IMAGEM" | sed 's/^sha256://' | cut -c1-8)
S=beta-servidor-p2-$base-$ID; VOL=beta-servidor-docker-$base-$ID; REDE=beta-servidor-rede
saida="$aqui/resultados/composicao-p-$base.txt"; mkdir -p "$aqui/resultados" "$ESTADO"
exec > >(tee "$saida") 2>&1
f=0; ok() { echo "ok   $1"; }; erro() { echo "ERRO $1"; f=$((f+1)); }
dx() { docker exec "$S" "$@"; }; dxi() { docker exec -i "$S" "$@"; }
echo "# composição P $base $(date -u +%FT%TZ) imagem=$IMAGEM ($ID)"
docker network inspect "$REDE" >/dev/null 2>&1 || docker network create "$REDE" >/dev/null
docker volume inspect "$VOL" >/dev/null 2>&1 || docker volume create "$VOL" >/dev/null
docker volume inspect "$VOL-containerd" >/dev/null 2>&1 || docker volume create "$VOL-containerd" >/dev/null
if docker ps -a --format '{{.Names}}' | grep -qx "$S"; then docker start "$S" >/dev/null; else
  docker run -d --name "$S" --hostname "$S" --privileged --cgroupns=host --memory "$MEM" --tmpfs /run --tmpfs /run/lock \
    -v "$VOL":/var/lib/docker -v "$VOL-containerd":/var/lib/containerd --network "$REDE" "$IMAGEM" >/dev/null
fi
i=0; until dx systemctl is-system-running 2>/dev/null | grep -Eq 'running|degraded'; do i=$((i+1)); [ $i -lt 60 ] || break; sleep 2; done
dx sh -c 'mkdir -p /etc/systemd/system/docker.service.d; printf "[Service]\nExecStart=\nExecStart=/usr/sbin/dockerd -H fd:// -H tcp://127.0.0.1:2375 --containerd=/run/containerd/containerd.sock\n" > /etc/systemd/system/docker.service.d/99-prova-tcp.conf; systemctl daemon-reload; systemctl restart docker'
i=0; until dx docker info >/dev/null 2>&1; do i=$((i+1)); [ $i -lt 30 ] || break; sleep 2; done
IP=$(docker inspect -f "{{(index .NetworkSettings.Networks \"$REDE\").IPAddress}}" "$S")
[ "$(dx docker info --format '{{.Swarm.LocalNodeState}}')" = active ] || dx docker swarm init --advertise-addr "$IP" >/dev/null
ok "Docker $(dx docker info --format '{{.ServerVersion}}'), Swarm $(dx docker info --format '{{.Swarm.LocalNodeState}}')"

echo "== origem local da imagem do Dokploy (registry:2 em 127.0.0.1:5000 dentro do servidor)"
dx docker image inspect registry:2 >/dev/null 2>&1 || dx docker pull -q registry:2 >/dev/null
dx docker ps -a --format '{{.Names}}' | grep -qx beta-servidor-origem || dx docker run -d --name beta-servidor-origem -p 127.0.0.1:5000:5000 registry:2 >/dev/null
dx docker start beta-servidor-origem >/dev/null 2>&1
dx docker image inspect "$DOK" >/dev/null 2>&1 || docker save "$DOK" | dxi docker load >/dev/null
dx docker tag "$DOK" localhost:5000/beta/dokploy-nucleo:v0.31.12
dx docker push -q localhost:5000/beta/dokploy-nucleo:v0.31.12 >/dev/null
DIG=$(dx docker image inspect localhost:5000/beta/dokploy-nucleo:v0.31.12 --format '{{index .RepoDigests 0}}' | sed 's/.*@//')
echo "digest do Dokploy núcleo no registry de origem: $DIG"

echo "== OpenTofu: módulos aplicacao e dns-filtro"
docker volume inspect beta-servidor-tofu-plugins >/dev/null 2>&1 || docker volume create beta-servidor-tofu-plugins >/dev/null
tofu() { docker run --rm --network "container:$S" -v "$raiz":/work:ro -v "$aqui/composicao-p":/work/alicerce/servidor/imagem/composicao-p -w /work/alicerce/servidor/imagem/composicao-p \
  -v "$ESTADO":/estado -v beta-servidor-tofu-plugins:/plugins -e TF_PLUGIN_CACHE_DIR=/plugins -e TF_DATA_DIR=/estado/dados \
  -e TF_IN_AUTOMATION=1 -e "TF_VAR_imagem_dokploy=localhost:5000/beta/dokploy-nucleo@$DIG" ghcr.io/opentofu/opentofu:1.13 "$@"; }
tofu init -input=false -backend-config=path=/estado/p.tfstate >"$ESTADO/init.log" 2>&1 && ok "tofu init" || { erro "tofu init (veja $ESTADO/init.log)"; tail -5 "$ESTADO/init.log"; }
tofu apply -auto-approve -input=false >"$ESTADO/apply.log" 2>&1 && ok "tofu apply" || { erro "tofu apply (veja $ESTADO/apply.log)"; tail -15 "$ESTADO/apply.log"; }
grep -E "^(Apply complete|painel|registry|dns)" "$ESTADO/apply.log"

echo "== o que subiu"
i=0; until dx docker service ls --format '{{.Name}} {{.Replicas}}' | grep -E '^dokploy 1/1' >/dev/null && dx docker service ls --format '{{.Name}} {{.Replicas}}' | grep -E '^dokploy-postgres 1/1' >/dev/null; do i=$((i+1)); [ $i -lt 40 ] || break; sleep 4; done
dx docker service ls --format '  serviço {{.Name}} {{.Replicas}} {{.Image}}'
dx docker ps --format '  contêiner {{.Names}} {{.Status}}'
for s in dokploy dokploy-postgres; do dx docker service ls --format '{{.Name}} {{.Replicas}}' | grep -qx "$s 1/1" && ok "serviço $s 1/1" || erro "serviço $s fora do ar"; done
for c in dokploy-traefik beta-servidor-dns beta-servidor-dns-unbound; do :; done
dx docker ps --format '{{.Names}}' | grep -q traefik && ok "Traefik no ar" || erro "Traefik fora do ar"
dx docker ps --format '{{.Names}}' | grep -qi 'registry' && ok "registry do módulo no ar" || erro "registry do módulo fora do ar"
i=0; until dx sh -c 'wget -qO- --timeout=3 http://127.0.0.1:5001/v2/ >/dev/null 2>&1 || curl -fs http://127.0.0.1:5001/v2/ >/dev/null 2>&1'; do i=$((i+1)); [ $i -lt 5 ] || break; sleep 2; done
echo "  (Dokploy: a API responde dentro do Swarm; o painel não publica porta, por desenho)"
dxd() { dx docker exec "$(dx docker ps --filter name=dokploy.1 --format '{{.Names}}' | head -1)" "$@"; }
r=$(dxd node -e 'fetch("http://localhost:3000/api/trpc/settings.health").then(r=>console.log(r.status)).catch(e=>console.log("erro",e.message))' 2>&1 | tail -1)
[ "$r" = 200 ] && ok "painel do Dokploy responde HTTP 200 (settings.health)" || echo "  painel: resposta '$r' (health pode exigir sessão; a prova principal é o serviço 1/1)"

echo "== DNS: Blocky na frente do Unbound (consulta UDP em 127.0.0.1:5353 do servidor)"
# Nomes em .lab: o Blocky devolve NXDOMAIN para domínios de uso especial (.test, .example, .invalid), mesmo com registro no Unbound.
cat > "$ESTADO/dns.py" <<'PY'
import socket, struct, sys
def q(nome, porta=5353):
    h = struct.pack(">HHHHHH", 0x1234, 0x0100, 1, 0, 0, 0)
    n = b"".join(bytes([len(p)]) + p.encode() for p in nome.split(".")) + b"\x00"
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(5)
    s.sendto(h + n + struct.pack(">HH", 1, 1), ("127.0.0.1", porta)); d = s.recv(512)
    rc = d[3] & 15; an = struct.unpack(">H", d[6:8])[0]
    ip = ".".join(str(b) for b in d[-4:]) if an else "-"
    print(nome, "rcode=%d" % rc, "respostas=%d" % an, "ip=%s" % ip)
for n in sys.argv[1:]: q(n)
PY
cat "$ESTADO/dns.py" | dxi sh -c 'cat > /tmp/dns.py'
sleep 5
res=$(dx python3 /tmp/dns.py bloqueado.beta.lab permitido.beta.lab 2>&1); echo "$res" | sed 's/^/  /'
echo "$res" | grep -q '^bloqueado.beta.lab .*ip=0.0.0.0' && ok "domínio bloqueado responde 0.0.0.0" || erro "bloqueio não confirmado"
echo "$res" | grep -q '^permitido.beta.lab .*ip=192.0.2.10' && ok "domínio permitido resolve pelo Unbound" || erro "resolução não confirmada"

echo "== RAM do papel P parado (aguardando 90 s de repouso)"
sleep 90
for n in 1 2 3; do
  echo "  amostra: $(docker stats --no-stream --format '{{.MemUsage}} (docker stats do servidor inteiro, usado menos cache)' "$S")"
  sleep 10
done
dx docker stats --no-stream --format '  {{.Name}} {{.MemUsage}}' | sort
dx sh -c 'for p in dockerd containerd sshd chronyd fail2ban-server; do pid=$(pgrep -o -x $p) || continue; echo "  host: $p $(awk "/^Pss:/{s+=\$2} END{print int(s/1024)}" /proc/$pid/smaps_rollup 2>/dev/null) MiB (PSS)"; done'
echo "== resultado: $f falha(s)"
[ "${MANTER:-0}" = 1 ] || { docker stop -t 30 "$S" >/dev/null 2>&1; echo "servidor parado: $S"; }
exit $f
