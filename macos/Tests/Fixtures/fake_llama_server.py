#!/usr/bin/env python3
"""Test fixture: answers like llama-server (health, OpenAI chat completions) without a model.
Content "SLOW" streams for ~10 s; "LINGER" keeps the stream open ~0.6 s after [DONE] (with a comment line in between); /apply-template and /tokenize count one token per word; "CRASH" exits with status 3 (and a file "crash-on-start" beside the model makes every start exit). Writes lines to <model path>.marker
(the server gets no inherited environment) when a streaming client disconnects early."""
import json, os, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

args = sys.argv[1:]
port = int(args[args.index("--port") + 1])
alias = args[args.index("--alias") + 1] if "--alias" in args else "fake"
key = os.environ.get("LLAMA_API_KEY", "")
counters = {"tokens": 0, "seconds": 0.0}
marker = args[args.index("--model") + 1] + ".marker" if "--model" in args else None
if marker:
    with open(marker, "a") as f:
        f.write("started\n")
    # A file "crash-on-start" beside the model: exit at once, like a runtime that can't load.
    if os.path.exists(os.path.join(os.path.dirname(marker), "crash-on-start")):
        os._exit(3)
    # A file "slow-start" beside it: take 3 s to come up, like a real model loading.
    if os.path.exists(os.path.join(os.path.dirname(marker), "slow-start")):
        time.sleep(3)

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    def log_message(self, *a): pass
    def reply(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self):
        if self.path == "/health":
            return self.reply(200, {"status": "ok"})
        if self.path == "/metrics":
            if self.headers.get("Authorization") != "Bearer " + key:
                return self.reply(401, {"error": {"message": "bad key"}})
            body = ("# HELP llamacpp:tokens_predicted_total Number of generation tokens processed.\n"
                    "llamacpp:tokens_predicted_total %d\n"
                    "llamacpp:tokens_predicted_seconds_total %.3f\n"
                    "llamacpp:requests_processing 0\nllamacpp:requests_deferred 0\n") % (counters["tokens"], counters["seconds"])
            self.send_response(200); self.send_header("Content-Type", "text/plain; version=0.0.4")
            self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body.encode())
            return
        self.reply(404, {"error": "nf"})
    def do_POST(self):
        if self.headers.get("Authorization") != "Bearer " + key:
            return self.reply(401, {"error": {"message": "bad key"}})
        raw = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        body = json.loads(raw)
        # Token counting for the gateway's context budget: one token per word.
        if self.path == "/apply-template":
            return self.reply(200, {"prompt": " ".join(str(m.get("content", "")) for m in body.get("messages", []))})
        if self.path == "/tokenize":
            return self.reply(200, {"tokens": list(range(len(body.get("content", "").split())))})
        # Each completion counts as 20 generated tokens in 0.5 s (40 tok/s) for /metrics.
        counters["tokens"] += 20; counters["seconds"] += 0.5
        text = body["messages"][-1]["content"]
        if "CRASH" in text:
            os._exit(3)
        if body.get("model") != alias:
            return self.reply(400, {"error": {"message": "wrong model " + str(body.get("model"))}})
        if not body.get("stream"):
            # "ECHO_BODY": the reply is the request body exactly as it arrived, so a test can
            # see what the gateway forwarded byte for byte (key order included).
            content = raw.decode() if "ECHO_BODY" in text else "fake reply max_tokens=%s" % body.get("max_tokens")
            return self.reply(200, {"id": "x", "object": "chat.completion", "model": alias,
                                    "choices": [{"index": 0, "message": {"role": "assistant", "content": content}, "finish_reason": "stop"}],
                                    "usage": {"prompt_tokens": 3, "completion_tokens": 3, "total_tokens": 6},
                                    "timings": {"prompt_n": 412, "prompt_ms": 2000.0, "prompt_per_second": 206.0,
                                                "predicted_n": 64, "predicted_ms": 4000.0, "predicted_per_second": 16.0}})
        self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.end_headers()
        n = 200 if "SLOW" in text else 5
        try:
            if "EVENT_LIMIT" in text:
                # A single full event, followed by more valid events, is fine.
                # One extra byte inside the same event must be rejected.
                size = (4 << 20) + int("PLUS_ONE" in text)
                self.wfile.write(b"data: " + (b"x" * (size - 8)) + b"\n\n")
                self.wfile.flush()
            if "MARKER_LIKE" in text:
                # A prefix and a multi-line event both look like a marker
                # to a line-based proxy. Neither means the reply is finished.
                self.wfile.write(b"data: [DONE] later\n\ndata: [DONE]\ndata: continuation\n\n")
            for i in range(n):
                ev = {"choices": [{"index": 0, "delta": {"content": "tok%d " % i}}]}
                self.wfile.write(("data: " + json.dumps(ev) + "\n\n").encode()); self.wfile.flush()
                time.sleep(0.05)
            if "CUT_SHORT" in text:
                # An incomplete event must never merge with a later error.
                self.wfile.write(b"data: incomplete-token\n"); self.wfile.flush()
                return
            ending = b"data:[DONE]\r\n\r\n" if "MARKER_LIKE" in text else b"data: [DONE]\n\n"
            if "MIXED_END" in text:
                # A CR by itself is a complete line break. The empty line
                # between events does not have to use the preceding style.
                sep = {"LF_CR": b"\n\r", "CRLF_CR": b"\r\n\r",
                        "CR_CRLF": b"\r\r\n", "CR_CR": b"\r\r"}[text.split()[-1]]
                self.wfile.write(b"data: final-token" + sep)
                ending = b"data: [DONE]" + sep
            self.wfile.write(ending); self.wfile.flush()
            if "HOLD_AFTER_DONE" in text and marker:
                # Hold the HTTP connection after the last event. The next
                # request must be able to finish before the client releases us.
                deadline = time.monotonic() + 8
                while not os.path.exists(marker + ".release") and time.monotonic() < deadline:
                    time.sleep(0.02)
            # "LINGER": keep the stream open a while after [DONE], as a real server may, so a
            # client that hangs up on [DONE] does so before the upstream stream has ended.
            # A keep-alive comment then follows, so the gateway writes to a client that has
            # already hung up (as it would with a server that pads or ends its stream late).
            if "LINGER" in text:
                time.sleep(0.3)
                self.wfile.write(b": linger\n\n"); self.wfile.flush()
                time.sleep(0.3)
        except (BrokenPipeError, ConnectionResetError):
            if marker:
                with open(marker, "a") as f:
                    f.write("client-disconnected\n")

ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
