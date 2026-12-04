#!/usr/bin/env bash
# Install or update ShadowCode on macOS from its GitHub release:
#
#   curl -fsSL https://raw.githubusercontent.com/ShadowfetchStudio/ShadowCode/main/scripts/install-macos.sh | bash
#
#   * Downloads ShadowCode_<version>_<arch>.dmg (x64 for Intel, aarch64 for
#     Apple silicon) and the release's ShadowCode_<version>_macos.sha256, and
#     refuses the image unless its SHA-256 matches.
#   * Copies ShadowCode.app into /Applications (or ~/Applications when
#     /Applications is not writable), replacing an earlier copy only after the
#     new one is complete. Settings and history live elsewhere
#     (~/Library/Application Support/ShadowCode) and are kept.
#   * Links the command-line tool as ~/.local/bin/shadowcode.
#   * The app is not notarized by Apple. Files fetched with curl are not
#     marked as downloaded, so macOS opens it without the "unidentified
#     developer" block; a .dmg downloaded in a browser needs System Settings ›
#     Privacy & Security › Open Anyway once instead.
#
# Environment: SHADOWCODE_VERSION (default: the latest release),
# SHADOWCODE_APP_DIR (default: /Applications).
set -euo pipefail
REPO="ShadowfetchStudio/ShadowCode"
fail() { printf 'ShadowCode installer: %s\n' "$*" >&2; exit 1; }
[[ "$(uname -s)" == Darwin ]] || fail "this installer is for macOS."

case "$(uname -m)" in
  x86_64) ARCH=x64 ;;
  arm64) ARCH=aarch64 ;;
  *) fail "unsupported processor $(uname -m)." ;;
esac
# A shell running under Rosetta reports x86_64 on Apple silicon.
if [[ "$ARCH" == x64 && "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]]; then
  ARCH=aarch64
fi

if ! /usr/bin/ruby --disable-gems -rfiddle -e 'Fiddle::Handle::DEFAULT["renamex_np"]' >/dev/null 2>&1; then
  fail "safe replacement requires the macOS system Ruby and exclusive rename support."
fi

fetch() { curl -fsSL --proto '=https' --tlsv1.2 --retry 3 "$@"; }
VERSION="${SHADOWCODE_VERSION:-}"
if [[ -z "$VERSION" ]]; then
  # The latest release's page redirects to its tag; no API token needed.
  LATEST="$(curl -fsSI --proto '=https' --tlsv1.2 "https://github.com/$REPO/releases/latest" \
    | awk 'tolower($1) == "location:" { print $2 }' | tr -d '\r')"
  VERSION="${LATEST##*/tag/v}"
fi
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "could not tell which version to install (got '$VERSION')."

DMG="ShadowCode_${VERSION}_${ARCH}.dmg"
SUMS="ShadowCode_${VERSION}_macos.sha256"
TAG="v$VERSION"
# ARM-only patches have an architecture-scoped tag. Older and coordinated
# versions use vVERSION. Only a missing release permits that fallback.
if [[ "$ARCH" == aarch64 && -n "${SHADOWCODE_VERSION:-}" ]]; then
  scoped_tag="macos-arm64-v$VERSION"
  status="$(curl --silent --show-error --head --output /dev/null --write-out '%{http_code}' \
    --proto '=https' --tlsv1.2 --retry 3 "https://github.com/$REPO/releases/tag/$scoped_tag")" || \
    fail "could not check the release tag for Apple silicon."
  case "$status" in
    200) TAG="$scoped_tag" ;;
    404) ;;
    *) fail "GitHub returned HTTP $status while checking the release tag for Apple silicon." ;;
  esac
fi
BASE="https://github.com/$REPO/releases/download/$TAG"
WORK="$(mktemp -d)"
MOUNT=""
STAGE=""
LOCK=""
CLI_STAGE=""
SWITCH_STARTED=0
NEW_APP_ID=""
NEW_CLI_ID=""
APP=""
CLI=""
# BSD mv -n checks the target separately and treats directories as containers.
# Darwin's RENAME_EXCL checks and moves in one filesystem operation.
rename_unused() {
  /usr/bin/ruby --disable-gems -rfiddle -e '
    move = Fiddle::Function.new(Fiddle::Handle::DEFAULT["renamex_np"],
      [Fiddle::TYPE_VOIDP, Fiddle::TYPE_VOIDP, Fiddle::TYPE_INT], Fiddle::TYPE_INT)
    exit if move.call(ARGV[0], ARGV[1], 4).zero?
    abort SystemCallError.new("Cannot move #{ARGV[0]} to #{ARGV[1]}", Fiddle.last_error).message
  ' "$1" "$2"
}
entry_exists() { [[ -e "$1" || -L "$1" ]]; }
same_entry() { entry_exists "$1" && [[ "$(stat -f '%d:%i' "$1")" = "$2" ]]; }

finish_slot() {
  local stage="$1" destination="$2" candidate="$3" previous="$4" candidate_id="$5" committed="$6"
  local retain=0
  [[ -n "$stage" ]] || return 0
  if [[ "$SWITCH_STARTED" = 1 && "$committed" = 0 ]]; then
    # Retract only the entry we published. A different entry may arrive
    # between stat and rename, so inspect the item we actually displaced.
    if ! entry_exists "$stage/$candidate" && same_entry "$destination" "$candidate_id"; then
      if rename_unused "$destination" "$stage/retracted"; then
        if ! same_entry "$stage/retracted" "$candidate_id"; then
          rename_unused "$stage/retracted" "$destination" || retain=1
        fi
      else
        retain=1
      fi
    fi
    if entry_exists "$stage/$previous"; then
      rename_unused "$stage/$previous" "$destination" || retain=1
    fi
  fi
  if [[ "$retain" = 1 ]]; then
    printf 'Recovery entries retained in %s\n' "$stage" >&2
  else
    rm -rf "$stage"
  fi
}

cleanup() {
  local committed=0
  # The exclusive final rename consumes the staged CLI link even if a
  # signal arrives before this shell can update a variable.
  if [[ "$SWITCH_STARTED" = 1 ]] && ! entry_exists "$CLI_STAGE/shadowcode" &&
     same_entry "$APP" "$NEW_APP_ID" && same_entry "$CLI" "$NEW_CLI_ID"; then
    committed=1
  fi
  finish_slot "$STAGE" "$APP" new.app previous.app "$NEW_APP_ID" "$committed"
  finish_slot "$CLI_STAGE" "$CLI" shadowcode previous "$NEW_CLI_ID" "$committed"
  if [[ -n "$LOCK" ]]; then rmdir "$LOCK" || true; fi
  if [[ -n "$MOUNT" ]]; then hdiutil detach -quiet "$MOUNT" 2>/dev/null || true; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

printf 'Downloading ShadowCode %s for %s...\n' "$VERSION" "$([[ $ARCH == x64 ]] && echo Intel || echo 'Apple silicon')"
fetch -o "$WORK/$SUMS" "$BASE/$SUMS" || fail "release $TAG has no macOS checksums ($SUMS)."
fetch -o "$WORK/$DMG" "$BASE/$DMG" || fail "release $TAG has no $DMG."
EXPECTED="$(awk -v name="$DMG" '$2 == name || $2 == "*" name { print $1 }' "$WORK/$SUMS")"
ACTUAL="$(shasum -a 256 "$WORK/$DMG" | awk '{ print $1 }')"
[[ "$EXPECTED" =~ ^[0-9a-f]{64}$ && "$EXPECTED" == "$ACTUAL" ]] || fail "$DMG does not match the release's checksum; nothing was installed."

MOUNT="$WORK/mount"
mkdir "$MOUNT"
hdiutil attach -quiet -nobrowse -readonly -noautoopen -mountpoint "$MOUNT" "$WORK/$DMG" || fail "could not open $DMG."
[[ -x "$MOUNT/ShadowCode.app/Contents/MacOS/shadowcode" ]] || fail "$DMG does not contain ShadowCode.app."

DEST="${SHADOWCODE_APP_DIR:-/Applications}"
if [[ ! -w "$DEST" ]]; then
  DEST="$HOME/Applications"
  mkdir -p "$DEST"
fi
APP="$DEST/ShadowCode.app"
mkdir "$DEST/.shadowcode-install.lock" 2>/dev/null || fail "check for an installation already in progress in $DEST."
LOCK="$DEST/.shadowcode-install.lock"
STAGE="$(mktemp -d "$DEST/.shadowcode-install.XXXXXXXX")"
ditto "$MOUNT/ShadowCode.app" "$STAGE/new.app"
[[ -x "$STAGE/new.app/Contents/MacOS/shadowcode" ]] || fail "the staged app is incomplete."
INFO="$STAGE/new.app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$INFO")" = com.shadowfetch.shadowcode &&
   "$(plutil -extract CFBundleExecutable raw "$INFO")" = shadowcode &&
   "$(plutil -extract CFBundleShortVersionString raw "$INFO")" = "$VERSION" ]] ||
  fail "the staged app does not match the requested ShadowCode release."
codesign --verify --deep --strict "$STAGE/new.app" || fail "the staged app failed macOS code-signature verification."
CLI_DIR="$HOME/.local/bin"
CLI="$CLI_DIR/shadowcode"
mkdir -p "$CLI_DIR"
CLI_ID=""
CLI_TARGET=""
if [[ -L "$CLI" ]]; then
  CLI_ID="$(stat -f '%d:%i' "$CLI")"
  CLI_TARGET="$(readlink "$CLI")"
  case "$CLI_TARGET" in
    */ShadowCode.app/Contents/MacOS/shadowcode) ;;
    *) fail "the CLI destination links to a different program: $CLI" ;;
  esac
elif [[ -e "$CLI" ]]; then
  fail "the CLI destination already contains a file or directory: $CLI"
fi
CLI_STAGE="$(mktemp -d "$CLI_DIR/.shadowcode-cli.XXXXXXXX")"
ln -s "$APP/Contents/MacOS/shadowcode" "$CLI_STAGE/shadowcode"
NEW_CLI_ID="$(stat -f '%d:%i' "$CLI_STAGE/shadowcode")"
NEW_APP_ID="$(stat -f '%d:%i' "$STAGE/new.app")"
APP_ID=""
if [[ -e "$APP" || -L "$APP" ]]; then
  APP_ID="$(stat -f '%d:%i' "$APP")"
  [[ -d "$APP" && ! -L "$APP" &&
     "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")" = com.shadowfetch.shadowcode &&
     "$(plutil -extract CFBundleExecutable raw "$APP/Contents/Info.plist")" = shadowcode ]] ||
    fail "the existing destination is not a ShadowCode app bundle: $APP"
  process_pattern="$(printf '%s' "$APP/Contents/MacOS/shadowcode" | sed 's/[][\\.^$*+?(){}|]/\\&/g')"
  if pgrep -f "^$process_pattern([[:space:]]|$)" >/dev/null; then
    fail "ShadowCode is running; quit it (ShadowCode › Quit) and run the installer again."
  else
    [[ "$?" = 1 ]] || fail "could not check whether ShadowCode is running; the existing installation was retained."
  fi
  # A CLI link or relative invocation can give the same binary a different
  # argv[0]. Check the executable file itself before moving its bundle.
  if lsof -nP -t -a -d txt "$APP/Contents/MacOS/shadowcode" > /dev/null 2>"$WORK/lsof.err"; then
    fail "the installed ShadowCode executable is in use; quit it and run the installer again."
  else
    [[ "$?" = 1 && ! -s "$WORK/lsof.err" ]] ||
      fail "could not confirm the installed executable is idle; the existing installation was retained."
  fi
fi
SWITCH_STARTED=1
if [[ -n "$APP_ID" ]]; then
  rename_unused "$APP" "$STAGE/previous.app" || fail "the original app moved during installation."
  same_entry "$STAGE/previous.app" "$APP_ID" ||
    fail "the app entry changed during installation; restoring it."
fi
rename_unused "$STAGE/new.app" "$APP" || fail "could not claim the app path: $APP"
# The presence of the staged link is also the rollback marker. Once rename
# succeeds, a signal cannot leave a published link pointing at a removed app.
if [[ -n "$CLI_ID" ]]; then
  rename_unused "$CLI" "$CLI_STAGE/previous" || fail "the original CLI entry moved during installation."
  [[ -L "$CLI_STAGE/previous" &&
     "$(stat -f '%d:%i' "$CLI_STAGE/previous")" = "$CLI_ID" &&
     "$(readlink "$CLI_STAGE/previous")" = "$CLI_TARGET" ]] ||
    fail "the CLI entry changed during installation; restoring it."
fi
rename_unused "$CLI_STAGE/shadowcode" "$CLI" || fail "could not claim the CLI path: $CLI"
same_entry "$APP" "$NEW_APP_ID" && same_entry "$CLI" "$NEW_CLI_ID" ||
  fail "an installation path changed before completion."
printf 'Installed ShadowCode %s in %s.\n' "$VERSION" "$APP"
case ":$PATH:" in
  *":$HOME/.local/bin:"*) printf 'The shadowcode command is ready in this terminal.\n' ;;
  *) printf 'For the shadowcode command, add ~/.local/bin to your PATH:\n  echo '\''export PATH="$HOME/.local/bin:$PATH"'\'' >> ~/.zprofile\n' ;;
esac
printf 'Open it from Applications, or run: open -a ShadowCode\n'
