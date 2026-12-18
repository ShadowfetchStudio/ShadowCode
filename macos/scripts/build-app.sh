#!/usr/bin/env bash
# Builds ShadowCode.app (Release, arm64), signs every nested binary inside-out with the
# Apple Development identity (hardened runtime) and verifies the signature.
#
#   scripts/build-app.sh [--test]        --test: bundle id com.shadowfetch.shadowcode.test, name "ShadowCode Test"
#
# Output: $SHADOWCODE_BUILD_ROOT/dist/<Name>.app (never inside the repository).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
PACKAGE="$(cd "$HERE/.." && pwd)"
BUILD_ROOT="${SHADOWCODE_BUILD_ROOT:-/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build}"
BUNDLE_ID="com.shadowfetch.shadowcode"
NAME="ShadowCode"
if [[ "${1:-}" == "--test" ]]; then BUNDLE_ID="com.shadowfetch.shadowcode.test"; NAME="ShadowCode Test"; fi
DIST="$BUILD_ROOT/dist"
APP="$DIST/$NAME.app"
SCRATCH="$BUILD_ROOT/swift-release"

if [[ "$(git -C "$PACKAGE" rev-parse --is-shallow-repository)" == true ]]; then
    echo "Build numbers require full history. Run git fetch --unshallow first." >&2
    exit 1
fi
set --
if [[ "${SHADOWCODE_ROOM_PROBE:-0}" == 1 ]]; then
    [[ "$BUNDLE_ID" == com.shadowfetch.shadowcode.test ]] || { echo "Probe requires --test." >&2; exit 2; }
    set -- -Xswiftc -DSHADOWCODE_ROOM_PROBE
fi
echo "==> Swift build (release, arm64)"
swift build -c release --arch arm64 --package-path "$PACKAGE" --scratch-path "$SCRATCH" \
    --product ShadowCode "$@" >&2
swift build -c release --arch arm64 --package-path "$PACKAGE" --scratch-path "$SCRATCH" \
    --product shadowcode-watchdog >&2
swift build -c release --arch arm64 --package-path "$PACKAGE" --scratch-path "$SCRATCH" \
    --product ShadowCodeArtwork >&2
BIN="$(swift build -c release --arch arm64 --package-path "$PACKAGE" --scratch-path "$SCRATCH" --show-bin-path)"

echo "==> llama.cpp (Metal)"
LLAMA="$("$HERE/build-llama.sh")"

echo "==> Artwork"
ART="$BUILD_ROOT/artwork"
rm -rf "$ART"
"$BIN/ShadowCodeArtwork" "$ART" >/dev/null
iconutil -c icns "$ART/AppIcon.iconset" -o "$ART/AppIcon.icns"

echo "==> Assemble $APP"
destination="$APP"
mkdir -p "$DIST"
stage="$(mktemp -d "$DIST/.build-app.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
APP="$stage/$NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Helpers" "$APP/Contents/Resources/Licenses"
cp "$BIN/ShadowCode" "$APP/Contents/MacOS/ShadowCode"
cp "$BIN/shadowcode-watchdog" "$APP/Contents/Helpers/shadowcode-watchdog"
cp "$LLAMA" "$APP/Contents/Helpers/llama-server"
cp "$ART/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$PACKAGE/Resources/Help.html" "$APP/Contents/Resources/Help.html"
# Official open-source agent icons, unmodified, with their licenses (THIRD_PARTY_NOTICES.md).
mkdir -p "$APP/Contents/Resources/AgentArt"
cp "$PACKAGE"/Resources/AgentArt/*.svg "$APP/Contents/Resources/AgentArt/"
cp "$PACKAGE"/Resources/AgentArt/*-LICENSE.txt "$APP/Contents/Resources/Licenses/"
cp "$PACKAGE/THIRD_PARTY_NOTICES.md" "$APP/Contents/Resources/Licenses/THIRD_PARTY_NOTICES.md"
if [[ "${SHADOWCODE_ROOM_PROBE:-0}" == 1 ]]; then cp "$PACKAGE/Tests/Fixtures/fake_acp_agent.py" "$APP/Contents/Resources/"; fi
cp "$PACKAGE/../LICENSE" "$APP/Contents/Resources/Licenses/ShadowCode-LICENSE.txt"
cp "$(dirname "$LLAMA")/../../LICENSE" "$APP/Contents/Resources/Licenses/llama.cpp-LICENSE.txt"
BUILD_NUMBER="$(git -C "$PACKAGE" rev-list --count HEAD 2>/dev/null || echo 1)"
sed -e "s/@BUNDLE_ID@/$BUNDLE_ID/" -e "s/@NAME@/$NAME/" -e "s/@BUILD@/$BUILD_NUMBER/" \
    "$PACKAGE/Resources/Info.plist.in" > "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist" >/dev/null
printf 'APPL????' > "$APP/Contents/PkgInfo"
for binary in "$APP/Contents/MacOS/ShadowCode" "$APP/Contents/Helpers/"*; do
    lipo -archs "$binary" | grep -qx arm64 || { echo "$binary is not arm64-only" >&2; exit 1; }
done

echo "==> Sign (inside-out, hardened runtime)"
IDENTITY="${SIGNING_IDENTITY:-$("$HERE/signing-identity.sh")}"
[[ "$IDENTITY" == "-" ]] && echo "warning: no Apple Development identity for team ${SIGNING_TEAM:-MJ53Q33F9P}; signing ad hoc" >&2
for helper in "$APP/Contents/Helpers/"*; do
    codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$helper"
done
codesign --force --options runtime --timestamp=none --sign "$IDENTITY" \
    --entitlements "$PACKAGE/Resources/ShadowCode.entitlements" "$APP"

echo "==> Verify"
codesign --verify --deep --strict --verbose=2 "$APP"
swift "$HERE/promote.swift" "$APP" "$destination"
echo "$destination"
