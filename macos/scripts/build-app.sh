#!/usr/bin/env bash
# Builds ShadowCode.app (Release, arm64), signs every nested binary inside-out with the
# Apple Development identity (hardened runtime) and verifies the signature.
#
#   scripts/build-app.sh [--test|--distribution]        --test: bundle id com.shadowfetch.shadowcode.test, name "ShadowCode Test"
#
# --distribution requires an explicit Developer ID Application identity and secure timestamps.
# A --test build is signed ad hoc and never asks the login Keychain for an identity. Set
# SIGNING_IDENTITY to sign any build with an identity you name (see signing-identity.sh).
# Output: $SHADOWCODE_BUILD_ROOT/dist/<Name>.app and <Name>-build-receipt.txt (never inside the
# repository). The default build root is a per-user cache folder.
# Without --test the model server is always built from a clean start.
set -euo pipefail
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != "--test" && "$1" != "--distribution" ) ]]; then
    echo "Usage: build-app.sh [--test|--distribution]" >&2
    exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
PACKAGE="$(cd "$HERE/.." && pwd)"
BUILD_ROOT="${SHADOWCODE_BUILD_ROOT:-$HOME/Library/Caches/ShadowCode-Build}"
BUNDLE_ID="com.shadowfetch.shadowcode"
NAME="ShadowCode"
LLAMA_OPTION="--clean"
IDENTITY_OPTION=""
if [[ "${1:-}" == "--test" ]]; then BUNDLE_ID="com.shadowfetch.shadowcode.test"; NAME="ShadowCode Test"; LLAMA_OPTION=""; IDENTITY_OPTION="--test"; fi
timestamp=--timestamp=none
if [[ "${1:-}" == --distribution ]]; then
    IDENTITY_OPTION=--distribution
    timestamp=--timestamp
    "$HERE/signing-identity.sh" --distribution >/dev/null
fi
DIST="$BUILD_ROOT/dist"
APP="$DIST/$NAME.app"
SCRATCH="$BUILD_ROOT/swift-release"

fail() { echo "build-app: $*" >&2; exit 1; }
inputs() { python3 -B "$HERE/build_inputs.py" "$PACKAGE/.."; }
digest() {
    local value
    value="$(shasum -a 256)" || return 1
    value="${value%% *}"
    [[ "$value" =~ ^[0-9a-f]{64}$ ]] || return 1
    printf '%s\n' "$value"
}

# Hold the same open directory through compilation and publication. Independent
# build roots can proceed, but the artwork and compiler caches here are shared.
mkdir -p "$BUILD_ROOT"
exec 9< "$BUILD_ROOT"
python3 -B -c 'import fcntl
try: fcntl.flock(9, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError: raise SystemExit("Another build is using this build folder.")' \
    || fail "Cannot reserve the build folder. Wait for other builds or choose another SHADOWCODE_BUILD_ROOT."

before="$(inputs)" || fail "Cannot inspect the source before building."
read -r revision BUILD_NUMBER dirty fingerprint <<< "$before"
[[ "$fingerprint" =~ ^[0-9a-f]{64}$ ]] || fail "Incomplete source snapshot."
if [[ "$IDENTITY_OPTION" == --distribution && "$dirty" != no ]]; then
    fail "Distribution requires a clean checkout."
fi
set --
if [[ "${SHADOWCODE_ROOM_PROBE:-0}" == 1 ]]; then
    [[ "$BUNDLE_ID" == com.shadowfetch.shadowcode.test ]] || { echo "Probe requires --test." >&2; exit 2; }
    set -- -Xswiftc -DSHADOWCODE_ROOM_PROBE
fi
echo "==> Swift build (release, arm64)"
# Use the same flags for every product. Changing the probe definition
# for Artwork would rebuild both shared modules immediately after the app.
for product in ShadowCode shadowcode-watchdog ShadowCodeArtwork; do
    swift build -c release --arch arm64 --package-path "$PACKAGE" --scratch-path "$SCRATCH" \
        --product "$product" "$@" >&2
done
BIN="$(swift build -c release --arch arm64 --package-path "$PACKAGE" --scratch-path "$SCRATCH" --show-bin-path)"

echo "==> llama.cpp (Metal)"
LLAMA="$("$HERE/build-llama.sh" $LLAMA_OPTION)"
LLAMA_BUILD_FOLDER="$(cd -P "$(dirname "$LLAMA")/.." && pwd -P)"
llama_receipt="$(sed 's/^/llama_server_/' "$LLAMA_BUILD_FOLDER/RECEIPT")" || fail "Cannot read the server receipt."

echo "==> Artwork"
ART="$BUILD_ROOT/artwork"
rm -rf "$ART"
"$BIN/ShadowCodeArtwork" "$ART" >/dev/null
iconutil -c icns "$ART/AppIcon.iconset" -o "$ART/AppIcon.icns"

echo "==> Assemble $APP"
destination="$APP"
mkdir -p "$DIST"
stage="$(mktemp -d "$DIST/.build-app.XXXXXXXX")"
cleanup_stage() {
    if [[ -f "$stage/receipt.txt.previous" && ! -f "$target" ]]; then
        echo "Build interrupted. Prior artifacts remain in $stage. Rebuild before installing." >&2
    else
        rm -rf "$stage"
    fi
}
trap cleanup_stage EXIT
APP="$stage/$NAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Helpers" "$APP/Contents/Resources/Licenses"
cp "$BIN/ShadowCode" "$APP/Contents/MacOS/ShadowCode"
cp "$BIN/shadowcode-watchdog" "$APP/Contents/Helpers/shadowcode-watchdog"
cp "$LLAMA" "$APP/Contents/Helpers/llama-server"
server_hash="$(digest < "$APP/Contents/Helpers/llama-server")" || fail "Cannot hash the staged server."
grep -Fx "llama_server_sha256=$server_hash" <<< "$llama_receipt" >/dev/null || fail "Server receipt mismatch."
cp "$ART/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$PACKAGE/Resources/Help.html" "$APP/Contents/Resources/Help.html"
# Official open-source agent icons, unmodified, with their licenses (THIRD_PARTY_NOTICES.md).
mkdir -p "$APP/Contents/Resources/AgentArt"
cp "$PACKAGE"/Resources/AgentArt/*.svg "$APP/Contents/Resources/AgentArt/"
cp "$PACKAGE"/Resources/AgentArt/*-LICENSE.txt "$APP/Contents/Resources/Licenses/"
cp "$PACKAGE"/Resources/RuntimeLicenses/*-LICENSE.txt "$APP/Contents/Resources/Licenses/"
cp "$PACKAGE/THIRD_PARTY_NOTICES.md" "$APP/Contents/Resources/Licenses/THIRD_PARTY_NOTICES.md"
if [[ "${SHADOWCODE_ROOM_PROBE:-0}" == 1 ]]; then cp "$PACKAGE/Tests/Fixtures/fake_acp_agent.py" "$APP/Contents/Resources/"; fi
cp "$PACKAGE/../NOTICE" "$APP/Contents/Resources/Licenses/NOTICE"
cp "$PACKAGE/../LICENSE" "$APP/Contents/Resources/Licenses/ShadowCode-LICENSE.txt"
cp "$LLAMA_BUILD_FOLDER/licenses/"*-LICENSE.txt "$APP/Contents/Resources/Licenses/"
sed -e "s/@BUNDLE_ID@/$BUNDLE_ID/" -e "s/@NAME@/$NAME/" -e "s/@BUILD@/$BUILD_NUMBER/" \
    "$PACKAGE/Resources/Info.plist.in" > "$APP/Contents/Info.plist"
swift_info="$(swift --version)" || fail "Cannot read the Swift version."
swift_version="$(grep -oE 'Apple Swift version.+' <<< "$swift_info")" || fail "Missing Swift version."
receipt="$stage/receipt.txt"
{
    echo "app=$NAME build $BUILD_NUMBER"
    echo "commit=$revision"
    echo "uncommitted_changes=$dirty"
    printf 'swift=%s\n%s\n' "$swift_version" "$llama_receipt"
} > "$receipt"
metadata_hash="$(digest < "$receipt")" || fail "Cannot hash the build metadata."
plutil -insert ShadowCodeMetadataSHA256 -string "$metadata_hash" "$APP/Contents/Info.plist"
# Bind the receipt's source identity to the signed app, even for equal build counts.
plutil -insert ShadowCodeCommit -string "$revision" "$APP/Contents/Info.plist"
plutil -insert ShadowCodeUncommittedChanges -string "$dirty" "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist" >/dev/null
printf 'APPL????' > "$APP/Contents/PkgInfo"
# Fix the design version before signing (see stamp.sh).
"$HERE/stamp.sh" "$APP/Contents/MacOS/ShadowCode" "$APP/Contents/Helpers/shadowcode-watchdog"
python3 -B "$HERE/runtime_paths.py" --remove "$APP/Contents/MacOS/ShadowCode" "$APP/Contents/Helpers/shadowcode-watchdog"

echo "==> Sign (inside-out, hardened runtime)"
IDENTITY="$("$HERE/signing-identity.sh" $IDENTITY_OPTION)"
for helper in "$APP/Contents/Helpers/"*; do
    codesign --force --options runtime "$timestamp" --sign "$IDENTITY" "$helper"
done
codesign --force --options runtime "$timestamp" --sign "$IDENTITY" \
    --entitlements "$PACKAGE/Resources/ShadowCode.entitlements" "$APP"

echo "==> Verify"
"$HERE/check-bundle.sh" "$APP" >&2
if [[ "$IDENTITY_OPTION" == --distribution ]]; then
    "$HERE/check-distribution.sh" "$APP" >&2
fi
# Append digests of the signed programs to the sealed build metadata.
{
    for binary in "$APP/Contents/MacOS/ShadowCode" "$APP/Contents/Helpers/"*; do
        hash="$(digest < "$binary")" || fail "Cannot hash ${binary##*/}."
        echo "signed_sha256_${binary##*/}=$hash"
    done
} >> "$receipt"

after="$(inputs)" || fail "Cannot inspect the source after building."
[[ "$after" == "$before" ]] || fail "Source changed during the build. Rebuild from stable inputs."
target="$DIST/$NAME-build-receipt.txt"
[[ ! -L "$target" && ( ! -e "$target" || -f "$target" ) ]] || fail "Invalid receipt destination."
swift "$HERE/promote.swift" --build "$APP" "$destination" "$receipt" "$target" "$BUNDLE_ID"
echo "$destination"
