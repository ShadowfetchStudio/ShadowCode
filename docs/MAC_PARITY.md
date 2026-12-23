# ShadowCode 3.0 for Mac: parity and status

What the 2.3.1 app did (README, engine routes, Tauri screens), what the 3.0 Mac app does
with it, and the state of each row as of release 3.0.0 (2026-12-16); rows were added
milestone by milestone from M1 (2026-12-15) on. Decisions: keep (same
capability), improve (kept, reworked), drop (not carried to the Mac app; reason given),
new (from the rebuild directive). Status: done (built and verified as stated), partial,
not done (with the reason). Evidence paths are under
`/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build/` unless noted.

| # | Feature | Decision | Why | Where in the Mac app | Status | How verified |
|---|---|---|---|---|---|---|
| 1 | Native Mac window (3 panes, menus, shortcuts, Settings) | improve | Tauri/WebKit window replaced by SwiftUI/AppKit; fixes oversized windows and theme bugs | `RootView`, `ShadowCodeCommands`, `SettingsView` | done | UI runs light/dark, `shots/` |
| 2 | Light/dark, Increase Contrast, Reduce Motion, VoiceOver labels | improve | system appearance only; no forced theme on first run | all views | done (contrast/motion code paths not screenshot) | dark run; `ax_driver audit` 0 unnamed of 16 |
| 3 | First-run onboarding | improve | Welcome steps: model, agent, project; replaced in M3 by the setup in row 81 | `WelcomeView` (empty state), `OnboardingView` | done | `shots/light-01`, `light-16` |
| 4 | Rooms (multi-agent conversations per project) | new | directive core | sidebar, `RoomView` | done (one agent verified live) | UI runs, CoordinatorTests |
| 5 | Add Agent wizard (choose, find, check, model, finish after a real reply) | new | directive §5 | `AddAgentWizard` | done | `shots/light-06..15`, `light-44..47` |
| 6 | Hermes Agent over ACP | new | first real agent | `HermesAdapter`, `ACPSession` | done | live with Qwen3 4B and Muse Glimmer 30B |
| 7 | Grok Build | improve | 2.x vendor CLI → ACP adapter | `GrokBuildAdapter` | done: detection, adapter, handshake, live reply | live check 2026-12-15 09:36 EST (owner-approved, after the owner's `grok login`): Grok Build 1.0.112 handshake passed (1.6 s) and one synthetic reply passed (2.9 s, "ShadowCode connection check OK"); no tools, no edits. The earlier 08:10 run was auth_required |
| 8 | Muse Code | new | Meta's CLI; in the official ACP registry (muse-code 1.4.28, `initialize` OK on 2026-12-14) | `UnsupportedAdapter` (profile: ACP stdio) | not done | scheduled with ShadowACP (registry-based ACP adapter); not installed here |
| 9 | OpenClaw | new | directive agent; driven through its own ACP bridge (1.6) | `OpenClawAdapter`, `OpenClawRuntime`, `OpenClawProfile`, guard plugin | done (commands not exercised live) | 1.6: `LiveOpenClawTests` with Qwen3 4B and Muse Glimmer 30B (reply, approved edit lands, denied edit byte-identical, loopback-only lsof, no survivors); UI run `shots/live-16/` |
| 10 | DotBot | new | github.com/stevederico/dotbot (MIT); spec in output/shadowcode-plans/DOTBOT_SPEC.md | `UnsupportedAdapter` | not done | scheduled with ShadowACP: stdio host, local provider only, never `dotbot serve` (binds all interfaces, no auth) |
| 11 | Codex, Claude Code, Cursor, Antigravity vendor CLIs | drop (for now) | 2.x single-agent picker; the directive's agent set is Muse/Hermes/Dot/Grok/OpenClaw; a registry-based ACP adapter is on the roadmap | — | not done | roadmap (universal ACP) |
| 12 | One model picker across subscriptions/local/API keys | improve | per-agent model choice in the wizard; shared local gateway | wizard Model step, Models page | partial: local models only | no cloud providers in M1 |
| 13 | Local models (managed llama.cpp) | improve | Metal build, unified-memory budget, Vulkan dropped on Mac | `InferenceProvider`, Models page | done | benchmarks, UI runs |
| 14 | Model downloads with consent, size, license, checksum | keep | | `DownloadConsentSheet`, `ModelDownloader` | done | `shots/light-03..05` |
| 15 | Import your own model file | improve | catalog-matched by size + SHA-256; used in place, not copied | Finder open, drag and drop | done | Muse Glimmer import; CoordinatorTests |
| 16 | Import from the Ollama store | keep (planned) | | — | not done | not reached in M1 |
| 17 | Model recommendations sized from unified memory | improve | 2.x treated GPU and RAM as separate pools | Models page fit labels | done | "Runs well" / "Tight on memory" labels |
| 18 | Approvals with real diffs, default deny | improve | native card, ⌘Y approve, ⌘D deny; "always" narrowed to once | inspector `ApprovalCard` | done | approve and deny live (file unchanged after deny) |
| 19 | Outside-project changes refused | keep | | `PathGuard`, approval card | done | CoordinatorTests |
| 20 | Durable tasks, restart recovery without replay | improve | state written before side effects | `Store`, `Coordinator` | done | StoreTests, CoordinatorTests |
| 21 | Stop, pause/resume | keep | | toolbar, Room menu | done | UI run; CoordinatorTests |
| 22 | Spending limits / budgets | improve | per-task turns, tokens, time (local: no money) | Settings › Agents | done | CoordinatorTests (deadline, turns) |
| 23 | Workspace memory with provenance | new | directive §8 | Memory page, inspector | done | `shots/dark-1x-memory-*` |
| 24 | Activity log | improve | searchable table | Activity page | done | `shots/light-30`, `dark-1x-activity` |
| 25 | Command palette | keep | ⌘K | `CommandPalette` | done | `shots/light-20`, `dark-02` |
| 26 | Keychain secrets | improve | gateway keys per agent; service = bundle id | `Keychain` | done | Keychain tests. The first UI runs used an isolated keychain. Must not be repeated: UI runs use an in-memory store ([rule](../.ai-learning/LEARNINGS.md)) |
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
| 38 | Updates check against GitHub | drop | no network calls by default; Help › Download Updates opens the releases page | — | dropped | — |
| 39 | Linux/Windows packaging (AppImage, deb, Flatpak, NSIS) | drop on Mac | platform-specific; kept in the tree for those platforms | — | dropped (Mac) | — |
| 40 | `shadowcode` CLI/TUI | drop (for now) | 2.x CLI stays with the Rust engine; the Mac app has no CLI yet | — | not done | — |
| 41 | Help | keep | local Help.html | Help menu | done | bundle contents |
| 42 | Signed app, hardened runtime, install script | improve | Apple Development signature; atomic install with `.previous` | `scripts/build-app.sh`, `scripts/install.sh` | done | codesign verify; install tests in scratch |

## UI milestone 1.5a (2026-12-15)
Evidence: `shots/matrix/` (light and dark at 760×560, 1200×760, 1440×900),
`logs/matrix-1.5a.log` (accessibility audits), `shots/s15-*` (live flows), unit tests.

| # | Feature | Decision | Where | Status | How verified |
|---|---|---|---|---|---|
| 43 | Navigation per the UI plan (New Conversation, Search, Inbox badge, Activity; Rooms pinned then recent; collapsible Workspace; Settings and status line) | new | `SidebarView`, `SidebarFooter` | done | matrix shots; status line shows waiting approvals, working agents and model state |
| 44 | Kit layout tokens (760×560 min, sidebar 196/232/320, inspector 248/292/380 hidden by default and remembered, overlay below 1040 pt, transcript 760, insets 24/16, composer 84–180) | new | `Layout`, `RootView` | done | matrix shots at 760×560 |
| 45 | ⌘K universal search (rooms, agents, memory, messages, commands; arrows and Return) | improve | `CommandPalette`, `Coordinator.search` | done | `s15-palette-light`, `s15-palette-jump`; ConversationTests |
| 46 | Room lifecycle: create/edit sheet with templates and limits, rename, participants, pin and reorder, duplicate setup, archive/restore, export Markdown/JSON, save as template, delete with scope and 30 s undo | new | `RoomEditorSheet`, sidebar context menu, Room menu | done | RoomLifecycleTests (9); `s15-newroom-*`, pinned room in `s15-mention` |
| 47 | Composer: Return sends, Shift-Return newline, IME-safe, dictation, structured @mentions with keyboard autocomplete, per-room drafts | improve | `ComposerTextView`, `ComposerView` | done | `s15-mention`, `s15-composer-multiline`; drafts row checked in SQLite; MentionQueryTests |
| 48 | Edit and regenerate as branches with a version switcher; pinned messages; find bar | new | `RoomView`, `Coordinator.editMessage/regenerate/showRevision` | done | live Hermes regenerate → "2 of 2" → "1 of 2" (`s15-regen-approval`, `s15-revision-1`); ConversationTests |
| 49 | Routing ("Sent to") and collapsible tool-call log from stored engine data | new | `RoutingLine`, `ToolLog` | done | live run (3–4 tool calls shown) |
| 50 | Approval card: Deny / Review / Approve Once, expiry countdown, automatic denial on expiry, read-only autonomy | improve | `ApprovalCard`, `ApprovalReviewSheet` | done | live deny from Review and with ⌘⌫ (`s15-approval-light`, `s15-review-sheet`); ProfileAndModelTests |
| 51 | Agent profiles (picture, name, role, accent, instructions, model, autonomy, commands, rooms); several agents of one kind | new | `AgentProfileSheet` | done (picture via unit test only) | live role and model change saved; ProfileAndModelTests |
| 52 | Add Agent in 7 steps (choose, discover, configure, model, permissions, verify, finish) | improve | `AddAgentWizard` | done | matrix `wizard-*`; real reply step unchanged from M1 |
| 53 | Model load/unload and measured benchmark | new | `BenchmarkRow`, `Gateway.benchmark` | done | Qwen3 4B on this Mac: 40.8 tok/s generation, 1,147 tok/s prompt, 15.0 s load (`s15-models-benchmark`) |
| 54 | Privacy & Storage: measured disk use by category, linked models apart, sanitized diagnostics with full preview | new | `PrivacySettings`, `StorageReport`, `DiagnosticsExport` | done | StorageTests; matrix `settings-Privacy&Storage-*` |

## UI milestone 1.5b (2026-12-15)
Evidence: `shots/matrix-15b/` (light and dark at 760×560, 1200×760, 1440×900),
`logs/matrix-1.5b.log` (accessibility audits), `shots/b-*` (live Hermes + Qwen3 4B flows),
unit tests. Rows 55–61: new 5, improve 2; done 6, partial 1 (notifications).

| # | Feature | Decision | Where | Status | How verified |
|---|---|---|---|---|---|
| 55 | Activity center: Working / Waiting / Done / Failed / Log, pause (unsent only), cancel, stop, retry, dismiss; progress only from an agent's plan; popover across rooms in the room toolbar | new | `ActivityView`, `ActivityTaskRow`, `ActivityPopoverButton`; `Coordinator.pause/dismissAttention` | done | ActivityCenterTests; live Hermes run (Working → Waiting → Done) `b-activity-*`; matrix `activity-*`. Hermes sends no plan (KNOWN_ISSUES 18) |
| 56 | Full Inbox: approval cards plus failures that need attention | improve | `InboxView` | done | live approval deny from the Inbox card (calc.py unchanged); quit/crash failures listed with Retry/Dismiss (`b-inbox-*`) |
| 57 | Memory explorer: filter, search, provenance, versions, approve/reject only through review, edit, delete with confirmation, Markdown/JSON export | improve | `MemoryView`, `MemoryDetailSheet`, `MemoryExporter` | done (export panel not driven in UI runs) | MemoryReviewTests; live Remember → Awaiting review → Approve → history v1/v2 → Show Source Message (`b-memory-*`) |
| 58 | Menu bar item with measured resource monitor (unified memory split, loaded model, tokens/s, queue) | new | `MenuBarController`, `CompanionView`, `ResourceMonitorView`; `Coordinator.resourceSnapshot` | done | ResourceMonitorTests, CompanionModelTests; live: 7.56 GB model, 33.7 tok/s since load (`b-companion-*`) |
| 59 | Quick Chat floating panel with a changeable global shortcut | new | `QuickChatController`, `HotKeyCenter`, `ShortcutRecorder` | done | ShortcutTests; live "6 times 7 is 42" streamed in the panel (`b-quickchat-*`) |
| 60 | Native notifications (task finished/failed, approval waiting) | new | `TaskNotifier`, `NotificationPlanner` | partial | NotificationPlannerTests; not shown live (permission prompt is the owner's, KNOWN_ISSUES 19) |
| 61 | Session recovery: quit confirmation, recorded interruptions, crash banner, remembered room | new | `AppDelegate`, `RecoveryBanner`, `Coordinator.shutdown/bootstrap` | done | SessionRecoveryTests; live quit with open work and kill -9 runs (`b-recovery-*`, `b-quit-confirm`) |
| 62 | ShadowBridge sidebar item | — | — | not done | hidden until T3 is connected (no T3 link in this app yet) |

## Milestone 1.6 (2026-12-15)
Evidence: `shots/matrix-16/` (light and dark at 760×560, 1200×760, 1440×900),
`shots/live-16/` (live OpenClaw setup, queue, approve/deny with Qwen3 4B),
`logs/matrix-1.6*.log` (AX audits), `logs/live-openclaw-*.log`, `logs/live-shared-*.log`.
Rows 63–69: new 5, improve 2; done 7.

| # | Feature | Decision | Where | Status | How verified |
|---|---|---|---|---|---|
| 63 | OpenClaw setup from the owner's offline archive (checksums, staging, no download) | new | `OpenClawInstall`, wizard `OpenClawSetupPanel` | done | OpenClawInstallTests (tampered archive refused, not-installed offers the archive); live UI setup in 5 s from the archive (`live-16/a3-unpacking`); refused folder (`matrix-16/setup-refused-*`) |
| 64 | One loaded model shared by all local agents with a fair line and backpressure | new | `FairQueue`, `InferenceGateway` | done | SchedulerTests; live Hermes + OpenClaw in one room on one llama-server (Muse Glimmer and Qwen3 4B) |
| 65 | Context budget per agent with a clear refusal | new | agent profile, `ContextBudget`, gateway | done | SchedulerGatewayTests (refusal + clamp), SchedulerCoordinatorTests (notice in the room, persisted); `matrix-16/profile-budget-*` |
| 66 | Memory pressure: no new loads, explained | new | `MemoryPressureWatcher`, gateway | done (pressure not induced live) | SchedulerGatewayTests (warning refuses a load, loaded model keeps serving) |
| 67 | The queue shown: Activity, room task strip, menu bar monitor, Models | new | `ModelSlotLine`, `ModelQueueList` | done | ModelQueuePresentationTests; live `live-16/b1..b4` ("Waiting for the local model (1st in line, behind Hermes)") |
| 68 | Interrupted / Stopped / Incomplete labels on replies | improve | `ReplyInterruption`, `MessageRow` | done | ReplyInterruptionTests; live `live-16/a9-room` (Interrupted), `c4-room-stopped-label` (Stopped) |
| 69 | Inbox filters (kind, room) | improve | `InboxView` | done | `matrix-16/inbox-*` (filter bar visible at 760×560; empty-filter state) |

## Milestone 2: ShadowBridge stage 1, read-only (2026-12-15)
Evidence: `shots/matrix-m2/` (light and dark at 760×560, 1200×760, 1440×900, connect flow),
`logs/live-t3-bridge-1..3.log`, `logs/swift-test-m2-1..3.log`, `logs/perf-m2.log`.
All against an isolated throwaway T3 Code 0.1.16 server, never the owner's.
Rows 70-76: new 7; done 6, design only 1.

| # | Feature | Decision | Where | Status | How verified |
|---|---|---|---|---|---|
| 70 | Connect T3 Code: official MCP + OAuth (PKCE, loopback redirect, state/iss), Read only enforced (broader grant handed back), connection test | new | `T3OAuth`, `ShadowBridge`, `ConnectT3Sheet` | done | BridgeSignInTests (4); BridgeModelTests guided flow; live 3/3 (`orchestration:read`, write refused by T3 Code); `matrix-m2/connect-step*` |
| 71 | Token only in the Keychain; Disconnect revokes in T3 Code and forgets all bridge data | new | `ShadowBridge`, `Store+Bridge` | done | token absent from the database bytes (test); live: revoked token fails in T3 Code |
| 72 | Projects shared by the person (none preselected); nothing else listed, streamed, stored or read | new | connect step 3, Settings › ShadowBridge | done | `onlySharedProjectsAreRead`, out-of-scope events not kept, `threadDetail` refuses other projects |
| 73 | Discovery of projects and threads, thread detail and status, persistent external thread IDs | new | `T3Types`, migration 7 | done | recorded fixtures decode; IDs survive restart and show offline (test); live rounds |
| 74 | Event subscription: three SSE streams with cursors, reconnect with capped jittered backoff, expiry on revoke, polling fallback | new | `MCPClient`, `ShadowBridge` | done | dropped stream resumes from cursor; revoked → expired without a retry storm; legacy server polled; live latency 3.5-5.7 ms received (first 164 ms) |
| 75 | Mission Control: link status, threads by shared project and phase (word + symbol), filter, needs-input list, model assignments, recent events, thread view with runs, items and completion evidence; sidebar item only while connected | new | `MissionControlView`, `BridgeModel` | done | BridgeModelTests; `matrix-m2/mission-*`, `thread-*` (sheet at 760 wide); AX 0 unnamed |
| 76 | Supervised delegation through T3 Code (launch, message, cancel, results, worktrees) | new | `Delegation.swift` (types only) | design only (stage 2, needs the owner's go-ahead) | DelegationDesignTests (state machine, evidence needs an independent review, policy refusals) |

## Milestone 3: real work and onboarding (2026-12-15)
Evidence: `logs/live-grok-tools-*.log`, `shots/matrix-onb/` (light and dark; choose step at
760×560, 1200×760, 1440×900; connect and first room at 1200×760), `logs/swift-test-onb-*.log`.
Rows 77-83: new 6, improve 1.

| # | Feature | Decision | Where | Status | How verified |
|---|---|---|---|---|---|
| 77 | Grok Build for real work: edit diffs from its rawInput, fetch/search shown on the card, denial ends as "stopped after you denied", usage from `_meta` | improve | `ACPSession`, `RawInputPreview` | done | ACPSessionTests (2 new); live `LiveGrokToolsTests` 2 of 3 runs passed (run 1 found the missing diff, fixed) |
| 78 | Agent directory: subscriptions first, open source ranked by GitHub stars (2026-12-15), honest Supported / Coming soon / Not supported | new | `AgentDirectory`, Agents › directory, onboarding | done | AgentDirectoryTests (4); `matrix-onb/choose-*` |
| 79 | Official logos for every open-source agent, unmodified, pinned with SHA-256, licences and brand terms | new | `DirectoryLogo`, `Resources/AgentArt`, THIRD_PARTY_NOTICES | done | files hashed against the pinned commits; `matrix-onb/choose-*` light/dark |
| 80 | Detection of installed agents without running them | new | `AgentLocator`, adapters' `detect` | done | AgentDirectoryTests (temp HOME, runtimes searched first); onboarding test |
| 81 | First-launch setup: welcome, choose, local model (only if needed), connect after a real reply, first room with a starter prompt; Skip everywhere; reopen from Agents | new | `OnboardingModel`, `OnboardingView` | done (Grok sign-in not run live by design) | OnboardingTests (3, fake ACP agent); live: Hermes + Qwen3 4B connected through onboarding, room created with the draft and no message sent (`matrix-onb/connect-light`, `first-room-*`) |
| 82 | Grok Bot: routine webhook out (key in Keychain), drop folder back (task ID + nonce, filtered attachments), only the person's message sent, honest Stop/timeout, rate limits, guided setup | new | `GrokBotAdapter`, `GrokBotSession`, `GrokBotSetupView` | done against a fake; live round trip needs the owner | GrokBotTests (9, fake webhook + simulated drop folder), OnboardingTests (setup round trip, abandoned setup forgets the key); `matrix-grokbot/grokbot-setup-*` |
| 83 | Links in agent messages limited to web, mail and ShadowCode's own viewable files | new | `LinkPolicy`, `MarkdownView` | done | GrokBotTests `linksInAgentText…` |
| 84 | OpenCode: `opencode acp` with a private profile (own config and XDG folders, project config ignored), only the local gateway (provider policy), edits ask, commands ask only when allowed, web off | new | `OpenCodeAdapter` | done | OpenCodeProfileTests (3); LiveOpenCodeTests on Qwen3 4B passed twice (reply, approved and denied edits, Stop, no survivors, loopback only) |
| 85 | Install an agent from its pinned official release (size and SHA-256 checked, own folder, old install kept on failure), or from the person's own copy of the archive | new | `RuntimeInstall`, `RuntimeInstallPanel` | done (OpenCode) | RuntimeInstallTests (6 + 1 opt-in with the real OpenCode zip); `matrix-opencode/connect-*` |
| 86 | Pi: RPC mode with ShadowCode's approval gate extension (edits, writes, commands, outside reads), private agent folder, only the local gateway, project `.pi` never loaded | new | `PiAdapter`, `PiRPCSession` | done | PiTests (7, fake RPC Pi); LivePiTests on Qwen3 4B passed twice; gate refusal of an outside read checked live; `matrix-pi/connect-*` |
| 87 | goose: `goose-acp` in Manual Approval mode, edit diffs from its raw tool input, private `GOOSE_PATH_ROOT`, no Keychain, only the local gateway, HTTPS closed (no models.dev fetch) | new | `GooseAdapter`, `ACPSession` | done | GooseTests (4); CoordinatorTests goose-style asks; LiveGooseTests on Qwen3 4B passed four times; real release installed by RuntimeInstallTests (opt-in) |
| 88 | Open Interpreter: `app-server` (Codex app-server protocol, a third session type), approval cards from the server's requests plus the change item (whole-file diff or exact command; anything without details, or asking for blanket write access, declined; sandboxed read-only commands listed in Activity), private `CODEX_HOME` and `HOME`, read-only no-network sandbox, only the local gateway, HTTPS closed | new | `OpenInterpreterAdapter`, `AppServerSession` | done | OpenInterpreterTests (15, fake app-server, one through the coordinator's Activity log); LiveOpenInterpreterTests on Qwen3 4B passed twice; real release installed by RuntimeInstallTests (opt-in) |
| 89 | nanobot: its ACP server run through ShadowCode's approval gate (`shadowcode_nanobot_gate.py` with nanobot's Python): read-only tools inside the project run unasked, writes and patches ask with the whole file, commands ask with the exact command line (or are refused when off), every other tool (later ones and MCP included) refused, the gate fails closed and nanobot doesn't start without it; private config, HOME, memory and workspace identity (nothing written into the project); only the local gateway; network refused in-process and HTTPS closed; official wheel plus a hash-locked Python 3.15 package set | new | `NanobotAdapter`, `NanobotGate`, `NanobotLock` | done | NanobotTests (11: gate decisions, network guard, fail-closed start, profile, detection, pin and lock); LiveNanobotTests on Qwen3 4B passed 7 times; in-app install from the wheel passed (opt-in LiveNanobotInstallTests) |
| 90 | ShadowCode's tools for agents (D40): `web_search` (Wikipedia), `web_fetch` (public http/https pages only, checked by lookup, redirect and connected address; no cookies; 2 MB/20 s) and `create_document` (Markdown to paged PDF plus `.md` in the room's Documents folder), each an Allow once/Deny card; served as an MCP server on the loopback gateway with a per-session token revoked at close; given to Hermes when not read-only (Grok wired, off until a live run) | new | `ActionToolbox`, `WebFetcher`, `DocumentMaker`, `ActionSession`, `ActionBroker` | done (Brave, Buffer, OpenClaw route not built) | ActionToolboxTests (28 in 5 suites, loopback web fixture, fake agent through the coordinator); LiveHermesActionsTests on Qwen3 4B passed twice; Grok off until run live with them |

## Counts after M3 (90 rows, 2026-12-15)
- Status: done 67, done against a fake 1 (Grok Bot, row 82: the live round trip needs the
  owner), partial 3 (model picker 12, command sandbox 36, notifications 60), design only 1
  (T3 delegation, row 76), not done 13, dropped 5. Rows 43-90 were added after the earlier count; Grok's
  ShadowCode tools are wired but off until a live run (row 90, KNOWN_ISSUES 49(e)).

## Release 3.0.0 (2026-12-16)
- The Crucible hardening pass (`.ai-learning/CRUCIBLE_2026-12-16.md`) fixed defects inside
  existing rows and added no row; the counts above are unchanged. Row 82 (Grok Bot) is still
  verified only against a fake, so the app's directory shows Grok Bot as **Preview** (a status
  added in 3.0.0 for an adapter tested only against a stand-in), never Supported.

## Earlier count (42 rows, after 1.6)
- Decisions: keep 11, improve 17, new 7, drop 7. "keep (planned)" and "improve (planned)"
  rows count under keep and improve.
- Status (after 1.6; OpenClaw, row 9, moved from not done to done): done 23, partial 2
  (model picker, command sandbox), not done 12,
  dropped 5 (native agent loop, terminal drawer, remote/voice/automations, update checks,
  Linux/Windows packaging). Vendor CLIs (row 11) and the CLI/TUI (row 40) are counted as
  not done because they may return through the roadmap.
