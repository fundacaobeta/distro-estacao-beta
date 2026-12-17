#!/bin/sh
# Gera doh-sets.nft: os conjuntos doh4 e doh6 da tabela "inet beta".
# O arquivo gerado esvazia e repoe os conjuntos numa unica transacao (nft -f), sem recarregar a tabela.
#
#   atualizar-doh.sh --semente --saida ARQ [--excluir "IPS"]
#       usa doh-semente-ipv4.txt e doh-semente-ipv6.txt, versionados aqui (lista minima).
#   atualizar-doh.sh --baixar --saida ARQ [--excluir "IPS"] [--url4 URL] [--url6 URL] [--minimo N]
#       baixa a lista ampla da comunidade (padrao: dibdot/DoH-IP-blocklists, GPL-3.0). A lista baixada
#       NAO e versionada nem entra na imagem (servidores/dns-e-filtragem R6). Falha, sem tocar no
#       arquivo de saida, se vier menos de N enderecos (padrao 50) ou se algum resolvedor do orgao estiver nela.
#
#   atualizar-doh.sh --pacote DIR --saida ARQ [--excluir "IPS"] [--minimo N]
#       modo da ESTACAO (timer beta-doh-atualizar, D25). Le a lista que o pacote do tenant entregou em
#       DIR (doh-ipv4.txt, doh-ipv6.txt e MANIFESTO com sha256 de cada um). Nao usa rede. Falha, sem tocar
#       no arquivo de saida, se o MANIFESTO faltar, se algum hash nao conferir, se vierem menos de N
#       enderecos. Resolvedor do orgao na lista e descartado (--excluir).
#   atualizar-doh.sh --empacotar DIR [--url4 URL] [--url6 URL]
#       modo da PIPELINE do tenant (nunca da estacao): baixa a lista ampla e grava em DIR os dois arquivos
#       e o MANIFESTO (origem, data e sha256).
#
# Sempre sao descartados: enderecos privados, de loopback e os de --excluir (resolvedores do orgao).
# POSIX sh. Sem rede no modo --semente.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
MODO= SAIDA= EXCLUIR= MINIMO=50 PACOTE=
URL4=https://raw.githubusercontent.com/dibdot/DoH-IP-blocklists/master/doh-ipv4.txt
URL6=https://raw.githubusercontent.com/dibdot/DoH-IP-blocklists/master/doh-ipv6.txt
while [ $# -gt 0 ]; do
  case $1 in
    --semente) MODO=semente; shift ;;
    --baixar) MODO=baixar; shift ;;
    --pacote) MODO=pacote; PACOTE=$2; shift 2 ;;
    --empacotar) MODO=empacotar; PACOTE=$2; shift 2 ;;
    --saida) SAIDA=$2; shift 2 ;;
    --excluir) EXCLUIR=$2; shift 2 ;;
    --url4) URL4=$2; shift 2 ;;
    --url6) URL6=$2; shift 2 ;;
    --minimo) MINIMO=$2; shift 2 ;;
    *) echo "opcao desconhecida: $1" >&2; exit 2 ;;
  esac
done
[ -n "$MODO" ] || { echo "uso: $0 --semente|--baixar|--pacote DIR|--empacotar DIR --saida ARQ" >&2; exit 2; }
[ "$MODO" = empacotar ] || [ -n "$SAIDA" ] || { echo "falta --saida" >&2; exit 2; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
hash256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

if [ "$MODO" = empacotar ]; then
  mkdir -p "$PACOTE"
  curl -fsSL --max-time 60 "$URL4" > "$PACOTE/doh-ipv4.txt"; curl -fsSL --max-time 60 "$URL6" > "$PACOTE/doh-ipv6.txt"
  { echo "# MANIFESTO beta.doh/v1 (gerado pela pipeline do tenant; a estacao so verifica)"
    echo "# origem: $URL4 e $URL6"
    echo "# data: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "$(hash256 "$PACOTE/doh-ipv4.txt")  doh-ipv4.txt"
    echo "$(hash256 "$PACOTE/doh-ipv6.txt")  doh-ipv6.txt"; } > "$PACOTE/MANIFESTO"
  echo "pacote DoH gravado em $PACOTE"; exit 0
fi

# Extrai enderecos validos: tira comentario, mantem so IPv4 com octetos <= 255 ou IPv6 hexadecimal.
limpa4() { sed 's/#.*//; s/[[:space:]]//g' | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' |
  awk -F. '$1<=255&&$2<=255&&$3<=255&&$4<=255' |
  grep -v -E '^(10\.|127\.|0\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|169\.254\.)' || true; }
limpa6() { sed 's/#.*//; s/[[:space:]]//g' | grep -E '^[0-9a-fA-F:]+:[0-9a-fA-F:]*$' |
  grep -v -i -E '^(::1|fe80:|fc|fd)' || true; }

if [ "$MODO" = pacote ]; then
  [ -f "$PACOTE/MANIFESTO" ] || { echo "sem $PACOTE/MANIFESTO: mantendo o arquivo anterior" >&2; exit 1; }
  for n in doh-ipv4.txt doh-ipv6.txt; do
    esperado=$(grep -E "^[0-9a-f]{64}  $n\$" "$PACOTE/MANIFESTO" | cut -d' ' -f1)
    [ -n "$esperado" ] || { echo "MANIFESTO sem hash de $n: mantendo o arquivo anterior" >&2; exit 1; }
    [ "$(hash256 "$PACOTE/$n")" = "$esperado" ] || { echo "hash de $n nao confere com o MANIFESTO: mantendo o arquivo anterior" >&2; exit 1; }
  done
  cat "$PACOTE/doh-ipv4.txt" > "$TMP/b4"; cat "$PACOTE/doh-ipv6.txt" > "$TMP/b6"
  ORIGEM="pacote do tenant ($(grep '^# origem:' "$PACOTE/MANIFESTO" | head -1 | cut -c3-); sha256 $(hash256 "$PACOTE/doh-ipv4.txt" | cut -c1-12) e $(hash256 "$PACOTE/doh-ipv6.txt" | cut -c1-12))"
  DATA=$(grep '^# data:' "$PACOTE/MANIFESTO" | head -1 | sed 's/^# data: *//')
elif [ "$MODO" = semente ]; then
  cat "$AQUI/doh-semente-ipv4.txt" > "$TMP/b4"; cat "$AQUI/doh-semente-ipv6.txt" > "$TMP/b6"
  ORIGEM="semente versionada (doh-semente-ipv4.txt e doh-semente-ipv6.txt)"
  DATA="semente de 2026-12-16 (saida deterministica)"
else
  curl -fsSL --max-time 60 "$URL4" > "$TMP/b4"; curl -fsSL --max-time 60 "$URL6" > "$TMP/b6"
  ORIGEM="$URL4 e $URL6"
  DATA=$(date -u +%Y-%m-%dT%H:%M:%SZ)
fi
limpa4 < "$TMP/b4" | sort -u > "$TMP/v4"
limpa6 < "$TMP/b6" | tr 'A-F' 'a-f' | sort -u > "$TMP/v6"
# Tira os resolvedores do orgao.
for ip in $EXCLUIR; do
  grep -v -x -F "$ip" "$TMP/v4" > "$TMP/t" || true; mv "$TMP/t" "$TMP/v4"
  grep -v -x -F "$ip" "$TMP/v6" > "$TMP/t" || true; mv "$TMP/t" "$TMP/v6"
done
N4=$(wc -l < "$TMP/v4" | tr -d ' '); N6=$(wc -l < "$TMP/v6" | tr -d ' ')
if [ "$MODO" = baixar ] || [ "$MODO" = pacote ]; then
  [ $((N4 + N6)) -ge "$MINIMO" ] || { echo "so $((N4 + N6)) enderecos (minimo $MINIMO): mantendo o arquivo anterior" >&2; exit 1; }
fi
{
  echo "# GERADO por atualizar-doh.sh. Origem: $ORIGEM"
  echo "# Data: $DATA. IPv4: $N4. IPv6: $N6. Carregar com: nft -f doh-sets.nft"
  echo "flush set inet beta doh4"
  echo "flush set inet beta doh6"
  [ "$N4" -eq 0 ] || echo "add element inet beta doh4 { $(paste -sd, "$TMP/v4" | sed 's/,/, /g') }"
  [ "$N6" -eq 0 ] || echo "add element inet beta doh6 { $(paste -sd, "$TMP/v6" | sed 's/,/, /g') }"
} > "$TMP/saida"
mv "$TMP/saida" "$SAIDA" 2>/dev/null || cp "$TMP/saida" "$SAIDA"
