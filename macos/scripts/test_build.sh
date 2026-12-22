#!/usr/bin/env bash
# Checks the build scripts with tiny local fixtures: a small Git repository stands in for
# llama.cpp and a stub stands in for CMake. Nothing is downloaded and no app is built.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$(mktemp -d "${TMPDIR:?}/shadowcode-build-test.XXXXXXXX")" && pwd -P)"
trap 'rm -rf "$root"' EXIT
failed() { echo "test_build: $*" >&2; exit 1; }

# No script may default to a folder that exists on only one person's Mac.
if grep -nE '(/Volumes|/Users)/' "$here"/*.sh "$here"/*.py "$here"/*.swift | grep -v '^[^:]*/test_build\.sh:'; then
    failed "a build script names a private folder"
fi

# --- The pinned model server -------------------------------------------------------------
source_repo="$root/source"
mkdir -p "$source_repo"/{licenses,ui,vendor/{cpp-httplib,wuffs,hash/xxhash,hash/rotate-bits,miniaudio,sheredom},ggml/src/ggml-cpu/llamafile}
for file in LICENSE licenses/LICENSE-jsonhpp vendor/cpp-httplib/LICENSE vendor/wuffs/LICENSE \
        vendor/hash/xxhash/LICENSE vendor/hash/rotate-bits/LICENSE.md; do
    echo "License text of $file" > "$source_repo/$file"
done
echo 'This software is available as a choice of the following licenses. Choose' > "$source_repo/vendor/miniaudio/miniaudio.h"
echo 'For more information, please refer to <http://unlicense.org/>' > "$source_repo/vendor/sheredom/subprocess.h"
printf '// Copyright 2024 Fixture\n// SOFTWARE.\nint x;\n' > "$source_repo/ggml/src/ggml-cpu/llamafile/sgemm.cpp"
printf 'build*\ndist\n' > "$source_repo/.gitignore"
fixture_git() { git -C "$source_repo" -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false "$@"; }
fixture_git init -q
fixture_git add -A
fixture_git commit -qm Fixture
commit="$(fixture_git rev-parse HEAD)"

scripts="$root/scripts"
mkdir -p "$scripts" "$root/bin"
sed "s/^COMMIT=.*/COMMIT=\"$commit\"/" "$here/build-llama.sh" > "$scripts/build-llama.sh"
grep -qF "$commit" "$scripts/build-llama.sh" || failed "the fixture commit was not set"
cat > "$root/bin/cmake" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
    --version) echo "cmake version 0.0-fixture" ;;
    --build)
        echo built >> "$CMAKE_CALLS"
        mkdir -p "$2/bin"
        echo 'int main(void) { return 0; }' | xcrun clang -arch arm64 -mmacosx-version-min=15.0 -x c - -o "$2/bin/llama-server" ;;
    *) printf '%s\n' "$@" > "$CMAKE_CALLS.flags" ;;
esac
STUB
chmod +x "$root/bin/cmake"
export PATH="$root/bin:$PATH" CMAKE_CALLS="$root/calls" LLAMA_SRC="$source_repo" SHADOWCODE_BUILD_ROOT="$root/build"
unset LLAMA_BUILD
builds() { [[ -f "$CMAKE_CALLS" ]] && wc -l < "$CMAKE_CALLS" | tr -d ' ' || echo 0; }
expect_builds() { [[ "$(builds)" == "$1" ]] || failed "$2: expected $1 builds, found $(builds)"; }
make_server() { bash "$scripts/build-llama.sh" "$@" 2>> "$root/log"; }

server="$(make_server)"
[[ "$server" == "$root/build/"* && -x "$server" ]] || failed "unexpected server path $server"
"$server" || failed "the fixture server did not run"
expect_builds 1 "first build"
grep -qx -- '-DLLAMA_USE_PREBUILT_UI=OFF' "$CMAKE_CALLS.flags" || failed "the build could download a web page"
[[ "$(make_server)" == "$server" ]]
expect_builds 1 "an unchanged build must be reused"

# Another program in the same place, as in review finding SC-044.
echo 'int main(void) { return 42; }' | xcrun clang -arch arm64 -mmacosx-version-min=15.0 -x c - -o "$server"
make_server > /dev/null
expect_builds 2 "a substitute program must be rebuilt"
"$server" || failed "the substitute program was accepted"

make_server --clean > /dev/null
expect_builds 3 "a release build must start clean"

# Changed flags use another folder and leave the first build in place.
sed -i '' 's/-DGGML_BLAS=OFF/-DGGML_BLAS=ON/' "$scripts/build-llama.sh"
other="$(make_server)"
expect_builds 4 "changed flags must be rebuilt"
[[ "$other" != "$server" && -x "$server" ]] || failed "changed flags reused the same folder"

for name in LICENSE ui/dist; do
    if [[ "$name" == ui/dist ]]; then mkdir "$source_repo/$name"; echo page > "$source_repo/$name/index.html"
    else echo changed >> "$source_repo/$name"; fi
    if make_server > /dev/null; then failed "a checkout with a changed $name was accepted"; fi
    fixture_git checkout -q -- . ; rm -rf "$source_repo/ui/dist"
done
mkdir "$source_repo/build-old"; touch "$source_repo/.DS_Store"
if ! grep -qx '.DS_Store' "$source_repo/.gitignore"; then rm "$source_repo/.DS_Store"; fi
make_server > /dev/null || failed "an earlier build folder in the checkout was refused"

# A folder with someone else's files is never emptied.
mkdir "$root/mine"; echo keep > "$root/mine/notes.txt"
if LLAMA_BUILD="$root/mine" make_server > /dev/null; then failed "a folder with other files was used"; fi
[[ "$(cat "$root/mine/notes.txt")" == keep ]] || failed "other files were removed"

# An empty license text in the pinned source stops the build.
: > "$source_repo/licenses/LICENSE-jsonhpp"
fixture_git commit -qam "Empty license"
sed -i '' "s/^COMMIT=.*/COMMIT=\"$(fixture_git rev-parse HEAD)\"/" "$scripts/build-llama.sh"
if make_server > /dev/null; then failed "an empty license text was accepted"; fi

# With no build root set, everything goes to the person's own cache folder.
fixture_git reset -q --hard "$commit"
sed -i '' "s/^COMMIT=.*/COMMIT=\"$commit\"/" "$scripts/build-llama.sh"
mkdir "$root/home"
server="$(env -u SHADOWCODE_BUILD_ROOT HOME="$root/home" bash "$scripts/build-llama.sh" 2>> "$root/log")"
[[ "$server" == "$root/home/Library/Caches/ShadowCode-Build/"* ]] || failed "unexpected default folder $server"

# --- The assembled app -------------------------------------------------------------------
app="$root/Fixture.app"
licenses="$app/Contents/Resources/Licenses"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$licenses"
program() { # FILE SDK
    echo 'int main(void) { return 0; }' | xcrun clang -arch arm64 -x c - -o "$1" \
        -Wl,-platform_version,macos,15.0,"$2" -mmacosx-version-min=15.0 2>/dev/null
}
sign() { for f in "$app/Contents/Helpers/"*; do codesign --force --sign - "$f" 2>/dev/null; done; codesign --force --sign - "$app" 2>/dev/null; }
check() { sign; bash "$here/check-bundle.sh" "$app" > /dev/null 2>> "$root/log"; }
main="$app/Contents/MacOS/ShadowCode"
program "$main" 15.0
program "$app/Contents/Helpers/shadowcode-watchdog" 15.0
program "$app/Contents/Helpers/llama-server" 26.0
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.shadowfetch.shadowcode.test</string>
<key>CFBundleExecutable</key><string>ShadowCode</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
cp "$here/../THIRD_PARTY_NOTICES.md" "$licenses/"
for name in ShadowCode-LICENSE.txt $(grep -oE '\| `[A-Za-z0-9._-]+-LICENSE\.txt` \|$' "$licenses/THIRD_PARTY_NOTICES.md" | grep -oE '[A-Za-z0-9._-]+-LICENSE\.txt'); do
    echo text > "$licenses/$name"
done
for name in nlohmann-json cpp-httplib; do
    [[ -s "$licenses/$name-LICENSE.txt" ]] || failed "the notices do not list $name"
done
# Every text the server build leaves is one the notices list.
for file in "$(dirname "$server")/../licenses/"*; do
    [[ -s "$licenses/${file##*/}" ]] || failed "the notices do not list ${file##*/}"
done
check || failed "a complete fixture app was refused: $(tail -1 "$root/log")"

: > "$licenses/cpp-httplib-LICENSE.txt"
if check; then failed "an empty license text was accepted"; fi
rm "$licenses/cpp-httplib-LICENSE.txt"
if check; then failed "a missing license text was accepted"; fi
echo text > "$licenses/cpp-httplib-LICENSE.txt"
echo text > "$licenses/Unlisted-LICENSE.txt"
if check; then failed "an unlisted component was accepted"; fi
rm "$licenses/Unlisted-LICENSE.txt"

program "$main" 26.0
if check; then failed "another design version was accepted"; fi
bash "$here/stamp.sh" "$main"
check || failed "the corrected design version was refused"
"$main" || failed "the program does not run after its version was set"
echo "Build cache, checkout, license and version stamp checks passed"
