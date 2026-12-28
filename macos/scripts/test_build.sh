#!/usr/bin/env bash
# Checks the build scripts with tiny local fixtures: a small Git repository stands in for
# llama.cpp and a stub stands in for CMake. Nothing is downloaded and no app is built.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$(mktemp -d "${TMPDIR:?}/shadowcode-build-test.XXXXXXXX")" && pwd -P)"
trap 'rm -rf "$root"' EXIT
failed() { echo "test_build: $*" >&2; exit 1; }

# Distribution cannot silently fall back to a development or ad hoc signature.
for invalid in "" "-" "Apple Development: Fixture"; do
    if SIGNING_IDENTITY="$invalid" "$here/build-app.sh" --distribution > "$root/distribution" 2>&1; then
        failed "accepted non-distribution identity"
    fi
    grep -q 'requires the full Developer ID' "$root/distribution" || failed "wrong refusal"
done
valid="Developer ID Application: Fixture"
[[ "$(SIGNING_IDENTITY="$valid" "$here/signing-identity.sh" --distribution)" == "$valid" ]] || failed "distribution identity changed"

# A misspelled test option must stop before selecting a production identity or building.
for option in --tset --test; do
    flags=("$option")
    if [[ $option == --test ]]; then flags+=(extra); fi
    status=0
    bash "$here/build-app.sh" "${flags[@]}" > "$root/arguments" 2>&1 || status=$?
    [[ $status == 2 ]] && grep -q '^Usage:' "$root/arguments" || failed "accepted invalid build flags"
done

# No script may default to a folder that exists on only one person's Mac.
if grep -nE '(/Volumes|/Users)/' "$here"/*.sh "$here"/*.py "$here"/*.swift | grep -v '^[^:]*/test_build\.sh:'; then
    failed "a build script names a private folder"
fi

# --- The pinned model server -------------------------------------------------------------
unset GIT_DIR GIT_COMMON_DIR GIT_WORK_TREE GIT_INDEX_FILE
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
cp "$here/build_inputs.py" "$scripts/"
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
echo ignored > "$source_repo/build-old/object"
make_server > /dev/null || failed "an earlier build folder in the checkout was refused"
bash "$here/test_build_inputs.sh" "$root" "$other"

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
cp "$here/../THIRD_PARTY_NOTICES.md" "$here/../../NOTICE" "$licenses/"
for name in ShadowCode-LICENSE.txt $(grep -oE '\| `[A-Za-z0-9._-]+-LICENSE\.txt` \|$' "$licenses/THIRD_PARTY_NOTICES.md" | grep -oE '[A-Za-z0-9._-]+-LICENSE\.txt'); do
    echo text > "$licenses/$name"
done
for name in nlohmann-json cpp-httplib YaRN ggllm.cpp; do
    [[ -s "$licenses/$name-LICENSE.txt" ]] || failed "the notices do not list $name"
done
# Every text the server build leaves is one the notices list.
for file in "$(dirname "$server")/../licenses/"*; do
    [[ -s "$licenses/${file##*/}" ]] || failed "the notices do not list ${file##*/}"
done
check || failed "a complete fixture app was refused: $(tail -1 "$root/log")"

if "$here/check-distribution.sh" "$app" > "$root/dist-check" 2>&1; then failed "accepted ad hoc distribution"; fi
grep -q 'Developer ID' "$root/dist-check" || failed "unexpected ad hoc refusal"
for name in YaRN ggllm.cpp; do
    file="$name-LICENSE.txt"
    rm "$licenses/$file"
    if check; then failed "accepted missing $file"; fi
    grep -Fq "$file is missing or empty" "$root/log" || failed "wrong refusal for $file"
    cp "$here/../Resources/RuntimeLicenses/$file" "$licenses/$file"
    check || failed "refused restored $file"
done
: > "$licenses/NOTICE"
if check; then failed "an empty project notice was accepted"; fi
rm "$licenses/NOTICE"
if check; then failed "a missing project notice was accepted"; fi
cp "$here/../../NOTICE" "$licenses/"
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

# --- Which identity signs the app (review finding SC-086) --------------------------------
# Stand-ins are the only programs the script can find here, so the login Keychain is never
# asked. The one for `security` records every call it gets.
tools="$root/identity-tools"
mkdir -p "$tools"
ln -s "$(command -v sed)" "$tools/sed"
cat > "$tools/security" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >> "$SECURITY_CALLS"
case "$1" in
    find-identity)
        if [[ -n "${FIXTURE_NAME:-}" ]]; then printf '  1) %s "%s"\n     1 valid identities found\n' "$FIXTURE_HASH" "$FIXTURE_NAME"; fi ;;
    find-certificate) echo "the certificate of $3" ;;
esac
STUB
cat > "$tools/openssl" <<'STUB'
#!/bin/bash
echo "subject= /CN=Fixture Person/OU=${FIXTURE_TEAM:-NOTEAM}/O=Fixture"
STUB
chmod +x "$tools/security" "$tools/openssl"
export SECURITY_CALLS="$root/security-calls" FIXTURE_HASH="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
unset SIGNING_IDENTITY SIGNING_TEAM FIXTURE_NAME FIXTURE_TEAM
choose() { # [--test]: prints the identity; what the script warned about goes to a file
    : > "$SECURITY_CALLS"
    PATH="$tools" "$BASH" "$here/signing-identity.sh" "$@" 2> "$root/identity-warnings"
}
asked() { [[ -s "$SECURITY_CALLS" ]]; }
warned() { [[ -s "$root/identity-warnings" ]]; }

# A test build is signed ad hoc without looking, also when a development identity is there.
[[ "$(choose --test)" == "-" ]] || failed "a test build is not signed ad hoc"
if asked; then failed "a test build asked the Keychain: $(head -1 "$SECURITY_CALLS")"; fi
if warned; then failed "a test build warned about the ad hoc signature it chose"; fi
export FIXTURE_NAME="Apple Development: Fixture Person (FIXTURE001)"
[[ "$(SIGNING_TEAM=FIXTURETEAM FIXTURE_TEAM=FIXTURETEAM choose --test)" == "-" ]] || failed "a test build used the development identity"
if asked; then failed "a test build asked the Keychain: $(head -1 "$SECURITY_CALLS")"; fi

# Any other build looks for the team's identity and is quiet when it finds one.
[[ "$(SIGNING_TEAM=FIXTURETEAM FIXTURE_TEAM=FIXTURETEAM choose)" == "$FIXTURE_HASH" ]] || failed "the team's identity was not chosen"
asked || failed "a build without --test did not look for an identity"
if warned; then failed "a build that found its identity warned: $(cat "$root/identity-warnings")"; fi
# Another team's identity is not used, and the build says that it signs ad hoc.
[[ "$(SIGNING_TEAM=FIXTURETEAM FIXTURE_TEAM=OTHERTEAM choose)" == "-" ]] || failed "another team's identity was chosen"
grep -q 'no Apple Development identity for team FIXTURETEAM; signing ad hoc' "$root/identity-warnings" \
    || failed "a build that found no identity did not say so"
unset FIXTURE_NAME
[[ "$(SIGNING_TEAM=FIXTURETEAM choose)" == "-" ]] || failed "an empty Keychain did not give an ad hoc signature"
warned || failed "a build that found no identity did not say so"

# SIGNING_IDENTITY is used as given, with no search and no warning: also "-" chosen on purpose.
for option in --test ""; do
    for given in "Fixture Identity" "-"; do
        [[ "$(SIGNING_IDENTITY="$given" choose $option)" == "$given" ]] || failed "SIGNING_IDENTITY=$given was not used ($option)"
        if asked; then failed "SIGNING_IDENTITY=$given still asked the Keychain ($option)"; fi
        if warned; then failed "SIGNING_IDENTITY=$given was warned about ($option): $(cat "$root/identity-warnings")"; fi
    done
done

# A mistyped option stops the build instead of starting a search.
if choose --tset > /dev/null; then failed "an unknown option was accepted"; fi
if asked; then failed "an unknown option asked the Keychain"; fi

# build-app.sh leaves the choice to that script and tells it about a test build.
grep -qE '^if \[\[ "\$\{1:-\}" == "--test" \]\]; then .*IDENTITY_OPTION="--test"' "$here/build-app.sh" \
    || failed "build-app.sh does not mark a test build for signing"
grep -qxF 'IDENTITY="$("$HERE/signing-identity.sh" $IDENTITY_OPTION)"' "$here/build-app.sh" \
    || failed "build-app.sh does not ask signing-identity.sh which identity to use"
if grep -nE 'SIGNING_IDENTITY:-|find-identity|signing ad hoc' "$here/build-app.sh"; then
    failed "build-app.sh chooses or warns about the identity itself"
fi
echo "Build cache, checkout, license, version stamp and signing identity checks passed"
