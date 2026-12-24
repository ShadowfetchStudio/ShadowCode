"""A stand-in for Open Interpreter's `app-server` (Codex app-server protocol: JSON-RPC
without the "jsonrpc" field, one message per line on stdio) for AppServerSession tests.

Turns are scripted by keyword in the prompt:
  "edit"     -> a fileChange item for calc.py (a - b -> a + b) and its approval request;
                writes the file only when the decision is exactly "accept".
  "twohunks" -> a fileChange whose diff has two hunks.
  "unnamed"  -> a fileChange whose second file has no path.
  "stale"    -> a fileChange whose diff doesn't match the file.
  "unknown"  -> an approval request for a change that was never announced.
  "grantroot" -> the calc.py edit, but its approval request also asks for write access
                under the project's parent folder (grantRoot).
  "readonly" -> a read-only command that runs inside the sandbox without asking.
  "command"  -> a command approval request (`rm -rf build`).
  "grants"   -> a permissions request and a user-input request.
  "slow"     -> streams text until turn/interrupt arrives, then ends "interrupted".
  "fail"     -> an error notification, then the turn fails.
  "ENDWITH <json>" -> text, then turn/completed with exactly this turn object.
  anything else -> replies "echo: <message>".
Each answer the client gives is echoed in the reply as "decision=<value>" or "<method>=<json>".
"""
import json
import os
import sys
import threading
import time

out_lock = threading.Lock()
answers = {}
answer_ready = threading.Condition()
interrupted = threading.Event()
next_id = [1000]
thread_id = "thread-1"


def emit(record):
    with out_lock:
        sys.stdout.write(json.dumps(record) + "\n")
        sys.stdout.flush()


def notify(method, params):
    emit({"method": method, "params": params})


def ask(method, params):
    next_id[0] += 1
    request_id = next_id[0]
    emit({"id": request_id, "method": method, "params": params})
    with answer_ready:
        while request_id not in answers:
            answer_ready.wait()
        return answers.pop(request_id)


def message(turn, text, item="msg-1"):
    notify("item/started", {"threadId": thread_id, "turnId": turn, "item": {"type": "agentMessage", "id": item, "text": ""}})
    notify("item/agentMessage/delta", {"threadId": thread_id, "turnId": turn, "itemId": item, "delta": text})
    notify("item/completed", {"threadId": thread_id, "turnId": turn, "item": {"type": "agentMessage", "id": item, "text": text}})


def finish(turn, status="completed", error=None):
    notify("thread/tokenUsage/updated", {"threadId": thread_id, "turnId": turn, "tokenUsage": {
        "last": {"inputTokens": 120, "outputTokens": 7, "totalTokens": 127, "cachedInputTokens": 0, "reasoningOutputTokens": 0},
        "total": {"inputTokens": 120, "outputTokens": 7, "totalTokens": 127, "cachedInputTokens": 0, "reasoningOutputTokens": 0},
        "modelContextWindow": 32768}})
    notify("turn/completed", {"threadId": thread_id, "turn": {"id": turn, "items": [], "status": status, "error": error}})


def file_change(turn, item, changes, write, grant_root=None):
    notify("item/started", {"threadId": thread_id, "turnId": turn,
                            "item": {"type": "fileChange", "id": item, "changes": changes, "status": "inProgress"}})
    answer = ask("item/fileChange/requestApproval", {"threadId": thread_id, "turnId": turn, "itemId": item,
                                                     "reason": None, "grantRoot": grant_root})
    decision = answer.get("result", {}).get("decision")
    if decision == "accept" and write:
        write()
    status = "completed" if decision == "accept" else "declined"
    notify("item/completed", {"threadId": thread_id, "turnId": turn,
                              "item": {"type": "fileChange", "id": item, "changes": changes, "status": status}})
    return decision


def run(turn, text):
    interrupted.clear()
    calc = os.path.join(os.getcwd(), "calc.py")
    if "grantroot" in text:
        diff = "@@ -1,2 +1,2 @@\n def add(a, b):\n-    return a - b\n+    return a + b\n"

        def write():
            with open(calc, "w") as handle:
                handle.write("granted\n")
        decision = file_change(turn, "fc-g", [{"path": "calc.py", "kind": {"type": "update", "move_path": None}, "diff": diff}],
                               write, grant_root=os.path.dirname(os.getcwd()))
        message(turn, "decision=%s" % decision)
    elif "readonly" in text:
        item = {"type": "commandExecution", "id": "cmd-r", "command": "/bin/zsh -lc 'cat calc.py'", "cwd": os.getcwd(),
                "status": "inProgress"}
        notify("item/started", {"threadId": thread_id, "turnId": turn, "item": item})
        notify("item/completed", {"threadId": thread_id, "turnId": turn, "item": dict(item, status="completed",
                                  aggregatedOutput="def add(a, b):\n", exitCode=0)})
        message(turn, "read it")
    elif "twohunks" in text:
        diff = "@@ -1,1 +1,1 @@\n-a = 1\n+a = 10\n@@ -3,1 +3,1 @@\n-c = 3\n+c = 30\n"
        decision = file_change(turn, "fc-2", [{"path": calc, "kind": {"type": "update", "move_path": None}, "diff": diff}], None)
        message(turn, "decision=%s" % decision)
    elif "ENDWITH" in text:
        message(turn, "Half")
        notify("turn/completed", {"threadId": thread_id, "turn": json.loads(text.rsplit("ENDWITH", 1)[1])})
        return
    elif "unnamed" in text:
        changes = [{"path": "calc.py", "kind": {"type": "add"}, "diff": "x"}, {"kind": {"type": "delete"}, "diff": ""}]
        message(turn, "decision=%s" % file_change(turn, "fc-u", changes, None))
    elif "withdrawn" in text:
        # "withdrawn integer|string": asks, then takes the question back once a file named "go" appears.
        # "withdrawn ending" ends the turn instead. "withdrawn late" takes it back after the answer.
        changes = [{"path": "new.txt", "kind": {"type": "add"}, "diff": "x\n"}]
        notify("item/started", {"threadId": thread_id, "turnId": turn,
                                "item": {"type": "fileChange", "id": "fc-w", "changes": changes, "status": "inProgress"}})
        request_id = 70 if "integer" in text else "70"
        emit({"id": request_id, "method": "item/fileChange/requestApproval",
              "params": {"threadId": thread_id, "turnId": turn, "itemId": "fc-w", "reason": None, "grantRoot": None}})
        if "late" in text:
            with answer_ready:
                while request_id not in answers:
                    answer_ready.wait()
        else:
            while not os.path.exists("go"):
                time.sleep(0.01)
        if "ending" not in text:
            notify("serverRequest/resolved", {"threadId": thread_id, "requestId": request_id})
            time.sleep(0.5)
            message(turn, "answers=%s" % [answers[key]["result"]["decision"] for key in list(answers)])
    elif "stale" in text:
        diff = "@@ -1,2 +1,2 @@\n def nothing():\n-    pass\n+    return 1\n"
        decision = file_change(turn, "fc-3", [{"path": "calc.py", "kind": {"type": "update", "move_path": None}, "diff": diff}], None)
        message(turn, "decision=%s" % decision)
    elif "edit" in text:
        diff = "@@ -1,2 +1,2 @@\n def add(a, b):\n-    return a - b\n+    return a + b\n"

        def write():
            with open(calc) as handle:
                content = handle.read()
            with open(calc, "w") as handle:
                handle.write(content.replace("a - b", "a + b"))
        decision = file_change(turn, "fc-1", [{"path": "calc.py", "kind": {"type": "update", "move_path": None}, "diff": diff}], write)
        message(turn, "decision=%s" % decision)
    elif "unknown" in text:
        answer = ask("item/fileChange/requestApproval", {"threadId": thread_id, "turnId": turn, "itemId": "never-announced",
                                                         "reason": "trust me", "grantRoot": None})
        message(turn, "decision=%s" % answer.get("result", {}).get("decision"))
    elif "command" in text:
        notify("item/started", {"threadId": thread_id, "turnId": turn, "item": {
            "type": "commandExecution", "id": "cmd-1", "command": "/bin/zsh -lc 'rm -rf build'", "cwd": os.getcwd(),
            "status": "inProgress"}})
        answer = ask("item/commandExecution/requestApproval", {"threadId": thread_id, "turnId": turn, "itemId": "cmd-1",
                                                               "command": "  " if "empty command" in text else "/bin/zsh -lc 'rm -rf build'", "cwd": os.getcwd(),
                                                               "reason": "clean up"})
        decision = answer.get("result", {}).get("decision")
        notify("item/completed", {"threadId": thread_id, "turnId": turn, "item": {
            "type": "commandExecution", "id": "cmd-1", "command": "rm -rf build", "status": "declined" if decision != "accept" else "completed",
            "aggregatedOutput": "", "exitCode": 0 if decision == "accept" else None}})
        message(turn, "decision=%s" % decision)
    elif "grants" in text:
        permissions = ask("item/permissions/requestApproval", {"threadId": thread_id, "turnId": turn, "itemId": "p-1",
                                                               "permissions": {"network": {"enabled": True}}, "reason": "fetch"})
        user_input = ask("item/tool/requestUserInput", {"threadId": thread_id, "turnId": turn, "itemId": "q-1", "questions": []})
        message(turn, "permissions=%s input=%s" % (json.dumps(permissions.get("result"), sort_keys=True),
                                                   json.dumps(user_input.get("result"), sort_keys=True)))
    elif "slow" in text:
        notify("item/started", {"threadId": thread_id, "turnId": turn, "item": {"type": "agentMessage", "id": "msg-s", "text": ""}})
        for count in range(400):
            if interrupted.is_set():
                break
            notify("item/agentMessage/delta", {"threadId": thread_id, "turnId": turn, "itemId": "msg-s", "delta": "%d " % count})
            time.sleep(0.05)
        finish(turn, "interrupted" if interrupted.is_set() else "completed")
        return
    elif "fail" in text:
        notify("error", {"threadId": thread_id, "turnId": turn, "willRetry": False,
                         "error": {"message": "stream disconnected before completion", "codexErrorInfo": None}})
        finish(turn, "failed", {"message": "stream disconnected before completion", "codexErrorInfo": None})
        return
    else:
        message(turn, "echo: " + text)
    finish(turn)


turns = [0]
for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    record = json.loads(line)
    method = record.get("method")
    if method is None:
        with answer_ready:
            answers[record["id"]] = record
            answer_ready.notify_all()
        continue
    if method == "initialize":
        emit({"id": record["id"], "result": {"userAgent": "fake-app-server/0.0.71", "codexHome": "/nowhere",
                                             "platformFamily": "unix", "platformOs": "macos"}})
    elif method == "initialized":
        pass
    elif method == "thread/start":
        emit({"id": record["id"], "result": {"thread": {"id": thread_id, "cwd": record["params"]["cwd"]},
                                             "model": "local", "approvalPolicy": record["params"].get("approvalPolicy")}})
    elif method == "turn/start":
        turns[0] += 1
        turn = "turn-%d" % turns[0]
        text = record["params"]["input"][0]["text"]
        emit({"id": record["id"], "result": {"turn": {"id": turn, "items": [], "status": "inProgress", "error": None}}})
        notify("turn/started", {"threadId": thread_id, "turn": {"id": turn, "items": [], "status": "inProgress", "error": None}})
        threading.Thread(target=run, args=(turn, text), daemon=True).start()
    elif method == "turn/interrupt":
        interrupted.set()
        emit({"id": record["id"], "result": {}})
    else:
        emit({"id": record["id"], "error": {"code": -32601, "message": "unknown method " + method}})
