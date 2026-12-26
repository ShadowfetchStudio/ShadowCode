"""Remove unused build directories from the Swift executables staged for signing.

A SwiftPM build can embed its PackageFrameworks and Xcode toolchain paths even when
every dependency uses an absolute system name. Only edit a staging copy, and never
guess at which search paths an @rpath dependency needs.
"""
import argparse
from pathlib import Path
import re
import subprocess


def commands(program):
    text = subprocess.check_output(["otool", "-l", str(program)], text=True)
    paths, dependencies = [], []
    for command in re.split(r"(?m)^Load command \d+\s*$", text)[1:]:
        kind = re.search(r"(?m)^\s*cmd\s+(LC_\w+)", command)
        if not kind:
            continue
        if kind[1] == "LC_RPATH":
            value = re.search(r"(?m)^\s*path\s+(.+?) \(offset \d+\)", command)
            if not value:
                raise ValueError(f"Cannot read a search path in {program.name}")
            paths.append(value[1])
        elif kind[1].endswith("_DYLIB") and kind[1] != "LC_ID_DYLIB":
            value = re.search(r"(?m)^\s*name\s+(.+?) \(offset \d+\)", command)
            if not value:
                raise ValueError(f"Cannot read a dependency in {program.name}")
            dependencies.append(value[1])
    if not dependencies:
        raise ValueError(f"No dynamic dependencies found for {program.name}")
    return paths, dependencies


def check(program, *, remove=False):
    if program.is_symlink() or not program.is_file():
        raise ValueError(f"Expected an ordinary staged program at {program}")
    paths, libraries = commands(program)
    external = sorted({path for path in paths if path.startswith("/") and
                       not path.startswith(("/usr/lib/", "/System/Library/"))})
    if not external:
        return
    if not remove:
        raise ValueError(f"{program.name} contains {len(external)} build-machine search paths")
    if any(not name.startswith(("/usr/lib/", "/System/Library/")) for name in libraries):
        raise ValueError(f"Review the non-system dependencies of {program.name} before changing search paths")
    args = ["install_name_tool"]
    for path in external:
        args.extend(["-delete_rpath", path])
    subprocess.run([*args, str(program)], check=True)
    final, retained = commands(program)
    if retained != libraries or final != [path for path in paths if path not in external]:
        raise ValueError(f"Search-path verification failed for {program.name}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--remove", action="store_true", help="Only on a staging copy before signing")
    parser.add_argument("program", metavar="FILE", nargs="+", type=Path)
    args = parser.parse_args()
    for file in args.program:
        check(file, remove=args.remove)
