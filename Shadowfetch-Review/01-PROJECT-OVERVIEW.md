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
