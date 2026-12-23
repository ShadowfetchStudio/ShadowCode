#!/usr/bin/env bash
# Tests check-start.sh with stand-in apps: folders shaped like an app whose program is a
# short script. No real app is started.
#
#   bash scripts/test_check_start.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d "${TMPDIR:?}/shadowcode-check-start.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
fail() { echo "test_check_start: $*" >&2; exit 1; }

# make_app NAME IDENTIFIER: reads the stand-in program (a bash script) from standard input.
# The program finds the folder that holds its app in $beside and its own name in $name.
make_app() {
    local app="$work/$1.app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$2</string>
<key>CFBundleExecutable</key><string>ShadowCode</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
    {
        echo '#!/bin/bash'
        echo "beside='$work' name='$1'"
        cat
    } > "$app/Contents/MacOS/ShadowCode"
    chmod +x "$app/Contents/MacOS/ShadowCode"
}

# 1. A probe build is refused before it is started (it would stop itself on purpose).
make_app probe com.shadowfetch.shadowcode.test <<'PROGRAM'
echo started > "$beside/started-$name"
PROGRAM
: > "$work/probe.app/Contents/Resources/fake_acp_agent.py"
status=0
bash "$here/check-start.sh" "$work/probe.app" > "$work/probe.out" 2>&1 || status=$?
[[ ! -e "$work/started-probe" ]] || fail "a probe build was started"
[[ "$status" == 2 ]] || fail "a probe build ended with status $status, not 2: $(cat "$work/probe.out")"
grep -q "probe build" "$work/probe.out" || fail "the refusal does not name the probe build: $(cat "$work/probe.out")"

# 2. Anything but the .test app is still refused before it is started.
make_app other com.example.made-up <<'PROGRAM'
echo started > "$beside/started-$name"
PROGRAM
status=0
bash "$here/check-start.sh" "$work/other.app" > "$work/other.out" 2>&1 || status=$?
[[ ! -e "$work/started-other" ]] || fail "an app with another identifier was started"
[[ "$status" == 2 ]] || fail "another identifier ended with status $status, not 2: $(cat "$work/other.out")"

# 3. An ordinary test build is started with a private home and library, and without the
#    things one Mac has only one of (the global shortcut and the menu bar). The stand-in
#    opens a library the way the script looks for it, writes down what it was given, and
#    waits to be stopped.
make_app plain com.shadowfetch.shadowcode.test <<'PROGRAM'
mkdir -p "$SHADOWCODE_HOME"
sqlite3 "$SHADOWCODE_HOME/shadowcode.sqlite" \
    "CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT); INSERT INTO settings VALUES ('app.running', '1');"
env > "$beside/given"
exec sleep 60
PROGRAM
bash "$here/check-start.sh" "$work/plain.app" > "$work/plain.out" 2>&1 || fail "an ordinary test build was refused: $(cat "$work/plain.out")"
grep -q "kept running" "$work/plain.out" || fail "the script did not report a start: $(cat "$work/plain.out")"
given() { sed -n "s/^$1=//p" "$work/given"; }
root="$(dirname "$(given SHADOWCODE_HOME)")"
[[ "$root" == */shadowcode-start.* ]] || fail "the library was not in a new temporary folder: $root"
[[ "$(given SHADOWCODE_HOME)" == "$root/data" ]] || fail "the library was not private: $(given SHADOWCODE_HOME)"
[[ "$(given HOME)" == "$root/home" && "$(given CFFIXED_USER_HOME)" == "$root/home" ]] || fail "the home folder was not private: $(given HOME)"
[[ "$(given SHADOWCODE_SKIP_ONBOARDING)" == 1 ]] || fail "setup was not skipped"
[[ "$(given SHADOWCODE_SKIP_SYSTEM_UI)" == 1 ]] \
    || fail "the start may take the global shortcut and a menu bar item (SHADOWCODE_SKIP_SYSTEM_UI is not set)"
[[ ! -e "$root" ]] || fail "the temporary folder was left behind: $root"

echo "check-start.sh refuses probe builds and other apps, and starts a test build in private"
