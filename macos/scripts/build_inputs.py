"""Capture local build inputs without writing the index or recording private filenames."""

import hashlib
import os
from pathlib import Path
import re
import stat
import subprocess
import sys


def snapshot(directory, pin=None):
    root = Path(directory).resolve(strict=True)

    # Git inherited from a hook can otherwise inspect a different checkout or index.
    env = dict(os.environ, GIT_OPTIONAL_LOCKS="0")
    for key in ("GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"):
        env.pop(key, None)

    def git(*args):
        return subprocess.check_output(["git", "-C", root, *args], env=env)

    if git("rev-parse", "--show-toplevel").rstrip(b"\n") != os.fsencode(root):
        raise ValueError("Git is inspecting a different source directory")
    head = git("rev-parse", "HEAD").decode("ascii").strip()
    if not re.fullmatch(r"[a-f0-9]{40}(?:[a-f0-9]{24})?", head):
        raise ValueError("Cannot determine the source revision")

    if pin is not None:
        if head != pin:
            raise ValueError(f"llama.cpp checkout is {head}, expected {pin}")
        # Ignored UI files can enter the build. Only ignore build folders and Finder metadata.
        status = git("status", "--porcelain", "--untracked-files=all", "--ignored=matching")
        result = subprocess.run(["grep", "-v", "-E", r"^!! (build[^/]*/|(.*/)?\.DS_Store)$"],
                                input=status, stdout=subprocess.PIPE)
        if result.returncode not in (0, 1):
            raise ValueError("Cannot filter llama.cpp checkout status")
        if result.stdout:
            raise ValueError("The llama.cpp checkout has changes. Use a clean one.")
        version = head
    else:
        if git("rev-parse", "--is-shallow-repository").strip() != b"false":
            raise ValueError("Build numbers require full history. Run git fetch --unshallow first.")
        count = git("rev-list", "--count", head).decode("ascii").strip()
        if not re.fullmatch(r"[1-9][0-9]*", count):
            raise ValueError("Cannot determine the build number")
        status = git("status", "--porcelain", "--untracked-files=all", "-z")
        version = f"{head} {count} {'yes' if status else 'no'}"

    # A second edit to a modified or untracked file need not change porcelain output.
    # Bind the snapshot to the physical checkout, index and actual bytes read from disk.
    digest = hashlib.sha256(os.fsencode(root) + b"\0")
    index = git("ls-files", "--stage", "-z")
    if not index:
        raise ValueError("Empty source inventory")
    # An index that intentionally skips disk inspection cannot establish a clean build.
    if any(row[:1] != b"H" for row in git("ls-files", "-v", "-z").split(b"\0") if row):
        raise ValueError("Build inputs must not use skipped or assumed-unchanged index entries")
    digest.update(index)
    paths = {row.split(b"\t", 1)[1] for row in index.split(b"\0") if row}
    if pin is None:
        digest.update(status)
        paths.update(git("ls-files", "--others", "--exclude-standard", "-z").split(b"\0")[:-1])
        # SwiftPM consumes the Sources tree and packaging copies matching artwork
        # even if a developer's local exclude rules hide them from git status.
        ignored = git("ls-files", "--others", "--ignored", "--exclude-standard", "-z", "--",
                      "macos/Sources", "macos/Resources", "macos/Package.swift", "macos/scripts",
                      "macos/Tests/Fixtures/fake_acp_agent.py", "macos/THIRD_PARTY_NOTICES.md", "LICENSE", "NOTICE")
        extra = {name for name in ignored.split(b"\0") if name and not name.endswith(b"/.DS_Store")
                 and b"/__pycache__/" not in name}
        if extra:
            paths.update(extra)
            version = f"{head} {count} yes"
        # A local developer build may have deliberately removed tracked files.
        if status:
            paths.difference_update(git("ls-files", "--deleted", "-z").split(b"\0"))
    checked = set()
    for name in sorted(paths):
        path = root / os.fsdecode(name)
        if path.parent not in checked:
            if path.parent.resolve(strict=True) != path.parent:
                raise ValueError("Redirected source directory")
            checked.add(path.parent)
        mode = path.lstat().st_mode
        digest.update(name + b"\0" + str(mode).encode() + b"\0")
        if stat.S_ISLNK(mode):
            digest.update(os.fsencode(os.readlink(path)) + b"\0")
            digest.update(os.fsencode(path.resolve(strict=True)) + b"\0")
            mode = path.stat().st_mode
        if not stat.S_ISREG(mode):
            raise ValueError("Cannot verify a non-file source input")
        content = hashlib.sha256()
        with path.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                content.update(chunk)
        digest.update(content.digest())
    if git("rev-parse", "HEAD").decode("ascii").strip() != head:
        raise ValueError("Revision changed during source inspection")
    return f"{version} {digest.hexdigest()}"


if __name__ == "__main__":
    try:
        print(snapshot(*sys.argv[1:]))
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"Cannot inspect build inputs: {error}")
