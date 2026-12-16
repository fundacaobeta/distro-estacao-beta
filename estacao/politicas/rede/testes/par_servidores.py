#!/usr/bin/env python3
"""Ouvintes TCP/UDP simples da "internet" falsa do teste do firewall (so dentro do conteiner de teste).
Uso: par_servidores.py IP:PORTA/tcp|udp,... (o DoH e feito pelo dnsdist, ver par.sh)."""
import socket, socketserver, sys, threading

def tcp_eco(ip, porta):
    class H(socketserver.BaseRequestHandler):
        def handle(self): self.request.sendall(b"TCP-OK\n")
    class S(socketserver.ThreadingTCPServer): allow_reuse_address = True
    S((ip, porta), H).serve_forever()

def udp_eco(ip, porta):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind((ip, porta))
    while True:
        d, a = s.recvfrom(1024); s.sendto(b"UDP-OK", a)

alvos = []
for ip in sys.argv[1].split(","):
    ap, proto = ip.split("/"); h, p = ap.split(":")
    alvos.append((tcp_eco if proto == "tcp" else udp_eco, (h, int(p))))
for f, a in alvos: threading.Thread(target=f, args=a, daemon=True).start()
print("par pronto", flush=True)
threading.Event().wait()
