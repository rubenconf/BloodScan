"""Demo servers on localhost: a greeting on 2222 and 2525, HTTP on 8080."""

import http.server
import socketserver
import threading


def greeter(port, greeting):
    class Handler(socketserver.BaseRequestHandler):
        def handle(self):
            self.request.sendall(greeting)

    return socketserver.ThreadingTCPServer(("127.0.0.1", port), Handler)


class Web(http.server.SimpleHTTPRequestHandler):
    server_version = "demo/1.0"
    sys_version = ""

    def log_message(self, *args):
        pass


socketserver.ThreadingTCPServer.allow_reuse_address = True
servers = [
    greeter(2222, b"SSH-2.0-OpenSSH_9.6\r\n"),
    greeter(2525, b"220 mail.demo ESMTP\r\n"),
    http.server.ThreadingHTTPServer(("127.0.0.1", 8080), Web),
]
for server in servers[1:]:
    threading.Thread(target=server.serve_forever, daemon=True).start()
servers[0].serve_forever()
