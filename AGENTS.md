# ShadowCode: rules for coding agents

Workspace rules first: `/Volumes/NVME1TB/AI-Workspace/AGENTS.md` (stay in the workspace,
no secrets in git, no push/publish/deploy/delete outside `scratch/` without the owner).

## What lives here
- `macos/`: ShadowCode 3.0 for Mac (Swift package: `ShadowCodeKit`, `ShadowCodeApp`,
  `ShadowCode` app, `shadowcode-watchdog`, `ShadowCodeArtwork` dev tool). Active work.
- `native/`, `src-tauri/`, `ui/`: the 2.x Rust engine and Tauri/React app (Linux/Windows;
  deprecated on macOS). Don't change them for Mac work.
- `docs/rebuild/`: the owner's directive and blueprint (product spec).
- `docs/ui-kit/`: the owner's UI kit (interface authority; migration is its own milestone).
- `.ai-learning/`: project memory. Read `SESSION_HANDOFF.md`, `KNOWN_ISSUES.md` and
  `DESIGN_DECISIONS.md` before starting; update them when you learn or decide something.

## Build and test (Mac)
- `cd macos && swift test` — must pass; strict Swift 6, warnings are errors.
- `macos/scripts/build-app.sh [--test]` — Release bundle, signed, verified. Output goes to
  `$SHADOWCODE_BUILD_ROOT` (default `/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build`),
  never inside the repository.
- `macos/scripts/install.sh [--test] [--skip-build] [--force]` with `INSTALL_DIR`.
  Never install into /Applications or touch the Dock unless the owner asks.
- Rust (2.x): `CARGO_TARGET_DIR` outside the repo; `cargo test -p shadowcode-core`.

## Rules
- Anything you launch uses the `.test` build (`--test`, bundle id
  `com.shadowfetch.shadowcode.test`), a temporary HOME and `SHADOWCODE_HOME` in scratch.
  Never run against the owner's real data, Keychain or agent accounts; don't call paid APIs.
- Never read or write `~/.hermes`, `~/.t3/userdata`, or the owner's "Hermes Agents" folders.
- Model files in `/Volumes/NVME1TB/AI-Workspace/models/` are read-only: reference them,
  never move, rewrite or copy them into a test HOME.
- Other machines (popos, omarchy, imac, windows): read-only.
- No remote, push, tag or release. Commit locally in focused commits ending with the
  co-author line the session gives you.
- Verify before claiming: never report a test as passed unless you ran it; no placeholder
  UI or fake functionality.
- Official Hermes/OpenClaw art: unmodified, licenses kept (`macos/THIRD_PARTY_NOTICES.md`).
