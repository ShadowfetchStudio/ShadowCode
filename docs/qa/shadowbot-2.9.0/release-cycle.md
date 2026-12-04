# ShadowCode 2.9.0 — Local Grok-Bot Parity & macOS Release Cycle

**Date:** 2026-12-03  
**Hardware:** Apple Silicon Mac mini (macOS 27.2.1, arm64)  
**Baseline:** `9838e527` (`v2.8.0` + PR #27, PR #28, PR #29)

## 1. Local Grok Bot 1.6.0 Analysis (Static Artifact Inspection)

Inspected `/Applications/Grok Bot.app` (`com.anysphere.sand` v1.6.0, `app.asar` + `Grok Bot Computer Use.app/Contents/MacOS/CUGrokBotService`) to map local desktop capabilities, menus, options, and UI ergonomics:

- **Local Computer Use:** Accessibility trust check (`AXIsProcessTrusted`), Screen Recording preflight (`CGPreflightScreenCaptureAccess`), window focus/launch, clicking/pressing controls, typing/keystrokes, scrolling, and local window screenshot capture.
- **Permissions & Rules:** Per-bot approval policies (`Always ask`, `Allow without asking` / safe reads) and per-capability toggles.
- **Info Pane & Quick Menus:** Segmented Details pane (`Activity`, `Abilities`, `Library`), connected apps, knowledge files, skills, MCP tools, routines, and quick-start bot presets.
- **Avatar Library:** Expanded geometric/character shapes (20 shapes supported in ShadowCode 2.9.0).

## 2. Coverage Matrix

| Component | Changes in 2.9.0 | Verification | Status |
| --- | --- | --- | --- |
| `native/core/src/store/bots.rs` | Added backward-compatible `BotAbilities` (`computer_use`, `shell_commands`, `file_edits`, `bot_handoff`, `approval_mode`) and 7 new shapes (20 total) with strict validation | `cargo test -p shadowcode-core --test bots` (9/9 passed) | Verified |
| `native/core/src/tools/bot_app.rs` & `bot_app.js` | Added `open_app`, `focus`, `keystroke`, `scroll`, and `screenshot` (owner-only `0600` temp PNG, untrusted-data framing, secure/password-field refusal, allowlisted bundle IDs) | `cargo test -p shadowcode-core` + `cargo fmt --check` | Verified |
| `native/core/src/tools.rs`, `permissions.rs`, `approvals/assess.rs` | Enforced `BotAbilities` in tool schema advertisement and execution; enforced `always_ask` tightening; added approval descriptions and risk assessments for all 8 `bot_app` actions | `cargo test -p shadowcode-core --lib bot_approval_cards` (passed) | Verified |
| `src-tauri/src/bot_window.rs` & `main.rs` | Added `computer_use_permissions` (`AXIsProcessTrusted` + `CGPreflightScreenCaptureAccess`), allowlisted `open_mac_privacy_settings`, and connected-app-checked `launch_bot_app` | `cargo test -p shadowcode-desktop --bin shadowcode bot_window` (2/2 passed) | Verified |
| `ui/src/lib/bots.ts` & `BotAbilitiesPanel.tsx` | Added `BotAbilities` types/helpers, 5 `BOT_STARTER_PRESETS`, and `BotAbilitiesPanel` with `role="switch"` toggles, approval selector, and quick connections | `BotAbilitiesPanel.test.tsx` + full Vitest suite (181/181 files, 1,035/1,035 tests) | Verified |
| `ui/src/components/BotComputer.tsx` | Added per-app **Launch** button, on-demand **Check Mac computer-use access** with Accessibility & Screen Recording status badges and 1-click System Settings links | `BotComputer.test.tsx` (9/9 passed) | Verified |
| `ui/src/components/BotProfileDialog.tsx` | Added 7 new shape icons (20 total) and 5 one-click starter bot presets for new bots | `BotProfileDialog.identity.test.tsx` (passed) | Verified |
| `ui/src/components/BotsWorkspace.tsx` & `.css` | Upgraded Details pane to 3-tab segmented control (`Activity` \| `Abilities` \| `Library`), added chat-header `Abilities` button and `Local Mac` pill, refined cards/switches/roster styling | `BotsWorkspace.roster.test.tsx` + `npm --prefix ui run build` | Verified |
| Security & Secrets | Verified bundle-ID allowlist, `privacy_settings_url` strict allowlist, `0600` screenshot permissions, secure-field blocking, `check-secrets.mjs` | `node scripts/check-secrets.mjs` (0 secrets) | Verified |
| Local Apple Silicon Build & Install | Built signed Apple Silicon `ShadowCode.app` v2.9.0 via `scripts/build-macos-app.sh` from `02cc1ec5e2b4d00d028552d55acfb8b3e27a633b`, verified `codesign --verify --deep --strict`, backed up prior v2.8.0 install outside Git, installed `/Applications/ShadowCode.app` (binary SHA-256 `46aa177c01a8afa6b9687a10c98d931bb33bb7dd5823484efd587db4ff463889`), relaunched (`ShadowCode 2.9.0`, SQLite `integrity_check = ok`), packaged & verified `ShadowCode_2.9.0_aarch64.dmg` (`073ee85cdfb2adb5d7317df56d49b1b2f38153c39dfae6821fa40208d9e4e7da`) and published GitHub Release `v2.9.0` | `codesign`, `hdiutil verify`, `shasum -a 256`, `gh release view v2.9.0` | Verified |

## 3. Security Review Summary

- **Connected-app boundary:** `open_app`, `focus`, `keystroke`, `scroll`, `screenshot`, and `launch_bot_app` all verify that the target bundle ID is saved in the active bot's `apps` allowlist; arbitrary bundle IDs or filesystem paths are rejected.
- **Password & protected content protection:** `bot_app.js` refuses `inspect`, `press`, `fill`, `keystroke`, `scroll`, and `screenshot` on windows or focused controls marked `AXSecureTextField` or `AXContainsProtectedContent`.
- **System Settings deep-link allowlist:** `open_mac_privacy_settings` only accepts `"accessibility"` and `"screen_recording"`, mapping to fixed `x-apple.systempreferences:` URLs.
- **Screenshot storage:** Local window snapshots are written to a `0700` temp directory with `0600` file permissions and carry `_untrusted_notice` framing.
- **Ability tightening:** Disabling an ability removes the tool from model schemas AND blocks direct invocation; `approval_mode = "always_ask"` only tightens `Allow → Ask` and never weakens `Deny` or `ReadOnly`.
