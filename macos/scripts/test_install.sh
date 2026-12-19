#!/usr/bin/env bash
# Exercise installation only in a fresh test directory with tiny ad-hoc signed fixtures.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(mktemp -d "${TMPDIR:?}/shadowcode-install.XXXXXXXX")"
trap 'rm -rf "$root"' EXIT
export SHADOWCODE_BUILD_ROOT="$root/build"
export INSTALL_DIR="$root/Test Applications"
source_app="$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test.app"
installed="$INSTALL_DIR/ShadowCode Test.app"
previous="$installed.previous"
mkdir -p "$source_app/Contents/MacOS"
echo 'int main(void) { return 0; }' | xcrun clang -x c - -o "$source_app/Contents/MacOS/ShadowCode"

build_fixture() {
    cat > "$source_app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.shadowfetch.shadowcode.test</string>
<key>CFBundleExecutable</key><string>ShadowCode</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>$1</string>
</dict></plist>
PLIST
    codesign --force --timestamp=none --sign - "$source_app"
}
install_fixture() {
    bash "$here/install.sh" --test --skip-build
}
check_version() {
    codesign --verify --deep --strict "$1"
    [[ "$(plutil -extract CFBundleVersion raw "$1/Contents/Info.plist")" == "$2" ]]
}
build_fixture 1
install_fixture
check_version "$installed" 1
[[ ! -e "$previous" ]]
build_fixture 2

# An occupied backup location must leave both the existing app and the
# unrelated directory intact. Simulate that with a marker in our fixture.
mkdir "$previous"
touch "$previous/keep"
if install_fixture; then
    echo "Unexpected replacement of an unrelated backup" >&2
    exit 1
fi
check_version "$installed" 1
[[ -f "$previous/keep" ]]
mv "$previous" "$root/marker"
install_fixture
check_version "$installed" 2
check_version "$previous" 1
build_fixture 3
install_fixture
check_version "$installed" 3
check_version "$previous" 2
[[ "$(find "$INSTALL_DIR" -mindepth 1 -maxdepth 1 | wc -l)" -eq 2 ]]
echo "Clean install, refused backup and two replacements passed"
