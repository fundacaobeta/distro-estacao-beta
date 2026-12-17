"""Servidor HTTPS de teste. Atende qualquer Host (o Chromium mapeia os nomes para 127.0.0.1)."""
import http.server, ssl, threading

PAGINA = """<!doctype html><html><head><title>Titulo Secreto da Pagina</title></head><body>
<h1>Pagina de teste</h1>%s</body></html>"""
LOGIN = """<form id="f" method="POST" action="/entrar"><input name="usuario" value=""><input type="password" name="senha" value="">
<button id="b" type="submit">Entrar</button></form>"""


def criar(porta, cert, chave):
    class H(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a):
            pass

        def _html(self, corpo, codigo=200):
            b = (PAGINA % corpo).encode()
            self.send_response(codigo)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(b)))
            self.end_headers()
            self.wfile.write(b)

        def _redir(self, destino):
            if "\r" in destino or "\n" in destino:  # sem quebra de cabeçalho (response splitting)
                raise ValueError("destino de redirecionamento com CR/LF")
            self.send_response(302)
            self.send_header("Location", destino)
            self.send_header("Content-Length", "0")
            self.end_headers()

        def do_GET(self):
            caminho = self.path.split("?")[0]
            host = (self.headers.get("Host") or "").split(":")[0]
            if caminho == "/login":
                return self._html(LOGIN)
            if caminho == "/entrar-google":
                return self._redir(
                    f"https://accounts.google.com:{porta}/o/oauth2/v2/auth?client_id=abc&response_type=code"
                    f"&redirect_uri=https%3A%2F%2F{host}%3A{porta}%2Fcb&state=segredo-state-999")
            if caminho == "/entrar-sso":
                return self._redir(
                    f"https://sso.prefeitura.gov.br:{porta}/realms/betim/protocol/openid-connect/auth?client_id=x&login_hint=maria.silva")
            return self._html(f"<p>host {host} caminho {caminho}</p>")

        def do_POST(self):
            n = int(self.headers.get("Content-Length") or 0)
            self.rfile.read(n)
            self._html("<p>login recebido</p>")

    srv = http.server.ThreadingHTTPServer(("0.0.0.0", porta), H)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    ctx.load_cert_chain(cert, chave)
    srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv
