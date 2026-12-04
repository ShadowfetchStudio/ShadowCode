# ShadowCode 2.10.0 — Apple Silicon Computer-Use Release Cycle

## Scope & Standing Defaults

- **Repository:** `ShadowfetchStudio/ShadowCode` (`main` baseline `f44440e2`, `2.9.1`).
- **Release Target:** macOS Apple Silicon (`aarch64-apple-darwin`) packaged bundle and DMG (`macos-arm64-v2.10.0`). Cross-platform source compatibility preserved without publishing Intel, Windows, or Linux artifacts for this maintenance cycle.
- **Installed Baseline:** `/Applications/ShadowCode.app` `2.9.1` (executable SHA-256 `f0bd4b5134db8feed7aec8f5c19736340db6995049c2e111078a527366a79af2`).

## Key Upgrades in 2.10.0

1. **Window-Relative Quartz Mouse Actions (`click`, `drag`, targeted `scroll`):**
   - Added `click` (left/right, single/double click, optional `command`/`shift`/`option`/`control` modifiers), `drag` (`x, y -> to_x, to_y`), and optional `(x, y)` targeting on `scroll` in `native/core/src/tools/bot_app.rs` and `native/core/src/tools/bot_app.js`.
   - Every coordinate is validated in Rust (`0..=16384`) and strictly bounded against the verified target window's live `bounds` (`0 <= x < width`, `0 <= y < height`) before converting to display coordinates (`target.x + x`, `target.y + y`) and posting via Quartz `CGEventPostToPid`.
2. **Multi-Character Unicode Typing (`type_text`):**
   - Added `type_text` (1–500 Unicode scalars, supporting `\n` and `\t`, rejecting control characters) via Quartz `CGEventKeyboardSetUnicodeString` and Return/Tab physical keycodes.
   - Enforces `checkFocusedField(true)` so password fields (`AXSecureTextField`) and protected ancestors (`AXContainsProtectedContent`) are strictly refused before posting.
3. **Native macOS Menu Bar Invocation (`menu_action`):**
   - Added `menu_action` (`menu_path`: 2–4 item path, e.g. `["File", "Save"]` or `["File", "Export", "PDF"]`) via System Events `menuBars[0]` after focus verification, refusing disabled or protected menu items.
4. **Richer `inspect` Geometry & Safe Control State:**
   - Apple Silicon `inspect` now includes window `bounds`, window-relative control `bounds` (`{x, y, width, height}`), and safe boolean `checked` state for `AXCheckBox`/`AXRadioButton` while never reading `AXTextField`/`AXTextArea` `AXValue` and preserving the 56,000-byte payload budget.
5. **Approval Cards & Computer Panel Polish:**
   - Added plain-language approval assessments (`Risk::ControlsApp`, `Undo::No`) and permission prompts for `click`, `drag`, `type_text`, and `menu_action` in `native/core/src/approvals/assess.rs` and `native/core/src/permissions.rs`.
   - Upgraded `ui/src/components/BotComputer.tsx` and `ui/src/components/BotsWorkspace.css` to surface live Apple Silicon capability readiness badges (`Click & drag`, `Type & shortcuts`, `Menu bar`, `Window vision`) inside the Mac access card.

## Component Coverage Matrix

| Component / Workflow | Reviewed | Tested | Status | Evidence |
|---|---|---|---|---|
| `bot_app.rs` schema & validation | Yes | Yes | Verified | `cargo test -p shadowcode-core --locked --lib bot_app` |
| `bot_app.js` Quartz mouse, text, menu & `inspect` bounds | Yes | Yes | Verified | `node scripts/test-bot-app-accessibility.mjs` (15/15 incl. live arm64 Quartz) |
| `bot_app_capture.rs` & `window_frame.rs` | Yes | Yes | Verified | Existing CoreGraphics window ID + local vision frame delivery preserved |
| `permissions.rs` & `approvals/assess.rs` | Yes | Yes | Verified | `cargo test -p shadowcode-core --locked --lib bot_approval_cards` |
| `BotComputer.tsx` & `BotsWorkspace.css` | Yes | Yes | Verified | `npm --prefix ui run typecheck && npm --prefix ui test && npm --prefix ui run build` |
| Secret & hygiene gate | Yes | Yes | Verified | `node scripts/check-secrets.mjs` |
| Local Apple Silicon build, backup, install & launch | Yes | Yes | Verified | `ShadowCode 2.10.0` (`arm64`), `codesign --verify --deep --strict` PASS, installed at `/Applications/ShadowCode.app`, running PID verified |
| GitHub Apple Silicon release (`macos-arm64-v2.10.0`) | Yes | Yes | Verified | Published DMG + SHA-256 checksum (`hdiutil verify` VALID) |

## Verification & Release Receipt

| Field | Value |
|---|---|
| Merged PR | `ShadowfetchStudio/ShadowCode#33` (`a7765e73`) |
| GitHub release tag | `macos-arm64-v2.10.0` |
| Release URL | https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/macos-arm64-v2.10.0 |
| Installed binary | `/Applications/ShadowCode.app/Contents/MacOS/shadowcode` (`ShadowCode 2.10.0`, `arm64`) |
| Executable SHA-256 | `d76e1e3a386d1fa62040e10534cbc4357eb3ffa3cfb29d8df0e02bad8f4e8420` |
| DMG asset | `ShadowCode_2.10.0_aarch64.dmg` (45 MiB) |
| DMG SHA-256 | `650160b66f95446f0480f2b3adc4aca935525338b8b674f20072ea48b20756dd` |
| `hdiutil verify` | VALID |
| `codesign --verify --deep --strict` | PASS (ad-hoc `-`) |
| UI suite | `tsc --noEmit` PASS; Vitest 181/181 files PASS; `vite build` PASS (2.01s) |
| JXA & Quartz suite | `node scripts/test-bot-app-accessibility.mjs` 15/15 PASS (234 ms, incl. live arm64 Quartz mouse/drag/Unicode text event construction) |
| Rust & clippy | `cargo fmt --all --check` PASS; `bot_app` + `bot_approval_cards` + `--test bots` + `bot_window` PASS; `cargo clippy --workspace --all-targets --locked -- -D warnings` PASS |
| Secret scan | `node scripts/check-secrets.mjs` PASS (0 secrets in 1,684 tracked files) |
| Rollback backup | Pre-activation `ShadowCode 2.9.1` app bundle + SQLite snapshot stored locally outside Git |
