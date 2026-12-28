#!/usr/bin/env bash
# Runs the app's tests in the control style customers get.
#
#   scripts/shipped-style-tests.sh [--filter REGEX] [swift build options, such as --scratch-path DIR or --skip-build]
#
# macOS draws controls, and SwiftUI chooses some behaviour, from the SDK version stamped in the
# running program. The app carries the stamp stamp.sh gives it. Swift's own test runner carries a
# newer one, so `swift test` alone checks a window, fills and accessibility elements that customers
# never get: a test can pass there and fail in the app. This runs the app's test bundle in a copy
# of that runner with the app's stamp. The installed tools are not changed. Use a temporary HOME
# and SHADOWCODE_HOME (see TESTING.md).
#
# It says which stamp it ran with. It fails when a test fails, when the runner stops before its
# summary, and when no test ran. shots.sh draws its pictures through this script.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PACKAGE="$(cd "$HERE/.." && pwd)"

filter=""
skip=0
options=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --filter) filter="${2:?usage: shipped-style-tests.sh [--filter REGEX] [swift build options]}"; shift 2 ;;
        --filter=*) filter="${1#--filter=}"; shift ;;
        --skip-build) skip=1; shift ;;
        *) options+=("$1"); shift ;;
    esac
done
if [[ $skip -eq 0 ]]; then swift build --package-path "$PACKAGE" --build-tests ${options[@]+"${options[@]}"} >&2; fi
products="$(swift build --package-path "$PACKAGE" --show-bin-path ${options[@]+"${options[@]}"})"

# Swift 6.4 makes one bundle for each test target. Earlier versions make one for the package,
# which holds the kit's tests too: there, only the app's are run unless a filter says otherwise.
bundle=""
for name in ShadowCodeAppTests ShadowCodePackageTests; do
    if [[ -d "$products/$name.xctest" ]]; then bundle="$products/$name.xctest/Contents/MacOS/$name"; break; fi
done
[[ -f "$bundle" ]] || { echo "No test bundle in $products" >&2; exit 1; }
if [[ -z "$filter" && "${bundle##*/}" == ShadowCodePackageTests ]]; then filter='^ShadowCodeAppTests\.'; fi

work="$(mktemp -d "${TMPDIR:-/tmp}/shadowcode-shipped-style.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
# One name for every run: macOS files a program's settings under its name.
runner="$work/shots-runner"
cp "$(dirname "$(xcrun --find swift)")/../libexec/swift/pm/swiftpm-testing-helper" "$runner"
"$HERE/stamp.sh" "$runner" 2>/dev/null || { echo "The copy of Swift's test runner could not be given the app's stamp (stamp.sh)" >&2; exit 1; }
signing="$(codesign --force --sign - "$runner" 2>&1)" || { echo "The copy of Swift's test runner could not be signed: $signing" >&2; exit 1; }
stamp="$(xcrun vtool -show-build "$runner" | awk '$1 == "minos" { m = $2 } $1 == "sdk" { s = $2 } END { print "minimum " m ", SDK " s }')"
echo "runner stamp: $stamp (${bundle##*/}${filter:+, filter $filter})"

platform="$(xcode-select -p)/Platforms/MacOSX.platform/Developer"
log="$work/run.log"
events="${SHADOWCODE_TEST_EVENTS:-$work/events.jsonl}"
[[ ! -e "$events" && ! -L "$events" ]] || { echo "Use a fresh SHADOWCODE_TEST_EVENTS path" >&2; exit 1; }
swift test --package-path "$PACKAGE" ${options[@]+"${options[@]}"} list --skip-build > "$work/plan"
source "$HERE/test-log.sh"
status=0
DYLD_FRAMEWORK_PATH="$products:$platform/Library/Frameworks:$platform/Library/PrivateFrameworks" \
DYLD_LIBRARY_PATH="$products:$platform/usr/lib" \
    run_shadowcode_logged_test "$log" "$runner" --test-bundle-path "$bundle" --testing-library swift-testing --event-stream-output-path "$events" --no-parallel ${filter:+--filter "$filter"} || status=$?

if [[ $status -ne 0 ]]; then
    if grep -q 'Test run with' "$log"; then
        echo "Tests failed in the control style customers get (runner stamp: $stamp)." >&2
    else
        echo "The test runner stopped with status $status before its summary: no test matched, or it ended early (runner stamp: $stamp)." >&2
    fi
    exit "$status"
fi
# A runner that stops before its summary can still exit with success.
if ! grep -Eq 'Test run with [1-9][0-9]* tests? .*passed' "$log"; then
    echo "No test ran to the end in the control style customers get (runner stamp: $stamp)." >&2
    exit 1
fi
python3 -B "$HERE/verify_tests.py" app "$work/plan" "$events" "$log" ${filter:+--filter "$filter"}
echo "Passed in the control style customers get (runner stamp: $stamp)."
