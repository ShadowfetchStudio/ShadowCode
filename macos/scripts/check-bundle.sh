#!/usr/bin/env bash
# Checks an assembled ShadowCode app: programs, version stamps, license texts and signature.
#
#   scripts/check-bundle.sh "path/to/ShadowCode.app"
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
APP="${1:?usage: check-bundle.sh APP}"
fail() { echo "check-bundle: $*" >&2; exit 1; }

main="$APP/Contents/MacOS/ShadowCode"
watchdog="$APP/Contents/Helpers/shadowcode-watchdog"
server="$APP/Contents/Helpers/llama-server"
for binary in "$main" "$watchdog" "$server"; do
    [[ -x "$binary" ]] || fail "${binary##*/} is missing"
    [[ "$(lipo -archs "$binary")" == arm64 ]] || fail "${binary##*/} is not arm64-only"
done
"$HERE/stamp.sh" --check "$main" "$watchdog"
python3 -B "$HERE/runtime_paths.py" "$main" "$watchdog"
# The model server draws nothing, so it keeps the SDK it was built with.
minimum="$(xcrun vtool -show-build "$server" | awk '$1 == "minos" { print $2 }')"
[[ "$minimum" == "15.0" ]] || fail "llama-server needs macOS $minimum, expected 15.0"

# Every license file is listed in the notices, and every one listed is there.
licenses="$APP/Contents/Resources/Licenses"
notices="$licenses/THIRD_PARTY_NOTICES.md"
[[ -s "$licenses/NOTICE" ]] || fail "NOTICE is missing or empty"
[[ -s "$notices" ]] || fail "THIRD_PARTY_NOTICES.md is missing"
# The `|` before the name limits this to the component table's last column.
listed="$(grep -oE '\| `[A-Za-z0-9._-]+-LICENSE\.txt` \|$' "$notices" | grep -oE '[A-Za-z0-9._-]+-LICENSE\.txt')"
for name in ShadowCode-LICENSE.txt $listed; do
    [[ -s "$licenses/$name" ]] || fail "license text $name is missing or empty"
done
for file in "$licenses"/*-LICENSE.txt; do
    name="${file##*/}"
    [[ "$name" == ShadowCode-LICENSE.txt ]] || grep -qxF "$name" <<< "$listed" || fail "$name is not listed in THIRD_PARTY_NOTICES.md"
done
codesign --verify --deep --strict "$APP" || fail "the signature is not valid"
echo "Bundle checked: programs, version stamps, $(wc -w <<< "$listed" | tr -d ' ') third-party license texts, signature"
