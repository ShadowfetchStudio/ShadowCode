# ShadowCode 3.0 for Mac: parity and status

What the 2.3.1 app did (README, engine routes, Tauri screens), what the 3.0 Mac app does
with it, and the state after milestone M1 (2026-12-15). Decisions: keep (same
capability), improve (kept, reworked), drop (not carried to the Mac app; reason given),
new (from the rebuild directive). Status: done (built and verified as stated), partial,
not done (with the reason). Evidence paths are under
`/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build/` unless noted.

| # | Feature | Decision | Why | Where in the Mac app | Status | How verified |
|---|---|---|---|---|---|---|
| 1 | Native Mac window (3 panes, menus, shortcuts, Settings) | improve | Tauri/WebKit window replaced by SwiftUI/AppKit; fixes oversized windows and theme bugs | `RootView`, `ShadowCodeCommands`, `SettingsView` | done | UI runs light/dark, `shots/` |
| 2 | Light/dark, Increase Contrast, Reduce Motion, VoiceOver labels | improve | system appearance only; no forced theme on first run | all views | done (contrast/motion code paths not screenshot) | dark run; `ax_driver audit` 0 unnamed of 16 |
| 3 | First-run onboarding | improve | Welcome steps: model, agent, project | `WelcomeView` | done | `shots/light-01`, `light-16` |
| 4 | Rooms (multi-agent conversations per project) | new | directive core | sidebar, `RoomView` | done (one agent verified live) | UI runs, CoordinatorTests |
| 5 | Add Agent wizard (choose, find, check, model, finish after a real reply) | new | directive §5 | `AddAgentWizard` | done | `shots/light-06..15`, `light-44..47` |
| 6 | Hermes Agent over ACP | new | first real agent | `HermesAdapter`, `ACPSession` | done | live with Qwen3 4B and Muse Glimmer 30B |
| 7 | Grok Build | improve | 2.x vendor CLI → ACP adapter | `GrokBuildAdapter` | partial: detection, adapter, handshake | live check 2026-12-15 (owner-approved): Grok Build 1.0.112 handshake OK, `session/new` auth_required (CLI not signed in); reply not reached, so not Verified |
| 8 | Muse Code | new | Meta's CLI | `UnsupportedAdapter` | not done | not installed; it uses its own session protocol, not ACP |
| 9 | OpenClaw | new | planned M5 | `UnsupportedAdapter` | not done (detect only) | milestone M5 |
| 10 | DotBot | new | | `UnsupportedAdapter` | not done | no connectable release identified (open question) |
| 11 | Codex, Claude Code, Cursor, Antigravity vendor CLIs | drop (for now) | 2.x single-agent picker; the directive's agent set is Muse/Hermes/Dot/Grok/OpenClaw; a registry-based ACP adapter is on the roadmap | — | not done | roadmap (universal ACP) |
| 12 | One model picker across subscriptions/local/API keys | improve | per-agent model choice in the wizard; shared local gateway | wizard Model step, Models page | partial: local models only | no cloud providers in M1 |
| 13 | Local models (managed llama.cpp) | improve | Metal build, unified-memory budget, Vulkan dropped on Mac | `InferenceProvider`, Models page | done | benchmarks, UI runs |
| 14 | Model downloads with consent, size, license, checksum | keep | | `DownloadConsentSheet`, `ModelDownloader` | done | `shots/light-03..05` |
| 15 | Import your own model file | improve | catalog-matched by size + SHA-256; used in place, not copied | Finder open, drag and drop | done | Muse Glimmer import; CoordinatorTests |
| 16 | Import from the Ollama store | keep (planned) | | — | not done | not reached in M1 |
| 17 | Model recommendations sized from unified memory | improve | 2.x treated GPU and RAM as separate pools | Models page fit labels | done | "Runs well" / "Tight on memory" labels |
| 18 | Approvals with real diffs, default deny | improve | native card, ⌘Y approve, ⌘⌫ deny; "always" narrowed to once | inspector `ApprovalCard` | done | approve and deny live (file unchanged after deny) |
| 19 | Outside-project changes refused | keep | | `PathGuard`, approval card | done | CoordinatorTests |
| 20 | Durable tasks, restart recovery without replay | improve | state written before side effects | `Store`, `Coordinator` | done | StoreTests, CoordinatorTests |
| 21 | Stop, pause/resume | keep | | toolbar, Room menu | done | UI run; CoordinatorTests |
| 22 | Spending limits / budgets | improve | per-task turns, tokens, time (local: no money) | Settings › Agents | done | CoordinatorTests (deadline, turns) |
| 23 | Workspace memory with provenance | new | directive §8 | Memory page, inspector | done | `shots/dark-1x-memory-*` |
| 24 | Activity log | improve | searchable table | Activity page | done | `shots/light-30`, `dark-1x-activity` |
| 25 | Command palette | keep | ⌘K | `CommandPalette` | done | `shots/light-20`, `dark-02` |
| 26 | Keychain secrets | improve | gateway keys per agent; service = bundle id | `Keychain` | done | Keychain tests; isolated keychain in UI runs |
| 27 | API keys (OpenRouter etc.) in a Models & Accounts tab | keep (planned) | | — | not done | no cloud provider in M1 |
| 28 | Native agent loop (2.x built-in agent with tools) | drop | ShadowCode coordinates external agents instead of being one | — | dropped | directive §2 |
| 29 | Review/rewind, checkpoints | keep (planned) | | — | not done | M1 scope; Changed files list only |
| 30 | Worktrees side by side | keep (planned) | | — | not done | M1 scope |
| 31 | Secret checks before commits/pushes, commit → PR | keep (planned) | | — | not done | M1 has no git actions |
| 32 | Subagents, roles, second opinions | improve (planned) | becomes multi-agent rooms and delegation (M6) | — | not done | roadmap M6 |
| 33 | Repo map / code search / LSP | keep (planned) | | — | not done | agents bring their own tools in M1 |
| 34 | CLAUDE.md / Cursor rules / skills support | improve (planned) | per-agent profiles | — | not done | roadmap |
| 35 | Terminal drawer | drop (for now) | the user's own Terminal is better; agents' commands are off by default | — | dropped | — |
| 36 | Shell sandbox for agent commands | improve | Hermes commands are off unless allowed in Settings › Permissions; no Seatbelt profile is applied to Hermes yet (stated in the UI) | Settings › Permissions | partial | text verified in `shots/light-35` |
| 37 | Remote access (phone), voice input, automations | drop | Linux/web-UI features; out of the directive's M1 scope | — | dropped | — |
| 38 | Updates check against GitHub | drop | repository deleted; no network calls by default | — | dropped | — |
| 39 | Linux/Windows packaging (AppImage, deb, Flatpak, NSIS) | drop on Mac | platform-specific; kept in the tree for those platforms | — | dropped (Mac) | — |
| 40 | `shadowcode` CLI/TUI | drop (for now) | 2.x CLI stays with the Rust engine; the Mac app has no CLI yet | — | not done | — |
| 41 | Help | keep | local Help.html | Help menu | done | bundle contents |
| 42 | Signed app, hardened runtime, install script | improve | Apple Development signature; atomic install with `.previous` | `scripts/build-app.sh`, `scripts/install.sh` | done | codesign verify; install tests in scratch |

## Counts (42 rows)
- Decisions: keep 11, improve 17, new 7, drop 7. "keep (planned)" and "improve (planned)"
  rows count under keep and improve.
- Status: done 21, partial 3 (Grok Build, model picker, command sandbox), not done 13,
  dropped 5 (native agent loop, terminal drawer, remote/voice/automations, update checks,
  Linux/Windows packaging). Vendor CLIs (row 11) and the CLI/TUI (row 40) are counted as
  not done because they may return through the roadmap.
