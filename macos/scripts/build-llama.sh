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
actual="$(git -C "$SRC" rev-parse HEAD)"
[[ "$actual" == "$COMMIT" ]] || { echo "llama.cpp checkout is $actual, expected $COMMIT" >&2; exit 1; }
# Ignored files count too: a prebuilt web page in ui/ would be compiled in. Only build folders
# and Finder's .DS_Store are let through.
changes="$(GIT_OPTIONAL_LOCKS=0 git -C "$SRC" status --porcelain --untracked-files=all --ignored=matching \
    | grep -v -E '^!! (build[^/]*/|(.*/)?\.DS_Store)$' || true)"
[[ -z "$changes" ]] || { echo "The llama.cpp checkout has changes. Use a clean one:" >&2; echo "$changes" >&2; exit 1; }

digest() { shasum -a 256 | cut -d' ' -f1; }
COMPILER="$(xcrun clang --version | head -1)"
SDK="$(xcrun --sdk macosx --show-sdk-version)"
# Name the SDK. Left out, the compiler may pick another installed one than the one recorded.
FLAGS+=("-DCMAKE_OSX_SYSROOT=$(xcrun --sdk macosx --show-sdk-path)")
KEY="$(printf '%s\n' "$COMMIT" "${FLAGS[@]}" "$COMPILER" "$SDK" "$(cmake --version | head -1)" | digest)"
OUT="${LLAMA_BUILD:-$BUILD_ROOT/llama-build/${KEY:0:16}}"
SERVER="$OUT/bin/llama-server"
RECEIPT="$OUT/RECEIPT"

recorded() { sed -n "s/^$1=//p" "$RECEIPT" 2>/dev/null; }
if [[ $CLEAN -eq 0 && -x "$SERVER" && "$(recorded key)" == "$KEY" && "$(recorded sha256)" == "$(digest < "$SERVER")" ]]; then
    echo "Reusing the llama-server built from ${COMMIT:0:12}" >&2
else
    # Never empty a folder this script did not make. The default one is named by the key.
    if [[ -n "${LLAMA_BUILD:-}" && -e "$OUT" && ! -e "$OUT/.shadowcode-llama-build" && -n "$(ls -A "$OUT")" ]]; then
        echo "$OUT holds files this script did not make. Set LLAMA_BUILD to an empty folder." >&2; exit 1
    fi
    rm -rf "$OUT"
    mkdir -p "$OUT"
    touch "$OUT/.shadowcode-llama-build"
    cmake -S "$SRC" -B "$OUT" -G "Unix Makefiles" "${FLAGS[@]}" >&2
    cmake --build "$OUT" -j "$(sysctl -n hw.perflevel0.physicalcpu 2>/dev/null || echo 8)" --target llama-server >&2
    printf 'key=%s\ncommit=%s\nsha256=%s\ncompiler=%s\nsdk=%s\n' \
        "$KEY" "$COMMIT" "$(digest < "$SERVER")" "$COMPILER" "$SDK" > "$RECEIPT.partial"
    mv "$RECEIPT.partial" "$RECEIPT"
fi
# Must link only system frameworks.
if otool -L "$SERVER" | tail -n +2 | grep -v -E '^\s+/(System/Library|usr/lib)/' ; then
    echo "llama-server links non-system libraries" >&2; exit 1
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
echo "$SERVER"
