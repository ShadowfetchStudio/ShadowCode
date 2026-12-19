#!/usr/bin/env bash
# Builds ShadowCode (Release), verifies its signature, stages it next to the destination
# and swaps it in atomically, keeping the previous copy as "ShadowCode.app.previous".
#
#   scripts/install.sh [--force] [--test] [--skip-build]
#
#   INSTALL_DIR   destination folder (default /Applications)
#   --force       install even while ShadowCode is running (it is not quit for you)
#   --test        install the .test build ("ShadowCode Test.app")
#   --skip-build  install the last build from the dist folder
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
BUILD_ROOT="${SHADOWCODE_BUILD_ROOT:-/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build}"
INSTALL_DIR="${INSTALL_DIR:-/Applications}"
FORCE=0; TEST=""; BUILD=1; NAME="ShadowCode"; BUNDLE_ID="com.shadowfetch.shadowcode"
for argument in "$@"; do
    case "$argument" in
        --force) FORCE=1 ;;
        --test) TEST="--test"; NAME="ShadowCode Test"; BUNDLE_ID="com.shadowfetch.shadowcode.test" ;;
        --skip-build) BUILD=0 ;;
        *) echo "unknown option: $argument" >&2; exit 2 ;;
    esac
done
DEST="$INSTALL_DIR/$NAME.app"

running() { pgrep -f "$DEST/Contents/MacOS/ShadowCode" >/dev/null 2>&1; }
if running && [[ $FORCE -eq 0 ]]; then
    echo "$NAME is running from $DEST. Quit it first, or pass --force." >&2
    exit 1
fi

if [[ $BUILD -eq 1 ]]; then "$HERE/build-app.sh" $TEST >&2; fi
SOURCE="$BUILD_ROOT/dist/$NAME.app"
[[ -d "$SOURCE" ]] || { echo "No build at $SOURCE" >&2; exit 1; }

echo "==> Verify signature of the build"
codesign --verify --deep --strict "$SOURCE"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$SOURCE/Contents/Info.plist")" == "$BUNDLE_ID" ]] \
    || { echo "Unexpected bundle identifier in $SOURCE" >&2; exit 1; }

mkdir -p "$INSTALL_DIR"
WORK="$(mktemp -d "$INSTALL_DIR/.$NAME.install.XXXXXXXX")"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/$NAME.app"
echo "==> Stage at $STAGE"
ditto "$SOURCE" "$STAGE"
codesign --verify --deep --strict "$STAGE"

# Keep the live path intact even if copying the backup or activating the
# new build is interrupted. Only retire matching bundles into our work area.
if [[ -e "$DEST" || -L "$DEST" ]]; then
    [[ -d "$DEST" && ! -L "$DEST" ]] || { echo "Unexpected destination at $DEST" >&2; exit 1; }
    [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST/Contents/Info.plist")" == "$BUNDLE_ID" ]] \
        || { echo "Different app at $DEST" >&2; exit 1; }
    ditto "$DEST" "$WORK/Previous.app"
    swift "$HERE/promote.swift" "$WORK/Previous.app" "$DEST.previous"
fi
if running && [[ $FORCE -eq 0 ]]; then
    echo "$NAME started during installation. Quit it and try again." >&2
    exit 1
fi
echo "==> Swap into $DEST"
swift "$HERE/promote.swift" "$STAGE" "$DEST"
codesign --verify --deep --strict "$DEST"
echo "Installed $DEST"
# (An `[[ … ]] && echo` last line would make a first install exit 1.)
if [[ -e "$DEST.previous" ]]; then echo "Previous copy kept at $DEST.previous"; fi
