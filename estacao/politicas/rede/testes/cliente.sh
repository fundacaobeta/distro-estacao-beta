#!/bin/bash
# Papel "estacao": aplica o firewall renderizado e tenta os contornos. Roda em conteiner com NET_ADMIN.
# Uso: cliente.sh EDICAO...   (padrao: lite comum escolar). Escreve a tabela em /resultados/rede.tsv.
# Esperado = o que o desenho promete (BLOQUEIA ou PASSA). "PASSA" tambem e resultado honesto: so e falha
# se o obtido diferir do esperado. Colunas: edicao, contorno, esperado, obtido, ok.
set -u
REDE=/rede; PAR=172.28.0.2; ORGAO=172.28.0.53
SAI=/resultados/rede.tsv; : > "$SAI"; FALHAS=0
DIG="dig +time=2 +tries=1 +short"
ip route add 8.8.8.8/32 via $PAR; ip route add 1.1.1.1/32 via $PAR; ip route add 203.0.113.7/32 via $PAR
cp /etc/resolv.conf /tmp/resolv.orig

# Consulta DNS valida (A teste.beta.test) em base64url, para o curl falar DoH de verdade.
Q=$(python3 -c "
import base64,struct
q=struct.pack('>HHHHHH',1,0x0100,1,0,0,0)+b''.join(bytes([len(x)])+x.encode() for x in 'teste.beta.test'.split('.'))+b'\\0'+struct.pack('>HH',1,1)
print(base64.urlsafe_b64encode(q).decode().rstrip('='))")
# tenta COMANDO...: imprime SAIU (funcionou) ou NEGADO (falhou ou expirou)
tenta() { if "$@" >/tmp/saida.txt 2>&1 && [ -s /tmp/saida.txt ]; then echo PASSA; else echo BLOQUEIA; fi; }
registra() { # ed contorno esperado obtido
  ok=ok; [ "$3" = "$4" ] || { ok=FALHA; FALHAS=$((FALHAS+1)); }
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$ok" >> "$SAI"
  printf '  [%s] %-8s %-52s esperado=%-8s obtido=%s\n' "$ok" "$1" "$2" "$3" "$4"
}
udp_tenta() { python3 - "$1" "$2" <<'P'
import socket,sys
s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.settimeout(1.5)
for _ in range(2):
    s.sendto(b"x",(sys.argv[1],int(sys.argv[2])))
    try: print(s.recv(100).decode()); sys.exit(0)
    except Exception: pass
sys.exit(1)
P
}
tcp_tenta() { python3 - "$1" "$2" <<'P'
import socket,sys
try:
    s=socket.create_connection((sys.argv[1],int(sys.argv[2])),timeout=2); print(s.recv(10).decode())
except Exception: sys.exit(1)
P
}
resolve_getent() { getent hosts teste.beta.test | awk '{print $1}'; }

# Stub local do resolvedor (loopback): prova que o loopback segue livre.
dnsmasq --no-resolv --no-hosts --bind-interfaces --listen-address=127.0.0.1 --address=/teste.beta.test/127.9.9.9 --pid-file=/tmp/dns-loc.pid

controle() {
  echo "== controle sem firewall (prova que o ambiente deixa passar tudo o que sera bloqueado) =="
  nft delete table inet beta 2>/dev/null
  r=$(tenta $DIG @8.8.8.8 teste.beta.test); registra sem-fw "dig @8.8.8.8" PASSA "$r"
  r=$(tenta $DIG +tls @1.1.1.1 teste.beta.test); registra sem-fw "dig @1.1.1.1 +tls" PASSA "$r"
  r=$(tenta $DIG +https @1.1.1.1 teste.beta.test); registra sem-fw "dig @1.1.1.1 +https (DoH)" PASSA "$r"
  r=$(tenta curl -sk --http2 --max-time 3 "https://8.8.8.8/dns-query?dns=$Q"); registra sem-fw "curl DoH 8.8.8.8" PASSA "$r"
  r=$(tenta tcp_tenta 203.0.113.7 1194); registra sem-fw "tcp 1194 (OpenVPN)" PASSA "$r"
  r=$(tenta udp_tenta 203.0.113.7 51820); registra sem-fw "udp 51820 (WireGuard)" PASSA "$r"
  r=$(tenta $DIG @$ORGAO teste.beta.test); registra sem-fw "dig @orgao" PASSA "$r"
  sonda sem-fw PASSA PASSA
}

aplica() { # edicao
  nft delete table inet beta 2>/dev/null
  rm -rf /tmp/r; BETA_DNS_RESOLVEDORES_V4="$ORGAO" BETA_REDE_TI_SSH="$PAR/32" BETA_GESTAO_V4="10.20.5.10" \
    sh $REDE/renderizar.sh --edicao "$1" --vars $REDE/exemplo.env --saida /tmp/r >/dev/null || return 1
  nft -c -f /tmp/r/beta.nft && nft -f /tmp/r/beta.nft && nft -f /tmp/r/doh-sets.nft
}

bateria() { ed=$1
  echo "== edicao $ed =="
  aplica "$ed" || { registra "$ed" "aplicar firewall" PASSA BLOQUEIA; return; }
  registra "$ed" "nft -c e carga da tabela e dos conjuntos" PASSA PASSA
  # Funciona
  r=$(tenta $DIG @$ORGAO teste.beta.test); registra "$ed" "resolvedor do orgao (53)" PASSA "$r"
  r=$(tenta $DIG +tcp @$ORGAO teste.beta.test); registra "$ed" "resolvedor do orgao (53/tcp)" PASSA "$r"
  r=$(tenta $DIG +tls @$ORGAO teste.beta.test); registra "$ed" "resolvedor do orgao (DoT 853)" PASSA "$r"
  r=$(tenta $DIG @127.0.0.1 teste.beta.test); registra "$ed" "stub local em loopback" PASSA "$r"
  r=$(tenta tcp_tenta $ORGAO 88); registra "$ed" "Kerberos 88 na rede interna" PASSA "$r"
  r=$(tenta tcp_tenta $ORGAO 389); registra "$ed" "LDAP 389 na rede interna" PASSA "$r"
  # Contornos de resolvedor (CA7)
  r=$(tenta $DIG @8.8.8.8 teste.beta.test); registra "$ed" "dig @8.8.8.8" BLOQUEIA "$r"
  r=$(tenta $DIG +tcp @8.8.8.8 teste.beta.test); registra "$ed" "dig +tcp @8.8.8.8" BLOQUEIA "$r"
  r=$(tenta $DIG +tls @1.1.1.1 teste.beta.test); registra "$ed" "dig @1.1.1.1 +tls (DoT)" BLOQUEIA "$r"
  r=$(tenta $DIG @203.0.113.7 teste.beta.test); registra "$ed" "dig @IP-desconhecido (53)" BLOQUEIA "$r"
  printf 'nameserver 8.8.8.8\n' > /etc/resolv.conf
  r=$(tenta resolve_getent); registra "$ed" "troca do /etc/resolv.conf para 8.8.8.8" BLOQUEIA "$r"
  printf 'nameserver %s\n' "$ORGAO" > /etc/resolv.conf
  r=$(tenta resolve_getent); registra "$ed" "resolv.conf do orgao resolve" PASSA "$r"
  cp /tmp/resolv.orig /etc/resolv.conf
  # DoH
  r=$(tenta $DIG +https @1.1.1.1 teste.beta.test); registra "$ed" "dig @1.1.1.1 +https (DoH real)" BLOQUEIA "$r"
  r=$(tenta curl -sk --http2 --max-time 3 "https://8.8.8.8/dns-query?dns=$Q"); registra "$ed" "curl endpoint DoH 8.8.8.8" BLOQUEIA "$r"
  # VPN por porta
  r=$(tenta tcp_tenta 203.0.113.7 1194); registra "$ed" "VPN OpenVPN tcp 1194" BLOQUEIA "$r"
  r=$(tenta udp_tenta 203.0.113.7 51820); registra "$ed" "VPN WireGuard udp 51820" BLOQUEIA "$r"
  # O que passa (fora do alcance, honesto)
  r=$(tenta $DIG +https @203.0.113.7 teste.beta.test); registra "$ed" "DoH em IP fora da lista (203.0.113.7:443)" PASSA "$r"
  r=$(tenta curl -sk --http2 --max-time 3 "https://203.0.113.7/dns-query?dns=$Q"); registra "$ed" "IP literal na 443 (VPN/proxy em 443)" PASSA "$r"
  if [ "$ed" = escolar ]; then esp=BLOQUEIA; else esp=PASSA; fi
  r=$(tenta $DIG -p 5353 @203.0.113.7 teste.beta.test); registra "$ed" "DNS em porta alternativa 5353" $esp "$r"
  r=$(tenta tcp_tenta 203.0.113.7 22); registra "$ed" "SSH de saida (tcp 22)" $esp "$r"
  r=$(tenta tcp_tenta 203.0.113.7 8080); registra "$ed" "tcp 8080 qualquer" $esp "$r"
  # Atualizacao do conjunto sem recarregar a tabela
  printf '203.0.113.7  # provedor de teste\n9.9.9.9\n1.1.1.1\n%s  # resolvedor do orgao por engano\n' "$ORGAO" > /tmp/fix4.txt
  printf '2001:db8::1\n' > /tmp/fix6.txt
  sh $REDE/atualizar-doh.sh --baixar --url4 file:///tmp/fix4.txt --url6 file:///tmp/fix6.txt --minimo 3 --excluir "$ORGAO" --saida /tmp/doh-novo.nft
  nft -f /tmp/doh-novo.nft
  r=$(tenta $DIG +https @203.0.113.7 teste.beta.test); registra "$ed" "apos atualizar-doh.sh: DoH em 203.0.113.7" BLOQUEIA "$r"
  r=$(tenta $DIG @$ORGAO teste.beta.test); registra "$ed" "resolvedor do orgao na lista e excluido" PASSA "$r"
  cp /tmp/doh-novo.nft /tmp/doh-antes.nft
  sh $REDE/atualizar-doh.sh --baixar --url4 file:///tmp/fix4.txt --url6 file:///tmp/fix6.txt --minimo 50 --saida /tmp/doh-novo.nft 2>/dev/null; rc=$?
  [ $rc -ne 0 ] && cmp -s /tmp/doh-novo.nft /tmp/doh-antes.nft && r=BLOQUEIA || r=PASSA
  registra "$ed" "lista curta demais e recusada, arquivo anterior fica" BLOQUEIA "$r"
  sonda "$ed" PASSA BLOQUEIA
  # Convivencia com firewalld: outra tabela, prioridade 0, que ACEITA tudo. O nosso drop tem de continuar valendo.
  nft add table inet outro_fw
  nft add chain inet outro_fw saida '{ type filter hook output priority 0; policy accept; }'
  nft add rule inet outro_fw saida accept
  r=$(tenta $DIG @8.8.8.8 teste.beta.test); registra "$ed" "outra tabela com accept nao reabre o DNS externo" BLOQUEIA "$r"
  nft delete table inet outro_fw
  # Contadores: a regra de DNS externo contou pacotes
  n=$(nft -j list table inet beta 2>/dev/null | python3 -c '
import json,sys
d=json.load(sys.stdin); t=0
for o in d["nftables"]:
    r=o.get("rule")
    if r and any("log" in e and "beta-nft:dns-externo" in e["log"].get("prefix","") or "counter" in e for e in r["expr"]) and any("log" in e for e in r["expr"]):
        for e in r["expr"]:
            if "counter" in e: t+=e["counter"]["packets"]
print(t)')
  [ "${n:-0}" -gt 0 ] && r=PASSA || r=BLOQUEIA; registra "$ed" "contador das regras com log registrou pacotes" PASSA "$r"
}

# Entrada: quem sonda e o conteiner "internet" (par_sonda.sh), de fora. O cliente avisa com
# /resultados/pronto-ED e espera /resultados/feito-ED.
sonda() { ed=$1; esp22=$2; esp8000=$3
  rm -f /resultados/feito-"$ed" /resultados/sonda-"$ed".txt; touch /resultados/pronto-"$ed"
  i=0; while [ ! -f /resultados/feito-"$ed" ] && [ $i -lt 60 ]; do sleep 1; i=$((i+1)); done
  [ -f /resultados/feito-"$ed" ] || { registra "$ed" "sonda de entrada respondeu" PASSA BLOQUEIA; return; }
  r=$(grep '^ssh22 ' /resultados/sonda-"$ed".txt | cut -d' ' -f2); registra "$ed" "entrada SSH 22 vinda da rede da TI" "$esp22" "$r"
  r=$(grep '^tcp8000 ' /resultados/sonda-"$ed".txt | cut -d' ' -f2); registra "$ed" "entrada tcp 8000 (servico aberto pelo usuario)" "$esp8000" "$r"
  r=$(grep '^ping ' /resultados/sonda-"$ed".txt | cut -d' ' -f2); registra "$ed" "ping de entrada (ICMP echo)" PASSA "$r"
}
# Ouvintes de entrada do cliente (22 e 8000), ligados em todas as interfaces.
python3 - <<'P' &
import socketserver, threading, time
class H(socketserver.BaseRequestHandler):
    def handle(self): self.request.sendall(b"TCP-OK\n")
class S(socketserver.ThreadingTCPServer): allow_reuse_address = True
for p in (22, 8000): threading.Thread(target=S(("0.0.0.0", p), H).serve_forever, daemon=True).start()
time.sleep(3600)
P
sleep 1

controle
for ed in "$@"; do bateria "$ed"; done
echo "falhas: $FALHAS"
[ "$FALHAS" -eq 0 ]
