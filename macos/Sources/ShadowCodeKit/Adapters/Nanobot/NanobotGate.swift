/// ShadowCode's approval gate for nanobot (D39), written into the agent's private profile and
/// run with nanobot's own Python (`python -I shadowcode_nanobot_gate.py --config … --workspace …
/// --memory … [--allow-commands]`). `--describe` reads one tool call as JSON and prints what the
/// gate would do, without importing nanobot (used by the tests).
enum NanobotGate {
    static let fileName = "shadowcode_nanobot_gate.py"

    static let source = #"""
# ShadowCode approval gate for nanobot. Written by ShadowCode into this agent's private
# profile and run with nanobot's own Python: python -I <this file> --config ... --workspace ...
#
# It runs nanobot's ACP server (protocol v1) with three changes, and refuses to start if any
# of them can't be made:
# * Every tool call passes through `gate` first. Only READ_ONLY tools run unasked, and only
#   inside the project. File writes and patches ask with the whole file before and after;
#   commands ask with the exact command line (or are refused when commands are off). Every
#   other tool, including tools nanobot adds later and MCP tools, is refused.
# * Each ACP turn records its session, so the gate knows whom to ask.
# * nanobot's memory store and its workspace identity file live in ShadowCode's private
#   profile, not in the project.
# * A Python audit hook refuses every network connection and name lookup that isn't for
#   this Mac (loopback), and any connection to the closed proxy port, and logs each one as
#   "shadowcode-gate: blocked ..." on stderr.
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shlex
import sys
from pathlib import Path

READ_ONLY = frozenset({"read_file", "list_dir", "find_files", "grep"})
PATH_KEYS = ("path", "file_path", "filepath", "directory", "dir", "root", "folder")
MAX_FILE_BYTES = 2_000_000


def _real(workspace, value):
    path = os.path.expanduser(value)
    if not os.path.isabs(path):
        path = os.path.join(workspace, path)
    return os.path.realpath(path)


def _inside(workspace, path):
    root = os.path.realpath(workspace)
    return path == root or path.startswith(root.rstrip(os.sep) + os.sep)


def _read_text(path):
    """(exists, text); text None when the file isn't readable UTF-8 text."""
    if not os.path.exists(path):
        return False, None
    if not os.path.isfile(path) or os.path.getsize(path) > MAX_FILE_BYTES:
        return True, None
    try:
        with open(path, "rb") as handle:
            return True, handle.read().decode("utf-8")
    except (OSError, UnicodeDecodeError):
        return True, None


def _deny(reason):
    return {"action": "deny", "reason": reason}


def _patch_result(workspace, edits):
    """The files apply_patch would write, as [(path, old or None, new)], or a refusal reason.
    Mirrors nanobot 0.5.1's ApplyPatchTool: actions add/replace, CRLF kept."""
    if not isinstance(edits, list) or not edits:
        return None, "must provide edits"
    writes, originals, order = {}, {}, []
    for edit in edits:
        if not isinstance(edit, dict):
            return None, "each edit must be an object"
        raw = edit.get("path")
        if not isinstance(raw, str) or not raw.strip():
            return None, "every edit needs a path"
        path = _real(workspace, raw)
        if not _inside(workspace, path):
            return None, "%s is outside the project folder" % raw
        action = edit.get("action")
        if action not in ("add", "replace"):
            return None, "unknown action: %s" % action
        old_text = edit.get("old_text") or ""
        if action == "replace" and not old_text:
            return None, "old_text required for replace: %s" % raw
        new_text = edit.get("new_text")
        if not isinstance(new_text, str):
            return None, "new_text required for %s: %s" % (action, raw)
        content = writes.get(path)
        if content is None:
            exists, text = _read_text(path)
            if exists and text is None:
                return None, "file is not UTF-8 text: %s" % raw
            if not exists and action == "replace":
                return None, "file to update does not exist: %s" % raw
            originals[path] = text
            order.append(path)
            content = text or ""
        norm = content.replace("\r\n", "\n")
        if action == "add":
            norm_new = new_text.replace("\r\n", "\n")
            if norm and norm_new and not norm.endswith("\n") and not norm_new.startswith("\n"):
                norm += "\n"
            updated = norm + norm_new
            if updated and not updated.endswith("\n"):
                updated += "\n"
        else:
            norm_old = str(old_text).replace("\r\n", "\n")
            pos = norm.find(norm_old)
            if pos < 0:
                return None, "old_text not found in %s" % raw
            if norm.find(norm_old, pos + 1) >= 0:
                return None, "old_text appears multiple times in %s" % raw
            updated = norm[:pos] + new_text.replace("\r\n", "\n") + norm[pos + len(norm_old):]
        writes[path] = updated.replace("\n", "\r\n") if "\r\n" in content else updated
    return [(path, originals[path], writes[path]) for path in order], None


def describe(name, args, workspace, allow_commands):
    """What the gate does with one tool call: allow, deny (with the reason the model sees)
    or ask (with what the card shows). Pure: reads files, never writes."""
    if not isinstance(name, str) or not isinstance(args, dict):
        return _deny("ShadowCode couldn't read this tool call, so it didn't run.")
    if name in READ_ONLY:
        for key in PATH_KEYS:
            value = args.get(key)
            if isinstance(value, str) and value and not _inside(workspace, _real(workspace, value)):
                return _deny("Reading outside the project folder isn't allowed in ShadowCode.")
        return {"action": "allow"}
    if name == "write_file":
        raw, content = args.get("path"), args.get("content")
        if not isinstance(raw, str) or not raw.strip() or not isinstance(content, str):
            return _deny("write_file needs a path and content.")
        path = _real(workspace, raw)
        if not _inside(workspace, path):
            return _deny("Changing files outside the project folder isn't allowed in ShadowCode.")
        exists, old = _read_text(path)
        if exists and old is None:
            return _deny("ShadowCode can only show changes to text files, so it refused this write.")
        return {"action": "ask", "kind": "edit", "title": "Write " + os.path.basename(path),
                "diffs": [{"path": path, "old": old, "new": content}]}
    if name == "apply_patch":
        if args.get("dry_run") is True:
            edits = args.get("edits")
            if isinstance(edits, list):
                for edit in edits:
                    raw = edit.get("path") if isinstance(edit, dict) else None
                    if not isinstance(raw, str) or not raw.strip() or not _inside(workspace, _real(workspace, raw)):
                        return _deny("Reading outside the project folder isn't allowed in ShadowCode.")
            elif edits is not None:
                return _deny("Error applying patch: must provide edits")
            return {"action": "allow"}
        files, error = _patch_result(workspace, args.get("edits"))
        if error:
            return _deny("Error applying patch: " + error)
        names = [os.path.basename(path) for path, _, _ in files]
        title = "Edit " + names[0] + (" and %d more" % (len(names) - 1) if len(names) > 1 else "")
        return {"action": "ask", "kind": "edit", "title": title,
                "diffs": [{"path": path, "old": old, "new": new} for path, old, new in files]}
    if name == "exec":
        command = args.get("command", args.get("cmd"))
        if isinstance(command, list) and all(isinstance(part, str) for part in command):
            command = shlex.join(command)
        if not isinstance(command, str) or not command.strip():
            return _deny("exec needs a command.")
        if not allow_commands:
            return _deny("Running commands is turned off in ShadowCode (Settings > Permissions).")
        folder = args.get("working_dir") or args.get("workdir") or workspace
        cwd = _real(workspace, folder) if isinstance(folder, str) else workspace
        return {"action": "ask", "kind": "execute", "title": "Run " + command[:80], "command": command, "cwd": cwd}
    return _deny("ShadowCode doesn't allow nanobot's %s tool here, so it didn't run." % name)


LOOPBACK = frozenset({"127.0.0.1", "::1", "localhost", "::ffff:127.0.0.1"})
CLOSED_PROXY_PORT = 9


def network_guard(event, args):
    """sys.addaudithook: only this Mac, and never the closed proxy port."""
    if event in ("socket.connect", "socket.sendto", "socket.sendmsg"):
        address = args[1] if len(args) > 1 else None
        if not isinstance(address, tuple) or len(address) < 2:
            return  # a Unix socket or connected sendmsg without destination
        host, port = str(address[0]), address[1]
        if host in LOOPBACK and port != CLOSED_PROXY_PORT:
            return
        print("shadowcode-gate: blocked a network connection to %s:%s" % (host, port), file=sys.stderr, flush=True)
        raise PermissionError("ShadowCode doesn't let nanobot use the network.")
    if event == "socket.getaddrinfo":
        host = args[0]
        if isinstance(host, bytes):
            host = host.decode("ascii", "replace")
        if host is None or str(host) in LOOPBACK:
            return
        print("shadowcode-gate: blocked a name lookup for %s" % host, file=sys.stderr, flush=True)
        raise PermissionError("ShadowCode doesn't let nanobot use the network.")


def _arguments(raw):
    if isinstance(raw, dict):
        return raw
    if isinstance(raw, str):
        try:
            value = json.loads(raw)
        except ValueError:
            return None
        return value if isinstance(value, dict) else None
    return None


def install(workspace, allow_commands, memory_root):
    """Patches nanobot; raises if anything it depends on has changed."""
    import contextvars
    import inspect

    from acp import schema as s
    from nanobot.acp import agent as acp_agent
    from nanobot.acp import v1
    from nanobot.agent import context as agent_context
    from nanobot.agent.tools import execution
    from nanobot.agent.tools.tool_search import discovery_target
    from nanobot.session import location as session_location

    original = getattr(execution, "_execute_tool_call_inner", None)
    if not inspect.iscoroutinefunction(original):
        raise RuntimeError("nanobot's tool execution changed")
    if list(inspect.signature(original).parameters)[:2] != ["run_tools", "wire_call"]:
        raise RuntimeError("nanobot's tool execution signature changed")
    def names(code):
        found = set(code.co_names)
        for const in code.co_consts:
            if inspect.iscode(const):
                found |= names(const)
        return found

    if "_execute_tool_call_inner" not in names(execution.execute_tool_calls.__code__):
        raise RuntimeError("nanobot no longer runs tools through the gated function")
    hint = getattr(execution, "with_tool_error_hint", None)
    if not callable(hint):
        raise RuntimeError("nanobot's tool error helper changed")
    if not inspect.iscoroutinefunction(getattr(acp_agent.NanobotAgent, "_turn", None)):
        raise RuntimeError("nanobot's ACP turn changed")
    if not callable(getattr(v1.V1Agent, "on_connect", None)):
        raise RuntimeError("nanobot's ACP connection changed")
    store = getattr(agent_context, "MemoryStore", None)
    if not isinstance(store, type):
        raise RuntimeError("nanobot's memory store changed")
    locator = getattr(session_location, "SessionLocation", None)
    if not isinstance(inspect.getattr_static(locator, "_workspace_id_path", None), staticmethod):
        raise RuntimeError("nanobot's workspace identity file changed")

    session = contextvars.ContextVar("shadowcode_session", default=None)
    state = {"client": None}
    options = [s.PermissionOption(option_id="allow_once", name="Allow once", kind="allow_once"),
               s.PermissionOption(option_id="reject_once", name="Reject", kind="reject_once")]

    def refuse(name, reason):
        return hint("Error: " + reason), {"name": name, "status": "error", "detail": reason[:120]}

    async def gate(run_tools, wire_call, *rest, **kwargs):
        try:
            _, call = discovery_target(run_tools, wire_call)
            name, args = call.name, _arguments(call.arguments)
            decision = describe(name, args, workspace, allow_commands)
        except Exception as exc:  # fail closed
            return refuse(getattr(wire_call, "name", "tool"), "ShadowCode's gate couldn't check this call (%s)." % type(exc).__name__)
        if decision["action"] == "allow":
            return await original(run_tools, wire_call, *rest, **kwargs)
        if decision["action"] == "deny":
            return refuse(name, decision["reason"])
        sid, client = session.get(), state["client"]
        if sid is None or client is None:
            return refuse(name, "There was no one to ask, so ShadowCode didn't run it.")
        if decision["kind"] == "edit":
            content = [s.FileEditToolCallContent(type="diff", path=d["path"], old_text=d["old"], new_text=d["new"])
                       for d in decision["diffs"]]
            raw = {"path": decision["diffs"][0]["path"]}
            locations = [s.ToolCallLocation(path=d["path"]) for d in decision["diffs"]]
        else:
            content = [s.ContentToolCallContent(type="content", content=s.TextContentBlock(type="text", text="In " + decision["cwd"]))]
            raw = {"command": decision["command"], "cwd": decision["cwd"]}
            locations = None
        update = s.ToolCallUpdate(tool_call_id=str(getattr(wire_call, "id", "") or "call"), title=decision["title"],
                                  kind=decision["kind"], status="pending", content=content, raw_input=raw, locations=locations)
        response = await client.request_permission(session_id=sid, tool_call=update, options=options)
        outcome = response.outcome
        if getattr(outcome, "outcome", None) != "selected" or getattr(outcome, "option_id", None) != "allow_once":
            return refuse(name, "This was declined in ShadowCode, so nothing changed. Don't try it again.")
        if decision["kind"] == "edit":
            again = describe(name, args, workspace, allow_commands)
            if again.get("diffs") != decision["diffs"]:
                return refuse(name, "The file changed after the person approved, so ShadowCode didn't apply it.")
        return await original(run_tools, wire_call, *rest, **kwargs)

    original_turn = acp_agent.NanobotAgent._turn

    async def turn(self, session_id, message, emit):
        token = session.set(session_id)
        try:
            return await original_turn(self, session_id, message, emit)
        finally:
            session.reset(token)

    original_connect = v1.V1Agent.on_connect

    def on_connect(self, conn):
        state["client"] = conn
        return original_connect(self, conn)

    class PrivateMemoryStore(store):
        def __init__(self, _workspace, *args, **kwargs):
            super().__init__(Path(memory_root), *args, **kwargs)

    # nanobot keeps a workspace's identity in <project>/.nanobot/workspace-id; ShadowCode
    # keeps it in the profile instead, one folder per project path.
    identities = os.path.join(os.path.dirname(os.path.abspath(memory_root)), "workspace-ids")

    def workspace_id_path(workspace_path):
        key = hashlib.sha256(str(Path(workspace_path).resolve(strict=False)).encode()).hexdigest()[:32]
        folder = os.path.join(identities, key)
        os.makedirs(folder, mode=0o700, exist_ok=True)
        return Path(folder) / "workspace-id"

    os.makedirs(memory_root, mode=0o700, exist_ok=True)
    locator._workspace_id_path = staticmethod(workspace_id_path)
    execution._execute_tool_call_inner = gate
    acp_agent.NanobotAgent._turn = turn
    v1.V1Agent.on_connect = on_connect
    agent_context.MemoryStore = PrivateMemoryStore


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--describe", action="store_true")
    parser.add_argument("--config")
    parser.add_argument("--workspace")
    parser.add_argument("--memory")
    parser.add_argument("--allow-commands", action="store_true")
    parser.add_argument("--check-network", nargs=2, metavar=("HOST", "PORT"))
    options = parser.parse_args()
    sys.addaudithook(network_guard)
    if options.check_network:
        import socket
        host, port = options.check_network[0], int(options.check_network[1])
        try:
            socket.create_connection((host, port), timeout=2).close()
            print("connected")
        except PermissionError:
            print("blocked")
        except OSError:
            print("refused")
        return 0
    if options.describe:
        request = json.load(sys.stdin)
        print(json.dumps(describe(request.get("name"), request.get("arguments"), request["workspace"],
                                  bool(request.get("allowCommands"))), sort_keys=True))
        return 0
    if not (options.config and options.workspace and options.memory):
        print("ShadowCode's nanobot gate needs --config, --workspace and --memory.", file=sys.stderr)
        return 2
    workspace = os.path.realpath(options.workspace)
    try:
        install(workspace, options.allow_commands, options.memory)
        from nanobot.cli.commands import acp
    except Exception as exc:
        print("ShadowCode's approval gate couldn't load, so nanobot wasn't started: %s" % exc, file=sys.stderr)
        return 3
    print("shadowcode-gate: installed", file=sys.stderr)
    acp(workspace=workspace, config=options.config, acp_version="1", allow_client_mcp=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
"""#
}
