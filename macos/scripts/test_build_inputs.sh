#!/usr/bin/env bash
# Called by test_build.sh with its disposable checkout and a warm, verified fixture server.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="${1:?fixture root}"
server="${2:?fixture server}"
failed() { echo "test_build_inputs: $*" >&2; exit 1; }
[[ "$LLAMA_SRC" == "$root/source" && -d "$root/source/.git" && "$server" == "$root/build/"* ]] \
    || failed "expected the private test_build fixture"
tools="$root/faults"
mkdir "$tools"
real_git="$(command -v git)"
real_grep="$(command -v grep)"
real_shasum="$(command -v shasum)"
real_swift="$(command -v swift)"
export root server real_git real_grep real_shasum real_swift
export PATH="$tools:$PATH" FAULT=""

# A valid-looking prefix followed by an error must never count as a successful inspection.
cat > "$tools/git" <<'STUB'
#!/bin/bash
set -eu
case "$FAULT:${3:-}:${4:-}" in
    empty:status:*) ;;
    partial:status:*) echo ' M LICENSE' ;;
    ignored:status:*) echo '!! build-old/' ;;
    late:status:*)
        if [[ ! -e "$root/seen" ]]; then
            touch "$root/seen"
            exec "$real_git" "$@"
        fi ;;
    shallow:rev-parse:--is-shallow-repository) echo false ;;
    count:rev-list:--count|head:rev-parse:HEAD|inventory:ls-files:--stage) "$real_git" "$@" ;;
    *) exec "$real_git" "$@" ;;
esac
touch "$root/injected"
exit 128
STUB
cat > "$tools/grep" <<'STUB'
#!/bin/bash
if [[ "$FAULT" == filter && "$1" == -v ]]; then touch "$root/injected"; exit 2; fi
exec "$real_grep" "$@"
STUB
cat > "$tools/shasum" <<'STUB'
#!/bin/bash
if [[ "$FAULT" == signed && -e "$root/verified" ]]; then
    "$real_shasum" "$@"
    touch "$root/injected"
    exit 1
fi
exec "$real_shasum" "$@"
STUB
cat > "$tools/cmake" <<'STUB'
#!/bin/bash
set -eu
"$root/bin/cmake" "$@"
case "$FAULT:$1" in
    cmake:--version) touch "$root/injected"; exit 1 ;;
    checkout:--build) echo changed >> "$LLAMA_SRC/LICENSE"; touch "$root/injected" ;;
esac
STUB
chmod +x "$tools/"*

reject() {
    local fault="$1"
    shift
    rm -f "$root"/{injected,seen,verified,promoted}
    if FAULT="$fault" "$@" > "$root/out" 2> "$root/errors"; then failed "accepted $fault"; fi
    [[ -e "$root/injected" ]] || { cat "$root/errors" >&2; failed "did not reach $fault"; }
    [[ ! -e "$root/promoted" ]] || failed "$fault reached promotion"
}

helper="$root/scripts/build-llama.sh"
cp "$server" "$root/cached"
cp "$(dirname "$server")/../RECEIPT" "$root/cached-receipt"
cp "$CMAKE_CALLS" "$root/calls-before"
ln -s "$LLAMA_SRC" "$root/linked source"
LLAMA_SRC="$root/linked source" bash "$helper" > "$root/out"
grep -Fxq "$server" "$root/out" || failed "redirected helper checkout missed the cache"
for fault in empty partial ignored filter head inventory cmake late; do
    reject "$fault" bash "$helper"
    [[ ! -s "$root/out" ]] || failed "$fault returned a server"
    if grep -q 'Reusing the llama-server' "$root/errors"; then failed "$fault reused the cache"; fi
    cmp "$root/cached" "$server"
    cmp "$root/cached-receipt" "$(dirname "$server")/../RECEIPT"
    cmp "$root/calls-before" "$CMAKE_CALLS"
done
LLAMA_BUILD="$root/fresh" reject checkout bash "$helper" --clean
[[ -x "$root/fresh/bin/llama-server" && ! -e "$root/fresh/RECEIPT" && ! -s "$root/out" ]] \
    || failed "source drift left an eligible fresh server"
git -C "$LLAMA_SRC" checkout -q -- LICENSE

# Use the real publisher but no Swift build, signing, or live destination.
repo="$root/app source"
package="$repo/macos"
scripts="$package/scripts"
bin="$root/fixture bin"
export repo bin
mkdir -p "$scripts" "$package/Resources/AgentArt" "$package/Sources" "$bin"
cp "$here/build-app.sh" "$here/build_inputs.py" "$here/promote.swift" "$scripts/"
cp -R "$here/../Resources/RuntimeLicenses" "$package/Resources/"
echo license > "$repo/LICENSE"
echo notice > "$repo/NOTICE"
echo notices > "$package/THIRD_PARTY_NOTICES.md"
echo help > "$package/Resources/Help.html"
cat > "$package/Resources/Info.plist.in" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>@BUNDLE_ID@</string>
<key>CFBundleExecutable</key><string>ShadowCode</string>
<key>CFBundleVersion</key><string>@BUILD@</string>
</dict></plist>
PLIST
touch "$package/Resources/AgentArt/"{art.svg,art-LICENSE.txt}
echo program > "$bin/ShadowCode"
echo watchdog > "$bin/shadowcode-watchdog"
chmod +x "$bin/ShadowCode" "$bin/shadowcode-watchdog"
echo '#!/bin/bash' > "$bin/ShadowCodeArtwork"
echo 'mkdir -p "$1/AppIcon.iconset"' >> "$bin/ShadowCodeArtwork"
chmod +x "$bin/ShadowCodeArtwork"
echo '#!/bin/bash' > "$tools/iconutil"
echo 'touch "$5"' >> "$tools/iconutil"
for stub in "$scripts/stamp.sh" "$tools/codesign"; do
    printf '#!/bin/bash\nexit 0\n' > "$stub"
done
: > "$scripts/runtime_paths.py"
printf '#!/bin/bash\necho "$server"\n' > "$scripts/build-llama.sh"
printf '#!/bin/bash\n[[ "$1" == --test ]] && echo -\n' > "$scripts/signing-identity.sh"
cat > "$scripts/check-bundle.sh" <<'STUB'
#!/bin/bash
set -eu
touch "$root/verified"
case "$FAULT" in
    edit) echo changed > "$repo/LICENSE" ;;
    hidden) echo changed > "$repo/macos/Resources/AgentArt/extra.svg" ;;
    untracked) echo changed > "$repo/macos/Sources/local file.swift" ;;
    redirected) echo changed > "$root/linked help" ;;
    revision)
        "$real_git" -C "$repo" -c user.name=Fixture -c user.email=fixture@example.invalid \
            -c commit.gpgsign=false commit --amend -qm Different ;;
    *) exit 0 ;;
esac
touch "$root/injected"
STUB
cat > "$tools/swift" <<'STUB'
#!/bin/bash
set -eu
case "$1" in
    build) if [[ "$*" == *--show-bin-path* ]]; then echo "$bin"; fi ;;
    --version)
        echo 'Apple Swift version 0.0-fixture'
        if [[ "$FAULT" == swift ]]; then touch "$root/injected"; exit 1; fi ;;
    */promote.swift) touch "$root/promoted"; exec "$real_swift" "$@" ;;
    *) exit 2 ;;
esac
STUB
chmod +x "$scripts/"*.sh "$tools/"*
git -C "$repo" init -q
git -C "$repo" add -A
git -C "$repo" -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false commit -qm Fixture
export SHADOWCODE_BUILD_ROOT="$root/app build" SHADOWCODE_ROOM_PROBE=0
dist="$SHADOWCODE_BUILD_ROOT/dist"
app="$dist/ShadowCode Test.app"
receipt="$dist/ShadowCode Test-build-receipt.txt"
build=(bash "$scripts/build-app.sh" --test)
"${build[@]}" > "$root/out"
expected_head="$(git -C "$repo" rev-parse HEAD)"
grep -Fxq "commit=$expected_head" "$receipt"
grep -Fxq 'app=ShadowCode Test build 1' "$receipt"
grep -Fxq 'uncommitted_changes=no' "$receipt"
grep -Fxq 'swift=Apple Swift version 0.0-fixture' "$receipt"
[[ "$(grep -c '^signed_sha256_' "$receipt")" == 3 ]] || failed "missing signed hashes"
for name in YaRN ggllm.cpp; do
    cmp "$here/../Resources/RuntimeLicenses/$name-LICENSE.txt" "$app/Contents/Resources/Licenses/$name-LICENSE.txt"
done
cp "$receipt" "$root/clean.txt"
mv "$app" "$root/clean.app"
git -C "$repo" update-index --assume-unchanged LICENSE
echo changed >> "$repo/LICENSE"
if "${build[@]}" > "$root/out" 2> "$root/errors"; then failed "accepted unchecked index entry"; fi
grep -q 'assumed-unchanged' "$root/errors"
git -C "$repo" update-index --no-assume-unchanged LICENSE
git -C "$repo" checkout -q -- LICENSE
echo 'extra.svg' >> "$repo/.git/info/exclude"
echo icon > "$package/Resources/AgentArt/extra.svg"
"${build[@]}" > "$root/out"
grep -Fxq 'uncommitted_changes=yes' "$receipt"

# Stop an isolated publisher after the app swap, bypassing catch/defer. Inject
# the exit in the fixture copy only. The following normal build must recover.
sed 's/^        try commitReceipt(receipt, target)$/        _exit(73)/' \
    "$scripts/promote.swift" > "$root/interrupted.swift"
cp -R "$root/clean.app" "$root/ShadowCode Test.app"
status=0
"$real_swift" "$root/interrupted.swift" --build "$root/ShadowCode Test.app" "$app" \
    "$root/clean.txt" "$receipt" com.shadowfetch.shadowcode.test || status=$?
[[ "$status" == 73 && ! -e "$receipt" && ! -L "$receipt" ]] || failed "interrupted publication left a receipt"
diff -r "$root/clean.app" "$app"
grep -Fxq 'uncommitted_changes=yes' "$root/clean.txt.previous"

echo initial > "$repo/LICENSE"
echo initial > "$package/Sources/local file.swift"
mv "$package/Resources/Help.html" "$root/linked help"
ln -s "$root/linked help" "$package/Resources/Help.html"
GIT_DIR="$LLAMA_SRC/.git" GIT_WORK_TREE="$LLAMA_SRC" GIT_INDEX_FILE="$LLAMA_SRC/.git/index" \
    "${build[@]}" > "$root/out"
grep -Fxq "commit=$expected_head" "$receipt"
grep -Fxq 'uncommitted_changes=yes' "$receipt"
cp -R "$app" "$root/previous.app"
cp "$receipt" "$root/previous.txt"
# Do not even assemble the app when another build owns the shared root.
rm -f "$root/verified"
python3 -B - "$SHADOWCODE_BUILD_ROOT" "${build[@]}" > "$root/out" 2> "$root/errors" <<'PY'
import fcntl, os, subprocess, sys
folder = os.open(sys.argv[1], os.O_RDONLY)
fcntl.flock(folder, fcntl.LOCK_EX | fcntl.LOCK_NB)
if subprocess.run(sys.argv[2:], timeout=60).returncode != 1:
    sys.exit("competing build did not refuse shared intermediates")
PY
[[ ! -e "$root/verified" ]] && grep -q 'Cannot reserve the build folder' "$root/errors" \
    || failed "build with overlapping intermediates"
# Hold the same advisory lock as an active publisher in a different process.
rm -f "$root/promoted"
python3 -B - "$dist/.ShadowCode Test.app.lock" "${build[@]}" > "$root/out" 2> "$root/errors" <<'PY'
import fcntl, subprocess, sys
with open(sys.argv[1], "r+b") as lock:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    if subprocess.run(sys.argv[2:], timeout=60).returncode != 1:
        sys.exit("competing publisher did not refuse the occupied lock")
PY
[[ -e "$root/promoted" ]] && grep -q 'Cannot publish app and receipt' "$root/errors" \
    || failed "competing build did not reach the publisher"
diff -r "$root/previous.app" "$app"
cmp "$root/previous.txt" "$receipt"
for fault in empty partial head inventory shallow count late swift signed edit untracked redirected hidden revision; do
    reject "$fault" "${build[@]}"
    diff -r "$root/previous.app" "$app"
    cmp "$root/previous.txt" "$receipt"
done

mv "$receipt" "$root/original.txt"
ln -s "$root/original.txt" "$receipt"
rm -f "$root/promoted"
if "${build[@]}" > "$root/out" 2> "$root/errors"; then failed "accepted a redirected receipt"; fi
grep -q "Invalid receipt destination" "$root/errors"
[[ -L "$receipt" && ! -e "$root/promoted" ]] || failed "replaced a redirected receipt or app"
diff -r "$root/previous.app" "$app"
cmp "$root/previous.txt" "$root/original.txt"
