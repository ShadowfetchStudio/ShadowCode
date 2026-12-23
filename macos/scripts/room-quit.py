#!/usr/bin/env python3
"""Run only the instrumented .test bundle against disposable, offline ACP rooms."""
import argparse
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


def check_store(root, mode, count, history=0, length=0):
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
                cards = db.execute("SELECT state FROM approvals").fetchall()
                correct = (len(tasks) == 1 and tasks[0][1:3] == ("EDIT note.txt", "failed") and tasks[0][3] is not None
                           and runs == [(tasks[0][0],)] and cards == [("expired",)] and not (root / "project/note.txt").exists())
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
        states = {s: (n, d) for s, n, d in db.execute(
            "SELECT state,count(*),count(dispatched_at) FROM tasks GROUP BY state")}
        cards = dict(db.execute("SELECT state,count(*) FROM approvals GROUP BY state"))
        marker = db.execute("SELECT value FROM settings WHERE key='app.running'").fetchone()
        # Equal counts can hide a duplicated objective or a premature dispatch.
        # The fixture inserts these in send order, even when timestamps collide.
        wanted = [("EDIT note.txt",)] + [(f"Waiting {i}",) for i in range(1, count + 1)]
        tasks = db.execute("SELECT objective, id FROM tasks ORDER BY rowid").fetchall()
        if [(body,) for body, _ in tasks] != wanted:
            raise RuntimeError(f"Unexpected queue contents or order after {mode} in {root}")
        # Task rows alone cannot prove that the conversation the user sees
        # survived. Verify every earlier message and the exact task linkage.
        transcript = db.execute("SELECT body, task_id FROM messages WHERE sender='user' ORDER BY rowid")
        if transcript.fetchall() != [(earlier(i, length), None) for i in range(history)] + tasks:
            raise RuntimeError(f"Unexpected transcript or task link after {mode} in {root}")
        dispatched = db.execute("""
            SELECT t.objective FROM task_transitions tr LEFT JOIN tasks t ON t.id = tr.task_id
            WHERE tr.to_state = 'running' ORDER BY tr.id
        """).fetchall()
        if dispatched != (wanted if mode == "resume" else wanted[:1]):
            raise RuntimeError(f"Unexpected dispatch, replay or loss after {mode} in {root}")
    if mode == "resume":
        expected = ({"succeeded": (count, count), "failed": (1, 1)}, {"expired": 1}, ("0",))
    else:
        expected = ({"queued": (count, 0), "awaiting_approval": (1, 1)}, {"pending": 1}, ("1",)) if mode == "kill" else (
            {"paused": (count, 0), "failed": (1, 1)}, {"expired": 1}, ("0",))
    if (states, cards, marker) != expected or (root / "project/note.txt").exists():
        raise RuntimeError(f"Unexpected store after {mode}: {states}, {cards}, running={marker}")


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
    check_store(root, mode, count, history, length)
    if measure and mode in ("quit", "kill"):
        print(window_measurement(markers, count, history), flush=True)
    # The fixture inherits an isolated HOME, but its command line only contains
    # the bundled script. The watchdog identifies this trial by its parent PID.
    fixture = str(app / "Contents/Resources/fake_acp_agent.py")
    watchdog = f"{app}/Contents/Helpers/shadowcode-watchdog --parent {proc.pid} "
    for _ in range(30):
        processes = subprocess.check_output(["ps", "-axww", "-o", "command="], text=True)
        if not any(line.endswith(fixture) or line.startswith(watchdog) for line in processes.splitlines()):
            return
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
                trial(app, root, mode, args.count, args.history, length=args.length, measure=args.measure)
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


if __name__ == "__main__":
    main()
