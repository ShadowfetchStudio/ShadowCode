#!/usr/bin/env python3
"""Print where a program crashed, from the crash reports macOS wrote. For CI, after a failed step.

  crash-reports.py [folder]      default: ~/Library/Logs/DiagnosticReports
"""
import json
import pathlib
import sys
import time


def summary(path):
    header, _, body = path.read_text(errors="replace").partition("\n")
    report = json.loads(body)
    images = report.get("usedImages", [])
    lines = [f"== {json.loads(header).get('app_name', path.stem)}: {report.get('exception')} {report.get('termination', {}).get('indicator', '')}",
             f"   macOS {report.get('osVersion', {}).get('train')}, {report.get('vmRegionInfo', 'no address information')[:300]}"]
    for library, notes in report.get("asi", {}).items():
        lines += [f"   {library}: {note}" for note in notes]
    threads = report.get("threads", [])
    crashed = next((thread for thread in threads if thread.get("triggered")), None)
    frames = crashed.get("frames", []) if crashed else []
    shown = frames if len(frames) <= 140 else frames[:100] + frames[-40:]
    if len(shown) < len(frames):
        lines.append(f"   {len(frames)} frames; the first 100 and the last 40 follow")
    for index, frame in enumerate(shown):
        number = frame.get("imageIndex", -1)
        image = images[number].get("name", "?") if 0 <= number < len(images) else "?"
        source = f" ({frame['sourceFile']}:{frame.get('sourceLine')})" if "sourceFile" in frame else ""
        lines.append(f"   {index:3} {image}  {frame.get('symbol', hex(frame.get('imageOffset', 0)))}{source}")
    return "\n".join(lines)


def main():
    folder = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path.home() / "Library/Logs/DiagnosticReports"
    # macOS writes a report a little after the crash.
    for _ in range(12):
        reports = sorted(folder.glob("*.ips"))
        if reports:
            break
        time.sleep(5)
    if not reports:
        print("No crash reports.")
    for path in reports:
        try:
            print(summary(path))
        except (OSError, ValueError, AttributeError, TypeError) as error:
            print(f"== {path.name}: not readable as a crash report ({error})")


main()
