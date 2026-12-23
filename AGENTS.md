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
- `macos/scripts/shipped-style-tests.sh [--filter REGEX] [--skip-build]` — must pass too. It
  runs the app's tests in the control style customers get. `swift test` runs in a program
  with a newer SDK stamp than the app (`macos/scripts/stamp.sh`): another window colour, other
  fills and other accessibility elements, so a test can pass there and fail in the app.
  `macos/scripts/shots.sh FOLDER` draws the interfaces the same way.
- `macos/scripts/build-app.sh [--test]` — Release bundle, signed, verified. Output goes to
  `$SHADOWCODE_BUILD_ROOT` (default `~/Library/Caches/ShadowCode-Build`),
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
- Other machines (popos, omarchy, imac, windows): ShadowCode was erased from them on
  2026-12-15; every recovered commit is bundled in `output/backups/shadowcode-recovered/`.
  Don't reinstall or copy anything there.
- The remote is github.com/ShadowfetchStudio/ShadowCode (public). Agents commit locally in
  focused commits ending with the session's co-author line; only the coordinating session
  pushes, after verifying a milestone. No tags or releases without the owner.
- Test values must not look like real tokens (`node scripts/check-secrets.mjs` runs in CI).
- GitHub Actions: only `Checks` (ci.yml) runs. The 2.x Linux/Windows/macOS-Tauri build and
  release workflows were disabled on 2026-12-15 at the owner's request (files kept;
  re-enable with `gh workflow enable <file>`).
- Verify before claiming: never report a test as passed unless you ran it; no placeholder
  UI or fake functionality.
- Official Hermes/OpenClaw art: unmodified, licenses kept (`macos/THIRD_PARTY_NOTICES.md`).

## ShadowCode Product Excellence Score

For product reviews and substantial workflow changes, use the [100-point scorecard](.ai-learning/PRODUCT_EXCELLENCE.md). Preserve prior reviews. Record a baseline and repeat the five jobs for first-time and returning users. Cite evidence for each judgment. Keep untested areas pending and never rescale a partial score. Feature count earns zero. Serious security or data-loss issues block release at any score.
