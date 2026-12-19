#!/usr/bin/env python3
"""Repeat one prebuilt Release queue measurement, optionally under fixed added load."""
import argparse
from contextlib import contextmanager, nullcontext
from concurrent.futures import ThreadPoolExecutor
import math
import os
from pathlib import Path
import re
from statistics import median
import subprocess
import sys
import tempfile
from threading import Event
import time
import zlib

SIZES = (230, 500)


def compress(stop):
    block = b"abcdef" * 32768
    cycles = 0
    while not stop.is_set():
        end = time.monotonic() + .030
        while time.monotonic() < end:
            zlib.compress(block, 4)
        cycles += 1
        stop.wait(.020)
    return cycles


def write_ring(stop, folder):
    # Reuse at most 16 MiB on the same volume as the temporary libraries.
    block = b"0123456789abcdef" * 16384
    writes = 0
    with tempfile.TemporaryFile(dir=folder) as ring:
        while not stop.is_set():
            end = time.monotonic() + .040
            ring.seek(writes % 64 * len(block))
            ring.write(block)
            ring.flush()
            os.fsync(ring.fileno())
            writes += 1
            stop.wait(max(0, end - time.monotonic()))
    return writes


@contextmanager
def pressure(folder):
    """Use the same bounded load in the kit and the isolated test window."""
    load = os.getloadavg()[0]
    if load > 22:
        raise RuntimeError(f"Host load is already high ({load:.2f}). Wait before adding workers.")
    stop = Event()
    with ThreadPoolExecutor(max_workers=4) as pool:
        try:
            workers = [pool.submit(compress, stop) for _ in range(3)]
            writer = pool.submit(write_ring, stop, folder)
            yield
        finally:
            stop.set()
    cycles = [job.result() for job in workers]
    writes = writer.result()
    print(f"QUEUE-LOAD oneMinuteLoad={load:.2f} cycles={cycles} writes={writes}", flush=True)
    if not writes or not all(cycles):
        raise RuntimeError("Incomplete pressure run")


def summarize(output, rounds, history):
    """Reject partial logs, duplicate rounds and runs that skipped the benchmark."""
    counts = {"size", "round", "history", "reloads", "over50ms"}
    times = {"ms", "p99Ms", "slowestMs"}
    cells = {}
    for line in output.splitlines():
        if not line.startswith("QUEUE-FILL "):
            continue
        fields = re.findall(r"\b(\w+)=(\S+)", line)
        row = dict(fields)
        if len(row) != len(fields) or not (counts | times) <= row.keys():
            raise ValueError("Incomplete or repeated queue field")
        if (any(not row[k].isascii() or not row[k].isdigit() for k in counts)
                or any(not math.isfinite(float(row[k])) or float(row[k]) < 0 for k in times)
                or float(row["p99Ms"]) > float(row["slowestMs"]) or int(row["over50ms"]) > int(row["size"])):
            raise ValueError("Inconsistent queue measurement")
        key = int(row["size"]), int(row["round"])
        if int(row["history"]) != history or key in cells:
            raise ValueError("Unexpected history or duplicate queue measurement")
        cells[key] = row
    if set(cells) != {(n, r) for n in SIZES for r in range(1, rounds + 1)}:
        raise ValueError("Incomplete or unexpected queue measurements")
    for n in SIZES:
        rows = [cells[n, r] for r in range(1, rounds + 1)]
        batches = sorted(float(row["ms"]) for row in rows)
        p99 = median(float(row["p99Ms"]) for row in rows)
        worst = max(float(row["slowestMs"]) for row in rows)
        slow = sum(int(row["over50ms"]) for row in rows)
        refreshes = sum(int(row["reloads"]) for row in rows)
        print(f"QUEUE-SUMMARY size={n} history={history} fills={rounds} sends={n * rounds} "
              f"batchMedianMs={median(batches):.2f} batchP95Ms={batches[math.ceil(.95 * rounds) - 1]:.2f} "
              f"medianSendP99Ms={p99:.3f} worstSendMs={worst:.3f} over50ms={slow} reloads={refreshes}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path, help="Disposable run directory from macos/TESTING.md")
    parser.add_argument("--history", type=int, choices=(0, 10000), required=True)
    parser.add_argument("--rounds", type=int, default=5, help="Fills per size, 1 to 20")
    parser.add_argument("--pressure", action="store_true", help="Add three CPU workers and one writer")
    args = parser.parse_args()
    root = args.run.resolve()
    if not 1 <= args.rounds <= 20:
        parser.error("Use 1 to 20 rounds per size")
    if not all((root / d).is_dir() for d in ("release", "home", "tmp")):
        parser.error("Prepare an isolated Release run first using macos/TESTING.md")
    load = os.getloadavg()[0]
    env = dict(os.environ, HOME=str(root / "home"), CFFIXED_USER_HOME=str(root / "home"),
               TMPDIR=str(root / "tmp") + "/", SHADOWCODE_HOME=str(root / "home/data"),
               SHADOWCODE_BENCH="1", SHADOWCODE_QUEUE_READER="1", SHADOWCODE_QUEUE_HISTORY=str(args.history),
               SHADOWCODE_BENCH_ROUNDS=str(args.rounds), SHADOWCODE_QUEUE_SIZES=",".join(map(str, SIZES)))
    command = ["swift", "test", "-c", "release", "--scratch-path", str(root / "release"),
               "--skip-build", "--no-parallel", "--filter", "QueueFillBenchmark"]
    print(f"QUEUE-START oneMinuteLoad={load:.2f} pressure={args.pressure}", flush=True)
    with pressure(root / "tmp") if args.pressure else nullcontext():
        run = subprocess.run(command, cwd=Path(__file__).resolve().parents[1], env=env,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(run.stdout, end="")
    if run.returncode:
        return run.returncode
    summarize(run.stdout, args.rounds, args.history)
    return 0


if __name__ == "__main__":
    sys.exit(main())
