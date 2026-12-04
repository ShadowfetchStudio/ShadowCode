#!/usr/bin/env bash
# Exercise the real installer with a temporary application directory.
set -euo pipefail
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
export SHADOWCODE_APP_DIR="$root/Applications" HOME="$root/home" SHADOWCODE_VERSION=1.0.0
mkdir -p "$root/bin" "$SHADOWCODE_APP_DIR/ShadowCode.app" "$HOME"
export PATH="$root/bin:$PATH"
printf old > "$SHADOWCODE_APP_DIR/ShadowCode.app/generation"
old_info="$SHADOWCODE_APP_DIR/ShadowCode.app/Contents/Info.plist"
mkdir -p "$(dirname "$old_info")"
plutil -create xml1 "$old_info"
plutil -insert CFBundleIdentifier -string com.shadowfetch.shadowcode "$old_info"
plutil -insert CFBundleExecutable -string shadowcode "$old_info"
for suffix in new previous; do printf keep > "$SHADOWCODE_APP_DIR/ShadowCode.app.$suffix"; done
cat > "$root/bin/curl" <<'MOCK'
#!/bin/bash
if [[ -n "${TEST_FETCH_MARKER:-}" ]]; then touch "$TEST_FETCH_MARKER"; fi
if [[ " $* " == *" --write-out "* ]]; then
  printf '%s' "${TEST_SCOPED_TAG_STATUS:-404}"
  exit 0
fi
if [[ -n "${TEST_DOWNLOAD_URLS:-}" ]]; then printf '%s\n' "${!#}" >> "$TEST_DOWNLOAD_URLS"; fi
while [[ "$1" != -o ]]; do shift; done
case "$2" in
  *.sha256) for arch in aarch64 x64; do
    printf '%s  ShadowCode_1.0.0_%s.dmg\n' "$(printf image | shasum -a 256 | awk '{print $1}')" "$arch"
  done > "$2";;
  *.dmg) printf image > "$2";;
esac
MOCK
cat > "$root/bin/hdiutil" <<'MOCK'
#!/bin/bash
[[ "$1" = attach ]] || exit 0
while [[ "$1" != -mountpoint ]]; do shift; done
mkdir -p "$2/ShadowCode.app/Contents/MacOS"
app="$2/ShadowCode.app"
cp /usr/bin/true "$app/Contents/MacOS/shadowcode"
plutil -create xml1 "$app/Contents/Info.plist"
plutil -insert CFBundleIdentifier -string com.shadowfetch.shadowcode "$app/Contents/Info.plist"
plutil -insert CFBundlePackageType -string APPL "$app/Contents/Info.plist"
plutil -insert CFBundleExecutable -string shadowcode "$app/Contents/Info.plist"
plutil -insert CFBundleShortVersionString -string "${TEST_BUNDLE_VERSION:-1.0.0}" "$app/Contents/Info.plist"
codesign --force -s - "$app" || exit 1
if [[ "${TEST_DAMAGED_SIGNATURE:-}" = 1 ]]; then
  printf changed >> "$app/Contents/MacOS/shadowcode"
fi
MOCK
cat > "$root/bin/pgrep" <<'MOCK'
#!/bin/bash
exit "${TEST_PGREP_STATUS:-1}"
MOCK
cat > "$root/bin/lsof" <<'MOCK'
#!/bin/bash
if [[ "${TEST_LSOF_ERROR:-}" = 1 ]]; then echo 'Unable to enumerate processes' >&2; fi
exit "${TEST_LSOF_STATUS:-1}"
MOCK
cat > "$root/bin/ruby" <<'MOCK'
#!/bin/bash
if [[ "${TEST_NO_RENAME:-}" = 1 && "$#" = 4 ]]; then exit 1; fi
source_path="$5"
destination="$6"
if [[ "${TEST_FINAL_MOVE_FAIL:-}" = 1 && "$source_path" = */new.app ]]; then exit 42; fi
if [[ "${TEST_ROLLBACK_MOVE_FAIL:-}" = 1 && "$source_path" = */previous.app ]]; then exit 44; fi
if [[ "$source_path" = */new.app && "${TEST_NEW_APP_CLAIM:-}" = 1 ]]; then
  mkdir "$destination"
  printf 'new directory' > "$destination/concurrent"
fi
if [[ "$destination" = */previous.app && "${TEST_REPLACE_OLD_APP:-}" = 1 ]]; then
  mv "$source_path" "$SHADOWCODE_APP_DIR/original"
  mkdir "$source_path"
  printf 'replacement directory' > "$source_path/concurrent"
fi
if [[ "$destination" = */retracted && "$source_path" = */ShadowCode.app && "${TEST_REPLACE_DURING_RETRACTION:-}" = 1 ]]; then
  mv "$source_path" "$SHADOWCODE_APP_DIR/moved-candidate"
  mkdir "$source_path"
  printf 'third party' > "$source_path/concurrent"
fi
case "$destination" in
  */.shadowcode-cli.*/previous)
    case "${TEST_REPLACE_ORIGINAL:-}" in
      file) printf 'created by another program' > "$source_path.other"; mv -f "$source_path.other" "$source_path";;
      link) ln -s "$(readlink "$source_path")" "$source_path.other"; mv -f "$source_path.other" "$source_path";;
    esac
    if [[ -n "${TEST_REPLACE_ORIGINAL:-}" ]]; then stat -f '%d:%i' "$source_path" > "$HOME/concurrent-id"; fi
    /usr/bin/ruby "$@" || exit 1
    if [[ "${TEST_SECOND_CLAIM:-}" = 1 ]]; then printf 'another entry' > "$source_path"; fi
    if [[ "${TEST_INTERRUPT_AFTER_DISPLACE:-}" = 1 ]]; then kill -TERM "$PPID"; fi
    exit 0;;
  */.local/bin/shadowcode)
    if [[ "$source_path" = */previous ]]; then exec /usr/bin/ruby "$@"; fi
    if [[ "${TEST_CLI_MOVE_FAIL:-}" = 1 ]]; then exit 43; fi
    if [[ "${TEST_CLI_DIRECTORY_RACE:-}" = 1 ]]; then mkdir "$destination" || exit 1; fi
    if [[ "${TEST_CLI_REGULAR_RACE:-}" = 1 ]]; then printf 'concurrent file' > "$destination"; fi
    if [[ "${TEST_INTERRUPT_AFTER_LINK:-}" = 1 ]]; then
      /usr/bin/ruby "$@" || exit 1
      kill -TERM "$PPID"
      exit 0
    fi;;
esac
exec /usr/bin/ruby "$@"
MOCK
chmod +x "$root/bin/"*
# Inject failures around the unmodified installer’s absolute system-Ruby call.
# Dropping BASH_ENV inside the child makes the wrapper’s next call reach Ruby.
export SHADOWCODE_TEST_RUBY="$root/bin/ruby" BASH_ENV="$root/installer-fixture.env"
cat > "$BASH_ENV" <<'MOCK'
function /usr/bin/ruby { (unset BASH_ENV; exec "$SHADOWCODE_TEST_RUBY" "$@"); }
MOCK
if TEST_NO_RENAME=1 TEST_FETCH_MARKER="$root/fetched" bash scripts/install-macos.sh > "$root/preflight.log" 2>&1; then exit 1; fi
grep -F 'safe replacement requires the macOS system Ruby' "$root/preflight.log"
[[ ! -e "$root/fetched" && ! -e "$HOME/.local" && "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]

# A scoped ARM release downloads both files from exactly that tag. A missing
# scoped tag uses coordinated assets, but an indeterminate response stops.
if [[ "$(uname -m)" == arm64 || "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]]; then
  for tag_status in 200 404 503; do
    urls="$root/downloads-$tag_status"
    if TEST_SCOPED_TAG_STATUS="$tag_status" TEST_DOWNLOAD_URLS="$urls" TEST_PGREP_STATUS=0 bash scripts/install-macos.sh > "$root/tag-$tag_status.log" 2>&1; then exit 1; fi
    if [[ "$tag_status" == 503 ]]; then
      [[ ! -e "$urls" ]]
      grep -F 'GitHub returned HTTP 503' "$root/tag-$tag_status.log"
    else
      tag=v1.0.0
      if [[ "$tag_status" == 200 ]]; then tag=macos-arm64-v1.0.0; fi
      base="https://github.com/ShadowfetchStudio/ShadowCode/releases/download/$tag"
      printf '%s\n' "$base/ShadowCode_1.0.0_macos.sha256" "$base/ShadowCode_1.0.0_aarch64.dmg" > "$root/expected-urls"
      cmp "$root/expected-urls" "$urls"
    fi
  done
fi

for status in 0 2 3; do
  if TEST_PGREP_STATUS="$status" bash scripts/install-macos.sh; then exit 1; fi
  [[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
done
if TEST_LSOF_STATUS=0 bash scripts/install-macos.sh; then exit 1; fi
if TEST_LSOF_ERROR=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
plutil -replace CFBundleIdentifier -string org.example.other "$old_info"
if bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
plutil -replace CFBundleIdentifier -string com.shadowfetch.shadowcode "$old_info"
if TEST_REPLACE_OLD_APP=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/concurrent")" = 'replacement directory' ]]
rm "$SHADOWCODE_APP_DIR/ShadowCode.app/concurrent"
rmdir "$SHADOWCODE_APP_DIR/ShadowCode.app"
if TEST_NEW_APP_CLAIM=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/concurrent")" = 'new directory' ]]
rm "$SHADOWCODE_APP_DIR/ShadowCode.app/concurrent"
rmdir "$SHADOWCODE_APP_DIR/ShadowCode.app"
mv "$SHADOWCODE_APP_DIR/original" "$SHADOWCODE_APP_DIR/ShadowCode.app"
if TEST_CLI_MOVE_FAIL=1 TEST_REPLACE_DURING_RETRACTION=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/concurrent")" = 'third party' ]]
retained=( "$SHADOWCODE_APP_DIR"/.shadowcode-install.*/previous.app )
[[ "${#retained[@]}" = 1 && "$(cat "${retained[0]}/generation")" = old ]]
rm "$SHADOWCODE_APP_DIR/ShadowCode.app/concurrent"
rmdir "$SHADOWCODE_APP_DIR/ShadowCode.app"
mv "${retained[0]}" "$SHADOWCODE_APP_DIR/ShadowCode.app"
if TEST_FINAL_MOVE_FAIL=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
if TEST_FINAL_MOVE_FAIL=1 TEST_ROLLBACK_MOVE_FAIL=1 bash scripts/install-macos.sh; then exit 1; fi
retained=( "$SHADOWCODE_APP_DIR"/.shadowcode-install.*/previous.app )
[[ "${#retained[@]}" = 1 && "$(cat "${retained[0]}/generation")" = old ]]
mv "${retained[0]}" "$SHADOWCODE_APP_DIR/ShadowCode.app"
if TEST_BUNDLE_VERSION=0.9.0 bash scripts/install-macos.sh; then exit 1; fi
if TEST_DAMAGED_SIGNATURE=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
mkdir -p "$HOME/.local/bin/shadowcode"
if bash scripts/install-macos.sh; then echo 'Installer accepted a directory at the CLI destination' >&2; exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
[[ -z "$(ls -A "$HOME/.local/bin/shadowcode")" ]]
rmdir "$HOME/.local/bin/shadowcode"
printf keep > "$HOME/.local/bin/shadowcode"
if bash scripts/install-macos.sh; then echo 'Installer replaced an unrelated executable' >&2; exit 1; fi
[[ "$(cat "$HOME/.local/bin/shadowcode")" = keep ]]
rm "$HOME/.local/bin/shadowcode"
if TEST_CLI_DIRECTORY_RACE=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old && -z "$(ls -A "$HOME/.local/bin/shadowcode")" ]]
rmdir "$HOME/.local/bin/shadowcode"
if TEST_CLI_REGULAR_RACE=1 bash scripts/install-macos.sh; then exit 1; fi
[[ ! -L "$HOME/.local/bin/shadowcode" && "$(cat "$HOME/.local/bin/shadowcode")" = 'concurrent file' ]]
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
rm "$HOME/.local/bin/shadowcode"
ln -s old-target "$HOME/.local/bin/shadowcode"
if bash scripts/install-macos.sh; then exit 1; fi
[[ "$(readlink "$HOME/.local/bin/shadowcode")" = old-target ]]
rm "$HOME/.local/bin/shadowcode"
prior_cli_target="$root/old/ShadowCode.app/Contents/MacOS/shadowcode"
cli="$HOME/.local/bin/shadowcode"
for replacement in file link; do
  ln -s "$prior_cli_target" "$cli"
  if TEST_REPLACE_ORIGINAL="$replacement" bash scripts/install-macos.sh; then exit 1; fi
  [[ "$(stat -f '%d:%i' "$cli")" = "$(cat "$HOME/concurrent-id")" ]]
  if [[ "$replacement" = file ]]; then
    [[ ! -L "$cli" && "$(cat "$cli")" = 'created by another program' ]]
  else
    [[ "$(readlink "$cli")" = "$prior_cli_target" ]]
  fi
  [[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
  rm "$cli"
done
ln -s "$prior_cli_target" "$cli"
if TEST_REPLACE_ORIGINAL=file TEST_SECOND_CLAIM=1 bash scripts/install-macos.sh; then exit 1; fi
retained_cli=( "$HOME"/.local/bin/.shadowcode-cli.*/previous )
[[ "${#retained_cli[@]}" = 1 && "$(stat -f '%d:%i' "${retained_cli[0]}")" = "$(cat "$HOME/concurrent-id")" ]]
[[ "$(cat "${retained_cli[0]}")" = 'created by another program' && "$(cat "$cli")" = 'another entry' ]]
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
rm "$cli"
ln -s "$prior_cli_target" "$cli"
previous_id="$(stat -f '%d:%i' "$cli")"
if TEST_INTERRUPT_AFTER_DISPLACE=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(readlink "$cli")" = "$prior_cli_target" && "$(stat -f '%d:%i' "$cli")" = "$previous_id" ]]
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
if TEST_CLI_MOVE_FAIL=1 bash scripts/install-macos.sh; then exit 1; fi
[[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app/generation")" = old ]]
[[ "$(readlink "$HOME/.local/bin/shadowcode")" = "$prior_cli_target" ]]
mv "$SHADOWCODE_APP_DIR/ShadowCode.app" "$root/prior-app"
if TEST_CLI_MOVE_FAIL=1 bash scripts/install-macos.sh; then exit 1; fi
[[ ! -e "$SHADOWCODE_APP_DIR/ShadowCode.app" && ! -L "$SHADOWCODE_APP_DIR/ShadowCode.app" ]]
[[ "$(readlink "$HOME/.local/bin/shadowcode")" = "$prior_cli_target" ]]
if TEST_INTERRUPT_AFTER_LINK=1 bash scripts/install-macos.sh; then exit 1; fi
[[ -x "$HOME/.local/bin/shadowcode" && -x "$SHADOWCODE_APP_DIR/ShadowCode.app/Contents/MacOS/shadowcode" ]]
mv "$SHADOWCODE_APP_DIR/ShadowCode.app" "$root/interrupted-install"
mv "$root/prior-app" "$SHADOWCODE_APP_DIR/ShadowCode.app"
bash scripts/install-macos.sh
[[ -x "$HOME/.local/bin/shadowcode" && ! -e "$SHADOWCODE_APP_DIR/.shadowcode-install.lock" ]]
for suffix in new previous; do [[ "$(cat "$SHADOWCODE_APP_DIR/ShadowCode.app.$suffix")" = keep ]]; done

