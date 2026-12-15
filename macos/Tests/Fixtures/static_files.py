"""Serves one folder on loopback for RuntimeInstall tests and writes the chosen port to a file."""
import argparse
import functools
import http.server

parser = argparse.ArgumentParser()
parser.add_argument("--root", required=True)
parser.add_argument("--port-file", required=True)
args = parser.parse_args()


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=args.root))
with open(args.port_file, "w") as handle:
    handle.write(str(server.server_address[1]))
server.serve_forever()
