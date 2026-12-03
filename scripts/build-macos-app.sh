#!/usr/bin/env bash
# Build ShadowCode.app and ShadowCode_<version>_<arch>.dmg on macOS.
#
#   * The pinned llama.cpp runtime (Metal + CPU) is built first when
#     packaging/llama.cpp/bin does not already hold a macOS build of the pinned
#     commit (scripts/build-llama.cpp.sh --no-user-install), then bundled into
#     ShadowCode.app/Contents/Resources/llama.cpp.
#   * The app is signed ad hoc ("-"): it runs on this Mac and on Apple
#     silicon, but Gatekeeper asks before the first launch of a downloaded
#     copy until the app is signed with a Developer ID and notarized.
#   * Needs Xcode (or the Command Line Tools plus Xcode's metal compiler for
#     the runtime), Rust 1.95.0, Node 22 and cmake.
#
# Outputs (in $CARGO_TARGET_DIR or target/): release/bundle/macos/ShadowCode.app
# and release/bundle/dmg/ShadowCode_<version>_<arch>.dmg.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ "$(uname -s)" == Darwin ]] || { echo "Build the macOS app on macOS." >&2; exit 1; }
HOST_ARCH="$(uname -m)"
# A shell under Rosetta reports x86_64 on Apple silicon; still build arm64.
if [[ "$HOST_ARCH" == x86_64 && "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]]; then
  echo "This shell is running under Rosetta. Building the native Apple silicon (arm64) app." >&2
  HOST_ARCH=arm64
  export CARGO_BUILD_TARGET="${CARGO_BUILD_TARGET:-aarch64-apple-darwin}"
fi
printf 'Building ShadowCode.app for %s (%s)\n' \
  "$([[ "$HOST_ARCH" == arm64 ]] && echo 'Apple silicon' || echo Intel)" "$HOST_ARCH"
RUNTIME="$ROOT/packaging/llama.cpp/bin"
field() { [[ -f "$1" ]] && awk -F= -v key="$2" '$1 == key { print substr($0, length(key) + 2); exit }' "$1"; }
PINNED="$(field "$ROOT/tools/llama.cpp.pin" commit)"
if [[ ! -x "$RUNTIME/llama-server" || ! -f "$RUNTIME/default.metallib" \
      || "$(field "$RUNTIME/COMMIT" commit || true)" != "$PINNED" ]]; then
  bash "$ROOT/scripts/build-llama.cpp.sh" --no-user-install
fi
if [[ ! -x "$ROOT/ui/node_modules/.bin/tauri" ]]; then
  npm --prefix "$ROOT/ui" ci
fi
# CI=true keeps the DMG step from scripting Finder (which needs a desktop
# session and Automation permission); the image is the same.
cd "$ROOT"
bash "$ROOT/scripts/build-desktop-notices.sh"
# The compiler loads proc macros as host dylibs. Stripping their symbols can
# leave an unaligned LINKEDIT string pool that dyld on macOS 27 rejects.
# Shipped binaries retain the workspace's optimized, stripped release profile.
export CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP="${CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP:-none}"
BUNDLES="${SHADOWCODE_MACOS_BUNDLES:-app,dmg}"
CI=true "$ROOT/ui/node_modules/.bin/tauri" build --bundles "$BUNDLES" \
  --config "$ROOT/packaging/macos/bundle-runtime.conf.json" -- --locked
TARGET="${CARGO_TARGET_DIR:-$ROOT/target}"
TARGET_RELEASE="$TARGET/${CARGO_BUILD_TARGET:+$CARGO_BUILD_TARGET/}release"
APP="$TARGET_RELEASE/bundle/macos/ShadowCode.app"
[[ -x "$APP/Contents/MacOS/shadowcode" && -x "$APP/Contents/Resources/llama.cpp/llama-server" ]] \
  || { echo "The bundle is missing the app or its runtime: $APP" >&2; exit 1; }
codesign --verify --deep --strict "$APP"
printf 'Built %s\n' "$APP"
if [[ ",$BUNDLES," == *,dmg,* ]]; then
  ls "$TARGET_RELEASE"/bundle/dmg/*.dmg
fi
