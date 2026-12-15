"""Test fixture: a tiny web server on loopback for ShadowCode's web tools. Writes its port to
--port-file. Paths: /page (HTML), /plain, /big (3 MB), /image (PNG bytes), /missing (404),
/redirect?to=<url> (302), /w/api.php (a Wikipedia-like search answer), /set-cookie (sets a
cookie), /echo-headers (the request headers as JSON)."""
import argparse, json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

parser = argparse.ArgumentParser()
parser.add_argument("--port-file", required=True)
args = parser.parse_args()

PAGE = b"""<!doctype html><html><head><title>Test &amp; page</title><style>body{color:red}</style>
<script>var secret = "do not show";</script></head><body><h1>Hello</h1><p>First&nbsp;line<br>second line</p>
<ul><li>one</li><li>two &#8212; &#x2014;</li></ul><!-- hidden comment --></body></html>"""


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"

    def log_message(self, *_):
        pass

    def reply(self, status, body, content_type, extra=None):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        url = urlparse(self.path)
        q = parse_qs(url.query)
        if url.path == "/page":
            return self.reply(200, PAGE, "text/html; charset=utf-8")
        if url.path == "/plain":
            return self.reply(200, "plain text é".encode("utf-8"), "text/plain; charset=utf-8")
        if url.path == "/big":
            return self.reply(200, b"x" * (3 << 20), "text/plain")
        if url.path == "/image":
            return self.reply(200, b"\x89PNG\r\n\x1a\n" + b"\x00" * 64, "image/png")
        if url.path == "/missing":
            return self.reply(404, b"<html><title>Not here</title><body>nope</body></html>", "text/html")
        if url.path == "/redirect":
            return self.reply(302, b"", "text/plain", {"Location": q["to"][0]})
        if url.path == "/set-cookie":
            return self.reply(200, b"cookie set", "text/plain", {"Set-Cookie": "session=abc; Path=/"})
        if url.path == "/echo-headers":
            return self.reply(200, json.dumps({k.lower(): v for k, v in self.headers.items()}).encode(), "application/json")
        if url.path == "/w/api.php":
            term = q.get("srsearch", [""])[0]
            hits = [] if term == "nothing" else [
                {"title": "Swift (programming language)", "snippet": "<span class=\"searchmatch\">Swift</span> is a language &amp; more"},
                {"title": "Taylor Swift", "snippet": "A singer"},
            ][: int(q.get("srlimit", ["5"])[0])]
            return self.reply(200, json.dumps({"query": {"search": hits}}).encode(), "application/json; charset=utf-8")
        return self.reply(404, b"not found", "text/plain")


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
with open(args.port_file, "w") as f:
    f.write(str(server.server_address[1]))
server.serve_forever()
