"""A stand-in for `pi --mode rpc` (JSONL on stdio) for PiRPCSession contract tests.

Prompts are scripted by keyword:
  "edit"    -> tool_execution_start(edit calc.py), approval select; writes the file only
               when the answer is exactly "Allow once".
  "dialog"  -> an unrelated confirm dialog; replies with what the client answered.
  "unknown" -> an approval select for a tool call that was never announced.
  "slow"    -> streams text until an abort command arrives, then settles aborted.
  "fail"    -> the model request fails (assistant stopReason "error").
  "ENDWITH <json>" -> emits exactly these records; with [] Pi says it handled the prompt
               itself, so no run starts.
  anything else -> replies "echo: <message>".
"""
import json
import os
import sys
import threading
import time

out_lock = threading.Lock()
answers = {}
answer_ready = threading.Condition()
aborted = threading.Event()


def emit(record):
    with out_lock:
        sys.stdout.write(json.dumps(record) + "\n")
        sys.stdout.flush()


def wait_answer(request_id):
    with answer_ready:
        while request_id not in answers:
            answer_ready.wait()
        return answers.pop(request_id)


def text(message):
    emit({"type": "message_start", "message": {"role": "assistant", "content": []}})
    emit({"type": "message_update", "assistantMessageEvent": {"type": "text_delta", "contentIndex": 0, "delta": message}})
    emit({"type": "message_end", "message": {"role": "assistant", "content": [{"type": "text", "text": message}],
                                             "stopReason": "stop", "usage": {"input": 10, "output": 3, "cacheRead": 5}}})


def run(message):
    aborted.clear()
    if "ENDWITH" in message:
        for record in json.loads(message.rsplit("ENDWITH", 1)[1]):
            emit(record)
        return
    if "edit" in message:
        emit({"type": "tool_execution_start", "toolCallId": "call-1", "toolName": "edit",
              "args": {"path": "calc.py", "edits": [{"oldText": "a - b", "newText": "a + b"}]}})
        emit({"type": "extension_ui_request", "id": "ui-1", "method": "select",
              "title": "shadowcode-approval:call-1", "options": ["Allow once", "Reject"]})
        answer = wait_answer("ui-1")
        if answer.get("value") == "Allow once":
            path = os.path.join(os.getcwd(), "calc.py")
            with open(path) as handle:
                content = handle.read()
            with open(path, "w") as handle:
                handle.write(content.replace("a - b", "a + b"))
            emit({"type": "tool_execution_end", "toolCallId": "call-1", "toolName": "edit",
                  "result": {"content": [{"type": "text", "text": "Edited."}]}, "isError": False})
            text("done")
        else:
            emit({"type": "tool_execution_end", "toolCallId": "call-1", "toolName": "edit",
                  "result": {"content": [{"type": "text", "text": "blocked"}]}, "isError": True})
            text("not changed: " + json.dumps(answer, sort_keys=True))
    elif "dialog" in message:
        emit({"type": "extension_ui_request", "id": "ui-2", "method": "confirm", "title": "Delete everything?"})
        emit({"type": "extension_ui_request", "id": "ui-3", "method": "notify", "message": "fyi"})
        text("dialog answer: " + json.dumps(wait_answer("ui-2"), sort_keys=True))
    elif "unknown" in message:
        emit({"type": "extension_ui_request", "id": "ui-4", "method": "select",
              "title": "shadowcode-approval:never-announced", "options": ["Allow once", "Reject"]})
        text("unknown answer: " + json.dumps(wait_answer("ui-4"), sort_keys=True))
    elif "slow" in message:
        emit({"type": "message_start", "message": {"role": "assistant", "content": []}})
        for n in range(1, 2000):
            if aborted.is_set():
                break
            emit({"type": "message_update", "assistantMessageEvent": {"type": "text_delta", "contentIndex": 0, "delta": f"{n}\n"}})
            time.sleep(0.02)
        emit({"type": "message_end", "message": {"role": "assistant", "content": [], "stopReason": "aborted", "usage": {}}})
        emit({"type": "agent_settled", "aborted": True})
        return
    elif "fail" in message:
        emit({"type": "message_start", "message": {"role": "assistant", "content": []}})
        emit({"type": "message_end", "message": {"role": "assistant", "content": [], "stopReason": "error",
                                                 "errorMessage": "connection refused", "usage": {}}})
    else:
        text("echo: " + message)
    emit({"type": "agent_settled", "aborted": False})


for line in sys.stdin:
    record = json.loads(line)
    kind = record.get("type")
    if kind == "get_state":
        emit({"id": record.get("id"), "type": "response", "command": "get_state", "success": True, "data": {"model": None}})
    elif kind == "prompt":
        if record["message"].endswith("ENDWITH []"):
            emit({"id": record.get("id"), "type": "response", "command": "prompt", "success": True, "data": {"disposition": "handled"}})
            continue
        emit({"id": record.get("id"), "type": "response", "command": "prompt", "success": True, "data": {"disposition": "started"}})
        threading.Thread(target=run, args=(record["message"],), daemon=True).start()
    elif kind == "abort":
        aborted.set()
        emit({"id": record.get("id"), "type": "response", "command": "abort", "success": True})
    elif kind == "extension_ui_response":
        with answer_ready:
            answers[record["id"]] = record
            answer_ready.notify_all()
