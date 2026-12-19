#!/usr/bin/env python3
"""Validate a completed Swift room session and report latency tails in milliseconds."""
import argparse
import json
import math
from pathlib import Path
import re
import statistics

PHASES = ("setup", "pair", "policy", "draft", "export", "cleanup")
NUMBER = r"(\d+\.\d+)"
TRACE = re.compile(r"LIFE-PHASE round=(\d+) start=" + NUMBER +
                   "".join(f" {phase}={NUMBER}" for phase in (*PHASES, "total")))
BATCH = re.compile(r"LIFE round=(\d+) t=" + NUMBER + r" turns=(\d+) undo=(\d+) footprintMB=" +
                   NUMBER + r" descriptors=(\d+) p50=" + NUMBER + "ms max=" + NUMBER + "ms")
DONE = re.compile(r"LIFE completed rooms=(\d+) turns=(\d+) undo=(\d+)")
PASSED = re.compile(r"✔ Test keepOneCoordinatorAliveAcrossRooms\(\) passed after " + NUMBER + r" seconds?\.")


def summarize(values):
    ordered = sorted(values)
    n = len(ordered)
    return {"median": round(statistics.median(ordered), 3), "p95": ordered[math.ceil(n * .95) - 1],
            "p99": ordered[math.ceil(n * .99) - 1], "max": ordered[-1],
            "over250ms": sum(ms > 250 for ms in ordered), "over1s": sum(ms > 1000 for ms in ordered)}


def analyze(log, minimum_seconds=0):
    if not math.isfinite(minimum_seconds) or minimum_seconds < 0:
        raise ValueError("Expected a nonnegative minimum duration")
    cycles, samples, pending = [], [], []
    # The input contains both uptime and elapsed time, rounded at different
    # precisions. All samples have to agree on a possible session start.
    origin_min, origin_max = 0, math.inf
    last_end = 0
    done = passed = False
    for line in log.splitlines():
        if line.startswith("✘"):
            raise ValueError("The test run reported a failure")
        if match := PASSED.fullmatch(line):
            duration = float(match[1])
            if not done or passed or not math.isfinite(duration) or duration < minimum_seconds:
                raise ValueError("Unexpected or short session result")
            passed = True
        if not line.startswith("LIFE"):
            continue
        if done:
            raise ValueError("Extra records after the session ended")
        if match := TRACE.fullmatch(line):
            seq = int(match[1])
            start, *values, total = map(float, match.groups()[1:])
            if seq != len(cycles) + 1 or start < last_end - .000003:
                raise ValueError(f"Missing, overlapping or reordered cycle {seq}")
            if not math.isfinite(start + total) or abs(sum(values) - total) > .004:
                raise ValueError(f"Inconsistent phase times at cycle {seq}")
            if not cycles:
                origin_max = start + .000001
            last_end = start + total / 1000
            pending.append(total)
            cycles.append(dict(zip((*PHASES, "total"), (*values, total))))
        elif match := BATCH.fullmatch(line):
            seq = int(match[1])
            if not pending or seq != len(cycles) or (int(match[3]), int(match[4])) != (3 * seq, (seq + 3) // 4):
                raise ValueError(f"Invalid sample counts at cycle {seq}")
            pending.sort()
            if abs(pending[len(pending) // 2] - float(match[7])) > .006 or abs(pending[-1] - float(match[8])) > .006:
                raise ValueError(f"Elapsed times disagree at cycle {seq}")
            elapsed = float(match[2])
            origin = last_end - elapsed
            origin_min = max(origin_min, origin - .005002)
            origin_max = min(origin_max, origin + .005002)
            if origin_min > origin_max:
                raise ValueError(f"Sample time disagrees with phase times at cycle {seq}")
            samples.append((seq, elapsed, float(match[5]), int(match[6])))
            pending.clear()
        elif match := DONE.fullmatch(line):
            n = len(cycles)
            if not n or tuple(map(int, match.groups())) != (n, n * 3, (n + 3) // 4):
                raise ValueError("Room, turn or Undo counts disagree")
            done = True
        else:
            raise ValueError("Malformed session record")
    if not passed:
        raise ValueError("Missing completed room test")
    # A paced test may finish in the pause after the final cycle.
    required = [i for i in range(1, n + 1) if i <= 2 or i % 10 == 0]
    indices = [sample[0] for sample in samples]
    if indices != required and indices != required + [n]:
        raise ValueError("Missing or unexpected sample")
    if any(a[1] > b[1] for a, b in zip(samples, samples[1:])):
        raise ValueError("Elapsed time went backwards")
    if any(not math.isfinite(t + mib) or mib <= 0 or files <= 0 for _, t, mib, files in samples):
        raise ValueError("Invalid memory or descriptor sample")
    if last_end - origin_max > duration + .001:
        raise ValueError("Trace extends past the end of the test")
    worst = max(range(n), key=lambda i: cycles[i]["total"])
    return {"rooms": n, "turns": 3 * n, "undos": (n + 3) // 4, "seconds": duration,
            "samples": len(samples), "peakMiB": max(s[2] for s in samples),
            "peakDescriptors": max(s[3] for s in samples), "slowestRoom": worst + 1,
            "slowestPhase": max(PHASES, key=cycles[worst].get),
            "ms": {name: summarize([row[name] for row in cycles]) for name in (*PHASES, "total")}}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--minimum-seconds", type=float, default=0)
    args = parser.parse_args()
    try:
        print(json.dumps(analyze(args.log.read_text(), args.minimum_seconds), indent=2, allow_nan=False))
    except (OSError, ValueError) as error:
        parser.error(str(error))
