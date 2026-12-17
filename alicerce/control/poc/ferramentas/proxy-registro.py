#!/usr/bin/env python3
"""Proxy HTTP que só registra e recusa (403). Serve de testemunha do teste de saída de rede (ESTUDO.md §16.5):
o servidor Fleet roda numa rede Docker --internal com HTTP_PROXY/HTTPS_PROXY apontando para cá; toda tentativa de falar
com a internet por um cliente que respeita o proxy (o Go respeita) vira uma linha "TENTATIVA <método> <destino>" no log.
Nada é repassado. Uso: proxy-registro.py [porta]"""
import http.server, socketserver, sys, datetime

class H(http.server.BaseHTTPRequestHandler):
    def _r(self):
        alvo = self.path if self.command != "CONNECT" else self.path
        print(f"TENTATIVA {datetime.datetime.now(datetime.timezone.utc):%H:%M:%S} {self.command} {alvo}", flush=True)
        self.send_response(403); self.send_header("Content-Length", "0"); self.end_headers()
    do_GET = do_POST = do_PUT = do_HEAD = do_CONNECT = _r
    def log_message(self, *a): pass

class S(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True

if __name__ == "__main__":
    p = int(sys.argv[1]) if len(sys.argv) > 1 else 3128
    print(f"proxy-registro na porta {p}", flush=True)
    S(("0.0.0.0", p), H).serve_forever()
