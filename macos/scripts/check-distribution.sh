#!/usr/bin/env bash
# Inspect signatures after signing and again on the extracted release.
set -euo pipefail
app="${1:?usage: check-distribution.sh APP}"
team="${SIGNING_TEAM:-MJ53Q33F9P}"
fail() { echo "check-distribution: ${item##*/} $*" >&2; exit 1; }

for item in "$app" "$app/Contents/Helpers/shadowcode-watchdog" "$app/Contents/Helpers/llama-server"; do
    codesign --verify --strict "$item" || fail "has an invalid signature"
    details="$(codesign -dvvv "$item" 2>&1)" || fail "cannot be inspected"
    grep -q '^Authority=Developer ID Application: ' <<< "$details" || fail "requires Developer ID Application"
    grep -Fxq "TeamIdentifier=$team" <<< "$details" || fail "has an unexpected team"
    grep -q '^Timestamp=.' <<< "$details" || fail "has no secure timestamp"
    grep -Eq '^CodeDirectory .*flags=.*[(,]runtime[,)]' <<< "$details" || fail "requires hardened runtime"
done
echo "Developer ID, signing team, timestamps and hardened runtime verified for app and both helpers."
