#!/usr/bin/env bash
# Starts an assembled .test app with a new, empty data folder and stops it again.
#
#   scripts/check-start.sh "path/to/ShadowCode Test.app"
#
# Passes when the app opens its library and is still running five seconds later. It uses a
# temporary home, no agents and no accounts, and tells the app to leave the global shortcut
# and the menu bar alone (SHADOWCODE_SKIP_SYSTEM_UI). It refuses anything but the plain .test
# app, before starting it. scripts/test_check_start.sh tests this script with stand-in apps.
set -euo pipefail
APP="$(cd "${1:?usage: check-start.sh APP}" && pwd)"
identifier="$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")"
[[ "$identifier" == com.shadowfetch.shadowcode.test ]] || { echo "check-start: use a --test build, not $identifier" >&2; exit 2; }
# A probe build (SHADOWCODE_ROOM_PROBE=1) carries the scripted agent. It drives itself and
# stops on purpose, so it can't pass this check; scripts/room-quit.py is what runs it.
if [[ -e "$APP/Contents/Resources/fake_acp_agent.py" ]]; then
    echo "check-start: this is a probe build, which stops itself on purpose. Build without SHADOWCODE_ROOM_PROBE=1 for this check." >&2
    exit 2
fi

root="$(mktemp -d "${TMPDIR:-/tmp}/shadowcode-start.XXXXXXXX")"
pid=""
finish() {
    if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
    rm -rf "$root"
}
trap finish EXIT
mkdir -p "$root/home" "$root/tmp"
env -i PATH=/usr/bin:/bin LANG=en_US.UTF-8 HOME="$root/home" CFFIXED_USER_HOME="$root/home" TMPDIR="$root/tmp/" \
    SHADOWCODE_HOME="$root/data" SHADOWCODE_SKIP_ONBOARDING=1 SHADOWCODE_SKIP_SYSTEM_UI=1 \
    "$APP/Contents/MacOS/ShadowCode" > "$root/log" 2>&1 &
pid=$!

failed() { echo "check-start: $*" >&2; tail -20 "$root/log" >&2; exit 1; }
running() { kill -0 "$pid" 2>/dev/null; }
opened() { [[ "$(sqlite3 -readonly "$root/data/shadowcode.sqlite" "SELECT value FROM settings WHERE key='app.running'" 2>/dev/null)" == 1 ]]; }
for _ in $(seq 120); do
    running || failed "the app ended before it opened its library"
    if opened; then break; fi
    sleep 0.5
done
opened || failed "the app did not open its library within 60 seconds"
sleep 5
running || failed "the app ended soon after it opened"
echo "The app started, opened a new library and kept running"
