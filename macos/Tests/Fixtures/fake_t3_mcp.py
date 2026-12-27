#!/usr/bin/env python3
"""Test fixture: a stand-in for T3 Code's outside-agent MCP endpoint. Never shipped.

Shapes come from real responses of an isolated T3 Code 0.1.16 server (Tests/Fixtures/t3/*.json).
It implements T3's OAuth (metadata, dynamic registration, PKCE S256, token, revoke), MCP
2026-07-28 (server/discover, tools/list, tools/call, events/list, events/poll, events/stream as
SSE), and refuses write tools for a read-only grant the way T3 does (capability_denied).

The OAuth "user" approves automatically: GET /oauth/mcp/authorize redirects straight back
with a code (or with error=access_denied, a wrong state or a wrong issuer when configured).

Test controls (no auth): POST /_test/config, /_test/emit, /_test/thread, /_test/drop,
/_test/revoke-all; GET /_test/stats.
Usage: fake_t3_mcp.py --port-file <path>   (binds 127.0.0.1:0 and writes the port there)
"""
import base64, hashlib, json, os, sys, threading, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

FIX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "t3")
def load(name):
    with open(os.path.join(FIX, name + ".json")) as f:
        return json.load(f)

lock = threading.Condition()
state = {
    "config": {"access": "read-only", "deny": False, "bad_state": False, "bad_iss": False, "events": True,
               "heartbeat": 0.5, "legacy": False, "expires_in": 2592000},
    "clients": {}, "codes": {}, "tokens": {}, "revoked": [], "seq": 0, "events": [], "drop_gen": 0,
    "stats": {"calls": {}, "methods": {}, "streams_opened": 0, "stream_cursors": [], "authorize": 0},
    "projects": load("project_list")["projects"],
    "threads": {t["threadId"]: t for t in load("thread_list_all")["threads"]},
}
READ_TOOLS = {"t3_project_list", "t3_project_read", "t3_thread_list", "t3_thread_read", "t3_thread_search",
              "t3_worktree_list", "orchestrator_capabilities", "t3_environment_read", "t3_thread_wait"}
TOOLS = load("tools_list")["tools"]
EVENTS = load("events_list")["events"]
SCOPES = {"read-only": "orchestration:read", "approval-required": "orchestration:read orchestration:operate"}

def now_iso():
    t = time.time()
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(t)) + ".%03dZ" % int((t % 1) * 1000)

def count(kind, key):
    with lock:
        state["stats"][kind][key] = state["stats"][kind].get(key, 0) + 1

class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"
    def log_message(self, *a): pass

    def origin(self): return "http://127.0.0.1:%d" % self.server.server_address[1]

    def reply(self, code, obj, headers=None, ctype="application/json"):
        body = (json.dumps(obj) if ctype == "application/json" else obj).encode()
        self.send_response(code); self.send_header("Content-Type", ctype)
        for k, v in (headers or {}).items(): self.send_header(k, v)
        self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n) if n else b""

    def do_GET(self):
        u = urllib.parse.urlparse(self.path)
        q = dict(urllib.parse.parse_qsl(u.query))
        o = self.origin()
        if u.path == "/.well-known/oauth-protected-resource/mcp":
            return self.reply(200, {"resource": o + "/mcp", "authorization_servers": [o], "scopes_supported": ["orchestration:read", "orchestration:operate"],
                                    "bearer_methods_supported": ["header"], "resource_name": "T3 Code"})
        if u.path == "/.well-known/oauth-authorization-server":
            return self.reply(200, {"issuer": o, "authorization_endpoint": o + "/oauth/mcp/authorize", "token_endpoint": o + "/oauth/mcp/token",
                                    "registration_endpoint": o + "/oauth/mcp/register", "revocation_endpoint": o + "/oauth/mcp/revoke",
                                    "response_types_supported": ["code"], "grant_types_supported": ["authorization_code"],
                                    "code_challenge_methods_supported": ["S256"], "token_endpoint_auth_methods_supported": ["none"],
                                    "scopes_supported": ["orchestration:read", "orchestration:operate"], "authorization_response_iss_parameter_supported": True})
        if u.path == "/oauth/mcp/authorize":
            with lock:
                state["stats"]["authorize"] += 1
                cfg = dict(state["config"]); client = state["clients"].get(q.get("client_id"))
            if client is None or q.get("redirect_uri") not in client["redirect_uris"]:
                return self.reply(400, "unknown app", ctype="text/plain")
            if q.get("code_challenge_method") != "S256" or not q.get("code_challenge") or q.get("resource") != o + "/mcp":
                return self.reply(400, "bad request", ctype="text/plain")
            st = "wrong-" + q.get("state", "") if cfg["bad_state"] else q.get("state", "")
            iss = "http://evil.invalid" if cfg["bad_iss"] else o
            if cfg["deny"]:
                params = {"error": "access_denied", "state": st, "iss": iss}
            else:
                code = base64.urlsafe_b64encode(os.urandom(18)).decode().rstrip("=")
                with lock:
                    state["codes"][code] = {"client": q["client_id"], "redirect": q["redirect_uri"], "challenge": q["code_challenge"], "access": cfg["access"]}
                params = {"code": code, "state": st, "iss": iss}
            loc = q["redirect_uri"] + "?" + urllib.parse.urlencode(params)
            self.send_response(302); self.send_header("Location", loc); self.send_header("Content-Length", "0"); self.end_headers()
            return
        if u.path == "/_test/stats":
            with lock:
                return self.reply(200, {"stats": state["stats"], "revoked": state["revoked"], "tokens": len(state["tokens"]),
                                        "clients": len(state["clients"])})
        self.reply(404, {"error": "not found"})

    def do_POST(self):
        u = urllib.parse.urlparse(self.path)
        raw = self.body()
        if u.path == "/oauth/mcp/register":
            meta = json.loads(raw or b"{}")
            uris = meta.get("redirect_uris") or []
            if not uris or not all(x.startswith("https://") or x.startswith("http://127.0.0.1") or x.startswith("http://localhost") for x in uris):
                return self.reply(400, {"error": "invalid_redirect_uri", "error_description": "Redirect URIs must be https, or http on localhost."})
            cid = "client-%d" % (len(state["clients"]) + 1)
            with lock: state["clients"][cid] = {"redirect_uris": uris}
            return self.reply(201, {"client_id": cid, "client_name": meta.get("client_name", "app"), "redirect_uris": uris,
                                    "grant_types": ["authorization_code"], "response_types": ["code"], "token_endpoint_auth_method": "none"})
        if u.path == "/oauth/mcp/token":
            f = dict(urllib.parse.parse_qsl(raw.decode()))
            with lock: pending = state["codes"].pop(f.get("code", ""), None)
            ok = pending and pending["client"] == f.get("client_id") and pending["redirect"] == f.get("redirect_uri")
            if ok:
                challenge = base64.urlsafe_b64encode(hashlib.sha256(f.get("code_verifier", "").encode()).digest()).decode().rstrip("=")
                ok = challenge == pending["challenge"] and f.get("resource") == self.origin() + "/mcp"
            if not ok:
                return self.reply(400, {"error": "invalid_grant", "error_description": "The authorization code is invalid or expired."})
            with lock:
                tok = "fixture-access-%d" % (len(state["tokens"]) + 1)
                state["tokens"][tok] = pending["access"]
                exp = state["config"]["expires_in"]
            return self.reply(200, {"access_token": tok, "token_type": "Bearer", "expires_in": exp, "scope": SCOPES.get(pending["access"], "orchestration:read")})
        if u.path == "/oauth/mcp/revoke":
            f = dict(urllib.parse.parse_qsl(raw.decode()))
            with lock:
                if state["config"].pop("hold_revoke", False):
                    state["stats"]["holding"] = True
                    lock.wait_for(lambda: not state["stats"].get("holding"), timeout=10)
                if state["config"].get("revoke_unavailable"):
                    return self.reply(503, {})
                state["revoked"].append(f.get("token", ""))
                state["tokens"].pop(f.get("token", ""), None)
                lock.notify_all()
            return self.reply(200, {})
        if u.path.startswith("/_test/"):
            return self.control(u.path, json.loads(raw or b"{}"))
        if u.path == "/mcp":
            return self.mcp(raw)
        self.reply(404, {"error": "not found"})

    def control(self, path, body):
        with lock:
            if path == "/_test/config":
                state["config"].update(body)
            elif path == "/_test/release":
                state["stats"]["holding"] = False
                lock.notify_all()
            elif path == "/_test/emit":
                state["seq"] += 1
                tid = body.get("threadId"); t = state["threads"].get(tid)
                if t and body.get("status"):
                    t["status"] = body["status"]; t["waitingForInput"] = body.get("waitingForInput", False); t["updatedAt"] = now_iso()
                data = {"id": "%s:%s:%d" % (body["type"], tid, state["seq"]), "occurredAt": now_iso(), "projectId": body.get("projectId") or (t or {}).get("projectId"),
                        "threadId": tid, "parentThreadId": None, "actor": {"type": "agent", "id": "fakeacp"}, "isSubagentChild": False, "type": body["type"]}
                for k in ("runId", "outcome", "kind", "requestId"):
                    if k in body: data[k] = body[k]
                state["events"].append({"seq": state["seq"], "eventId": "evt_fixture_%d" % state["seq"], "name": body["type"], "timestamp": data["occurredAt"], "data": data})
                lock.notify_all()
            elif path == "/_test/thread":
                state["threads"][body["threadId"]] = body
            elif path == "/_test/drop":
                state["drop_gen"] += 1; lock.notify_all()
            elif path == "/_test/revoke-all":
                state["tokens"].clear(); lock.notify_all()
        self.reply(200, {"ok": True})

    def rpc_error(self, mid, code, message):
        return self.reply(200, {"jsonrpc": "2.0", "id": mid, "error": {"code": code, "message": message}})

    def mcp(self, raw):
        auth = self.headers.get("Authorization", "")
        tok = auth[7:] if auth.startswith("Bearer ") else ""
        with lock:
            access = state["tokens"].get(tok); cfg = dict(state["config"])
        if access is None:
            return self.reply(401, {"error": "invalid_token"}, headers={"WWW-Authenticate": 'Bearer resource_metadata="%s/.well-known/oauth-protected-resource/mcp"' % self.origin()})
        msg = json.loads(raw)
        method, mid, params = msg.get("method"), msg.get("id"), msg.get("params") or {}
        count("methods", method)
        meta = {"io.modelcontextprotocol/serverInfo": {"name": "T3 Code", "version": "0.1.16"}}
        ok = lambda result: self.reply(200, {"jsonrpc": "2.0", "id": mid, "result": dict(result, _meta=meta, resultType="complete")})
        if method == "server/discover":
            if cfg["legacy"]: return self.rpc_error(mid, -32601, "Method not found: server/discover")
            caps = {"tools": {"listChanged": True}}
            if cfg["events"]: caps["extensions"] = {"io.modelcontextprotocol/events": {}}
            return ok({"supportedVersions": ["2025-06-18", "2026-07-28"], "capabilities": caps})
        if method == "initialize":
            return self.reply(200, {"jsonrpc": "2.0", "id": mid, "result": {"protocolVersion": "2025-06-18", "capabilities": {"tools": {}},
                                                                         "serverInfo": {"name": "T3 Code", "version": "0.1.16"}}}, headers={"Mcp-Session-Id": "fixture-session"})
        if method == "tools/list":
            with lock:
                state["stats"]["tools_session"] = self.headers.get("Mcp-Session-Id")
            if "tools_reply" in cfg:
                reply = cfg["tools_reply"] or {"id": mid, "result": {"tools": [{"name": "matched"}]}}
                message = dict(reply, jsonrpc="2.0")
                headers = {"Mcp-Session-Id": "replacement-session"}
                if cfg.get("tools_sse"):
                    # The short stream can also contain messages intended for another call.
                    data = 'data: {"jsonrpc":"2.0","id":-1,"result":{}}\n\ndata: ' + json.dumps(message) + "\n\n"
                    return self.reply(200, data, headers=headers, ctype="text/event-stream")
                return self.reply(200, message, headers=headers)
            return ok({"tools": TOOLS})
        if method == "events/list":
            if not cfg["events"] or cfg["legacy"]: return self.rpc_error(mid, -32601, "Method not found: events/list")
            return ok({"events": [e for e in EVENTS if e["name"] != cfg.get("omit_event")]})
        if method == "tools/call":
            return self.tool(mid, access, params.get("name"), params.get("arguments") or {}, ok)
        if method == "events/poll":
            with lock:
                after = int((params.get("cursor") or "c.%d" % state["seq"]).split(".")[-1])
                evs = [e for e in state["events"] if e["seq"] > after and e["name"] == params.get("name")]
                cur = "c.%d" % state["seq"]
            return ok({"events": [self.wire(e) for e in evs], "cursor": cur, "truncated": False, "hasMore": False, "nextPollMs": 1000})
        if method == "events/stream":
            return self.stream(params)
        return self.rpc_error(mid, -32601, "Method not found: %s" % method)

    def wire(self, e):
        return {"eventId": e["eventId"], "name": e["name"], "timestamp": e["timestamp"], "data": e["data"]}

    def tool(self, mid, access, name, args, ok):
        count("calls", name)
        result = lambda sc: ok({"content": [{"type": "text", "text": json.dumps(sc)}], "structuredContent": sc, "isError": False})
        if name not in READ_TOOLS and access == "read-only":
            err = {"_tag": "OrchestratorMcpFailure", "code": "capability_denied", "message": "This tool changes the environment, and this MCP client was approved for read-only access."}
            return ok({"content": [{"type": "text", "text": json.dumps(err)}], "isError": True})
        with lock:
            projects = list(state["projects"]); threads = [dict(t) for t in state["threads"].values()]
            if state["config"].get("hold_once") == name:
                state["config"].pop("hold_once")
                state["stats"]["holding"] = True
                lock.wait_for(lambda: not state["stats"].get("holding"), timeout=10)
        if name == "t3_project_list":
            with lock:
                pages = state["config"].get("project_pages")
                if pages is not None:
                    state["stats"].setdefault("project_cursors", []).append(args.get("cursor"))
                    # Finite scripts keep a pagination regression from hanging the test runner.
                    if not pages:
                        return self.rpc_error(mid, -32000, "Unexpected extra page")
                    return result(pages.pop(0))
            return result({"projects": projects, "nextCursor": None})
        if name == "t3_thread_list":
            with lock:
                pages = state["config"].get("thread_pages")
                if pages is not None:
                    state["stats"].setdefault("thread_cursors", []).append(args.get("cursor"))
                    if not pages:
                        return self.rpc_error(mid, -32000, "Unexpected extra thread page")
                    return result(pages.pop(0))
            pid = args.get("projectId")
            sel = [t for t in threads if args.get("allProjects") or t["projectId"] == pid]
            return result({"projectId": pid, "currentThreadId": None, "threads": sel, "nextCursor": None, "total": len(sel)})
        if name == "t3_thread_read":
            with lock:
                requested = state["config"].get("read_other") or args.get("threadId")
            t = next((t for t in threads if t["threadId"] == requested), None)
            if t is None:
                return ok({"content": [{"type": "text", "text": json.dumps({"code": "not_found", "message": "No thread with that id."})}], "isError": True})
            detail = dict(t); detail["pendingRequestCount"] = 1 if t.get("waitingForInput") else 0
            return result({"thread": detail, "recentRuns": [{"runId": t.get("latestRunId") or "run:1", "ordinal": 1, "status": t["status"],
                                                             "providerInstanceId": t["providerInstanceId"], "model": t["model"],
                                                             "requestedAt": t["createdAt"], "startedAt": t["createdAt"], "completedAt": None}],
                           "items": [{"position": 0, "itemId": "item-1", "type": "user_message", "status": "completed", "text": "Hello from the fixture", "textTruncated": False, "updatedAt": t["createdAt"]}],
                           "nextPosition": 0, "hasMore": False})
        return result({})

    def stream(self, params):
        name = params.get("name"); args = params.get("arguments") or {}
        projects = set(args.get("projectIds") or [])
        with lock:
            state["stats"]["streams_opened"] += 1
            state["stats"]["stream_cursors"].append(params.get("cursor"))
            gen = state["drop_gen"]; hb = state["config"]["heartbeat"]
            after = int((params.get("cursor") or "c.%d" % state["seq"]).split(".")[-1])
            truncated = after < state["seq"] - 1000
            if state["config"].get("truncate_once") == name:
                state["config"].pop("truncate_once")
                state["config"]["hold_once"] = "t3_thread_list"
                truncated = True
                after = 770
        self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.send_header("Cache-Control", "no-cache"); self.end_headers()
        def send(obj):
            self.wfile.write(("data: " + json.dumps(obj) + "\n\n").encode()); self.wfile.flush()
        try:
            send({"jsonrpc": "2.0", "method": "notifications/events/active", "params": {"cursor": "c.%d" % after, "truncated": truncated, "heartbeatMs": int(hb * 1000)}})
            last_beat = time.time()
            while True:
                with lock:
                    lock.wait(timeout=0.05)
                    if state["drop_gen"] != gen: return
                    tok = (self.headers.get("Authorization") or "")[7:]
                    if tok not in state["tokens"]:
                        send({"jsonrpc": "2.0", "id": None, "error": {"code": -32003, "message": "Access revoked"}}); return
                    pending = [e for e in state["events"] if e["seq"] > after and e["name"] == name and (not projects or e["data"]["projectId"] in projects)]
                    newest = state["seq"]
                for e in pending:
                    p = self.wire(e); p["cursor"] = "c.%d" % e["seq"]
                    send({"jsonrpc": "2.0", "method": "notifications/events/event", "params": p})
                after = max(after, newest) if not pending else max(after, pending[-1]["seq"], newest)
                if time.time() - last_beat > hb:
                    self.wfile.write(b": heartbeat\n\n"); self.wfile.flush(); last_beat = time.time()
        except (BrokenPipeError, ConnectionResetError):
            return

srv = ThreadingHTTPServer(("127.0.0.1", 0), H)
srv.daemon_threads = True
port_file = sys.argv[sys.argv.index("--port-file") + 1]
with open(port_file + ".tmp", "w") as f: f.write(str(srv.server_address[1]))
os.rename(port_file + ".tmp", port_file)
srv.serve_forever()
