#!/usr/bin/env bash
# Builds the pinned llama.cpp llama-server for Apple silicon with Metal (shaders embedded,
# no OpenSSL/curl, no web page, static ggml). Prints the path of the built llama-server.
#
#   scripts/build-llama.sh [--clean]     --clean: ignore earlier builds (release builds do)
#
# An earlier build is reused only when its commit, build flags and compiler match and the
# program still has the digest recorded when it was built. A checkout with changes is refused.
#
#   SHADOWCODE_BUILD_ROOT  folder for the checkout and builds (default: a per-user cache)
#   LLAMA_SRC              use this checkout of the pinned commit
#   LLAMA_BUILD            build folder; empty, or one this script made
#
# Beside bin/ it leaves RECEIPT (what was built, with what) and licenses/ (the notices of the
# code compiled in).
set -euo pipefail
TAG="b13331"
COMMIT="9a576d6078994d9aa1af51e33daaa3bba677a5b2"
CLEAN=0
if [[ "${1:-}" == "--clean" ]]; then CLEAN=1; fi
BUILD_ROOT="${SHADOWCODE_BUILD_ROOT:-$HOME/Library/Caches/ShadowCode-Build}"
SRC="${LLAMA_SRC:-$BUILD_ROOT/llama.cpp-$TAG}"
# LLAMA_USE_PREBUILT_UI is on by default upstream: it would download a web page and compile it
# in. ShadowCode never serves that page.
FLAGS=(-DCMAKE_BUILD_TYPE=Release -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON
    -DGGML_BLAS=OFF -DLLAMA_CURL=OFF -DLLAMA_OPENSSL=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF
    -DLLAMA_BUILD_SERVER=ON -DLLAMA_BUILD_UI=OFF -DLLAMA_USE_PREBUILT_UI=OFF
    -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DCMAKE_OSX_ARCHITECTURES=arm64
    -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0)

if [[ ! -d "$SRC/.git" ]]; then
    mkdir -p "$(dirname "$SRC")"
    git clone --depth 1 --branch "$TAG" https://github.com/ggml-org/llama.cpp "$SRC" >&2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
fail() { echo "build-llama: $*" >&2; exit 1; }
inputs() { python3 -B "$HERE/build_inputs.py" "$SRC" "$COMMIT"; }
before="$(inputs)" || fail "Cannot verify the pinned checkout."
[[ "$before" == "$COMMIT "* && "${before#* }" =~ ^[0-9a-f]{64}$ ]] || fail "Incomplete source snapshot."

digest() {
    local value
    value="$(shasum -a 256)" || return 1
    value="${value%% *}"
    [[ "$value" =~ ^[0-9a-f]{64}$ ]] || return 1
    printf '%s\n' "$value"
}
compiler_info="$(xcrun clang --version)" || fail "Cannot read the compiler version."
COMPILER="${compiler_info%%$'\n'*}"
SDK="$(xcrun --sdk macosx --show-sdk-version)" || fail "Cannot read the SDK version."
# Name the SDK. Left out, the compiler may pick another installed one than the one recorded.
sdk_path="$(xcrun --sdk macosx --show-sdk-path)" || fail "Cannot locate the SDK."
FLAGS+=("-DCMAKE_OSX_SYSROOT=$sdk_path")
cmake_info="$(cmake --version)" || fail "Cannot read the CMake version."
cmake_version="${cmake_info%%$'\n'*}"
[[ -n "$COMPILER" && -n "$SDK" && -n "$sdk_path" && -n "$cmake_version" ]] || fail "Missing tool version."
KEY="$(printf '%s\n' "$COMMIT" "${FLAGS[@]}" "$COMPILER" "$SDK" "$cmake_version" | digest)" || fail "Cannot hash build settings."
OUT="${LLAMA_BUILD:-$BUILD_ROOT/llama-build/${KEY:0:16}}"
SERVER="$OUT/bin/llama-server"
RECEIPT="$OUT/RECEIPT"

receipt() {
    printf 'key=%s\ncommit=%s\nsha256=%s\ncompiler=%s\nsdk=%s\n' "$KEY" "$COMMIT" "$1" "$COMPILER" "$SDK"
}
reuse=0
if [[ $CLEAN -eq 0 && -x "$SERVER" && -f "$RECEIPT" ]]; then
    hash="$(digest < "$SERVER")" || fail "Cannot hash the cached server."
    recorded="$(cat "$RECEIPT")" || fail "Cannot read the cached receipt."
    expected="$(receipt "$hash")" || fail "Cannot format the expected receipt."
    if [[ "$recorded" == "$expected" ]]; then reuse=1; fi
fi
if [[ $reuse -eq 0 ]]; then
    # Never empty a folder this script did not make. The default one is named by the key.
    if [[ -n "${LLAMA_BUILD:-}" && -e "$OUT" && ! -e "$OUT/.shadowcode-llama-build" ]]; then
        contents="$(ls -A "$OUT")" || fail "Cannot inspect the output folder."
        [[ -z "$contents" ]] || fail "$OUT holds files this script did not make. Set LLAMA_BUILD to an empty folder."
    fi
    rm -rf "$OUT"
    mkdir -p "$OUT"
    touch "$OUT/.shadowcode-llama-build"
    cmake -S "$SRC" -B "$OUT" -G "Unix Makefiles" "${FLAGS[@]}" >&2
    cmake --build "$OUT" -j "$(sysctl -n hw.perflevel0.physicalcpu 2>/dev/null || echo 8)" --target llama-server >&2
    hash="$(digest < "$SERVER")" || fail "Cannot hash the built server."
fi
# Must link only system frameworks. A failed inspection is not an empty set of violations.
links="$(otool -L "$SERVER")" || fail "Cannot inspect server dependencies."
[[ "$links" == *$'\n'* ]] || fail "Missing server dependencies."
if grep -v -E '^[[:space:]]+/(System/Library|usr/lib)/' <<< "${links#*$'\n'}" >&2; then
    fail "llama-server links non-system libraries"
elif [[ $? != 1 ]]; then
    fail "Cannot filter server dependencies."
fi

# The notices of llama.cpp and of the code inside it that is compiled into llama-server. Files
# with no license file of their own carry the text in the source; that part is copied as it is.
NOTICES="$OUT/licenses"
rm -rf "$NOTICES"
mkdir -p "$NOTICES"
cp "$SRC/LICENSE" "$NOTICES/llama.cpp-LICENSE.txt"
cp "$SRC/licenses/LICENSE-jsonhpp" "$NOTICES/nlohmann-json-LICENSE.txt"
cp "$SRC/vendor/cpp-httplib/LICENSE" "$NOTICES/cpp-httplib-LICENSE.txt"
cp "$SRC/vendor/wuffs/LICENSE" "$NOTICES/Wuffs-LICENSE.txt"
cp "$SRC/vendor/hash/xxhash/LICENSE" "$NOTICES/xxHash-LICENSE.txt"
cp "$SRC/vendor/hash/rotate-bits/LICENSE.md" "$NOTICES/rotate-bits-LICENSE.txt"
sed -n '/This software is available as a choice of the following licenses/,$p' \
    "$SRC/vendor/miniaudio/miniaudio.h" > "$NOTICES/miniaudio-LICENSE.txt"
sed -n '1,/For more information, please refer to/p' \
    "$SRC/vendor/sheredom/subprocess.h" > "$NOTICES/subprocess.h-LICENSE.txt"
sed -n '/^\/\/ Copyright/,/^\/\/ SOFTWARE\./p' \
    "$SRC/ggml/src/ggml-cpu/llamafile/sgemm.cpp" > "$NOTICES/llamafile-sgemm-LICENSE.txt"
for notice in "$NOTICES"/*; do
    [[ -s "$notice" ]] || { echo "Empty license notice: ${notice##*/}" >&2; exit 1; }
done

# Only a verified build can supply a path or become eligible for the next cache lookup.
after="$(inputs)" || fail "Cannot recheck the pinned checkout."
[[ "$after" == "$before" ]] || fail "The llama.cpp checkout changed during the build."
if [[ $reuse -eq 0 ]]; then
    receipt "$hash" > "$RECEIPT.partial"
    mv "$RECEIPT.partial" "$RECEIPT"
else
    echo "Reusing the llama-server built from ${COMMIT:0:12}" >&2
fi
echo "$SERVER"
