#!/usr/bin/env python3
"""Test fixture: a stand-in for a Grok Bot routine webhook and for Grok Bot itself. Never shipped.

The webhook side follows docs.grok.com/grok-bot/routine-triggers: POST with
`Authorization: Bearer <key>` and an optional JSON body; 200 means a run started. The "bot"
side simulates Grok Bot doing the run on this Mac: after `delay` seconds it writes into the
request's `deliver_to` folder, the way the routine's instruction asks (result.md, optional
attachments, then result.json echoing task_id and nonce).

Test controls (no auth): POST /_test/config {status, mode, delay, retry_after};
GET /_test/stats. Modes: deliver, none (never answers), wrong_nonce, symlink (result.md is
a link), attachments (pdf, png, a .sh and a fake pdf), outside (tries to write next to the
folder), late (delivers only after `delay`, used with short timeouts).
Usage: fake_grokbot.py --port-file <path> --key <test key>
"""
import json, os, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

args = dict(zip(sys.argv[1::2], sys.argv[2::2]))
KEY = args["--key"]
lock = threading.Lock()
state = {"config": {"status": 200, "mode": "deliver", "delay": 0.2, "retry_after": None},
         "requests": [], "auth_ok": 0, "auth_bad": 0, "delivered": 0}

PNG = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) + b"\x00" * 24
PDF = b"%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n"

def deliver(body, mode):
    folder = body.get("deliver_to")
    if not folder or not os.path.isdir(folder):
        return
    def write(name, data):
        with open(os.path.join(folder, name), "wb") as f:
            f.write(data if isinstance(data, bytes) else data.encode())
    objective = body.get("objective", "")
    phrase = objective.split(": ", 1)[1] if ": " in objective else objective
    if mode == "symlink":
        os.symlink("/etc/hosts", os.path.join(folder, "result.md"))
    else:
        write("result.md", "Done by the fake bot.\n\n" + phrase + "\n")
    if mode == "attachments":
        write("report.pdf", PDF)
        write("chart.png", PNG)
        write("run.sh", "echo hi\n")
        write("fake.pdf", "not a pdf")
    if mode == "outside":
        write("../escaped.md", "should never be read")
    nonce = body.get("nonce") if mode != "wrong_nonce" else "not-the-nonce"
    write("result.json", json.dumps({"task_id": body.get("task_id"), "nonce": nonce}))
    with lock:
        state["delivered"] += 1

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, status, payload=None, headers=None):
        data = json.dumps(payload or {}).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(n) if n else b""
        return json.loads(raw) if raw else {}

    def do_GET(self):
        if self.path == "/_test/stats":
            with lock:
                return self.reply(200, {k: v for k, v in state.items() if k != "config"})
        self.reply(404)

    def do_POST(self):
        if self.path == "/_test/config":
            with lock:
                state["config"].update(self.body())
            return self.reply(200, {"ok": True})
        if self.path != "/routines/shadowcode/trigger":
            return self.reply(404, {"error": "no such webhook"})
        if self.headers.get("Authorization") != "Bearer " + KEY:
            with lock:
                state["auth_bad"] += 1
            return self.reply(401, {"error": "unauthorized"})
        body = self.body()
        with lock:
            state["auth_ok"] += 1
            state["requests"].append({"body": body, "content_type": self.headers.get("Content-Type"),
                                      "cookie": self.headers.get("Cookie")})
            config = dict(state["config"])
        if config["status"] != 200:
            headers = {"Retry-After": str(config["retry_after"])} if config.get("retry_after") else None
            return self.reply(config["status"], {"error": "refused"}, headers)
        if config["mode"] != "none":
            threading.Timer(config["delay"], deliver, (body, config["mode"])).start()
        self.reply(200, {"status": "started"})

server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
with open(args["--port-file"] + ".tmp", "w") as f:
    f.write(str(server.server_address[1]))
os.replace(args["--port-file"] + ".tmp", args["--port-file"])
server.serve_forever()
