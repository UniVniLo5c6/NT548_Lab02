import os
import ssl
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.error import URLError
from urllib.request import urlopen


CATALOG_URL = os.environ.get("CATALOG_URL", "https://catalog:8000")


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/products":
            self.send_error(404)
            return

        try:
            with urlopen(f"{CATALOG_URL}/products", timeout=5, context=ssl.create_default_context(cafile="/tls/server.crt")) as response:
                body = response.read()
        except (URLError, TimeoutError):
            self.send_error(502, "Catalog service unavailable")
            return

        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    server = HTTPServer(("0.0.0.0", 8000), Handler)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("/tls/server.crt", "/tls/server.key")
    server.socket = context.wrap_socket(server.socket, server_side=True)
    server.serve_forever()
