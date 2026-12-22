#!/usr/bin/env bash
# Keeps the design version of ShadowCode's own programs at the chosen value.
#
#   scripts/stamp.sh FILE...           set the version, where the build tools chose another
#   scripts/stamp.sh --check FILE...   fail unless every file has it
#
# macOS draws controls in the style of the SDK version stamped in the running program. The build
# tools pick that stamp: Swift 6.4 writes the deployment target, other versions write the SDK they
# used. DESIGN_SDK records the choice, so a tool update can't restyle the app. Raising it is a
# design change that needs its own visual, keyboard and accessibility pass.
set -euo pipefail
DESIGN_SDK="15.0"
MINIMUM_MACOS="15.0"
CHECK=0
if [[ "${1:-}" == "--check" ]]; then CHECK=1; shift; fi
[[ $# -gt 0 ]] || { echo "usage: stamp.sh [--check] FILE..." >&2; exit 2; }
wanted="$MINIMUM_MACOS $DESIGN_SDK"
stamp() { xcrun vtool -show-build "$1" | awk '$1 == "minos" { m = $2 } $1 == "sdk" { s = $2 } END { print m, s }'; }
for file in "$@"; do
    if [[ $CHECK -eq 0 && "$(stamp "$file")" != "$wanted" ]]; then
        xcrun vtool -set-build-version macos "$MINIMUM_MACOS" "$DESIGN_SDK" -replace -output "$file.stamped" "$file"
        chmod +x "$file.stamped"
        mv "$file.stamped" "$file"
    fi
    found="$(stamp "$file")"
    [[ "$found" == "$wanted" ]] || { echo "${file##*/} is stamped for macOS ${found/ / with SDK }, expected ${wanted/ / with SDK }" >&2; exit 1; }
done
