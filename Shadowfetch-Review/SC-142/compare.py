#!/usr/bin/env python3
"""compare.py LABEL_A[:DATABASE] LABEL_B[:DATABASE] [--details N]
Compares two recorded libraries row by row. It reads the untouched copies in evidence/LABEL/copy/, copies each
database with its -wal and -shm files once more to a temporary folder, and opens only those. DATABASE defaults
to shadowcode.sqlite. Exit status: 0 the same rows everywhere, 1 there are differences, 2 a library can't be read."""
import argparse
import shutil
import sqlite3
import sys
import tempfile
from pathlib import Path

R = Path.cwd()


def load(spec, scratch):
    label, _, name = spec.partition(":")
    name = name or "shadowcode.sqlite"
    source = R / "evidence" / label / "copy"
    work = Path(tempfile.mkdtemp(prefix="cmp-", dir=scratch))
    for suffix in ("", "-wal", "-shm"):
        f = source / (name + suffix)
        if f.exists():
            shutil.copy2(f, work / f.name)
    if not (work / name).exists():
        sys.exit(f"no {name} in {source}")
    db = sqlite3.connect(work / name)
    db.text_factory = lambda b: b.decode("utf-8", "replace")
    check = [r[0] for r in db.execute("PRAGMA integrity_check")]
    version = db.execute("PRAGMA user_version").fetchone()[0]
    tables = {}
    for (table,) in db.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name"):
        info = db.execute(f'PRAGMA table_info("{table}")').fetchall()
        columns = [c[1] for c in info]
        key = [c[1] for c in sorted((c for c in info if c[5]), key=lambda c: c[5])]
        rows = db.execute(f'SELECT * FROM "{table}"').fetchall()
        if key:
            at = [columns.index(k) for k in key]
            keyed = {tuple(r[i] for i in at): r for r in rows}
        else:
            keyed = {(n, r): r for n, r in enumerate(rows)}
        tables[table] = (columns, key, keyed, len(rows))
    db.close()
    return dict(spec=spec, check=check, version=version, tables=tables)


def short(value, size=90):
    text = repr(value)
    return text if len(text) <= size else text[:size] + "…"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("a")
    parser.add_argument("b")
    parser.add_argument("--details", type=int, default=0)
    args = parser.parse_args()
    scratch = R / "build" / "tmp"
    scratch.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=scratch) as holder:
        a, b = load(args.a, holder), load(args.b, holder)
    print(f"A = {args.a}: format {a['version']}, integrity_check {a['check'][:3]}")
    print(f"B = {args.b}: format {b['version']}, integrity_check {b['check'][:3]}")
    different = 0
    names = sorted(set(a["tables"]) | set(b["tables"]))
    same_tables = []
    for table in names:
        if table not in a["tables"] or table not in b["tables"]:
            where = "B" if table not in a["tables"] else "A"
            n = (b if where == "B" else a)["tables"][table][3]
            print(f"  {table}: only in {where} ({n} rows)")
            different += 1
            continue
        ca, _, ra, na = a["tables"][table]
        cb, _, rb, nb = b["tables"][table]
        only_a = [k for k in ra if k not in rb]
        only_b = [k for k in rb if k not in ra]
        changed = [k for k in ra if k in rb and dict(zip(ca, ra[k])) != dict(zip(cb, rb[k]))]
        if not only_a and not only_b and not changed and ca == cb:
            same_tables.append(f"{table}({na})")
            continue
        different += 1
        print(f"  {table}: A {na} rows, B {nb} rows; only in A {len(only_a)}, only in B {len(only_b)}, changed {len(changed)}"
              + ("" if ca == cb else f"; columns differ: {sorted(set(ca) ^ set(cb))}"))
        for k in only_a[: args.details]:
            print(f"      only in A: {short(dict(zip(ca, ra[k])), 300)}")
        for k in only_b[: args.details]:
            print(f"      only in B: {short(dict(zip(cb, rb[k])), 300)}")
        for k in changed[: args.details]:
            va, vb = dict(zip(ca, ra[k])), dict(zip(cb, rb[k]))
            diff = {c: (va.get(c), vb.get(c)) for c in sorted(set(va) | set(vb)) if va.get(c) != vb.get(c)}
            print(f"      changed {short(k)}: " + "; ".join(f"{c}: {short(x)} -> {short(y)}" for c, (x, y) in diff.items()))
    print("  the same rows in: " + (", ".join(same_tables) or "no table"))
    print("RESULT: " + ("the same rows in every table" if not different else f"differences in {different} of {len(names)} tables"))
    if a["check"] != ["ok"] or b["check"] != ["ok"]:
        print("RESULT: a library failed its integrity check")
        sys.exit(2)
    sys.exit(1 if different else 0)


if __name__ == "__main__":
    main()
