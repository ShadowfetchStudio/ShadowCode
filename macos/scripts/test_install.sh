#!/usr/bin/env bash
# Exercise installation only in a fresh test directory with tiny ad-hoc signed fixtures.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(mktemp -d "${TMPDIR:?}/shadowcode-install.XXXXXXXX")"
trap 'rm -rf "$root"' EXIT
export SHADOWCODE_BUILD_ROOT="$root/build"
export INSTALL_DIR="$root/Test Applications"
source_app="$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test.app"
receipt="$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test-build-receipt.txt"
commit="0123456789abcdef0123456789abcdef01234567"
installed="$INSTALL_DIR/ShadowCode Test.app"
previous="$installed.previous"
mkdir -p "$source_app/Contents/MacOS" "$source_app/Contents/Helpers"
echo 'int main(void) { return 0; }' | xcrun clang -x c - -o "$source_app/Contents/MacOS/ShadowCode"
for helper in llama-server shadowcode-watchdog; do
    cp "$source_app/Contents/MacOS/ShadowCode" "$source_app/Contents/Helpers/$helper"
    codesign --force --timestamp=none --sign - "$source_app/Contents/Helpers/$helper"
done

build_fixture() {
    cat > "$source_app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.shadowfetch.shadowcode.test</string>
<key>CFBundleExecutable</key><string>ShadowCode</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>$1</string>
<key>ShadowCodeCommit</key><string>$commit</string>
<key>ShadowCodeUncommittedChanges</key><string>no</string>
</dict></plist>
PLIST
    {
        echo "app=ShadowCode Test build $1"
        echo "commit=$commit"
        echo "uncommitted_changes=no"
        echo "swift=Apple Swift version fixture"
        echo "llama_server_commit=$commit"
    } > "$receipt"
    local metadata_hash
    metadata_hash="$(shasum -a 256 < "$receipt")"
    plutil -insert ShadowCodeMetadataSHA256 -string "${metadata_hash%% *}" "$source_app/Contents/Info.plist"
    codesign --force --timestamp=none --sign - "$source_app"
    {
        for binary in "$source_app/Contents/MacOS/ShadowCode" "$source_app/Contents/Helpers/"*; do
            hash="$(shasum -a 256 < "$binary")"
            echo "signed_sha256_${binary##*/}=${hash%% *}"
        done
    } >> "$receipt"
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
refuse_receipt() {
    if install_fixture > "$root/log" 2>&1; then
        echo "Accepted $1 receipt" >&2
        exit 1
    fi
    grep -q 'build receipt' "$root/log" || { cat "$root/log" >&2; exit 1; }
    check_version "$installed" 2
    check_version "$previous" 1
}
mv "$receipt" "$root/good.txt"
refuse_receipt missing
ln -s "$root/good.txt" "$receipt"
refuse_receipt redirected
rm "$receipt"
for field in app commit uncommitted_changes swift llama_server_commit signed_sha256_ShadowCode \
    signed_sha256_shadowcode-watchdog signed_sha256_llama-server; do
    sed "s/^$field=/$field=wrong/" "$root/good.txt" > "$receipt"
    refuse_receipt "mismatched $field"
done
cat "$root/good.txt" "$root/good.txt" > "$receipt"
refuse_receipt duplicate
cp "$root/good.txt" "$receipt"
# Simulate a valid but different build being copied during a concurrent publication.
mkdir "$root/tools"
cat > "$root/tools/ditto" <<'STUB'
#!/bin/bash
set -eu
/usr/bin/ditto "$@"
plutil -replace CFBundleVersion -string 4 "$2/Contents/Info.plist"
codesign --force --timestamp=none --sign - "$2"
STUB
chmod +x "$root/tools/ditto"
PATH="$root/tools:$PATH" refuse_receipt "changed stage"
rm "$root/tools/ditto"
# An app started while staging must leave BOTH installed generations alone.
cat > "$root/tools/pgrep" <<'STUB'
#!/bin/bash
if [[ -f "$marker" ]]; then exit 0; fi
touch "$marker"
exit 1
STUB
chmod +x "$root/tools/pgrep"
if marker="$root/launched" PATH="$root/tools:$PATH" install_fixture > "$root/log" 2>&1; then
    echo "Replaced a running application" >&2
    exit 1
fi
grep -q "started during installation" "$root/log" || { cat "$root/log" >&2; exit 1; }
check_version "$installed" 2
check_version "$previous" 1
rm "$root/tools/pgrep"
# Fail activation after rotating the backup and require the reverse swap.
cat > "$root/tools/swift" <<'STUB'
#!/bin/bash
if [[ "$3" == "$installed" ]]; then echo "Injected activation failure" >&2; exit 1; fi
exec /usr/bin/swift "$@"
STUB
chmod +x "$root/tools/swift"
if installed="$installed" PATH="$root/tools:$PATH" install_fixture > "$root/log" 2>&1; then
    echo "Ignored activation failure" >&2
    exit 1
fi
grep -q "Injected activation failure" "$root/log" || { cat "$root/log" >&2; exit 1; }
check_version "$installed" 2
check_version "$previous" 1
rm "$root/tools/swift"
# Start another installer after the first has copied the old app, before it
# promotes that copy. The second process must leave both paths untouched.
cat > "$root/tools/ditto" <<'STUB'
#!/bin/bash
set -eu
/usr/bin/ditto "$@"
if [[ "$2" == */Previous.app ]]; then
    if PATH="$base_path" bash "$script" --test --skip-build >"$marker" 2>&1; then
        echo "Concurrent destination installer succeeded" >&2
        exit 1
    fi
    grep -q "installation in progress" "$marker" || { cat "$marker" >&2; exit 1; }
    touch "$marker.refused"
fi
STUB
chmod +x "$root/tools/ditto"
base_path="$PATH" marker="$root/contender" script="$here/install.sh" PATH="$root/tools:$PATH" install_fixture
[[ -e "$root/contender.refused" ]]
check_version "$installed" 3
check_version "$previous" 2
[[ "$(find "$INSTALL_DIR" -mindepth 1 -maxdepth 1 | wc -l)" -eq 2 ]]
echo "Clean install, refused backup, competing installer refusal and two replacements passed"
