"""Serves build/web on this computer, sending unknown paths to index.html as a real host would. Usage: python3 serve.py 8787 [folder]"""
import functools
import http.server
import pathlib
import socketserver
import sys

ROOT = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else pathlib.Path(__file__).resolve().parent.parent / "build" / "web").resolve()


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?")[0].split("#")[0]
        if not (ROOT / path.lstrip("/")).is_file():
            plain = path.rstrip("/") + ".html"  # /privacy, /terms and /delete-account
            self.path = plain if (ROOT / plain.lstrip("/")).is_file() else "/index.html"
        super().do_GET()

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


class Server(http.server.ThreadingHTTPServer):
    def server_bind(self):
        # The usual version looks up this computer's name first, which can take half a minute on a Mac.
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = "localhost", self.server_address[1]


Server(("127.0.0.1", int(sys.argv[1])), functools.partial(Handler, directory=str(ROOT))).serve_forever()
