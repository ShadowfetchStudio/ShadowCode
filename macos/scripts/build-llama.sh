#!/usr/bin/env bash
# Builds the pinned llama.cpp llama-server for Apple silicon with Metal (shaders embedded,
# no OpenSSL/curl, static ggml) into $LLAMA_BUILD (default: the scratch build folder).
# Prints the path of the built llama-server.
set -euo pipefail
TAG="b13331"
COMMIT="9a576d6078994d9aa1af51e33daaa3bba677a5b2"
BUILD_ROOT="${SHADOWCODE_BUILD_ROOT:-/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build}"
SRC="${LLAMA_SRC:-$BUILD_ROOT/llama.cpp-$TAG}"
OUT="${LLAMA_BUILD:-$SRC/build-rel}"
if [[ ! -d "$SRC/.git" ]]; then
    git clone --depth 1 --branch "$TAG" https://github.com/ggml-org/llama.cpp "$SRC" >&2
fi
actual="$(git -C "$SRC" rev-parse HEAD)"
[[ "$actual" == "$COMMIT" ]] || { echo "llama.cpp checkout is $actual, expected $COMMIT" >&2; exit 1; }
if [[ ! -x "$OUT/bin/llama-server" ]]; then
    cmake -S "$SRC" -B "$OUT" -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON \
        -DGGML_BLAS=OFF -DLLAMA_CURL=OFF -DLLAMA_OPENSSL=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
        -DLLAMA_BUILD_SERVER=ON -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DCMAKE_OSX_ARCHITECTURES=arm64 \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 >&2
    cmake --build "$OUT" -j "$(sysctl -n hw.perflevel0.physicalcpu 2>/dev/null || echo 8)" --target llama-server >&2
fi
# Must link only system frameworks.
if otool -L "$OUT/bin/llama-server" | tail -n +2 | grep -v -E '^\s+/(System/Library|usr/lib)/' ; then
    echo "llama-server links non-system libraries" >&2; exit 1
fi
echo "$OUT/bin/llama-server"
