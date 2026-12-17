#!/usr/bin/env bash
# bancada-titulo: Firewall nftables no kernel real (DNS, DoT, DoH, VPN por porta, entrada) em namespaces de rede
# bancada-tempo: 5-10 min
# bancada-risco: rede
# bancada-requer: root nao-conteiner
# bancada-comandos: nft ip unshare mount dig curl dnsmasq dnsdist stunnel4 openssl python3 ping sha256sum
# bancada-pacotes-debian: nftables iproute2 util-linux bind9-dnsutils curl dnsmasq-base dnsdist stunnel4 openssl python3 iputils-ping
# bancada-pacotes-fedora: nftables iproute util-linux bind-utils curl dnsmasq dnsdist stunnel openssl python3 iputils
# bancada-nota: usa dois namespaces de rede (beta-cli e beta-par) ligados por um par veth. As regras nft valem so dentro do namespace beta-cli; a tabela nft e a rede do hospedeiro nao sao tocadas (o modulo confere isso). Ao instalar dnsdist/stunnel, desative os servicos que o pacote liga (systemctl disable --now dnsdist stunnel4).
#
# Reaproveita estacao/politicas/rede/testes/{par.sh,cliente.sh}, escritos para dois conteineres Docker, mudando so
# os caminhos (/rede, /testes, /resultados) numa copia temporaria. Os esperados sao os do dono do dominio.
# Uso: sudo lab/bancada-x86/modulos/03-rede.sh        EDICOES="lite comum escolar"
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "03-rede" "$0"

EDICOES=${EDICOES:-lite comum escolar}
REDE_DIR=$(b_repo estacao/politicas/rede)
[ -f "$REDE_DIR/testes/cliente.sh" ] || { b_teste repo-rede falha "estacao/politicas/rede/testes existe" "" "ausente"; b_fim; exit $?; }

if ! b_confirmar_descartavel "cria dois namespaces de rede (beta-cli, beta-par) e um par veth; sobe dnsmasq, dnsdist e stunnel nesses namespaces; nao altera a tabela nft nem a rede do hospedeiro"; then
  b_teste confirmacao pulado "Confirmacao de maquina descartavel" "" "" "a pessoa nao confirmou (ou nao ha terminal); nada foi alterado"
  b_fim 0; exit 0
fi

# Os arquivos temporarios ficam em /run (o namespace de montagem do teste cobre /tmp com um tmpfs vazio).
W=$(mktemp -d /run/beta-bancada-03.XXXXXX)
mkdir -p "$W/res" "$W/testes"
cp "$REDE_DIR"/testes/* "$W/testes/" 2>/dev/null
for f in par.sh cliente.sh par_servidores.py par_sonda.sh; do
  sed -e "s|^REDE=/rede;|REDE=$REDE_DIR;|" -e "s|/resultados|$W/res|g" -e "s|/testes/|$W/testes/|g" "$REDE_DIR/testes/$f" > "$W/testes/$f"
done
sed -i "s|^REDE=/rede;|REDE=$REDE_DIR;|" "$W/testes/cliente.sh"
chmod +x "$W/testes/"*.sh

limpa() {
  for ns in beta-par beta-cli; do
    ip netns pids "$ns" 2>/dev/null | xargs -r kill 2>/dev/null
  done
  sleep 1
  ip netns del beta-cli 2>/dev/null; ip netns del beta-par 2>/dev/null
  rm -rf "$W"
}
trap limpa EXIT INT TERM
ip netns del beta-cli 2>/dev/null; ip netns del beta-par 2>/dev/null

NFT_ANTES=$(nft list ruleset 2>/dev/null | sha256sum | cut -d' ' -f1)
b_teste kernel-nft info "Versao do nft e do kernel" "" "$(nft --version 2>&1 | head -1); kernel $AMB_KERNEL"

# --- topologia: cli(172.28.0.3) --- par(172.28.0.2; 8.8.8.8, 1.1.1.1, 203.0.113.7, 172.28.0.53)
if ! { ip netns add beta-par && ip netns add beta-cli \
     && ip link add eth0 netns beta-par type veth peer name eth0 netns beta-cli \
     && ip -n beta-par addr add 172.28.0.2/24 dev eth0 && ip -n beta-cli addr add 172.28.0.3/24 dev eth0 \
     && ip -n beta-par link set eth0 up && ip -n beta-cli link set eth0 up \
     && ip -n beta-par link set lo up && ip -n beta-cli link set lo up; } >"$W/ns.log" 2>&1; then
  b_teste topologia falha "Criar os namespaces e o par veth" "ip netns funciona" "$(tail -n 2 "$W/ns.log")"; b_fim; exit $?
fi
b_teste topologia ok "Namespaces beta-cli e beta-par criados e ligados por veth"

# papel "internet"
ip netns exec beta-par unshare -m sh -c "mount -t tmpfs tmpfs /tmp && exec sh $W/testes/par.sh" >"$W/par.log" 2>&1 &
i=0; until grep -q "par pronto" "$W/par.log" 2>/dev/null; do sleep 1; i=$((i+1)); [ $i -lt 40 ] || break; done
if ! grep -q "par pronto" "$W/par.log"; then
  b_teste par falha "O par (resolvedores, DoT, DoH, VPN de teste) sobe" "par pronto" "$(tail -n 3 "$W/par.log" | tr '\n' ' ')"
  b_fim; exit $?
fi
b_teste par ok "O par 'internet' (dnsmasq, stunnel, dnsdist, servidores TCP/UDP) sobe no namespace beta-par"

# papel "estacao": cliente.sh com /etc/resolv.conf e /tmp privados
ip netns exec beta-cli unshare -m bash -c "
  mount -t tmpfs tmpfs /tmp
  cp /etc/resolv.conf /tmp/resolv.base 2>/dev/null || echo 'nameserver 127.0.0.1' > /tmp/resolv.base
  mount --bind /tmp/resolv.base /etc/resolv.conf
  exec bash $W/testes/cliente.sh $EDICOES" >"$W/cli.log" 2>&1
RC=$?
tail -n 3 "$W/cli.log"
cp "$W/res/rede.tsv" "$B_DIR/rede.tsv" 2>/dev/null

# --- converte a tabela do dono (edicao, contorno, esperado, obtido, ok) em registros
n=0
if [ -s "$W/res/rede.tsv" ]; then
  while IFS=$'\t' read -r ed contorno esp obt ok; do
    n=$((n+1))
    id=$(printf 'rede.%s.%02d' "$ed" "$n")
    if [ "$ok" = ok ]; then b_teste "$id" ok "[$ed] $contorno" "$esp" "$obt"; else b_teste "$id" falha "[$ed] $contorno" "$esp" "$obt"; fi
  done < "$W/res/rede.tsv"
else
  b_teste cliente falha "cliente.sh produz a tabela de resultados" "rede.tsv" "vazio (saida 0=$RC); ultimas linhas: $(tail -n 3 "$W/cli.log" | tr '\n' ' ')"
fi
[ "$RC" -eq 0 ] && b_teste cliente-saida ok "cliente.sh terminou sem divergencia (falhas: 0)" || b_teste cliente-saida info "Codigo de saida do cliente.sh" "0" "$RC"

# --- o hospedeiro nao foi tocado
NFT_DEPOIS=$(nft list ruleset 2>/dev/null | sha256sum | cut -d' ' -f1)
[ "$NFT_ANTES" = "$NFT_DEPOIS" ] && b_teste hospedeiro-intocado ok "A tabela nft do hospedeiro e igual antes e depois" "mesmo hash" "igual" \
  || b_teste hospedeiro-intocado falha "A tabela nft do hospedeiro e igual antes e depois" "mesmo hash" "mudou"

b_humano 1 rede.firewalld "Se a maquina real usa firewalld ou ufw, instale a tabela renderizada (estacao/politicas/rede/renderizar.sh --edicao comum --vars estacao/politicas/rede/exemplo.env --saida DIR; sudo nft -f DIR/beta.nft) e rode 'nft list ruleset' e 'dig @8.8.8.8 example.com' ANTES de religar o firewalld." "O DNS para 8.8.8.8 continua bloqueado e 'nft list ruleset' mostra a tabela inet beta e a do firewalld lado a lado. Remova com: sudo nft delete table inet beta"
b_fim
