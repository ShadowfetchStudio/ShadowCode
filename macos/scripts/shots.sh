#!/usr/bin/env bash
# Draws the main interfaces into a folder, in the control style customers get.
#
#   scripts/shots.sh OUTPUT_FOLDER [swift test options, such as --scratch-path DIR or --skip-build]
#
# macOS picks the control style from the SDK version stamped in the running program. Swift's own
# test runner has a newer stamp than the app, so its images show other controls. This runs the
# snapshot tests in a copy of that runner with the app's stamp (stamp.sh). The installed tools are
# not changed. Use a temporary HOME and SHADOWCODE_HOME (see TESTING.md).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PACKAGE="$(cd "$HERE/.." && pwd)"
OUTPUT="${1:?usage: shots.sh OUTPUT_FOLDER [options]}"
shift
mkdir -p "$OUTPUT"
OUTPUT="$(cd "$OUTPUT" && pwd)"

skip=0
options=()
for option in "$@"; do
    if [[ "$option" == --skip-build ]]; then skip=1; else options+=("$option"); fi
done
if [[ $skip -eq 0 ]]; then swift build --package-path "$PACKAGE" --build-tests ${options[@]+"${options[@]}"} >&2; fi
products="$(swift build --package-path "$PACKAGE" --show-bin-path ${options[@]+"${options[@]}"})"

# Swift 6.4 makes one bundle for each test target. Earlier versions make one for the package.
bundle=""
for name in ShadowCodeAppTests ShadowCodePackageTests; do
    if [[ -d "$products/$name.xctest" ]]; then bundle="$products/$name.xctest/Contents/MacOS/$name"; break; fi
done
[[ -f "$bundle" ]] || { echo "No test bundle in $products" >&2; exit 1; }

developer="$(xcode-select -p)"
work="$(mktemp -d "${TMPDIR:-/tmp}/shadowcode-shots.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
runner="$work/shots-runner"
cp "$(dirname "$(xcrun --find swift)")/../libexec/swift/pm/swiftpm-testing-helper" "$runner"
"$HERE/stamp.sh" "$runner" 2>/dev/null
codesign --force --sign - "$runner" 2>/dev/null

platform="$developer/Platforms/MacOSX.platform/Developer"
SHADOWCODE_SHOTS="$OUTPUT" \
DYLD_FRAMEWORK_PATH="$products:$platform/Library/Frameworks:$platform/Library/PrivateFrameworks" \
DYLD_LIBRARY_PATH="$products:$platform/usr/lib" \
    "$runner" --test-bundle-path "$bundle" --testing-library swift-testing --no-parallel --filter SnapshotTests
[[ -n "$(find "$OUTPUT" -name '*.png' -print -quit)" ]] || { echo "No image was written" >&2; exit 1; }
