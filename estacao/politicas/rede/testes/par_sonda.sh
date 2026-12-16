#!/bin/sh
# Sonda de entrada: quando o cliente avisa (/resultados/pronto-ED), tenta entrar nele de fora.
CLI=172.28.0.3
while :; do
  for f in /resultados/pronto-*; do
    [ -e "$f" ] || continue
    ed=${f#/resultados/pronto-}; rm -f "$f"
    {
      python3 -c "import socket,sys
for n,p in (('ssh22',22),('tcp8000',8000)):
    try: socket.create_connection(('$CLI',p),timeout=2).close(); print(n,'PASSA')
    except Exception: print(n,'BLOQUEIA')"
      ping -c1 -W2 $CLI >/dev/null 2>&1 && echo "ping PASSA" || echo "ping BLOQUEIA"
    } > /resultados/sonda-"$ed".txt
    touch /resultados/feito-"$ed"
  done
  sleep 0.5
done
