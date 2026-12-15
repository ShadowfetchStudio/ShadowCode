# Design decisions (ShadowCode 3.0 for Mac, milestone M1)

Governing spec: `docs/rebuild/DIRECTIVE.md` and `docs/rebuild/ShadowCode-Agent-Harness-Blueprint.pdf`.
UI authority from 2026-12-15: `docs/ui-kit/` (migration planned for the UI milestone, not M1).
Each entry: decision, why, what was rejected, how it is verified.

## D1. A new Swift harness; the 2.3.1 Rust engine is kept, not embedded (replace for Mac)
- Decision: the Mac app is a SwiftUI/AppKit shell over `ShadowCodeKit`, a Swift package
  (coordinator actor, adapters, inference gateway, SQLite store, Keychain). The Rust engine
  (`native/core`) and the Tauri/React app stay in the repository unchanged for Linux/Windows.
- Why: the directive replaced "port the coding agent" with a multi-agent harness (rooms,
  external agents over ACP, shared local gateway, durable tasks). The 2.3.1 engine is a
  single-agent coding harness with 295 routes; the parts M1 needs are small and were
  re-implemented following the engine's proven patterns (`REPO_AUDIT.md` §2): durable
  events read by cursor, default-deny approvals, kill-on-parent-death supervision,
  pinned llama.cpp with checksum-verified downloads, Keychain secrets.
- Rejected: embedding the engine as a helper over the control socket. It would bring the
  2.x data model (single agent, vendor CLIs, `/api/...` contract) into a product that no
  longer has that shape, plus Tauri-only build coupling (`KNOWN_ISSUES` 2.x #3).
- Consequence: features of 2.x that M1 does not cover are listed in `docs/MAC_PARITY.md`
  as not done, with reasons. Rust tests are unaffected (no Rust source changed).
- Verified: 70 Swift tests; UI end-to-end runs (see TEST_HISTORY).

## D2. macOS 15 minimum, arm64 only
- macOS 15 gives Swift 6 Observation, `Window` placement/resizability APIs, `Table`
  improvements, `.defaultScrollAnchor` and NSImage SVG rendering (14+). Liquid Glass APIs
  are only used behind `if #available(macOS 26, *)` (none used yet). arm64 only: Metal
  llama.cpp and unified-memory sizing assume Apple silicon.

## D3. Swift package, not an Xcode project
- `macos/Package.swift`: strict Swift 6 language mode, `-warnings-as-errors`, test targets
  run with `swift test`. `scripts/build-app.sh` assembles and signs the bundle. No
  generated project files to drift. Rejected: XcodeGen (another tool to install).

## D4. Layers
UI (SwiftUI views + `@MainActor` `AppModel`) → `Coordinator` actor → `AgentAdapter`
protocol → inference (`InferenceProvider`, `Gateway`) and tool services → persistence
(`Store` on SQLite, `Keychain`). The UI never touches the database; adapters never touch
the database or UI.

## D5. Local inference: llama.cpp (Metal) over MLX
- Measured on this Mac (Apple M6, 24 GB) with the same OpenAI-compatible requests
  (`PERFORMANCE_BASELINE.md`): Qwen3 4B decode 33.5 (llama.cpp Q4_K_M) vs 35 tok/s (MLX 4-bit),
  prefill 948 vs 1155 tok/s, footprint 2158 vs 3534 MB, and MLX LM needs a 466 MB Python
  runtime in the bundle. llama.cpp: one 10 MB self-contained binary, GGUF (largest model
  choice, Ollama store compatible), pinned and reproducible build.
- Pinned b13331 (commit 9a576d6…), built by `scripts/build-llama.sh` with Metal, embedded
  shaders, only system libraries linked (checked by the script).

## D6. One shared inference gateway, authenticated loopback
- Agents never see llama-server. `Gateway` listens on 127.0.0.1 only, each agent gets its
  own bearer token (Keychain), OpenAI-compatible subset (`/v1/models`,
  `/v1/chat/completions` streaming and not), bounded queue (one running request, up to 4
  waiting, then 429 with Retry-After), cancellation when the agent disconnects, 4 MB
  body limit and a `max_tokens` cap. No cloud fallback:
  if the model can't load the request fails with a reason.
- Memory budget: default min(75 % of unified memory, total − 8 GB) (16 GB on 24 GB),
  user-adjustable; a model whose estimate exceeds it is refused before loading.
- Idle unload after 15 minutes (setting); the model loads on first request.

## D7. Models: pinned catalog, consent, checksums; import-only entries used in place
- Downloads show size, license and source before starting and verify SHA-256.
- Import (Finder Open With, drag and drop) only accepts files matching a catalog entry
  by size and SHA-256, so size/license shown are true. Imported files are linked from
  the models folder, not copied (multi-GB files; the owner's model folder is read-only);
  deleting removes the link only.
- Muse Glimmer 30B Heretic IQ3_M is import-only (owner's test model, not offered for
  download). Open question for the owner: offer it in the public catalog or not.

## D8. Agents over the Agent Client Protocol; Hermes first
- Hermes Agent 1.0.1 speaks ACP (`hermes acp`): JSON-RPC 2.0 over stdio. ShadowCode is the
  ACP client: file reads/writes go through ShadowCode (path guard + approval cards),
  permission requests become default-deny approval cards, "always allow" is narrowed to
  once.
- Hermes isolation (found in the first UI run): private `HERMES_HOME` per connection,
  `HOME` passed explicitly, `XDG_*` inside the profile (Hermes otherwise writes a
  cross-profile lock to `~/.local/state/hermes`), models.dev catalog pointed at a closed
  loopback port, update and plugin checks off, telemetry off, its auto-started gateway
  given a 30 s idle exit and stopped by ShadowCode (pid, kind, home and argv verified).
- Muse = Meta's Muse Code CLI (`muse`), not installed here. Correction (coordinator,
  2026-12-15): Muse Code IS in the official ACP registry (muse-code 1.4.28; its ACP
  `initialize` answered in the 2026-12-14 compatibility report), so it belongs to ShadowACP
  (the registry-based ACP adapter), not a custom protocol. Shown as not connectable in this
  release with that reason. Grok = Grok Build (`~/.grok/bin/grok`, ACP): adapter
  exists; no live reply run (no go-ahead to use the owner's account). OpenClaw: detect
  only (M5). Dot = DotBot, github.com/stevederico/dotbot (MIT); spec in
  output/shadowcode-plans/DOTBOT_SPEC.md (stdio host, never `dotbot serve`, local provider
  only), scheduled with ShadowACP.

## D9. Transport-agnostic adapter boundary (coordinator note, 2026-12-15)
- `AdapterProfile` is data on each adapter: transport (native process, ACP stdio, MCP,
  REST, structured CLI, bridge, unknown), advertised session features
  (load/list/resume/fork/set_model), cancellation style, auth method, inference locality.
- `SupportLevel` gives the directive's states (Research Required, Available, Configured,
  Verified(date), Degraded, Unsupported) from detection + stored connection; Verified
  requires a dated passing end-to-end reply check.
- Cancellation never assumes a stop method: ACP `session/cancel` notification, pending
  permission requests answered "cancelled", then after 10 s the session's process is
  stopped by supervision.
- Not yet transport-agnostic (left for the ShadowACP step, too large for M1):
  `ConnectionConfig.executable` and `AgentRecord.executablePath` assume a local program;
  `AgentKind` is a closed enum (a registry-discovered agent needs an open identifier and
  stored display metadata); the wizard's Find step assumes an executable.
- Environment connections (ShadowBridge, M2): `ConnectionRole.environment` and the
  `EnvironmentConnection` protocol (projects, threads, delegation) exist so one can be
  added without changing the coordinator or the task contract. None ships in M1.

## D10. Durable tasks
- Task rows are written (state `queued`) before any side effect; transitions are
  transactional and checked against an allowed-transition table. On launch, tasks left
  `running` or `awaiting_approval` by an unclean quit become `interrupted` and are never
  re-sent (tested: restart recovery without duplicate side effects).
- Budgets per task: turns, tokens, wall-clock deadline (Settings › Agents). Pause holds
  new work per room; Stop cancels.

## D11. Secrets and logs
- Gateway keys in the login Keychain (service = bundle id, so the `.test` build never
  shares items with the real one). No API keys are needed in M1 (local model only); a
  Models & Accounts tab for cloud keys is not built (see MAC_PARITY).
- Error text shown to the user and stored task reasons and messages pass through
  `Redactor` (keys, tokens, bearer headers, the agent's own gateway key). Agent stderr
  is written to a mode-0600 log inside its private profile.

## D12. Helper supervision
- Every helper (llama-server, agents) runs under `shadowcode-watchdog`, which kills its
  child's process group when ShadowCode dies (kqueue NOTE_EXIT on the parent). Graceful
  stop: SIGTERM, grace period, SIGKILL. Verified: no leftover processes after quit in
  every UI run (`pgrep` checks in TEST_HISTORY).

## D13. Build output on the NVMe scratch folder (deviation)
- The brief asked for `/private/tmp/.../scratchpad/shadowcode-mac`. The system disk had
  under 10 GB free, so large output (Swift builds, llama.cpp, models, app bundles, UI-run
  homes) is in `/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build/`. Nothing is built
  inside the repository.

## D14. Artwork
- App icon: drawn in code (`AppIconArt`): dark glass tile, red corner brackets, chrome
  `</>`, Shadow family style. Muse, Dot, Grok: original concept badges drawn in code.
- Hermes and OpenClaw: their official MIT icons (owner-approved 2026-12-15), unmodified
  SVG masters rendered by NSImage; OpenClaw's tile colour and 86 % scale come from its own
  `icon.json`. Licenses in `THIRD_PARTY_NOTICES.md` and the bundle's `Resources/Licenses`.

## D15. Same bundle id and data folder as 2.x
- `com.shadowfetch.shadowcode` (2.x Tauri used the same id). 3.0 data lives in
  `~/Library/Application Support/ShadowCode/` beside 2.x's `config/ data/ state/`
  folders; names don't collide (`shadowcode.sqlite`, `Models/`, `Agents/`, `Logs/`).
  The `.test` build uses `ShadowCode.test/`. 2.x data is not read or migrated by 3.0.

## D16. History is never rewritten (1.5a)
- Removed agents are tombstones (`agents.removed_at`), not deleted rows: history keeps the
  sender's name and picture; `agents()` hides them, `agentDirectory()` includes them.
- Editing a prompt or regenerating a reply creates a `branches` row forking after the
  previous message; the new message/reply carries `branch_id` and `revision_of`. The room's
  `active_branch_id` selects the transcript; "‹ n of m ›" switches branches. Nothing stored
  is changed. Sessions are closed on a switch and new ones get the branch's history replayed
  (12,000 characters) so the agent sees the conversation the user sees.
- "Changed files" is one row per standardized path, latest change first, with every
  approved change kept underneath (`ChangedFiles.summarize`).

## D17. Room deletion is undoable for 30 seconds (1.5a)
- `deleteRoom` soft-deletes (`deleted_at`), cancels waiting/paused tasks and closes
  sessions; it is refused while an agent is acting. Purge happens after 30 s or at the next
  launch. The confirmation names what goes (messages, tasks, approval records, waiting
  tasks) and what doesn't (project files, models, agents). Archive is refused while work
  runs or waits, so nothing continues out of sight.

## D18. Approvals expire into a denial (1.5a)
- Each card has `expires_at` (Settings › Permissions, default 15 min). On expiry the
  request is recorded as expired and the agent is told "reject once"; nothing is ever
  approved automatically. Read-only autonomy denies every request at once and records it.
- Cards sit inline at the end of the conversation (the inspector is hidden by default per
  the kit); only the first waiting card takes ⌘⌫/⌘R/⌘Y.

## D19. Composer is an NSTextView bridge (1.5a)
- SwiftUI `TextEditor` can't tell Return from Shift-Return and breaks input-method
  composition when Return is intercepted. The bridge sends on Return only when no marked
  text exists, inserts a line on Shift-Return, and routes ↑↓/Tab/Escape to the mention list.
  Automatic spelling correction, text completion and substitutions are off (they changed
  "calc.py" to "calculate.py" in a live run); misspellings are still underlined.
- Mentions are structured (agent IDs picked from the list) and dropped at send if the
  "@Name" text was deleted. Drafts are stored per room, 600 ms after typing stops.

## D20. Measured, not estimated, model numbers (1.5a)
- "Measure Speed" runs a fixed ~400-token prompt and 128 generated tokens at temperature 0
  without prompt cache through the same admit/release queue agents use, and stores
  llama-server's own timings (fallback: wall clock), load time, footprint, hardware and
  settings. Unload is refused while a request is using the model.

## D21. Muse Code and DotBot go through ShadowACP (coordinator correction, 2026-12-15)
- Muse Code is in the official ACP registry (muse-code 1.4.28); DotBot is
  github.com/stevederico/dotbot (MIT, DOTBOT_SPEC.md). Both are scheduled with the
  registry-based ACP adapter work; the app says so instead of "not ACP"/"unidentified".

## D22. Progress only from the agent's own plan (1.5b)
- A task shows "Step n of m" and a determinate bar only when the agent sent an ACP `plan`
  (stored per task, migration 6). Otherwise it shows its real state and elapsed time; no
  invented percentages from turns or tokens.

## D23. Pause means "not sent yet" (1.5b)
- Only a queued (unsent) task can be paused; a running one can be stopped. A paused task
  stays paused through a room stop and resumes on demand. A run that loses the race with
  pause (or a terminal state) returns quietly instead of failing the task.

## D24. Memory review is its own action (1.5b)
- Proposed lessons ("Remember This…") stay Awaiting review until Approve; Reject keeps the
  record but never shares it. Editing never changes the review state. Every save is a new
  version with a reason ("Proposed from a message", "Edited", "Approved by you"); only
  approved, unexpired records reach agents. Export: Markdown or JSON
  (`shadowcode.memory.v1`) with state and provenance.

## D25. Quit and crash recovery records, never re-sends (1.5b)
- Quit with open work asks first. Quit (or the next launch after a crash, detected by the
  `app.running` setting) marks sent work failed with the reason and pauses unsent work;
  nothing is re-sent automatically because an agent may already have acted. The next
  launch shows a recovery banner only after an unexpected exit; failures go to the Inbox.
  The selected room is remembered.

## D26. Measured resources, polled only while visible (1.5b)
- Unified memory: total from `hw.memsize`, available from `kern.memorystatus_level`
  (macOS's free-memory percentage), ShadowCode from `phys_footprint` (TASK_VM_INFO), agents
  as the footprint of each agent session's process tree (`proc_listchildpids`, bounded),
  the model from the llama-server's footprint; "macOS and other apps" is the remainder.
  Generation speed is the delta of llama-server's `tokens_predicted_total` /
  `tokens_predicted_seconds_total` (`/metrics`) between polls; before an interval is
  measured, the server's own since-load average is shown and labelled so. Polling runs every
  2 s only while the menu bar popover or the Models page shows it.

## D27. Menu bar item, Quick Chat and notifications (1.5b)
- Menu bar item: AppKit `NSStatusItem` + `NSPopover`, on by default (Settings › General);
  while on, closing the window leaves agents working. SwiftUI `MenuBarExtra` was rejected:
  its window can't be opened through Accessibility on macOS 27 (FAILED_APPROACHES).
- Quick Chat: a non-activating floating `NSPanel` over any app, room picker, latest six
  messages with live streaming, Escape closes. Global shortcut via Carbon
  `RegisterEventHotKey` (no Accessibility permission), default ⌃⌥⌘Space, recordable or
  off; a refused registration is shown, not hidden.
- Notifications (task finished/failed, approval waiting) are off until turned on in
  Settings, which is the only place macOS's permission prompt can come from; they post only
  while ShadowCode isn't active. A pure planner decides what is news (tests).
