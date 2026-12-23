#!/usr/bin/env bash
# Draws the main interfaces into a folder, in the control style customers get.
#
#   scripts/shots.sh OUTPUT_FOLDER [swift test options, such as --scratch-path DIR or --skip-build]
#
# macOS picks the control style from the SDK version stamped in the running program. Swift's own
# test runner has a newer stamp than the app, so its images show other controls. This runs the
# snapshot tests through shipped-style-tests.sh, which prepares a copy of that runner with the
# app's stamp (stamp.sh). The installed tools are not changed. Use a temporary HOME and
# SHADOWCODE_HOME (see TESTING.md).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUTPUT="${1:?usage: shots.sh OUTPUT_FOLDER [options]}"
shift
mkdir -p "$OUTPUT"
OUTPUT="$(cd "$OUTPUT" && pwd)"

SHADOWCODE_SHOTS="$OUTPUT" "$HERE/shipped-style-tests.sh" --filter SnapshotTests "$@"
[[ -n "$(find "$OUTPUT" -name '*.png' -print -quit)" ]] || { echo "No image was written" >&2; exit 1; }
