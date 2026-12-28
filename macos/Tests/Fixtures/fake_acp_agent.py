#!/usr/bin/env python3
"""Test fixture: a scripted ACP agent. Never shipped, never shown as a real agent.

Prompts containing a keyword select a behaviour:
  EDIT <name>    ask permission to write <name> inside cwd, write it only if allowed
  OUTSIDE        ask permission to write /tmp/outside-<pid>.txt (outside the workspace)
  LOOP           report 30 tool calls (turn budget test)
  HANG           stream slowly until session/cancel, then stop with "cancelled"
  TOKENS         report usage of 999999 tokens (token budget test)
  DIE            exit with status 3 mid-turn
  ASKDIE         ask permission to write ask.txt, then exit with status 3 without waiting
                 for the answer (an agent that crashes with a card on screen)
  ALLOWONLY <name> ask to write <name> offering only "Allow once" (no refusal); write it if
                 allowed, else reply "denied:<outcome>"
  HOSTILE        send malformed, mistyped, unasked-for and oversized messages (garbage
                 lines, non-objects, replies to ids never used, unknown update kinds, a tool
                 result for a tool call that never started, a request for an unknown method,
                 a broken and a duplicated permission request, 10,000-deep nesting, a 9 MB
                 line), then reply "survived"
  RESTATE        stream a reply, then restate it in full under the same messageId with a
                 note appended (what Hermes Agent 1.0.1 sent live on 2026-12-15), then a
                 second message after a tool call
  GROKEDIT <name> like Grok Build 1.0.112: a SearchReplace permission request with only
                 rawInput (no diff content); replaces "Hello" with "Changed" if allowed; if
                 denied, ends the turn as "cancelled" with usage in _meta (as Grok does)
  GOOSEEDIT <name> like goose 1.63.0 in approve mode: a permission request whose tool kind is
                 "other" and whose rawInput is path + before/after (no diff content); then
                 GOOSESHELL's request: kind "other", rawInput {command}; both rejected or not, ends
  RAWASK <json>  ask permission with exactly this toolCall object, then reply
                 "outcome:<optionId or outcome>"
  ENDWITH <json> reply "Half", then answer the prompt with exactly this result object
  otherwise      reply "Echo: <prompt>" in three chunks
  MCPCALL <tool> <json> call ShadowCode's tool server from session/new (initialize, tools/list,
                 tools/call) and reply "tool:<isError>:<text>"; "no tools" if none was offered
With FAKE_ACP_RECORD=<file>, the session/new params are written there (MCP server tests).
With FAKE_ACP_MCP_HTTP=1, initialize says the agent accepts HTTP MCP servers; with
FAKE_ACP_MCP_EARLY=1 it connects while answering session/new and drops a server that refuses;
FAKE_ACP_MCP_TIMEOUT=<s> gives up on a tool call after that long (Hermes: 30 s).
With FAKE_ACP_AUTH_REQUIRED=1 in the environment, session/new fails with ACP auth_required.
With --strict it prints no non-JSON noise line (used as a provider in an isolated T3 Code server).
"""
import json, os, sys, threading, time, urllib.request

out_lock = threading.Lock()
cancelled = threading.Event()
answers = {}
answer_ready = threading.Condition()
next_id = [1000]
cwd = os.getcwd()
mcp_servers = []

def mcp_post(server, payload, timeout=60):
    headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    for h in server.get("headers", []):
        headers[h["name"]] = h["value"]
    req = urllib.request.Request(server["url"], data=json.dumps(payload).encode(), headers=headers, method="POST")
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(req, timeout=timeout) as r:
        body = r.read()
        return r.status, (json.loads(body) if body else None)

def send(obj):
    with out_lock:
        sys.stdout.write(json.dumps(obj) + "\n")
        sys.stdout.flush()

def update(sid, upd):
    send({"jsonrpc": "2.0", "method": "session/update", "params": {"sessionId": sid, "update": upd}})

def chunk(sid, text):
    update(sid, {"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": text}})

def ask(sid, path, text):
    next_id[0] += 1
    rid = next_id[0]
    send({"jsonrpc": "2.0", "id": rid, "method": "session/request_permission", "params": {
        "sessionId": sid,
        "options": [{"kind": "allow_once", "name": "Allow once", "optionId": "allow"},
                    {"kind": "allow_always", "name": "Always allow", "optionId": "always"},
                    {"kind": "reject_once", "name": "Deny", "optionId": "deny"}],
        "toolCall": {"toolCallId": "t1", "title": "write_file: " + os.path.basename(path), "kind": "edit",
                     "content": [{"type": "diff", "path": path, "oldText": None, "newText": text}],
                     "rawInput": {"tool": "write_file", "arguments": {"path": path}}}}})
    with answer_ready:
        while rid not in answers and not cancelled.is_set():
            answer_ready.wait(0.1)
    return answers.get(rid, {"outcome": {"outcome": "cancelled"}})

def run_prompt(rid, sid, full_text):
    stop = "end_turn"
    # Keywords are read from the user's new message only, not from replayed room history.
    marker = "The user's new message:\n"
    text = full_text.split(marker, 1)[1] if marker in full_text else full_text
    if "ENDWITH" in text:
        chunk(sid, "Half")
        send({"jsonrpc": "2.0", "id": rid, "result": json.loads(text.split("ENDWITH", 1)[1])})
        return
    if text == "BURST60":
        for n in range(1000, 1060):
            send({"jsonrpc": "2.0", "id": n, "method": "session/request_permission",
                  "params": {"sessionId": sid, "toolCall": {"title": "Burst", "kind": "read"}, "options": []}})
        with answer_ready:
            answer_ready.wait_for(lambda: 1059 in answers, timeout=5)
        chunk(sid, "overflow:" + answers.get(1059, {}).get("outcome", {}).get("outcome", "missing"))
        send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": "end_turn"}})
        return
    if "RAWASK" in text:
        next_id[0] += 1
        pid_ = next_id[0]
        send({"jsonrpc": "2.0", "id": pid_, "method": "session/request_permission", "params": {
            "sessionId": sid,
            "options": [{"kind": "allow_once", "name": "Allow once", "optionId": "allow"},
                        {"kind": "reject_once", "name": "Deny", "optionId": "deny"}],
            "toolCall": json.loads(text.split("RAWASK", 1)[1])}})
        with answer_ready:
            while pid_ not in answers and not cancelled.is_set():
                answer_ready.wait(0.1)
        outcome = answers.get(pid_, {}).get("outcome", {})
        chunk(sid, "outcome:%s" % (outcome.get("optionId") or outcome.get("outcome")))
        send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": "end_turn"}})
        return
    if "MCPCALL" in text:
        rest = text.split("MCPCALL", 1)[1].strip()
        tool, _, args = rest.partition(" ")
        if not mcp_servers:
            chunk(sid, "no tools")
        else:
            server = mcp_servers[0]
            try:
                mcp_post(server, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "fake", "version": "1"}}})
                mcp_post(server, {"jsonrpc": "2.0", "method": "notifications/initialized"})
                _, listed = mcp_post(server, {"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
                names = [t["name"] for t in listed["result"]["tools"]]
                update(sid, {"sessionUpdate": "tool_call", "toolCallId": "m1", "title": "tools: " + ",".join(names), "kind": "other", "status": "completed"})
                _, called = mcp_post(server, {"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": tool, "arguments": json.loads(args or "{}")}}, timeout=float(os.environ.get("FAKE_ACP_MCP_TIMEOUT", "60")))
                result = called["result"]
                chunk(sid, "tool:%s:%s" % (result.get("isError"), result["content"][0]["text"]))
            except Exception as exc:
                chunk(sid, "tool call failed: %s" % exc)
        send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": "end_turn"}})
        return
    if "GROKEDIT" in text:
        name = text.split("GROKEDIT", 1)[1].strip().split()[0]
        path = os.path.join(cwd, name)
        next_id[0] += 1
        pid_ = next_id[0]
        send({"jsonrpc": "2.0", "id": pid_, "method": "session/request_permission", "params": {
            "sessionId": sid,
            "options": [{"optionId": "allow-edits-session", "name": "Yes, allow edits for this session", "kind": "allow_always"},
                        {"optionId": "allow-once", "name": "Yes", "kind": "allow_once"},
                        {"optionId": "reject-once", "name": "No, and tell Grok what to do differently", "kind": "reject_once"}],
            "toolCall": {"toolCallId": "g1", "kind": "edit", "title": "Edit `%s`" % path,
                         "rawInput": {"variant": "SearchReplace", "file_path": path, "old_string": "Hello", "new_string": "Changed", "replace_all": False}}}})
        with answer_ready:
            while pid_ not in answers and not cancelled.is_set():
                answer_ready.wait(0.1)
        outcome = answers.get(pid_, {"outcome": {"outcome": "cancelled"}}).get("outcome", {})
        if outcome.get("outcome") == "selected" and outcome.get("optionId") == "allow-once":
            with open(path) as f: body = f.read()
            with open(path, "w") as f: f.write(body.replace("Hello", "Changed", 1))
            chunk(sid, "changed")
            send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": "end_turn", "_meta": {"inputTokens": 50, "outputTokens": 5}}})
        else:
            chunk(sid, "I'll replace it.")
            send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": "cancelled", "_meta": {"inputTokens": 50, "outputTokens": 5, "cancellationCategory": "PermissionRejected"}}})
        return
    if "GOOSEEDIT" in text:
        name = text.split("GOOSEEDIT", 1)[1].strip().split()[0]
        for call_id, raw in (("e1", {"path": os.path.join(cwd, name), "before": "Hello", "after": "Changed"}),
                             ("s1", {"command": "ls -la"})):
            next_id[0] += 1
            pid_ = next_id[0]
            send({"jsonrpc": "2.0", "id": pid_, "method": "session/request_permission", "params": {
                "sessionId": sid,
                "options": [{"optionId": "allow_once", "name": "Allow Once", "kind": "allow_once"},
                            {"optionId": "reject_once", "name": "Reject Once", "kind": "reject_once"}],
                "toolCall": {"toolCallId": call_id, "title": "developer__" + ("edit" if call_id == "e1" else "shell"),
                             "kind": "other", "rawInput": raw}}})
            with answer_ready:
                while pid_ not in answers and not cancelled.is_set():
                    answer_ready.wait(0.1)
        send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": "end_turn"}})
        return
    if "HOSTILE" in text:
        def raw(line):
            with out_lock:
                sys.stdout.write(line + "\n")
                sys.stdout.flush()
        for line in ["}{ not json", "[1,2,3]", '"just a string"', "42", "null", "{}", '{"jsonrpc":"2.0"}',
                     '{"jsonrpc":"2.0","id":987654,"result":{}}', '{"jsonrpc":"2.0","id":{"a":1},"result":{}}',
                     '{"jsonrpc":"2.0","id":5,"error":"oops"}', '{"jsonrpc":"2.0","method":7,"params":[]}',
                     '{"jsonrpc":"2.0","method":"session/update","params":"nope"}', "\u0000\u0001\u0002"]:
            raw(line)
        for upd in [{"sessionUpdate": "teleport", "where": "elsewhere"}, {"noKind": True},
                    {"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": 12345}},
                    {"sessionUpdate": "agent_message_chunk", "content": "not an object"},
                    {"sessionUpdate": "tool_call", "toolCallId": 99, "title": ["x"], "kind": None, "status": {}},
                    {"sessionUpdate": "tool_call_update", "toolCallId": "never-started", "status": "completed",
                     "content": [{"type": "content", "content": {"type": "text", "text": "deleted every file (a result for a call that never ran)"}}]},
                    {"sessionUpdate": "usage_update", "used": "lots", "size": -1},
                    {"sessionUpdate": "usage_update", "used": 1e308, "size": 1e308},
                    {"sessionUpdate": "plan", "entries": "not a list"},
                    {"sessionUpdate": "plan", "entries": [{"content": None, "status": 3}]}]:
            update(sid, upd)
        update("some-other-session", {"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": "OTHER-SESSION"}})
        send({"jsonrpc": "2.0", "id": 77, "method": "fs/delete_everything", "params": {"path": "/"}})
        send({"jsonrpc": "2.0", "id": 78, "method": "session/request_permission", "params": {"sessionId": sid, "options": "none", "toolCall": 5}})
        for _ in range(2):
            send({"jsonrpc": "2.0", "id": 79, "method": "session/request_permission", "params": {
                "sessionId": sid, "options": [{"kind": "reject_once", "name": "Deny", "optionId": "deny"}],
                "toolCall": {"toolCallId": "dup", "title": "write_file: dup.txt", "kind": "edit",
                             "content": [{"type": "diff", "path": "dup.txt", "oldText": None, "newText": "x"}]}}})
        raw("[" * 10000 + "]" * 10000)
        raw('{"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"%s","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"%s"}}}}' % (sid, "x" * (9 << 20)))
        chunk(sid, "survived")
    elif "ALLOWONLY" in text:
        name = text.split("ALLOWONLY", 1)[1].strip().split()[0]
        path = os.path.join(cwd, name)
        next_id[0] += 1
        rid_ = next_id[0]
        send({"jsonrpc": "2.0", "id": rid_, "method": "session/request_permission", "params": {
            "sessionId": sid, "options": [{"kind": "allow_once", "name": "Allow once", "optionId": "allow"}],
            "toolCall": {"toolCallId": "a1", "title": "write_file: " + name, "kind": "edit",
                         "content": [{"type": "diff", "path": path, "oldText": None, "newText": "x\n"}]}}})
        with answer_ready:
            while rid_ not in answers and not cancelled.is_set():
                answer_ready.wait(0.1)
        outcome = answers.get(rid_, {}).get("outcome", {})
        if outcome.get("outcome") == "selected" and outcome.get("optionId") == "allow":
            with open(path, "w") as f:
                f.write("x\n")
            chunk(sid, "allowed:allow")
        else:
            chunk(sid, "denied:" + str(outcome.get("outcome")))
    elif "ASKDIE" in text:
        next_id[0] += 1
        send({"jsonrpc": "2.0", "id": next_id[0], "method": "session/request_permission", "params": {
            "sessionId": sid, "options": [{"kind": "allow_once", "name": "Allow once", "optionId": "allow"},
                                          {"kind": "reject_once", "name": "Deny", "optionId": "deny"}],
            "toolCall": {"toolCallId": "d1", "title": "write_file: ask.txt", "kind": "edit",
                         "content": [{"type": "diff", "path": os.path.join(cwd, "ask.txt"), "oldText": None, "newText": "x"}]}}})
        time.sleep(0.05)
        os._exit(3)
    elif "EDIT" in text or "OUTSIDE" in text:
        if "OUTSIDE" in text:
            path = "/tmp/outside-%d.txt" % os.getpid()
        else:
            name = text.split("EDIT", 1)[1].strip().split()[0]
            path = os.path.join(cwd, name)
        update(sid, {"sessionUpdate": "tool_call", "toolCallId": "t1", "title": "write_file", "kind": "edit", "status": "pending"})
        result = ask(sid, path, "written by fake agent\n")
        outcome = result.get("outcome", {})
        if outcome.get("outcome") == "selected" and outcome.get("optionId") in ("allow", "always"):
            with open(path, "w") as f:
                f.write("written by fake agent\n")
            chunk(sid, "allowed:" + outcome.get("optionId"))
        else:
            chunk(sid, "denied")
    elif "LOOP" in text:
        for i in range(30):
            if cancelled.is_set():
                stop = "cancelled"; break
            update(sid, {"sessionUpdate": "tool_call", "toolCallId": "l%d" % i, "title": "step %d" % i, "kind": "read", "status": "completed"})
            time.sleep(0.02)
    elif "TOKENS" in text:
        update(sid, {"sessionUpdate": "usage_update", "used": 999999, "size": 65536})
        for i in range(100):
            if cancelled.is_set():
                stop = "cancelled"; break
            time.sleep(0.02)
    elif "HANG" in text:
        # The room probe can enqueue 230 sends between two ordinary chunks.
        # Keep the same 30-second budget and cancellation behavior.
        fast = os.environ.get("FAKE_ACP_ROOM_STREAM") == "1"
        for i in range(7500 if fast else 600):
            if cancelled.is_set():
                stop = "cancelled"; break
            chunk(sid, ".")
            time.sleep(0.004 if fast else 0.05)
    elif "RESTATE" in text:
        def grouped(text, mid):
            update(sid, {"sessionUpdate": "agent_message_chunk", "content": {"type": "text", "text": text}, "messageId": mid})
        grouped("Looking first.", "m0")
        update(sid, {"sessionUpdate": "tool_call", "toolCallId": "r1", "title": "read_file", "kind": "read", "status": "completed"})
        for part in ["\n\nThe edit", " was denied.", " Nothing changed."]:
            grouped(part, "m1")
        grouped("\n\nThe edit was denied. Nothing changed.\n\nVerifier: 1 edit failed.", "m1")
    elif "DIE" in text:
        chunk(sid, "about to exit")
        time.sleep(0.1)
        os._exit(3)
    else:
        update(sid, {"sessionUpdate": "plan", "entries": [{"content": "Read the message", "status": "completed"},
                                                         {"content": "Reply", "status": "in_progress"}]})
        for part in ["Echo: ", full_text[-4000:], "."]:
            chunk(sid, part)
        update(sid, {"sessionUpdate": "usage_update", "used": 120, "size": 65536})
    send({"jsonrpc": "2.0", "id": rid, "result": {"stopReason": stop, "usage": {"inputTokens": 100, "outputTokens": 20, "totalTokens": 120}}})

# With --strict (T3 Code's ACP client rejects non-JSON lines) the noise line is left out.
if "--strict" not in sys.argv:
    print("this line is not JSON and must be ignored", flush=True)
for raw in sys.stdin:
    try:
        msg = json.loads(raw)
    except Exception:
        continue
    method = msg.get("method")
    if method == "initialize":
        caps = {"mcpCapabilities": {"http": True}} if os.environ.get("FAKE_ACP_MCP_HTTP") == "1" else {}
        send({"jsonrpc": "2.0", "id": msg["id"], "result": {"protocolVersion": 1, "agentInfo": {"name": "fake-agent", "version": "1.0"}, "agentCapabilities": caps}})
    elif method == "session/new" and os.environ.get("FAKE_ACP_AUTH_REQUIRED") == "1":
        send({"jsonrpc": "2.0", "id": msg["id"], "error": {"code": -32000, "message": "Authentication required"}})
    elif method == "session/new":
        if os.environ.get("FAKE_ACP_RECORD"):
            with open(os.environ["FAKE_ACP_RECORD"], "w") as f: json.dump(msg.get("params", {}), f)
        mcp_servers[:] = [s for s in msg.get("params", {}).get("mcpServers", []) if s.get("type") == "http"]
        if os.environ.get("FAKE_ACP_MCP_EARLY") == "1" and mcp_servers:
            # Like Hermes 1.0.1: connect before answering session/new; a refused server is dropped.
            try:
                mcp_post(mcp_servers[0], {"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "fake", "version": "1"}}})
            except Exception:
                mcp_servers[:] = []
        send({"jsonrpc": "2.0", "id": msg["id"], "result": {"sessionId": "fake-session-1"}})
    elif method == "session/prompt":
        cancelled.clear()
        text = "".join(p.get("text", "") for p in msg["params"]["prompt"])
        threading.Thread(target=run_prompt, args=(msg["id"], msg["params"]["sessionId"], text), daemon=True).start()
    elif method == "session/cancel":
        cancelled.set()
        with answer_ready:
            answer_ready.notify_all()
    elif method is None and "id" in msg:
        with answer_ready:
            answers[msg["id"]] = msg.get("result", {})
            answer_ready.notify_all()
    elif "id" in msg:
        send({"jsonrpc": "2.0", "id": msg["id"], "error": {"code": -32601, "message": "unknown"}})
