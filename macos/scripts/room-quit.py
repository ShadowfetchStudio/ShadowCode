#!/usr/bin/env python3
"""Run only the instrumented .test bundle against disposable, offline ACP rooms."""
import argparse
import json
import math
import os
import plistlib
import re
import runpy
import signal
import sqlite3
import subprocess
import tempfile
import time
from pathlib import Path
from contextlib import closing, nullcontext


DELAYED = ("failed-send", "slow-send", "saving-quit", "active-quit", "failed-quit", "pair-quit", "recipient-quit")


def earlier(index, length=0):
    """The text RoomProbe.earlier gives an earlier message."""
    start = f"Earlier {index}"
    if not length:
        return start
    part = ("\n\nThe **build** reads `Package.swift` and checks each target before it starts. It then compares the result "
            "with the last run and lists what changed.\n\n- The first step took a little longer than before."
            "\n- The second step found nothing new to report.")
    return (start + part * (length // len(part) + 1))[:length]


def check_store(root, mode, count, history=0, length=0, *, stream=False):
    """Read the WAL before relaunch so startup repairs cannot hide a broken quit."""
    url = (root / "data/shadowcode.sqlite").as_uri() + "?mode=ro"
    with closing(sqlite3.connect(url)) as db:
        if mode == "pair-quit":
            drafts = db.execute("SELECT title, body FROM drafts JOIN rooms ON rooms.id=drafts.room_id ORDER BY title").fetchall()
            if (drafts != [("Other", "Other draft 🌊"), ("Review", "Keep this draft 🌲")]
                    or db.execute("SELECT 1 FROM tasks").fetchone() or db.execute("SELECT 1 FROM messages WHERE sender='user'").fetchone()
                    or db.execute("SELECT value FROM settings WHERE key='app.running'").fetchone() != ("0",)):
                raise RuntimeError(f"Unexpected drafts or delivery after simultaneous failures in {root}")
            return
        if mode in DELAYED:
            tasks = db.execute("SELECT id, objective, state, dispatched_at FROM tasks").fetchall()
            prompts = db.execute("SELECT body, task_id FROM messages WHERE sender='user'").fetchall()
            draft = db.execute("SELECT body FROM drafts").fetchall()
            runs = db.execute("SELECT task_id FROM task_transitions WHERE to_state='running'").fetchall()
            marker = db.execute("SELECT value FROM settings WHERE key='app.running'").fetchone()
            if mode == "active-quit":
                cards = db.execute("SELECT state, task_id FROM approvals").fetchall()
                correct = (len(tasks) == 1 and tasks[0][1:3] == ("EDIT note.txt", "failed") and tasks[0][3] is not None
                           and runs == [(tasks[0][0],)] and cards == [("expired", tasks[0][0])] and not (root / "project/note.txt").exists())
            elif mode in ("failed-quit", "recipient-quit"):
                correct = not runs and not tasks
            else:
                correct = not runs and len(tasks) == 1 and tasks[0][1:] == ("One delivery 🦉", "paused", None)
            if (not correct or marker != ("0",) or prompts != [(row[1], row[0]) for row in tasks]
                    or draft != [("Keep this draft 🌲",)]):
                raise RuntimeError(f"Unexpected delivery or next draft in {root}")
            return
        if mode.startswith("draft"):
            bodies = db.execute("SELECT body FROM drafts").fetchall()
            tasks = db.execute("SELECT count(*) FROM tasks").fetchone()
            if bodies != [("Unsent draft 🦉",)] or tasks != (0,):
                raise RuntimeError(f"Draft missing or sent after {mode} in {root}")
            return
        marker = db.execute("SELECT value FROM settings WHERE key='app.running'").fetchone()
        # Equal counts can hide a duplicated objective or a premature dispatch.
        # The fixture inserts these in send order, even when timestamps collide.
        wanted = [("EDIT note.txt",)] + [(f"Waiting {i}",) for i in range(1, count + 1)]
        if stream:
            # The only other prompt belongs to the actively cancelled stream.
            stream_task = db.execute("""
                SELECT t.room_id, t.state, t.dispatched_at IS NOT NULL, r.title FROM tasks t
                JOIN rooms r ON t.room_id=r.id WHERE t.objective='HANG'
            """).fetchall()
            main = db.execute("SELECT DISTINCT room_id FROM tasks WHERE objective<>'HANG'").fetchall()
            if (len(stream_task) != 1 or stream_task[0][1:] != ("cancelled", 1, "Stream")
                    or len(main) != 1 or main[0][0] == stream_task[0][0]):
                raise RuntimeError(f"Unexpected stream or replay in {root}")
            wanted.insert(0, ("HANG",))
        tasks = db.execute("""
            SELECT objective, id, room_id, state, dispatched_at IS NOT NULL FROM tasks ORDER BY rowid
        """).fetchall()
        if [(row[0],) for row in tasks] != wanted:
            raise RuntimeError(f"Unexpected queue contents or order after {mode} in {root}")
        # Bind state and approval ownership to the same tasks as the transcript.
        # A swap between the interrupted edit and a paused task preserves totals.
        edit, *waiting = tasks[1:] if stream else tasks
        room_id = edit[2]
        if room_id is None or any(row[2] != room_id for row in waiting):
            raise RuntimeError(f"Unexpected queue room after {mode} in {root}")
        interrupted = "awaiting_approval" if mode == "kill" else "failed"
        queued = {"kill": "queued", "resume": "succeeded"}.get(mode, "paused")
        if edit[3:] != (interrupted, 1) or any(row[3:] != (queued, mode == "resume") for row in waiting):
            raise RuntimeError(f"Unexpected task state or dispatch after {mode} in {root}")
        cards = db.execute("SELECT state, task_id, room_id FROM approvals").fetchall()
        if cards != [("pending" if mode == "kill" else "expired", edit[1], room_id)]:
            raise RuntimeError(f"Unexpected approval owner or state after {mode} in {root}")
        transcript = db.execute("SELECT body, task_id, room_id FROM messages WHERE sender='user' ORDER BY rowid")
        prior = [(earlier(i, length), None, room_id) for i in range(history)]
        if transcript.fetchall() != prior + [row[:3] for row in tasks]:
            raise RuntimeError(f"Unexpected transcript or task link after {mode} in {root}")
        dispatched = db.execute("""
            SELECT t.objective FROM task_transitions tr LEFT JOIN tasks t ON t.id = tr.task_id
            WHERE tr.to_state = 'running' ORDER BY tr.id
        """).fetchall()
        if dispatched != (wanted if mode == "resume" else wanted[:2 if stream else 1]):
            raise RuntimeError(f"Unexpected dispatch, replay or loss after {mode} in {root}")
    if marker != ("1" if mode == "kill" else "0",) or (root / "project/note.txt").exists():
        raise RuntimeError(f"Unexpected write or running marker after {mode} in {root}")


def window_measurement(markers, count, history):
    """Check every delayed send before attributing it to a phase."""
    def one(prefix, pattern):
        lines = [line for line in markers if line.startswith("ROOM-PROBE " + prefix)]
        match = re.fullmatch("ROOM-PROBE " + pattern, lines[0]) if len(lines) == 1 else None
        if match is None:
            raise ValueError(f"Missing, repeated or incomplete {prefix} measurement")
        return match.groups()

    ready, settle = one("ready ", rf"ready queued={count} approvals=1 enqueue_ms=([0-9]+) settle_ms=([0-9]+)")
    number = r"([0-9.]+(?:[eE][-+]?[0-9]+)?)"
    tail, peak, n, gap = one("history=", rf"history={history} p99_ms={number} max_ms={number} over50=([0-9]+) tick_gap_ms={number}")
    if (int(settle) > int(ready) or int(n) > count or float(tail) > float(peak)
            or not all(math.isfinite(float(x)) for x in (tail, peak, gap))
            or (float(peak) > 50) != (int(n) > 0)):
        raise ValueError("Inconsistent window measurement")
    # enqueue_ms truncates the full start-to-ready interval to whole milliseconds.
    if float(gap) >= int(ready) + 1:
        raise ValueError("Tick gap exceeds the measured window")
    phases = [0, 0, 0]
    early = 0
    last = 0
    slow = []
    for line in markers:
        if not line.startswith("ROOM-PROBE slow_send="):
            continue
        match = re.fullmatch(rf"ROOM-PROBE slow_send=([0-9]+) enter_ms={number} coordinator_ms={number} return_ms={number}", line)
        if not match:
            raise ValueError("Incomplete slow send")
        index = int(match[1])
        times = [float(x) for x in match.groups()[1:]]
        elapsed = sum(times)
        if not last < index <= count or not math.isfinite(elapsed) or elapsed <= 50:
            raise ValueError("Inconsistent slow send")
        early += index <= 25
        last = index
        slow.append(elapsed)
        phases[times.index(max(times))] += 1
    if len(slow) != int(n) or (slow and not math.isclose(max(slow), float(peak), rel_tol=0.00001)):
        raise ValueError("Missing or inconsistent slow sends")
    # The probe uses nearest rank. If p99 falls inside the recorded tail,
    # we know its exact value even though faster sends are omitted.
    offset = (count * 99 - 1) // 100 - (count - len(slow))
    if ((offset >= 0) != (float(tail) > 50)
            or (offset >= 0 and not math.isclose(sorted(slow)[offset], float(tail), rel_tol=0.00001))):
        raise ValueError("Inconsistent window percentile")
    return (f"WINDOW-FILL size={count} history={history} readyMs={ready} settleMs={settle} "
            f"p99Ms={tail} worstMs={peak} tickGapMs={gap} over50ms={n} first25={early} "
            f"enter={phases[0]} coordinator={phases[1]} return={phases[2]}")


def cycle_measurement(markers, mode, count, history, *, trace=False, stream=False, warm=False):
    """The app reports only after checking the displayed model. The caller also checks both closed stores."""
    summary = window_measurement(markers, count, history)
    fields = dict(s.split("=", 1) for s in summary.split()[1:])

    def record(key):
        values = [line for line in markers if line.startswith("ROOM-PROBE " + key)]
        if len(values) != 1:
            raise ValueError(f"Missing or repeated {key}")
        return values[0]

    if record("observed ") != f"ROOM-PROBE observed ordered={count} trace={int(trace)} stream={int(stream)} warm={int(warm)}":
        raise ValueError("The displayed conversation or diagnostic mode did not match")
    if record("observer_drops") != "ROOM-PROBE observer_drops=0":
        raise ValueError("An observer lost a room update")
    samples = record("durations_ns=").split("=", 1)[1].split(",")
    if len(samples) != count or not all(re.fullmatch(r"[0-9]{1,12}", s) for s in samples):
        raise ValueError("Incomplete raw timings")
    nanos = [int(value) for value in samples]
    ordered = sorted(nanos)

    def rank(p):
        return ordered[(p * count - 1) // 100] / 1_000_000

    misses = [i for i, duration in enumerate(nanos, 1) if duration > 50_000_000]
    slow = [line.split()[1:] for line in markers if line.startswith("ROOM-PROBE slow_send=")]
    if ([int(row[0].split("=")[1]) for row in slow] != misses
            or any(abs(sum(float(x.split("=")[1]) for x in row[1:]) - nanos[i-1] / 1_000_000) > 1e-6
                   for i, row in zip(misses, slow))
            or abs(rank(99) - float(fields["p99Ms"])) > 1e-6
            or abs(rank(100) - float(fields["worstMs"])) > 1e-6):
        raise ValueError("Raw timings disagree with the reported send times")
    chunks = ui_updates = delivered = 0
    if stream:
        match = re.fullmatch(r"ROOM-PROBE stream active=1 before=([1-9][0-9]*) during_fill=([0-9]+)"
                             r" ui_during_fill=([0-9]+) delivered=([1-9][0-9]*) cancelled=1",
                             record("stream "))
        if not match:
            raise ValueError("Missing active or cancelled stream")
        before, chunks, ui_updates, delivered = map(int, match.groups())
        if not before + chunks <= delivered <= 7500:
            raise ValueError("The model did not catch up with the second room")
        if count >= 230 and chunks == 0:
            raise ValueError("No stream activity during the fill")
    if trace and not re.fullmatch(r"ROOM-PROBE trace_events=[1-9][0-9]*", record("trace_events=")):
        raise ValueError("Missing trace")
    return dict(mode=mode, count=count, history=history, accepted=count, returned=len(nanos), queued=int(fields["size"]),
                visible=count, duplicates=0, ordered=True, p50_ms=rank(50), p95_ms=rank(95), p99_ms=rank(99),
                max_ms=rank(100), over50=len(misses), tick_gap_ms=float(fields["tickGapMs"]),
                settle_ms=int(fields["settleMs"]), durations_ns=nanos, stream=stream, stream_chunks=chunks,
                stream_ui_updates=ui_updates, stream_delivered=delivered,
                cancelled=int(stream), trace=trace, warm=warm, errors=[])


def launch_environment(root, mode, count, history=0, length=0):
    """What a probe start is given: private folders, and nothing else from the calling shell.

    SHADOWCODE_SKIP_SYSTEM_UI keeps the app from taking the global shortcut and from adding
    a menu bar item. Both belong to the copy of ShadowCode the person uses."""
    env = {k: os.environ[k] for k in ["PATH", "LANG", "LC_ALL", "USER", "LOGNAME"] if k in os.environ}
    env.update(HOME=str(root / "home"), CFFIXED_USER_HOME=str(root / "home"), TMPDIR=str(root / "tmp") + "/",
               SHADOWCODE_PROBE_ROOT=str(root), SHADOWCODE_HOME=str(root / "data"), SHADOWCODE_PROBE_MODE=mode,
               SHADOWCODE_PROBE_COUNT=str(count), SHADOWCODE_PROBE_HISTORY=str(history), SHADOWCODE_PROBE_LENGTH=str(length),
               SHADOWCODE_SKIP_ONBOARDING="1",
               SHADOWCODE_SKIP_SYSTEM_UI="1", PYTHONDONTWRITEBYTECODE="1")
    for flag in ("SHADOWCODE_PROBE_SHOT", "SHADOWCODE_PROBE_PASSIVE", "SHADOWCODE_STALE_QUIT"):
        if os.getenv(flag) == "1":
            env[flag] = "1"
    for key in ("TRACE", "STREAM", "WARM"):
        flag = "SHADOWCODE_PROBE_" + key
        if os.getenv(flag) == "1":
            env[flag] = "1"
    return env


def trial(app, root, mode, count, history=0, *, length=0, measure=False):
    env = launch_environment(root, mode, count, history, length)
    logfile = root / (mode + ".log")
    with logfile.open("wb") as out:
        start = time.monotonic()
        proc = subprocess.Popen([app / "Contents/MacOS/ShadowCode"], env=env, stdout=out, stderr=subprocess.STDOUT)
        while True:
            pid, status, usage = os.wait4(proc.pid, os.WNOHANG)
            if pid:
                code = proc.returncode = os.waitstatus_to_exitcode(status)
                break
            if time.monotonic() - start > 90:
                proc.kill()
                proc.wait()
                raise subprocess.TimeoutExpired(proc.args, 90)
            time.sleep(0.02)
    log = logfile.read_text(errors="replace")
    markers = [line for line in log.splitlines() if line.startswith("ROOM-PROBE ")]
    print(mode, code, f"{time.monotonic() - start:.3f}s", f"peak_mib={usage.ru_maxrss/2**20:.1f} cpu={usage.ru_utime + usage.ru_stime:.3f}", *markers, sep="\n", flush=True)
    required = {"pair-quit": ["AX pair-busy controls=", "requesting Quit while both rooms", "AX pair-recovery-1 controls=",
                              "AX pair-recovery-2 controls=", "both recoveries dismissed"],
                "active-quit": ["AX busy controls=", "requesting Quit with a blocked send", "writer released after Quit request",
                                 "clicked Cancel", "clicked Quit"],
                "recipient-quit": ["AX busy controls=", "requesting Quit with a blocked send", "stale recipient rejected",
                                   "AX recipient-quit controls=", "quit cancelled, recovery control and next draft available"],
                "failed-quit": ["AX busy controls=", "requesting Quit with a blocked send", "AX failed-quit controls=",
                                 "quit cancelled, recovery control and next draft available"],
                "saving-quit": ["AX busy controls=", "requesting Quit with a blocked send", "writer released after Quit request"],
                "failed-send": ["failed save kept text", "AX failed-send controls=", "AX manual-retry controls=",
                                "AX retrying controls=", "delayed send recovered one task and the next draft"],
                "slow-send": ["AX busy controls=", "AX other-room controls=", "AX pending-return controls=",
                              "AX draft-return controls=", "delayed send recovered one task and the next draft"],
                "draft": ["draft typed"], "draft-clear": ["draft typed"], "draft-older": ["draft typed"], "draft-reopen": ["draft reopened"],
                "quit": [f"ready queued={count} ", "clicked Cancel", "clicked Quit"],
                "kill": [f"ready queued={count} "],
                "resume": [f"verified paused={count} interrupted=1 approvals=0 writes=0", "AX recovery controls=",
                           f"resumed {count} approval-free"],
                "verify": [f"verified paused={count} interrupted=1 approvals=0 writes=0"]}[mode]
    if code != (-signal.SIGKILL if mode == "kill" else 0) or "ROOM-PROBE FAILED" in log or any(
            not any(marker in line for line in markers) for marker in required):
        raise RuntimeError(f"Unexpected exit or incomplete check. See {logfile}")
    if mode == "resume" and any("clicked Quit" in line for line in markers):
        raise RuntimeError(f"Obsolete quit warning after all work finished. See {logfile}")
    check_store(root, mode, count, history, length, stream=env.get("SHADOWCODE_PROBE_STREAM") == "1")
    if measure and mode in ("quit", "kill"):
        print(window_measurement(markers, count, history), flush=True)
    # The fixture inherits an isolated HOME, but its command line only contains
    # the bundled script. The watchdog identifies this trial by its parent PID.
    fixture = str(app / "Contents/Resources/fake_acp_agent.py")
    watchdog = f"{app}/Contents/Helpers/shadowcode-watchdog --parent {proc.pid} "
    for _ in range(30):
        processes = subprocess.check_output(["ps", "-axww", "-o", "command="], text=True)
        if not any(line.endswith(fixture) or line.startswith(watchdog) for line in processes.splitlines()):
            return markers
        time.sleep(0.1)
    raise RuntimeError("Scripted agent left running")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("app", type=Path)
    parser.add_argument("scratch", type=Path)
    parser.add_argument("--rounds", type=int, default=2)
    parser.add_argument("--count", type=int, default=30, help="Queued unsent turns behind the card (1–500)")
    parser.add_argument("--history", type=int, default=0, help="Prior messages in each queue fixture (0–10000)")
    parser.add_argument("--length", type=int, default=0, help="Characters in each prior message (0 for a few words, up to 5000)")
    parser.add_argument("--measure", action="store_true", help="Measure and validate the queue in the window without a forced reload")
    parser.add_argument("--pressure", action="store_true", help="Apply bounded CPU and disk work during each queue fill")
    parser.add_argument("--slow-send", action="store_true", help="Exercise typing, recovery and Quit while a send is blocked")
    parser.add_argument("--draft", action="store_true", help="Quit with new composer text before autosave, then reopen")
    parser.add_argument("--correct-clock", action="store_true", help="Repeat the draft check after a synthetic clock correction")
    parser.add_argument("--resume", action="store_true", help="Press Resume Paused after a crash and verify dispatch order")
    parser.add_argument("--stale-quit", action="store_true", help="Simulate stale idle and busy lists during recovery")
    args = parser.parse_args()
    if args.stale_quit:
        args.resume = True
        os.environ["SHADOWCODE_STALE_QUIT"] = "1"
    if args.correct_clock:
        args.draft = True
    if not 0 <= args.history <= 10000 or (args.draft and args.history):
        parser.error("Use 0–10000 prior messages with a queue fixture")
    if args.length and not (args.history and 50 <= args.length <= 5000):
        parser.error("--length needs --history and 50–5000 characters")
    if args.pressure:
        args.measure = True
        pressure = runpy.run_path(str(Path(__file__).with_name("queue-load.py")))["pressure"]
    if args.measure:
        if args.draft or args.slow_send:
            parser.error("--pressure and --measure require a queue fixture")
        os.environ["SHADOWCODE_PROBE_PASSIVE"] = "1"
    if args.slow_send and (args.resume or args.draft or args.history):
        parser.error("--slow-send needs a fresh room without other recovery modes")
    if args.resume and args.draft:
        parser.error("--resume requires a queue")
    if not 1 <= args.count <= 500 or args.rounds < 1:
        parser.error("Choose 1–500 turns and at least one round")
    diagnostics = {k.lower(): os.getenv("SHADOWCODE_PROBE_" + k) == "1" for k in ("TRACE", "STREAM", "WARM")}
    if any(diagnostics.values()) and (not args.measure or args.resume):
        parser.error("Room diagnostics need --measure and ordinary quit/kill pairs")
    app = args.app.resolve()
    with (app / "Contents/Info.plist").open("rb") as f:
        identifier = plistlib.load(f)["CFBundleIdentifier"]
    if identifier != "com.shadowfetch.shadowcode.test" or not (app / "Contents/Resources/fake_acp_agent.py").is_file():
        parser.error("Requires SHADOWCODE_ROOM_PROBE=1 scripts/build-app.sh --test")
    args.scratch.mkdir(parents=True, exist_ok=True)
    modes = DELAYED if args.slow_send else ("draft",) if args.draft else ("quit", "kill")
    for _ in range(args.rounds):
        for mode in modes:
            root = Path(tempfile.mkdtemp(prefix="room-", dir=args.scratch.resolve()))
            print(root, flush=True)
            for name in ("home", "tmp", "project"):
                (root / name).mkdir(mode=0o700)
            with pressure(root / "tmp") if args.pressure else nullcontext():
                markers = trial(app, root, mode, args.count, args.history, length=args.length, measure=args.measure)
            if args.slow_send:
                continue
            if args.correct_clock:
                # Change only this probe's closed, disposable database. Never touch the Mac clock.
                for reason, prior in (("clear", ""), ("older", "Older text")):
                    with closing(sqlite3.connect(root / "data/shadowcode.sqlite")) as db, db:
                        changed = db.execute("UPDATE drafts SET body=?, updated_at=updated_at+3600", (prior,)).rowcount
                        if changed != 1:
                            raise RuntimeError("Expected one synthetic draft")
                    trial(app, root, "draft-" + reason, args.count)
            if args.resume and mode == "kill":
                trial(app, root, "resume", args.count, args.history, length=args.length)
            else:
                trial(app, root, "draft-reopen" if args.draft else "verify", args.count, args.history, length=args.length)
            if args.measure:
                summary = cycle_measurement(markers, mode, args.count, args.history, **diagnostics)
                print("ROOM-CYCLE " + json.dumps(summary, allow_nan=False, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    main()
