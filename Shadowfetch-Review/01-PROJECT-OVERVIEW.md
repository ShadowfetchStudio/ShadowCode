# ShadowCode · Phase 1 · 27 December 2026

ShadowCode is a free open-source project workspace for people who want multiple independent coding agents working together. Customers choose a workspace and agents, assign work in shared rooms, review actions and changes, recover interrupted work and retain local project history. Check assistance and permission boundaries, especially when a customer switches rooms or closes the app.

The candidate is `6f5e79574318a3016e974d0062c5f4f386e1cabd`, tree `21c144efad2afe4100d4a57bb20b1e825ee00589`, 1,776 tracked files on a clean continuation of ccebf5fe. The existing 22 reports and two SC-142 records are preserved. No existing user modifications were found in the tested worktree. This local evidence branch starts at the same recoverable commit. The test-only archive SHA-256 is `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`. Its 38 files including three Mach-O executables matched after unpacking. Review notes are outside the bundle.

| Scope | Inventory and responsibility |
| --- | --- |
| macos · 340 paths | Apple silicon, macOS 15+, strict Swift 6 with warnings as errors, SwiftUI and AppKit, Kit, app, watchdog, development artwork tool. Coordinator handles routing, approvals and lifecycle. SQLite stores rooms, turns, tasks, events and drafts. Local llama.cpp and agent adapters, bridge, tool services, process control and security are separate boundaries. |
| native · 423, ui · 460, src-tauri · 12 | 2.3.1 portable Rust 2021 workspace with minimum Rust 1.95, Tauri, React and TypeScript. Linux and Windows, legacy Mac support. CLI, IPC and service paths are separate from the native Mac build. |
| Other tracked content | 123 vendor, 99 scripts, 99 docs, 62 learning, 40 licenses, 31 assets, 24 packaging and 24 review paths. Across the tree, 478 Rust, 268 Swift, 227 TypeScript and 199 TSX files. Scope counts are inventory, not inspection claims. |

**Reproduction.** The private campaign in sibling board97 owns the serial test slot. Run its supervised catalog with the verified Scratch image. Mac commands include swift test --no-parallel, scripts/shipped-style-tests.sh and scripts/build-app.sh --test. The portable workflow builds the offline UI before formatting, linting, desktop and workspace tests. The freeze, discovery and archive are scq07, scq07d and scq07r. See [matrix](14-TEST-MATRIX.md). Preserve isolated homes and all prior failures.

**Acceptance fixed before corrections.** Apply board97/RUBRIC.md, SHA-256 17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64. Enterprise v1 requires all ten domains at least 95, weighted at least 97 and chair at least 97. The existing certification requirement additionally holds the GitHub push until every role reaches 97. Open confirmed P0 through P2, a veto, failed mandatory tests or missing required evidence block approval regardless of score. Verification coverage is separate. No credit for unobserved behavior. Record each unresolved user path and external constraint.

---

# ShadowCode · 25 December 2026 · source and scope

The last documented Crucible run is [R31](../.ai-learning/CRUCIBLE_R31.md), 90/100 conditional under the separate release rubric. Main and the published build 1249 agree. [GitHub Actions](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/51773108715) completed with six passes and three skips. UI, packaging scripts and the four Mac jobs succeeded. The earlier SC-142 experiment and paused remaining-14 commit f4e4d4d1 predate this main. The old draft notes remain untouched.

The published archive `ShadowCode-3.0.2-1249.zip` matched both the posted SHA-256 and GitHub asset digest `8578f02f9c2b029f146c5db410f02eb8d46c273dc7b4cdf00ef99c98a4ed2461`. Deep strict code-signature verification passed for team MJ53Q33F9P. These checks identify the downloaded original only. The candidate is local. No update, installation over a user copy, external submission or publication took place.

## Review of 25 December 2026

Both the checked-out main branch and GitHub resolved to [2b883589](https://github.com/ShadowfetchStudio/ShadowCode/commit/2b883589769cab1c46d787f6d024c1c3344071a3). [Latest CI](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/51773108715) and [release](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v3.0.2-1249) checked separately. Published v3.0.2-1249 at 2b883589. Local inspection on macOS 27.3.1 arm64 with Swift 6.4. Package minimum macOS 15. Fresh git worktree review/board-dec25. Original main was clean. No changes to older worktrees including the paused ShadowCode notes. No open GitHub PRs when checked.

Mac workspaces and multi-agent rooms, approvals, files, local inference, remote providers, bridge, history, search, exports and recovery. Swift 6 AppKit/SwiftUI, SQLite, llama.cpp and watchdog. Legacy 2.x Rust, Tauri and React for Linux and Windows are separate distribution targets.

**Inventory** of 1741 tracked paths at baseline. Top-level counts include ui 460, native 423, macos 308, vendor 123, docs 99, scripts 99, .ai-learning 59, licenses 40, assets 31, Shadowfetch-Review 24, packaging 24, src-tauri 12. Main file types include .rs 478, .swift 242, .ts 227, .tsx 199, .md 180, .mjs 80, .json 52, other 45, .png 45, .sh 32, .py 23, .css 19. Counts cover the tree. Individual review coverage appears in reports 02–12.

**Reproduction.** From macos run swift test --no-parallel, scripts/shipped-style-tests.sh, scripts/shots.sh and scripts/build-app.sh --test. Test homes only. CI also exercises the UI and packaging scripts. Environment and execution counts in 14 and 16. Workspace home, temp, data and caches under scratch/board25/sc. No user accounts, real secrets, external broadcasts, installations or publishing.

**Acceptance criteria set at discovery.** Follow Board v1.0. All ten domains at least 95, weighted score at least 97, chair at least 97. No P0–P2 left. All builds, tests, workflow, accessibility, privacy and performance gates require evidence for this candidate. Preserve the prior register and keep unverified changes open. Require bounded bridge requests, safe interrupted migrations with retained backups, scripted room recovery, both Mac control styles, and no send over 50 ms on the agreed long-history fixture.

---

## Earlier board record

# Project overview · ShadowCode for Mac

Review Board baseline: commit 92eb5ffc. Branch `review/board-1`. Started 22 December 2026.

**Purpose.** A native Mac workspace where independent AI agents share rooms tied to a project folder, use one local model or account-backed providers, and ask before changing files. Audience: developers who use several coding agents. Free, Apache 2.0.

| Area | Facts |
|---|---|
| Platform | macOS 15 or later, Apple silicon. SwiftUI and AppKit |
| Code | About 29,900 lines of Swift in `macos/Sources`, 16,500 in tests. Strict Swift 6, warnings are errors |
| Modules | ShadowCodeKit (coordinator, adapters, inference, tools, SQLite), ShadowCodeApp (views, models), ShadowCode (app), ShadowCodeWatchdog (helper) and ShadowCodeArtwork (development only) |
| Dependencies | System frameworks and sqlite3. Pinned llama.cpp b13331 as a separate helper |
| Build | `macos/scripts/build-app.sh [--test]` |
| Tests | `cd macos && swift test --no-parallel`, Python and shell script tests, opt-in snapshots, probes and live tests |
| CI | `.github/workflows/ci.yml` on macos-15 with an older compiler than local Xcode 27.1 |
| Out of scope | `native/`, `src-tauri/`, `ui/`: 2.x for Linux and Windows, deprecated on Mac |

macOS 15 or later is the stated requirement. The complete checks ran on macOS 27.3. GitHub's macOS 15.8.3 runner found SC-117 and other faults there. After the corrections, all engine and app tests that ran passed on it at `1690a8c8`, and at `7ad464d2` all ten jobs passed twice. That runner is a virtual Mac. Nobody has tried a real Mac with macOS 15, and macOS 26 was not tested. At `fc80c2c8`, version 3.0.2, all ten passed once. 3.0.2 is offered for macOS 15 or later. The Chief has not approved it for release, macOS 15 or macOS 26. Versions 3.0.0 and 3.0.1 are affected by SC-117.

**Features.** Onboarding and agent setup, rooms and participants, mentions, message queue with pause/resume/stop, approvals and edit review, conflict resolution and undo, versions, activity, inbox, memory, Mission Control, Quick Chat and Companion, local models and gateway, export, recovery, Settings and Help.

## Acceptance criteria

The board's release requirements apply to everything that can be checked here: every reviewer at least 95, weighted score at least 97, no open P0, P1 or P2, builds and tests pass, and no release-critical check outstanding. Each reviewer fixes weighted criteria before corrections begin and keeps them for later rounds.

## Out of scope, by the owner's decision of 22 December 2026

Real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review by a person, and first-time human users.

These could not be run here, so they carry no weight, cost no points and do not block the verdict. The verdict says nothing about them. Defects that can be shown in code, fixtures or rendered images still count, whichever area they touch.
