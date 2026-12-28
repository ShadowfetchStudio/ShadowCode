# Design decisions (ShadowCode 3.0 for Mac, milestone M1)

## 3.0.2 Mac · Build 1307

Use separate representations for an edited message and its recipient instructions. Preserve the exact objective. Prefer a complete matching attachment block, then recognize the list by its heading and file rows. Refuse ambiguous multiline edits before creating work. Message history alone cannot distinguish every typed list from a generated one.

Delay creation of the room editor until its draft read succeeds. Keep Quick Chat independent. Retain a pending focus request through window attachment and respect the order of Find and message-field requests. Tests should exercise both directions of the shortcut sequence.

## [Build 1301 · Evolution](../Shadowfetch-Review/22-EVOLUTION.md)

For WAL handoff, keep SQL permissions restricted on a lock-compatible descriptor. Bind checked recipients through edits and verify the exact set at dispatch. Preserve the prior installation on abort.


## 27 December 2026 · Build 1300 review

Group a draft body and its file references in a single transaction. If a writer is already running, use a savepoint to preserve unrelated edits. Compare the complete saved row with an exactly representable test time. Bind a picked participant to its ID. Ask for confirmation if names in the text would widen the audience, and check the roster at dispatch. Determine prompt eligibility before limiting history. Preserve visible revision neighbors and fetch interruption state without relying on the first 200 completed tasks.

Commit the starter draft with the first room. Protect historical senders from stale profile saves. Use temporary access for checks on a new local profile and confirm durable storage on connection. Account cleanup must preserve live events and pending retries. Give a standalone Markdown link a native control with the same opening policy. Keep diagnostic previews scoped to their originating view. The [correction log](../Shadowfetch-Review/15-CORRECTION-LOG.md) distinguishes proposed changes from measured behavior.

[25 December 2026 · Adversarial board](BOARD_2026-12-25.md) · The storage layer owns temporary files and retirement timing. A page ceiling and repeated-token guard terminate unbounded project discovery. The bridge saves the effective event mode. Invalid build arguments stop before signing identity selection. Older unmarked partial files are left alone. This trades possible disk use for protection of unrelated data.

[R28](CRUCIBLE_R28.md) · Capture the owning turn before suspension. Recheck its identity before requesting permission and dispatch. Index original tasks by correlation while preserving order and excluding revisions.

[Crucible R23](CRUCIBLE_2026-12-20_R23.md) · Reserve the longest matching name before excluding slash and backslash paths. This keeps a shorter participant name from matching part of a multiword path. Explicit selections still apply.

[Crucible R22](CRUCIBLE_2026-12-20_R22.md) · Establish a continuous deadline and request identity before opening a card. Check the wall-clock deadline again on the writer. Store nil decisions explicitly so early withdrawal remains observable.

[Round 20](CRUCIBLE_2026-12-19_R20.md#reviewing-changes-at-the-end-of-a-file) · Prepare the comparison off the main actor and cap only the labelled preview. Map the original conflict line to a comparison row. A retry can reclaim an interrupted transfer only after verifying the recorded ownership of the partial.

[Round 20](CRUCIBLE_2026-12-19_R20.md#making-room-for-the-next-decision) · Read inbox cards on the committed display connection. Keep decisions on the writer. Coalesce incoming refreshes and check for a newer reload before publishing. Preserve the selected-room task index and keep full edits out of the SQLite sort.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-while-another-editor-is-writing) · After handing the displaced descriptor to the monitor, compare its bytes and check the live file identity last. Use timestamps only to skip routine polls. Keep reservation and eligibility checks in the same transaction as the save journal.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-file-comparisons) · Compare a committed snapshot outside the coordinator and Store actors. Coalesce display refreshes after rapid decisions, but keep each approval decision and check the current writer state before applying a selected edit.

[Round 20](CRUCIBLE_2026-12-19_R20.md#restoring-the-sidebar-and-inspector) · Keep temporary panel visibility separate from the saved layout. The View commands, room toolbar and SwiftUI bindings share the same availability rules. Switching to Activity hides the inspector without rewriting the preference.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-tool-updates) · Use the existing display reader for long tool histories. Keep a single scheduled refresh for progress bursts and index calls by task off the main actor. Keep the 500 ms checkpoint gap. Two longer deferrals traded better draft medians for slower sends or more work left at shutdown.

[Round 20](CRUCIBLE_2026-12-19_R20.md#compact-library-recovery) · Use a scrollable recovery view with a selectable location. Offer a separate confirmation sheet only for an unreadable database. Neither pressing Return by default nor dismissing the sheet should move a file.

[Round 20](CRUCIBLE_2026-12-19_R20.md#short-drafts-and-long-transcripts) · Use a lazy read-only connection for the editor. A reader that protects sends from history work can still delay short reads behind a long one. Retain the display fallback if opening the connection fails.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-the-library-cannot-grow-or-open) · Represent a failed open as a separate scene with no fallback database. Only an unreadable closed library is eligible for a confirmed move. Rename the main file last and retain enough information to restore its companions or identify the remaining backup.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-a-file-while-working) · Register exports before suspending. Serialize generation and file replacement so two requests for one name finish in order. The diagnostics sheet owns its error and dismisses only after success.

[Round 20](CRUCIBLE_2026-12-19_R20.md#exports-and-draft-reads) · Open a temporary reader for each export and finish its transaction before encoding. Load drafts from the display reader. Prefer staged changes in the composer and skip cancelled tasks. Leave the preference writer alone.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-a-selected-agent-leaves) · Route all failed submissions through the same recovery handling. Keep the actual cause and its suggested action available. A recipient mismatch can strand the original just as a storage failure can.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Keep the default SQLite page size. The smaller pages moved one common synthetic workload above the hard checkpoint threshold and increased median checkpoint time across all four workloads. Preserve the existing migration and durability behavior.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · The app retains failed submissions only while their alerts await review. Subsequent ordinary errors retain the latest notice behind them. The alert names the room or Quick Chat. Neither original text is sent, persisted to a new location or copied without a user action.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Register delivery synchronously in the model. Use the same task handle to block a duplicate and wait for the result before asking the store how much work Quit would stop. Keep the error alert available on a failed save. Nothing resends automatically.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · The main-actor model tracks in-flight revisions by room and composer. The editor blocks repeated Return before its delivery task starts. Typing stays available. A storage failure holds the original text for an explicit copy action only while the alert exists. Use one result layout per prepared statement and rebuild it on recompile. Preserve full branching and edit history on any revision. Keep the installed application in place while preparing its previous copy. Pass identical compiler options to all test bundle products.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Use a lazy read-only WAL connection for task and conversation display. The single writer still owns admission, permissions, mutations and checkpointing. Retry a blocked hard checkpoint after 128 pages of growth or through the idle loop. Count the next refresh interval from publication. Starting that clock before a long query left the main thread with no interval between updates. The first event, tokens and approvals remain immediate. Use the adapter's discovery result for every connectable agent. A direct choice checks that one agent. Back opens the full gallery. File lookup runs off the main actor for entries without adapters. A manually selected copy keeps its path when another lookup finishes and must pass its own checks. Keep task and idle deadlines on ContinuousClock. Share the next wake-up so cancelling a completed turn releases its wait without leaving a new long sleep per turn. Replacing the earliest alarm is necessary only for an earlier deadline. Track sidebar status independently of the whole task list. Bind Command-Return to the selected agent's check only in Discover. Opening the sheet does not launch it. Use a partial revision index for non-NULL links. Build it before dropping the old index in one transaction. A failed conversion is logged and retried on reopen. Schema version 8 and message order stay unchanged.

[Round 19](CRUCIBLE_2026-12-19_R19.md) · Recovery tests compare ordered objectives and running transitions at every stage. Counts alone missed six altered stores.

[Round 16](CRUCIBLE_2026-12-18_R16.md) · Checkpoint the database log when writes pause, not inside the commit that crosses 1,000 pages. Commits only record the log size; the store checkpoints (passive) after 500 ms without a commit, and a commit still checkpoints at 8,000 pages so the log stays bounded. The next writer trims the log file to 4 MiB. Durability is unchanged. An endurance run that ends early must name its cause: the test reports stop signals and the script prints a verdict.

[Round 15 · build 924](R15_FOLLOWUP.md#recognizing-complete-replies--build-924) · Interpret a carriage return immediately and consume a following line feed once. Otherwise a server that holds the connection open can delay the final result. Keep the event bound after conversion.

[Round 15 · build 923](R15_FOLLOWUP.md#local-model-completion--build-923) · The gateway waits for a complete event with exactly one data field containing [DONE]. It marks completion before the final write, ends the upstream read and releases the slot. A closed socket alone cannot prove that the agent received the whole reply.

[Round 15 · build 922](R15_FOLLOWUP.md#live-queue-order--build-922) · Use the committed transition number to distinguish successive admissions of a message. An ID alone cannot distinguish the old place in line from the new one. Check the current number and start the turn in one transaction. Keep the lookup index compatible with schema 8.

[Round 15 · build 921](R15_FOLLOWUP.md#queue-order-and-version-recovery--build-921) · Keep queued IDs in FIFO order per room and agent. Validate the task version during admission and again at delivery. Switch versions separately from dispatch. Use one transaction for recovery and read committed work on Quit because visible tasks can lag. Async stream callbacks must not retain the owner that stores their continuations. End coordinator subscriptions during shutdown. Keep provider status subscriptions during idle model unloading.

[Round 15 · build 920](R15_FOLLOWUP.md) · When no agents are configured, show the agent picker and keep a local download optional. With a connected provider, proceed to the project or conversation. Show a model badge only if the active agents need that download.

[Round 15 · build 919](R15_FOLLOWUP.md) · Associate each live adapter with its starting agent and effective command permission. Recheck active membership and permission together after building the context. On change, stop before sending and ask for review. Only a NULL override inherits. Unknown autonomy is read-only. Comparing draft bytes protects visually identical source text.

[Round 15 · build 918](R15_FOLLOWUP.md) · Order explicit edits using the last persisted SQLite timestamp, including clear markers. Advance its representable seconds value on tied or backward clocks. Preserve the revision loaded by the composer. Check an ignored write for the same durable content before discarding anything pending. A different saved draft requires review.

[Round 15 · build 917](R15_FOLLOWUP.md) · Use an explicit setter closure for composer input. It stays synchronous and avoids a failing Swift 6.1.2 code generation path for the direct method reference. Retain the hosted compiler check.

[Round 15 · build 916](R15_FOLLOWUP.md) · Stage unsaved text per room on input, outside observation. Keep the original edit timestamp through the 600 ms debounce, disappearance and Quit. Only discard the revision that was saved or sent. Flush before shutdown and cancel termination on failure. The dispatch limit belongs at Send. Preserve UTF-8 bytes through SQLite and reject embedded nulls before dispatch. Quick Chat remains separate.


[Round 15 · build 915](R15_FOLLOWUP.md) · Clear visible room state synchronously on selection. Recheck the scope after asynchronous reads. During a sustained burst, group room refreshes up to 80 ms apart. Preserve direct token and approval handling.

[Round 15 · build 914](R15_FOLLOWUP.md) · Store the new branch, message, tasks and draft clear in one write transaction. Verify membership again before dispatch. Keep only an empty body and a timestamp after a clear so a delayed autosave cannot restore sent text.

[Round 15 · build 913](R15_FOLLOWUP.md) · Use a transaction for one membership change and keep revision checks for whole-room edits. Verify the effective accessibility name of the toolbar icon in a running package.

[Round 15 · build 912](R15_FOLLOWUP.md) · Limit recovery to one compensating swap and surface every retained copy. Observe a stable stamp across periodic checks before publishing a late write. Inspect immediately at expiry, quit or eviction. Stream delayed copies in 256 KiB chunks.

[Round 15 · build 911](R15_FOLLOWUP.md) · Quote each historical body separately and bound context before appending the current message. Place recovery notes on the history side. Preserve message-only transports and the original stored text.

[Round 15 · build 910](R15_FOLLOWUP.md) · Establish the displaced-file stamp after unlink and check again after reading the proposal. Transfer each retired descriptor into the bounded room monitor before any await, including compensating exchanges.

[Round 15 · build 909](R15_FOLLOWUP.md) · Read the transcript and revision groups from a single message list. Combine room refreshes while preserving the most recent request. Keep approval controls at the end with an edge scroll position. A change of file metadata triggers a digest comparison before reporting a recovery.

[Round 15 · build 907](R15_FOLLOWUP.md) · Resolve aliases on the way to a project, while requiring an unlinked regular file with the saved identity at the leaf. Keep a relative path and the activity under one transaction.

[Round 15 · build 905](CRUCIBLE_2026-12-17_R15.md) · Hold every displaced file open, remove it, then read it once more; put late bytes back or keep them beside the file. Report a save only while the file keeps ShadowCode's inode, size and modification time. Copy ACL and extended attributes with direct calls rather than `fcopyfile`.

[Round 14 · build 904](CRUCIBLE_2026-12-17_R14.md) · Reserve one turn per room and agent until the run unwinds. Consult persisted state before dispatch and stop draining on shutdown.

[Round 14 · build 903](CRUCIBLE_2026-12-17_R14.md) · Require a single-link regular file, a nonblocking exclusive advisory lock and atomic exchange. Check identity and bytes before publication and during rollback. Stop with a recovery path on an ambiguous rollback.

## Round 13 · Serialize helper writes and closure

Reject new work under the state lock. All writes recheck the state on the writer queue. Close the input once on that queue and keep the pipe alive until then. Calling close directly could invalidate a checked handle. Holding the state lock during a write could prevent Stop from reaching a blocked reader.

## Round 12 · Guarded replacement and bounded journal

Replace a reviewed file by writing the new bytes beside it and exchanging the two with `renamex_np(RENAME_SWAP)`. The displaced bytes must equal the bytes that were reviewed, or the other program's file is exchanged straight back and nothing is recorded. Volumes without the exchange fall back to compare-then-rename. Applied decisions beyond the 20-entry Undo list become `settled`: their text is dropped and the row only keeps the review closed. Undone rows beyond 20 are removed, and deleting a room removes its decisions. The watchdog returns as soon as the helper's process group is empty instead of sleeping a fixed 200 ms.

## Round 11 · Previously approved decisions

Filter active decisions by room and conflict ID. Preserve approval history and the ability to review after Undo. The display limit for recent Undo actions must never decide whether a conflict is active.

## Round 10 · Saved conflict resolutions

Write each resolution to SQLite as `applying` before replacing the file, then close its approvals and mark it `applied` in one transaction. If recording fails, restore the original bytes and report the error. Undo reads this saved history, so it survives a relaunch. On launch, an `applying` record is dropped if the file still has its earlier bytes and kept as undoable otherwise. External writes between the final comparison and the replacement still need separate work.

## Round 9 · Stale review decisions

Reserve each conflict while resolving it, then rerun detection against the current approvals before replacing bytes. A second window can outlive the first decision and Undo. A stale choice now asks the reviewer to refresh. This guard covers one coordinator. External writes and interruption between disk and database operations still require separate recovery work.

**Round 8 · local edits and retries** · Abort conflict writes when the latest bytes cannot be reconstructed exactly or touch disputed lines. Retain Undo until atomic replacement succeeds. Find previous retries by the original correlation and dependency across the entire room history. See [the regression record](CRUCIBLE_2026-12-17_R8.md).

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
  re-implemented following the engine's proven patterns (`REPO_AUDIT.md` `2): durable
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
  off; a refused registration is shown, not hidden. macOS does not refuse a shortcut that
  another app holds (KNOWN_ISSUES 20), so no warning can come from that: the caption says
  so, and to choose another when Quick Chat stays closed or the other app responds too.
- Notifications (task finished/failed, approval waiting) are off until turned on in
  Settings, which is the only place macOS's permission prompt can come from; they post only
  while ShadowCode isn't active. A pure planner decides what is news (tests).

## D28. One model slot, shared fairly (1.6)
- Every local agent reaches the model through ShadowCode's gateway, which holds exactly
  one slot over one llama-server (`--parallel 1`): one request generates, the rest wait.
- The line is fair (`FairQueue`): each agent has its own first-in-first-out line and the
  slot goes to the lines in turn, so one busy agent can't starve another. Bounds: 3 waiting
  per agent, 12 in total; past them the agent gets HTTP 429 with Retry-After (backpressure;
  agents retry) and the Activity log notes it.
- The model is resolved when a request is served, not when it is queued; only the slot
  holder touches the provider. Switching models while requests wait therefore loads the new
  model only after the running request is done, and two models are never loaded together.
- Context budget per agent (agent profile: whole context, 8K, 16K, 32K or 64K tokens;
  setting `agent.<id>.context_budget`). The gateway counts the prompt the way the model
  sees it (llama-server `/apply-template`, then `/tokenize`, a few ms), keeps an eighth of
  the budget (64 to 1,024 tokens) for the reply, refuses a prompt that doesn't fit with
  `context_length_exceeded` and a notice in the agent's room, and clamps `max_tokens` to
  what is left. Agents are told the budget as their context length when they start.
- Memory pressure: a `DispatchSource` memory-pressure source (normal/warning/critical).
  Under warning or critical no model is loaded (503 `memory_pressure`, with a notice saying
  why and what to do); a model already loaded keeps serving, because unloading it would
  only make the next request load it again.
- Stopping an agent's last task drops its waiting requests and stops its generating one,
  even if the agent doesn't hang up by itself; a waiting request whose client disconnects
  leaves the line at once.
- The queue (holder, waiting entries in serve order, pressure) is published as an event:
  Activity and the room's task strip say "Waiting for the local model (2nd in line,
  behind Hermes)", and the menu bar monitor and Models list the line.
- Not chosen: llama-server `--parallel N` with several slots. It splits the context
  between slots (each agent would get 1/N of it) and multiplies KV-cache memory; on 24 GB
  with a 13 GB model one slot with a fair line is the honest choice.

## D29. OpenClaw adapter (1.6)
How another app can drive OpenClaw 2026.12.8 (read in its source and docs, checked live):
- Supported routes: the Gateway WebSocket protocol (docs/gateway/external-apps.md; the full
  API, with a device-signature handshake) and `openclaw acp` (docs/cli/acp.md), an Agent
  Client Protocol bridge onto the same Gateway. Embedding guidance:
  docs/gateway/embedding.md (supervise `openclaw gateway run`, use RPC, not state files;
  exit code 78 means a configuration error).
- Chosen: the ACP bridge, because ShadowCode already speaks ACP. It gives initialize,
  session/new, prompt, `session/cancel`, list/resume/close and a partial load; streaming
  `agent_message_chunk`, thoughts, `tool_call`/`tool_call_update` (rawInput has the full
  parameters), `usage_update`, `session_info_update`. Per-session MCP servers are refused,
  so ShadowCode sends none. The bridge uses no client fs/terminal methods.
- Authentication: the bridge authenticates to the Gateway with the Gateway token
  (`OPENCLAW_GATEWAY_TOKEN` in the environment) and pairs as a local device; silent local
  pairing needs that shared token, which only ShadowCode has (OpenClaw's default
  `autoApproveLocal`). The model provider key is the agent's own ShadowCode gateway token,
  substituted from the environment (`${SC_MODEL_KEY}`), never written to disk.
- Permissions: the bridge relays only exec (shell command) approvals as
  `session/request_permission` (src/acp/permission-relay.ts); plugin approvals and file
  changes are not relayed. ShadowCode therefore loads its own OpenClaw plugin
  (`shadowcode-guard`, written into the agent's private profile at each start) which uses
  the documented `before_tool_call` hook: reading tools pass, write/edit/apply_patch wait
  for ShadowCode's answer through a gateway route (`POST /shadowcode/v1/tool-approval`,
  authenticated with the agent's own token), and every other tool is blocked. The hook's
  timeout is raised to OpenClaw's maximum (10 minutes); an unanswered change is then
  blocked. Any error reaching ShadowCode blocks the tool (fail closed). The question is
  matched to the session by the Gateway session key `agent:main:acp-bridge:<ACP id>`;
  unknown sessions and another agent's token are denied. ShadowCode builds the diff from
  the tool's parameters (write: whole file; edit: replacements applied to the current file;
  apply_patch: per-file hunks) and refuses changes outside the project, as for Hermes.
- Model: `models.mode replace` with one provider (ShadowCode's gateway), no fallbacks, and
  the plugin's `before_model_request` hook throws for any other provider, which fails the
  request without sending it (fail closed).
- Closed by configuration: Gateway `mode local`, `bind loopback`, token auth, Tailscale
  off, Control UI off, SSH pairing off; mDNS/Bonjour off; no channels
  (`OPENCLAW_SKIP_CHANNELS`, none configured); update check and auto-update off; telemetry
  off (`telemetry.enabled false`, `DO_NOT_TRACK`); only the guard plugin may load
  (`plugins.allow`), memory slot empty (the default memory plugin starts a background
  "dreaming" job); tools: profile `minimal` plus read/write/edit/apply_patch, with web,
  UI, messaging, nodes, automation, sessions, media, memory, cron and the Gateway tool
  denied. Commands only when the user allows them: then `exec` with `tools.exec.mode ask`
  (OpenClaw's own approvals, relayed over ACP; not exercised live in 1.6).
- Loopback check: OpenClaw binds both 127.0.0.1 and [::1] for `bind loopback` (also with
  `bind custom` + 127.0.0.1, checked during exploration). Both are loopback; the live test
  asserts with lsof that every listener is one of them and that no established connection
  leaves the machine.
- Isolation: HOME, OPENCLAW_HOME, OPENCLAW_STATE_DIR and OPENCLAW_CONFIG_PATH point into
  the agent's folder; `~/.openclaw` is never read. OpenClaw writes its bootstrap files
  (AGENTS.md, SOUL.md…) into a private workspace in that folder, not the project.
- Processes: one Gateway per OpenClaw agent, under the watchdog, on a random loopback port
  with a random token that exists only in the environment; refcounted by the agent's
  sessions, stopped 20 s after the last one closes, when the agent is removed, and at quit.
  Stopping snapshots the process tree first and kills survivors that left the process
  group (checked by identical arguments, so a reused pid isn't touched).
- Install: detection finds ShadowCode's own copy (`<data>/Runtimes/openclaw`) or an
  `openclaw` on the usual paths with a supported Node.js (`>=24.16 <25 || >=26.1`). With
  none, the wizard offers "Set Up from Archive…": the owner's offline archive is checked
  against pinned SHA-256 checksums (OpenClaw also against the archive's SHA256SUMS.txt;
  Node.js against the publisher checksum recorded in the owner's archive manifest),
  unpacked with /usr/bin/tar into a staging folder, run once (`--version` of Node and the
  package version), then moved into place. No network download is offered in 1.6.
- Connected only after a real reply (the same connection check as Hermes).

## D30. ShadowBridge stage 1: read-only T3 Code over its official MCP (M2)
What T3 Code 0.1.16 offers another app (read in its source at tag v0.1.16 and
docs/user/outside-agents.md, checked against an isolated throwaway server):
- One external interface: the MCP endpoint `<origin>/mcp` with OAuth 2.1 (dynamic client
  registration, PKCE S256 only, `iss` on the redirect, resource indicator, revocation; no
  refresh tokens; access tokens last 30 days). The person approves on T3 Code's own
  `/connect-agent` page, with a pairing code or a signed-in browser, and picks an access
  level: Read only (`orchestration:read`), Supervised, Auto-accept edits, Auto, Full access.
- MCP 2026-07-28 with the Events extension (`events/list`, `events/poll`, `events/stream`
  over SSE with cursors and 30 s heartbeats). Events: run settled (with outcome), needs
  input (approval or question), input resolved, plus guest/PR/workflow events. No event
  when a thread starts.
Chosen:
- **Read only and nothing else.** ShadowCode asks for Read only, checks the granted scope,
  and if T3 Code granted more it revokes that token and the check fails ("choose Read only").
  The client also keeps its own allow-list of eight read tools (`T3ToolPolicy.readOnly`)
  and refuses anything else before sending it; T3 Code refuses writes too
  (`capability_denied`, verified live). Belt and braces: tools/list shows all 67 tools to a
  read-only client, so the list can't be trusted as the boundary.
- **Sign-in through the browser with a loopback redirect** (`http://127.0.0.1:<random>/callback`,
  NWListener, local connections only, one callback, state compared in constant time, `iss`
  must match). T3 Code accepts loopback redirects on any port. No embedded web view: the
  person approves in T3 Code's own page in their browser, where their T3 session lives.
- **Same-host rule.** The authorization server, its endpoints and the MCP URL must share the
  host; `http` only on loopback. A pasted URL can't send the token elsewhere.
- **Project scope chosen by the person, none preselected.** Only shared projects are listed,
  streamed (event filter `projectIds`), stored or read; `threadDetail` refuses a thread
  that isn't in a shared project. Project names and folders of all projects are shown only
  in the chooser.
- **Token only in the Keychain** (account `t3bridge.token`); the database holds the
  connection description (address, client ID, scope, expiry, server version, project
  scope) under `bridge.connection`, cursors under `bridge.cursor.<event>`, and the read
  model in three tables (migration 7). Disconnect revokes in T3 Code, deletes the Keychain
  item and clears all bridge rows and settings.
- **Following:** one SSE stream per event type (three), resumed from its cursor after a drop;
  one supervisor with capped jittered backoff (1, 2, 4 … 60 s, ±20 %); 401 or "Access
  revoked" ends in `expired` with no retries. Because there is no thread-started event, the
  thread list is also polled: every 20 s while Mission Control is on screen, every 120 s
  otherwise. A server without the Events extension is polled only (shown as such).
- **External IDs are T3 Code's own** (`mcp:…`, `mcp:launch:<hash of clientRequestId>`), kept
  in `bridge_threads` with first-seen time so they survive restarts and show while offline.
- **Stage 2 types now, not wired:** `DelegationRequest` (idempotency = T3's
  `clientRequestId`), permission ceiling (Supervised by default), budgets, `DelegationState`
  transitions, `CompletionEvidence` (build, tests, and a review by a different provider)
  and `DelegationPolicy` refusals (recursion, modes above the ceiling, per-room limit, a
  second writer without a worktree). Delegation needs the owner's go-ahead.
- **Not done on purpose:** reading T3 Code's database or `~/.t3/userdata`, private
  WebSocket/RPC APIs, UI automation, or any change to T3 Code. The MCP URL is pasted by the
  person (T3 Code › Settings › Sharing & access); `t3 status --json` doesn't expose it.

## D31. Grok Build as "Grok", and the Actions toolbox design (M3; first slice built, see D40)

Grok Build 1.0.112 (grok-4.7) verified live with the owner's sign-in (LiveGrokToolsTests,
2026-12-15): web search and fetch (it asks before each fetch, per URL), approved edit,
denied edit (file unchanged), Stop within ~0.05 s, and a reply afterwards. Facts learned:
* Edit requests carry no ACP `diff` content, only `rawInput` (`variant` Write /
  SearchReplace with `file_path`, `content` or `old_string`/`new_string`/`replace_all`).
  ShadowCode builds the card's diff from it (`RawInputPreview`).
* After a denial Grok ends the turn `cancelled` (`cancellationCategory:
  PermissionRejected`); ShadowCode reports it as `denied`, not "Stopped by you".
* Usage is in the result's `_meta` (inputTokens/outputTokens), not `usage`.
* Options include allow_always ("always allow swift.org for this project", "allow edits in
  project/ for this session"); ShadowCode still answers allow_once only.

Actions toolbox, as designed (paused 2026-12-15 by the owner's onboarding priority; the
first slice, without Brave, Buffer and OpenClaw, was built after stage 3, D40):
* One `ActionService` (Kit) with `create_document` (native PDF: block Markdown parser plus
  inline `AttributedString(markdown:)`, CoreText pagination into a CGPDF context, Letter or
  A4 by locale, title/date header, page numbers, metadata; saved under
  `<data>/Documents/<room>/` with a .md copy), `web_search` (Wikipedia, no key; Brave with
  the owner's key from the Keychain), `web_fetch` (http/https only, private/loopback/
  link-local addresses refused after resolution and on every redirect, 2 MB and 20 s caps,
  ephemeral session without cookies, HTML reduced to text), and `social_post` (Buffer).
* Delivery: Grok and Hermes get ShadowCode's tools as an HTTP MCP server in `session/new`
  `mcpServers` (both accept it: Grok advertises `mcpCapabilities.http`; Hermes 1.0.1
  `acp_adapter/server.py` `_attach_session_mcp`). The route lives on the existing loopback
  gateway (always started at bootstrap) with a per-session random bearer token mapped to
  room:agent and revoked when the session closes. OpenClaw (no per-session MCP) gets the
  same tools from the guard plugin (`api.registerTool`) calling `/shadowcode/v1/action`
  with its gateway token and session key, as the tool-approval route does.
* Every action is an approval card; web research may offer "allow web research for this
  task" (a ShadowCode-side grant, task-scoped, read-only network); posting is allow-once
  only and the card shows the exact text, channel and account.
* Approval waiters must be keyed by approval ID (now per task), and the store must only
  move a task back to running when no other approval of it is pending.
* Buffer's official MCP: `https://mcp.buffer.com/mcp` (the only official endpoint per
  developers.buffer.com), Streamable HTTP, OAuth only: RFC 9728 metadata names
  `https://auth.buffer.com` (authorize `/auth`, token `/token`, dynamic registration `/reg`,
  PKCE S256, public client, `resource` parameter, scopes incl. `posts:write`,
  `account:read`, `offline_access`). The T3 OAuth code (DCR + PKCE + loopback) generalises
  to it. Tools: get_account, list_channels, get_channel, list_posts, get_post, create_post,
  edit_post, delete_post, ideas, templates. Rate limits shared with the API key, 429 with
  Retry-After. Contract tests use a fake; live posting waits for the owner per run.

## D32. Onboarding and the agent directory (M3, owner priority 2026-12-15)
Owner: "for the app and for people who download it I want onboarding to be very simple.
Connect grok bot to hermes, open claw and the other half dozen rank by popularity. Make sure
that all open source options use their own logo and icons in the app." Spec:
`output/shadowcode-plans/ONBOARDING_SPEC.md`.
- **One directory, one source of truth.** `AgentDirectory` (ShadowCodeKit) lists every
  agent once: "Your subscriptions" (Grok, Grok Bot) first, then open source ranked by
  GitHub stars measured 2026-12-15 (OpenClaw 396k, Hermes 273k, OpenCode 233k, AutoGPT
  189k, Pi 127k, OpenHands 96k, Open Interpreter 69k, goose 58k, nanobot 51k). Onboarding
  and Agents both read it. Support is explicit per entry: Supported (an adapter that
  passed live tests), Coming soon, or Not supported with a reason (AutoGPT: a
  Docker-hosted web platform with no local agent interface). Nothing says Supported before
  its live Qwen3 4B test (reply, approved edit, denied edit, cancel).
- **Detection never runs anything.** `AgentLocator` only checks for executable files in
  ShadowCode's runtimes, each agent's documented install folders, the usual user bins,
  PATH and Homebrew. For supported kinds the adapter's own `detect` decides, so onboarding
  and Add Agent can never disagree (they did once: PATH found `grok` that the adapter
  didn't accept).
- **Five steps, fewer when they don't apply.** Welcome → Choose → Local model → Connect →
  First room. The model step appears only when a chosen agent thinks with a local model
  and none is installed. *Deviation from the spec order* (connect before model): a
  local-model agent can't answer its check without a model, so asking for the model first
  avoids a guaranteed failure and a second pass. Skip Setup is on every step; Agents ›
  Set Up Agents and the Agents menu reopen it. Connected only after a real reply
  ("It replied in 47.0 s"); failures say one sentence and offer one fix (Sign in to Grok,
  Check Again, Open Models). The Grok sign-in button runs Grok Build's own `grok login`
  only on a click. The first room gets the connected agents and a starter prompt that
  waits in the composer: nothing is sent until the person presses Send.
- **Logos.** Every open-source entry shows its official logo, unmodified, from a pinned
  commit with its SHA-256 (THIRD_PARTY_NOTICES), following each brand page (no
  recolouring, no words beside the logo, no implied endorsement). Marks without their
  own tile sit on a plain backing (white or grey, or the system fill the project's own
  macOS icon definition names). AutoGPT (logo only under the Polyform Shield platform
  licence), Grok and Grok Bot (no xAI licence) get neutral tiles. Unsupported tiles keep
  full-strength logos; their state is a word ("Coming soon"), not dimming.
- **Quit with a sheet open** (bug found here, existed before): SwiftUI's Quit item didn't
  reach the app delegate while a sheet was up, and calling `NSApp.terminate` from a
  main-actor Task deadlocked (AppKit's `_shouldTerminate` spins a nested run loop waiting
  for `.terminateLater`, while the shutdown needs the main queue). The app now owns the
  Quit command: `AppModel.quit()` closes any sheet, then terminates from a run-loop timer.

## D33. Grok Bot through its official routes only (M3, GROKBOT_SPEC)
- **Out: the routine webhook.** The person asks Grok Bot for a routine with a webhook
  trigger and pastes its URL and key into ShadowCode (Agents › Grok Bot, Add Agent, or
  onboarding). The key goes only to the Keychain (`grokbot-key.<agent>`), is never shown or
  logged, and is redacted from errors; the URL is a setting. HTTPS only (plain HTTP only to
  loopback, for the contract tests); no cookies, no cache, an ephemeral session.
- **Only the person's words leave the Mac.** For agents reached over the internet through a
  webhook (`transport == .rest`), the coordinator sends the message alone: no project
  path, workspace memory or room history. The body is `{shadowcode_task, task_id, nonce,
  room, objective, deliver_to, how_to_deliver}`.
- **Back: a drop folder.** `~/ShadowCode Drop/Grok Bot/<task id>/`, created 0700, watched
  with a kqueue vnode source (FSEvents isn't needed for one directory) plus a 5-second
  re-check. A result is accepted only when `result.json` (regular file, ≤ 64 KB) echoes
  the task ID and the one-time nonce (constant-time compare). Then `result.md` (≤ 1 MB,
  UTF-8, not a link) and up to 20 attachments (pdf, md, txt, png, jpg, csv; ≤ 25 MB each;
  content must match the type; names sanitized) are copied into the agent's own profile
  folder, and the room shows the Markdown with links to those copies. Everything else is
  listed as ignored and logged.
- **Links in agent text** now open only through `LinkPolicy`: web and mail links, and files
  inside ShadowCode's data folder with a viewable type. A link can't launch an app, run a
  script, reach another folder or fire a URL scheme (including `grokbot://`).
- **Honest limits.** 200 means "a run started". There's no official cancel or progress:
  the room shows "Sent to Grok Bot · waiting for its result"; Stop says Grok Bot may still
  finish the run in its own app; after 30 minutes the task fails with "No result came
  back". ShadowCode enforces Grok's documented limits (200 runs an hour per routine, 300
  in total) before sending, and explains 401/403/404/429 in one sentence each.
- **Connected only after the round trip.** The check sends a tiny task whose result must
  come back with the right ID, nonce and check phrase. That needs the owner's routine and
  Grok Bot's local execution, so the live run waits for the owner.
- **Identity.** An original slate badge (a result arriving in a tray); no xAI marks.
- **Never:** cookies or session reuse, Accessibility driving of Grok Bot, reading
  `~/.grokbot`, automatic deep links, or an agent entering the key.

## D34. OpenCode over ACP, and Install from a pinned official release (M3 stage 3)
- **Route.** `opencode acp` (ACP v1 over stdio), verified against OpenCode 2.5.1's own docs
  (`cli/acp.mdx`, `permissions.mdx`, `config.mdx`, `providers.mdx`) and its source
  (`packages/cli/src/server-process.ts` for the environment flags). Session load, list,
  resume and fork are advertised; `session/cancel` ends the turn as cancelled and rejects
  pending permissions.
- **Private profile, never the person's OpenCode.** Each agent gets
  `<profile>/opencode.json` (0600) passed with `OPENCODE_CONFIG`, plus its own XDG config,
  data, state and cache folders inside the profile, so `~/.config/opencode` and OpenCode's
  saved logins are never read or written. `OPENCODE_DISABLE_PROJECT_CONFIG=1` because a
  project's `opencode.json` overrides the global one and could turn approvals off (the live
  test plants a permissive one and checks edits still ask). Models fetch, free models,
  auto-update and Claude Code import are off.
- **Local model only.** One custom provider, `shadowcode`, using OpenCode's bundled
  OpenAI-compatible package pointed at the gateway (`baseURL`), with the gateway token in
  the environment (`SHADOWCODE_GATEWAY_KEY`), never in the file. `policies` deny every
  provider and allow only `shadowcode`. Live: no non-loopback connection from OpenCode.
- **Permissions (last match wins):** `*` ask; read, glob, grep, question allow; edit ask;
  shell ask when commands are allowed in Settings › Permissions, otherwise deny; web
  fetch, web search and image generation deny; outside the project ask. ShadowCode's own
  approval card shows the diff; Read only autonomy rejects with OpenCode's `reject_once`.
- **Install.** A tile can offer Install only for a release pinned in
  `RuntimeInstall.pinned`: the publisher's own GitHub asset with its exact size and
  SHA-256 (cross-checked with the release's SHA256SUMS and GitHub's digest). Nothing is
  fetched until the click; the panel names the version, size and source first. The
  download is HTTPS only (loopback HTTP for tests), lands in `Runtimes/.downloads`, must
  match size and checksum, then unpacks (`ditto`/`tar`) into a staging folder. The program
  must be a regular file inside the archive and answer `--version` with the pinned
  version under a temporary HOME. Only then does it replace `Runtimes/<agent>`. A failure
  leaves the previous install untouched and no partial folders. "Use My Archive…" runs
  the same checks on a copy the person already has (only read). Detection looks in
  `Runtimes/<agent>/bin` first.
- **Supported** after the live Qwen3 4B run passed twice: reply, approved edit (diff on the
  card, file unchanged until approval), denied edit (byte-identical), Stop (cancelled in
  under 0.03 s, then still answers), no survivors after quit.
- **Avatar.** OpenCode's own logo (brand kit square), the same one the directory shows.

## D35. Pi over its RPC mode, with ShadowCode's own approval gate (M3 stage 3)
- **Route.** `pi --mode rpc` (JSONL records on stdio, LF framing; Pi 1.10.0 docs `rpc.md`,
  `rpc-commands.md`, `json.md`, `rpc-extension-ui.md`). `PiRPCSession` waits for
  `get_state`, sends `prompt`, streams `message_update` text and thinking, shows
  `tool_execution_start/end`, ends the turn at `agent_settled` (`aborted` → cancelled),
  sums assistant `usage`, and stops with `abort`. Pi isn't ACP, so this is a second
  session type beside `ACPSession`.
- **Approvals Pi doesn't have.** Pi's security page says it doesn't ask before tool calls.
  ShadowCode loads only its own extension (`--no-extensions -e shadowcode-gate.js`,
  written into the profile): at Pi's `tool_call` hook every edit, write and command, and
  every read, grep, find or ls outside the project, waits on
  `ctx.ui.select("shadowcode-approval:<toolCallId>", ["Allow once", "Reject"])`. In RPC mode
  that becomes an `extension_ui_request`. ShadowCode builds the card from the same call's
  `tool_execution_start` arguments (sent before the hook), with a diff from
  `RawInputPreview`. Only the exact answer "Allow once" runs the call; anything else,
  including a withdrawn or cancelled dialog, blocks it. A request for a call ShadowCode
  never saw is refused, and any other extension dialog is answered `cancelled`.
- **Private and local.** `--agent-dir <profile>/agent` holds Pi's settings, logins, models
  and sessions (`~/.pi/agent` is never read). `models.json` has one provider, `shadowcode`
  (openai-completions at the gateway; `apiKey: "$SHADOWCODE_GATEWAY_KEY"` read from the
  environment). Pi runs with a minimal environment, so it has no cloud keys, and
  `PI_OFFLINE=1`. `--no-approve` plus `defaultProjectTrust: never` mean a project's `.pi`
  settings, extensions, MCP and skills never load (the live test plants one that would
  write a marker). Also `--no-mcp`, `--no-skills`, `--no-prompt-templates`, `--no-themes`
  and `--no-session`. Tools: read, grep, find, ls, edit and write, plus bash only when
  commands are allowed, and then it still asks.
- **Detection.** `pi` is a common name, so a program counts only if Pi's own `package.json`
  (`@earendil-works/pi-coding-agent`) sits beside it or in the package it links into.
- **Install.** Pi's release is a folder (the program loads its assets, native prebuilds and
  WASM from beside itself), so `RuntimeRelease.keepFolder` keeps `pi/` whole under
  `Runtimes/pi`. Pinned: v1.10.0 `pi-darwin-arm64.tar.gz`, 48,220,918 bytes, SHA-256
  f62b267c…1f8f.
- **Supported** after `LivePiTests` passed twice on Qwen3 4B; the outside-the-project read
  gate was also checked live (asked, refused, no contents returned).

## D36. goose over its ACP server, in Manual Approval mode; Open Interpreter not supported (M3 stage 3; Open Interpreter part superseded by D37)
- **Route.** `goose-acp --with-builtin developer`, goose's dedicated ACP server (v1.63.0
  `crates/goose/src/acp/server.rs`, `tool_calls/conversion.rs`; docs
  `environment-variables.md`, `providers.md`, `goose-permissions.md`). It runs on
  `ACPSession` like Hermes, OpenClaw, Grok and OpenCode.
- **Approvals.** goose defaults to Autonomous (no asks), so ShadowCode sets
  `GOOSE_MODE=approve`: every tool call asks. goose's asks carry the tool kind "other" and
  only `rawInput` (write: `path` + `content`; edit: `path` + `before`/`after`; shell:
  `command`). `ACPSession` now builds the diff from `rawInput` even when the kind is
  unspecified, calls the ask an edit if it has a diff and a command if it has `command`, and
  adds "Outside the project folder: <path>" when it points outside. `RawInputPreview`
  understands `before`/`after`.
- **Private and local.** `GOOSE_PATH_ROOT=<profile>/goose` (config, data and state; never
  `~/.config/goose`), `GOOSE_DISABLE_KEYRING=1` (never the Keychain), the OpenAI provider
  pointed at the gateway (`OPENAI_HOST`, `OPENAI_BASE_PATH`, token as `OPENAI_API_KEY` in
  the environment only), telemetry and AI session naming off, minimal environment.
- **No HTTPS.** goose downloads the models.dev catalog (about 7 MB) at every start-up with no
  setting to stop it (`crates/goose/src/model_catalog.rs`). The first live run caught it in
  goose's data folder. ShadowCode sets `HTTPS_PROXY=http://127.0.0.1:9` (nothing listens)
  with `NO_PROXY` for loopback: goose uses its bundled catalog, the plain-HTTP loopback
  gateway is unaffected, and no HTTPS request can leave. The live test checks that no
  catalog was written.
- **Install.** Pinned: v1.63.0 `goose-acp-aarch64-apple-darwin.tar.gz` (member
  `goose-acp`), 9,167,276 bytes, SHA-256 08586c0d…8783, from github.com/aaif-goose/goose.
  The goose desktop app alone doesn't count; detection looks for `goose-acp`.
- **Supported** after `LiveGooseTests` passed on Qwen3 4B four times (twice before the
  HTTPS change, twice after).
- **Open Interpreter: Not supported.** Checked at rust-v0.0.71 (`codex-rs/acp-server/src/lib.rs`):
  its ACP permission requests carry only a title and a reason. There is no path, diff or
  command, and a file change is titled "File change". ShadowCode couldn't show what the person
  would approve. Those details exist only in its Codex app-server protocol, which would be a
  third session type; that route waits for the coordinator's decision. **Superseded by D37**
  (the owner chose the app-server route: "Build it").

## D37. Open Interpreter over its Codex app-server protocol (M3 stage 3; supersedes the Open Interpreter part of D36)
- **Decision.** The owner chose to build it ("Build it"). Open Interpreter (Apache-2.0, a
  Codex fork; pinned rust-v0.0.71) runs as `<program> app-server`, the third session type
  beside ACP and Pi's RPC: `AppServerSession`. JSON-RPC without the "jsonrpc" field, one
  message per line on stdio; `initialize`, `initialized`, `thread/start` (cwd, approval
  policy on-request, ephemeral), then `turn/start` and `turn/interrupt`. Checked against
  the schema its binary generates and its docs (config-reference, providers, harness,
  permissions, sandbox).
- **Approval cards.** A change's path and unified diff arrive in the fileChange item
  (`item/started`, `item/fileChange/patchUpdated`); the approval request names only the
  item. ShadowCode keeps each item's changes and builds the card from them: for an update
  the hunks are applied to the file as it is now, so the card shows the whole file before
  and after (if the hunks don't match, the changed lines with a note saying so); adds,
  deletes, moves and paths outside the project are spelled out. A request that also carries
  `grantRoot` (write access under a folder for the rest of the session) is declined without
  a card and logged as "Declined: asked for blanket write access to <root>": nothing verifies
  that "accept" would stay limited to the one change (coordinator review of 3170bf1). Commands show
  the exact command line and folder. A request whose change was never described, or a
  command with no text, is declined without a card; commands are declined without asking
  unless Settings › Permissions allows them. Extra permission requests get nothing, input
  requests get no answers, MCP elicitations and the legacy approval methods are refused.
  Options are Allow once and Reject only (never "for this session"). Stop answers open
  requests "cancel" and sends `turn/interrupt`; the end of a turn declines anything still
  open. Never auto-approved.
- **Private and local.** `CODEX_HOME=<profile>/codex` and `HOME=<profile>/home`: its
  config, credentials (file store), sessions and history are its own, never `~/.codex` or
  `~/.openinterpreter`. A project's `.codex/config.toml` asking for `never` and
  `danger-full-access` was ignored live. One provider: Chat Completions at the gateway,
  token from `SHADOWCODE_GATEWAY_KEY` (environment only). No update check, analytics,
  feedback, history, hooks, memories, apps, plugins, web search or subagents. HTTPS closed
  as for goose (D36). A logging deny-proxy saw no outbound request at start-up in the probe;
  the live test checks for established non-loopback connections (none).
- **Sandbox.** Permission profile `shadowcode`: commands may read the system minimum and the
  project, write nothing, use no network. A read outside the project was refused live.
  Read-only commands inside the sandbox run without asking (as `on-request` intends), but
  each is listed in the room's tool calls and in Activity ("<agent>: Run <command>"); any
  write goes through apply_patch and its card.
- **Making a 4B model edit.** Three settings were needed, each found in the probe: the
  native harness (`harness = ""`; the qwen-code and local harnesses advertise `{input}` tools
  their handlers reject over Chat Completions), a model catalog entry
  (`model_catalog_json`, `apply_patch_tool_type = "freeform"`; unknown models get no edit
  tool) with ShadowCode's short instructions and the patch format, and `approval_policy =
  "on-request"` (`untrusted` is no longer accepted).
- **Install.** Pinned: rust-v0.0.71 `codex-aarch64-apple-darwin.tar.gz`, 98,886,638 bytes,
  SHA-256 1c5dcc6f…3327 (matches GitHub's digest), from
  github.com/openinterpreter/openinterpreter; the logo stays the site icon already in
  THIRD_PARTY_NOTICES.
- **Supported** after `LiveOpenInterpreterTests` passed twice on Qwen3 4B Instruct 2507.
  Qwen3 4B can't write the patch format unaided (it puts line numbers after `@@`), so the
  live test's edit prompts give it the patch (KNOWN_ISSUES 45).

## D38. The gateway forwards the agent's request bytes, changing only what it must
- **Decision.** `InferenceGateway.chatCompletions` still decodes the body to validate it,
  check the model, cap `max_tokens`/`max_completion_tokens` and count the prompt, but what it
  sends upstream is the agent's own bytes with only `model` and the caps replaced in place
  (a missing cap is appended). `JSONObjectEdit.setting` scans the top level of the object
  (strings and nesting skipped exactly) and refuses anything that isn't one object, in
  which case the old re-encoding is the fallback.
- **Why.** `JSONValue` keeps objects as dictionaries and encodes with sorted keys, so every
  tool schema reached the model alphabetised. Order is meaning for a small model and for
  llama.cpp's grammar: Qwen3 4B garbled nanobot's `apply_patch` every time through the
  gateway and never directly (KNOWN_ISSUES 46). Numbers also no longer pass through
  `Double`.
- **Not done.** Responses were already streamed byte for byte; nothing else in the request
  is rewritten. `/apply-template` (prompt counting) still gets a re-encoded copy; only the
  count is used.

## D39. nanobot through an approval gate ShadowCode adds (M3 stage 3)
- **Decision.** The coordinator approved building it ("same pattern as Pi", D35). nanobot
  0.5.1 (MIT, HKUDS) has an ACP server (`nanobot acp`), but it never sends
  `session/request_permission`: every tool runs at once. ShadowCode therefore never starts
  `nanobot acp` directly. It runs `shadowcode_nanobot_gate.py` (written into the profile,
  0600) with nanobot's Python (`-I`), which wraps nanobot's single tool-execution function
  (`agent/tools/execution._execute_tool_call_inner`, the only path every tool call takes,
  MCP's `call_tool` included) and then starts nanobot's own ACP server (v1, client MCP off).
- **Fails closed.** Allow-list: `read_file`, `list_dir`, `find_files`, `grep`, and only when
  every path argument resolves inside the project. `write_file` and `apply_patch` ask with
  the whole file before and after (the patch applied as nanobot's ApplyPatchTool does: add
  or replace, CRLF kept); paths outside the project, non-text files and patches that can't
  apply are refused with nanobot's own error wording. After approval the change is described
  again and refused if the file changed meanwhile. `exec` asks with the exact command line
  and folder, or is refused while commands are off. Every other tool, including tools a later
  nanobot adds and MCP tools, is refused. Options are Allow once and Reject; anything else
  is a refusal. The gate checks each nanobot function it wraps (name, coroutine, parameters,
  that `execute_tool_calls` really calls it) and nanobot doesn't start if any check fails
  (exit 3, the reason on stderr).
- **Private and local.** `HOME=<profile>/home`; config at `<profile>/nanobot/config.json`
  with one provider, `custom`, at the gateway, the token as `${SHADOWCODE_GATEWAY_KEY}` (environment only);
  web, CLI apps, image generation, dream, transcription and Langfuse off,
  `restrictToWorkspace`, no MCP servers; nanobot's memory store and its workspace identity
  file (`.nanobot/workspace-id`, normally in the project) moved into the profile.
  Network: HTTPS/HTTP proxies at the closed port as for goose (D36), and an audit hook in the
  process refuses and logs any connection or name lookup that isn't loopback, and any
  connection to the closed port. The live test checks the log (none) and the open sockets
  (none outside loopback).
- **Install.** Pinned: the official wheel `nanobot_ai-0.5.1-py3-none-macosx_13_0_arm64.whl`
  (42,588,952 bytes, SHA-256 b76cfd88…eee0) from github.com/HKUDS/nanobot releases, into a
  venv made by Python 3.15 (Homebrew or python.org; never downloaded). pip runs isolated
  with `--require-hashes --no-deps --only-binary=:all:` on `NanobotLock`: 108 packages pinned
  by version and SHA-256, made from a clean install's `pip freeze` and the hashes of every
  downloaded file. Python 3.15 works (every dependency has a cp315 wheel), so no other
  Python is pinned. The logo is the official mark already in THIRD_PARTY_NOTICES.
- **Supported** after `LiveNanobotTests` passed 5 times on Qwen3 4B Instruct 2507 (after the
  gateway fix, D38; before it, 4 runs failed at the edit step).

## D40. ShadowCode's own tools for agents, first slice (M3, D31's design)
- **What.** Three tools, each behind an approval card: `web_search` (Wikipedia's search API,
  no key; the card names the query and the wiki), `web_fetch` (one http/https page; the card
  shows the full address) and `create_document` (Markdown to PDF plus a `.md` copy in
  `<data>/Documents/<room>/`; the card shows the file name and the first 1,500 characters).
  Options are Allow once and Deny. A denial returns a fixed text telling the agent not to
  try another way. Calls that can't be valid (bad address, `localhost`, `.local`, userinfo,
  empty title, unknown tool) are refused before any card. Not built: Brave search, Buffer
  `social_post`, delivery to OpenClaw, task-scoped "allow web research".
- **Delivery.** An MCP server (Streamable HTTP, JSON answers only, protocol versions
  2024-11-05 to 2025-11-25) at `/shadowcode/v1/mcp` on the existing loopback gateway.
  Each room session gets a random `sc-tools-…` bearer token, given only in that session's
  `session/new` `mcpServers` and accepted only until the session closes. The token is
  reserved before the agent starts: Hermes 1.0.1 connects while it answers `session/new`,
  got 401 in the first live run and parked the server for good. Until the session is
  attached the token can list tools but not call them. Non-loopback `Origin` headers get
  403 and anything but POST 405. Offered to agents whose adapter has `.actionTools`
  (Hermes only for now) and that aren't read-only. The agent must advertise
  `mcpCapabilities.http` (Grok does) or its adapter must know it accepts HTTP servers anyway
  (Hermes 1.0.1 doesn't advertise it but registers them, `_attach_session_mcp`).
- **Cards.** `ActionSession` wraps the agent's `ACPSession`: a tool call yields a
  `.permission` event into the running turn, so it goes through the coordinator's normal
  card path (Activity, read-only auto-deny, waiters by task, one card at a time per turn).
  The waiter is stored before the card is shown. A call with no turn running is refused.
  When the client disconnects or the turn ends, the card is withdrawn: recorded as expired,
  taken down and answered "no", so it can't be approved after the call is gone. Where an
  adapter knows the agent's wait (Hermes 1.0.1: 30 s, fixed in its `session_local_mcp.py`),
  the card expires 3 s before it (`PermissionAsk.expiresIn`) and shows that countdown.
- **Web fetch.** Ephemeral `URLSession`: no cookies, cache, credentials or proxies; User-Agent
  `ShadowCode/3.0 (web_fetch)`; 2 MB and 20 s caps; at most 5 redirects. Each host is
  resolved and every address must be public (refused: private, loopback, link-local, CGNAT,
  benchmarking, documentation, multicast and reserved IPv4; IPv6 loopback, ULA, link-local,
  site-local, multicast, documentation, NAT64 and IPv4-mapped forms of those). Each redirect
  is checked the same way. After reading, the address the connection really used
  (`URLSessionTaskMetrics.remoteAddress`) must also pass, or the page is thrown away (fail
  closed if it's unknown). Only text, HTML, JSON and XML are read; HTML is reduced to text
  without scripts, styles or comments; the agent gets at most 20,000 characters.
- **Documents.** Native: block Markdown parser (headings, paragraphs, bullets and numbered
  lists with nesting, quotes, code fences, rules) and inline `AttributedString(markdown:)`
  (bold, italic, code, links with the address shown), CoreText pagination into a CGPDF
  context, Letter in the Americas that use it, else A4, a title and date header, "Page n of
  N" and PDF metadata (title, creator). Files are never replaced (" 2", " 3"…), the folder is
  0700. The reply links the PDF; LinkPolicy already opens PDFs inside the data folder.
- **Verified.** Unit, fixture and coordinator tests (ActionToolboxTests, 28 in 5 suites)
  and `LiveHermesActionsTests` on Qwen3 4B twice (document and fetch cards approved, PDF
  made, page title read back). Grok is wired the same way but off (no `.actionTools`)
  until a live run with the tools after the owner's sign-in (coordinator, after b7029c2).

## D41. "Preview" for an adapter tested only against a stand-in (release 3.0.0)
- **Rule.** An agent directory entry says **Supported** only when its adapter passed a live
  test with the real agent (reply, approved edit, denied edit, cancel). **Preview**
  (`DirectoryEntry.Support.preview(kind)`) means the adapter exists and passed its tests
  against a stand-in, but its live round trip hasn't run. Otherwise Coming soon or Not
  supported, with the reason.
- **Behaviour.** A Preview is selectable and set up like a Supported entry (`kind` returns it),
  and it still shows Connected only after a real answer. Its onboarding badge reads Preview
  (orange); the description adds "Preview: tested only against a stand-in so far; the first
  real run is yours."; the Agents card reads "Preview · not yet verified end to end"; both
  add "preview, not yet verified end to end" for VoiceOver.
- **Guard.** AgentDirectoryTests keeps a map from each Supported id to its Live*Tests suite
  and checks that the file exists in the target, so a new Supported entry needs a live test
  next to it. Grok Bot is the only Preview (KNOWN_ISSUES 36, 66).

## D42. What each copy of ShadowCode may reach (isolation round, 2026-12-22)
macOS keeps settings (UserDefaults) and saved keys (Keychain) per user and per bundle
identifier. A private HOME or `SHADOWCODE_HOME` moves neither. So the copy's identifier
decides what it may open, and only the released app (`com.shadowfetch.shadowcode`, exactly)
gets the person's real library, settings and saved keys.
- **Library folder (SC-082).** `AppPaths.standard` gives `ShadowCode` to the released
  identifier only, `ShadowCode.test` to an identifier that ends in `.test`, and
  `ShadowCode.dev` to every other copy, including one with no identifier (`swift run`, the
  bare program). Before, every identifier that did not end in `.test` opened the real library.
- **A bad `SHADOWCODE_HOME` ends the start (SC-082).** A value that is set but is not a full
  path (empty, relative) used to be ignored, and the copy went on with its default folder.
  Now `standard` throws. The program's entry point (`ShadowCodeLauncher`, which runs before
  SwiftUI and AppKit exist) prints one line and exits with status 2.
- **Pointed at the released library (SC-082).** `SHADOWCODE_HOME` could still name the released
  app's own folder, and a test build then opened it. Every other copy now refuses that folder
  and any folder inside it. The comparison follows links and is made with the person's home
  from the account record too, because a test build usually has a private one.
- **The released app refuses `SHADOWCODE_HOME` (SC-083).** The variable moves the library and
  nothing else, so a released build that got a private library still used the person's real
  settings and saved keys. It happened once: a tracing tool that was told to start a test
  build started the installed app. That start now ends in the entry point, before a setting
  is read. No script, guide or CI step starts the released app with the variable, so moving
  settings and keys with the folder as well would have been code that nothing uses.
  `CFFIXED_USER_HOME` has the same effect: macOS follows it for the library, while the name of
  the saved keys stays. The released app refuses it as well, unless it names the person's own
  home. An empty value is refused too: it selects the library folder of the whole Mac. HOME alone does not move the library (measured, macOS 27.3), so a released
  app that is started with only a private HOME opens the real library, as it would without it.
- **Shortcut and menu bar (SC-089).** One Mac has one of each for every copy. Probe builds
  (compiled in) and starts that set `SHADOWCODE_SKIP_SYSTEM_UI` (check-start.sh, room-quit.py)
  register no global shortcut and add no menu bar item (`SystemPresence`). A test build that
  a person opens by hand still does both, because that is how they are tried.
- **Saved keys (SC-084).** `AppBootstrap.secretStore`: a test build that was given a private
  library keeps agent keys and tokens in memory. The Keychain does not move with the library,
  so such a run left its keys in the login Keychain under the test name. They are gone when
  it quits: a second start on the same private library asks for them again. A test build
  opened by hand and every other copy keep the Keychain, each under its own identifier.
- **Home folder for agents (SC-085).** `AppBootstrap.agentHome`. Agents such as Grok Build
  find their program and their sign-in through HOME. A test build whose HOME is the person's
  own (read from the account record, so a link or another spelling makes no difference), is
  missing or is not a full path, gives its agents `Home` inside its library. A test build that
  was given another HOME keeps it. Refusing to start without `SHADOWCODE_HOME` was the other
  choice. It would have ended the documented way to try a test build by hand, and it would
  not have closed the gap: that variable moves the library, not HOME. An agent has to be
  signed in again inside a test build. A copy with no identifier (`swift run`, the bare
  program) is treated the same way: nobody ships one, and no guide asks for the person's agents
  there. Set HOME to a prepared folder to give it some. The released app and copies with other
  identifiers use HOME as before. A fork is such a copy, and its users need their agents.
- **One open copy per library (SC-092).** A copy that starts takes work in progress for the
  leftovers of a crash. Reproduced with two coordinators on one folder: the second marked the
  first's running task as failed and expired its waiting approval, and the approved edit was
  never written. Now `Coordinator(locksLibrary: true)` takes an exclusive `flock` on the
  library folder (`LibraryLock`) before it reads or writes anything. A second copy shows
  "ShadowCode is already open with this library." and touches nothing. The lock is on the
  folder, so there is no lock file to go stale: macOS drops it when the process ends, also
  after a force quit. It is close-on-exec, so agents never hold it. The damage screen takes
  the same lock before it moves or restores files, and then
  checks that the library is still damaged: another copy may have repaired it, taken new work
  and quit while the screen stood open. It drops a copy from its list only when that copy
  can't be read, so a refusal never makes it offer an older one. Checked on APFS, HFS+, exFAT and FAT32
  images (macOS 27.3). A drive that can't lock opens its library as before, without this
  protection, and two Macs with one library on a network drive were not tested. A version
  from before this change takes no lock, so it can still share a library with a newer one.
- **Grok sign-in (SC-096).** `grok login` was the one program started with the app's whole
  environment and its HOME. `GrokBuildAdapter.environment` now builds what both the sign-in
  and the agent get: HOME (where Grok Build keeps the sign-in), PATH (its own folder and
  macOS's, which has `open`), locale, TMPDIR and USER. The adapter has found a real sign-in
  with exactly this set (TEST_HISTORY, 2026-12-15). `open` reaches macOS without anything
  else from the environment (tried with an app name that does not exist).

[R27](CRUCIBLE_R27.md) · Trim Grok Bot text before accepting completion. An attachment alone can complete the task.

## 26 December 2026 UTC · Recovery, connections and user intent

At `fa5d9d87` recovery validates a private copy and tracks SQLite companions with the primary file. Later failures in [record 16](../Shadowfetch-Review/16-REGRESSION-REPORT.md) show why a healthy primary file alone cannot identify the latest committed content. At `194ddf2e`, compare the observed log boundaries with the SQLite checkpoint on a private copy. Preserve ambiguous input for recovery.

At `1d8d4351` a new bridge grant requires fresh project selection. Repeating a server address cannot identify the previous account. Publish a complete listing before advancing the cursor. At `43f856fe` Back and deselection retire outstanding setup checks. Treat a quoted value cut at an escape as private through the end of that line.

### 26 December 2026 · Handing off a library

Quit has one owner. Wait for in-flight session closures before cleaning profiles. Settle partial text, tasks and approvals in one transaction. An interactive retry happens after agents stop, with pending reply bodies retained. Leave the interrupted-run marker in place if the user declines. Drain the idle checkpointer and retire the original writer while holding the library lock. A read-only replacement preserves inspection of a closed store.

On the test Mac, an ordinary SQLite close can leave a 32 KiB shared-memory index and an empty write-ahead log. Removing the log alone made a later read fail with SQLite status 14. At final close, let SQLite switch to a standalone main database when possible. A blocked switch preserves the log for active readers. The next writer enables WAL as usual. Never remove these files by hand. Keep the lock with the writer on a failed read-only reopen.

### 26 December 2026 · Ownership during agent startup

Register a launch before awaiting teardown of its predecessor. Stop joins the existing cleanup and cancels the pending launch, including its logger. An old close identifies the specific endpoint it acquired. A profile path alone can identify a different process by then. Quit cancels active connection checks and joins both openings and closings before relinquishing library ownership.

Count time spent waiting for an idle checkpoint toward the bounded retry interval. Preserve the half-second idle floor and four-second cap. The automatic five-second drain assertion is unchanged. Exercise interruption by exiting a locked synthetic child. Keeping two writers alive does not represent a process exit.

### 26 December 2026 · Protecting a busy agent profile

A profile can be busy even when no session is cached. Keep a count across opens, closes and checks. The last user handles deferred cleanup if no room still owns a session. A new opener waits for a cleanup already in progress. Refuse folder deletion while busy, reserve the profile during deletion and leave its agent registered if quit takes over before removal.

Each routine stream cancels only its own worker. Reject cancellation at dispatch, admission and transport boundaries and join the worker on close. A remote service may still finish an accepted request. Cancel wizard tasks when the sheet closes and ignore obsolete results before publishing or announcing them.

### 26 December 2026 · Agent removal and cancellation

Both removal choices revoke the agent connection. Reserve the profile for either choice, and let the person stop an active task or finish its check before removal. Only explicit folder deletion removes files. Include replacement executable discovery in quit cancellation because version detection can run a subprocess. Wake its existing stop task and await exit before releasing library ownership. Enforce the byte limit at the newline as well as on an unfinished record.

### 26 December 2026 · Recheck the program before opening a room

Take the effective command grant when entering the session lookup. After any earlier room cleanup, recheck participation, branch, program, model and permissions before preparing credentials. Validate again after tool reservation and before the prompt. A conflict releases the reservation without labelling the agent broken. Keep instruction edits for future requests. Apply launch and connection check results on the store actor only if the original program, model and last successful check still match.

### 26 December 2026 · Mac build 1284 · Changes to room activity

The queue, status strip and routing index still update when tasks change. The Stop button and the message actions observe a separate Boolean that changes only when the room gains or loses actionable work. Waiting turns must not trigger repeated updates to an unchanged command state. Exercise all task states and clearing the selection.

The optional room probe measures the original main-actor interval, including dispatch, persistence and resumption. Trace only fixed event names, timings, counts and ordinals. Check the ordered display model and stream delivery after the timer. A model update does not prove that a frame was presented. Keep the test-only exit trace off unless explicitly selected. Restore the window's event method before releasing each simulated click handler.

### 26 December 2026 · ShadowCode 3.0.2 build 1285

An approval key is a navigation command while the card is covered. It reveals the card and leaves the decision pending. A second intentional command can answer it. A denial-only request explains the restriction. The review sheet shows who asked and which room owns the request.

The inspector has a focusable SwiftUI close button. AppKit holds the draft and selection, so the overlay remembers its window and previous editor. For an offscreen native push button the harness invokes its enabled command once. A false accessibility return after actual delivery must never trigger another click. SwiftUI controls still receive accessibility presses. Separate tests send pointer and keyboard events.

Each coordinator observer owns up to 256 pending entries and a single wake signal. Keep independent invalidations in order and coalesce only replaceable snapshots. Discard a superseded stream body under pressure only if that reply has a newer body. A lost room update requests recovery from current state, including the displayed room, Quick Chat and background plans. Reconciliation does not erase the loss counter.

### 26 December 2026 · ShadowCode 3.0.2 build 1286

Pending global state is bounded by ten distinct kinds, separate from 256 ordinary queue entries. A delayed change advances as the observer reads. New warnings cannot eject it again. A lost project memory change needs one re-read of the project on screen. Complete snapshots of model status and queue position keep only the newest value. A forced loss still appears in the room probe.

Track actual plan and reply deliveries during each overflow read. Comparing the values misses a change from one plan to another and back, including a clear. An older task may also finish outside the most recent 200 completed tasks. On overflow forget obsolete progress for unseen agent and room pairs. When the room opens, consult its own task page once. A live event supersedes that delayed lookup.

A visible single edit keeps its author, and duplicate or ambiguous names include their position. Use the stored decision for the banner and spoken text. The three leading time-sensitive announcements keep priority. If a direct result would have been reduced to a count, preserve the most recent one in the same announcement.

### 26 December 2026 · ShadowCode 3.0.2 build 1287

A newer submission can finish earlier. When rebuilding each agent's plan after a missed event, prefer an active task. For two candidates in the same activity state use dispatch time, falling back to creation for records without that field. Preserve store order for ties. An empty plan on the winning task removes the previous plan. Live plan events during a delayed read keep their existing priority.

The contributor names are necessary to understand whose proposal won. Use the same native caption ink for them as for the result. The existing size, order, command and focus target are unchanged.

Opening a database after a clean exit still saves the running marker before continuing. Keeping its journal format between launches changed the cost of entering WAL by less than a millisecond at the median in a simplified trial. It did not improve the first write. No additional writes, altered synchronization or deferred protection were adopted.

### 26 December 2026 · ShadowCode 3.0.2 build 1288

The task page is ordered by submission. Its oldest item cannot establish the latest dispatch after a pause. Keep all live work. On overflow, treat the completed part of a full global page as inconclusive and defer recovery of background agents until their room opens. A complete room page still suffices.

For a full room page during repair, rank task keys on the display reader. Prefer running and awaiting-approval tasks. Compare dispatch time, with creation time and row order as stable tie breakers. Decode just the winning record per agent, including a dispatched record whose plan is empty. Preserve ordinary task list limits. The supplementary query is outside the regular refresh path. An event received during a read takes priority.

Use the existing hint ink for all inspector section headings so the native header trait, icon and grouping stay consistent.

### 26 December 2026 · ShadowCode 3.0.2 build 1289

SC26-83. The framework may measure a closed inspector. Condition its contents on the first request, keeping the width, opening preference, compact overlay, focus handling and subsequent panel lifetime intact. Retain a per-window flag so switching rooms does not substitute another window’s preferences. Leave the original message editor and stable scroll anchor in place. Neither experiment established enough benefit to justify altering editing or scrolling behavior.

### 26 December 2026 · ShadowCode 3.0.2 build 1290

SC26-84. A utility worker can outlive the main actor’s measurement interval. Record active worker identities under the same lock used for event capture and include each boundary’s count. Keep the raw begin and end events separate from the active set. A missing endpoint without a matching snapshot remains an invalid trace. Do not force a synchronous database copy, sleep, relax the 90-second process timeout or manufacture a final event.

### 26 December 2026 · ShadowCode 3.0.2 build 1291

SC26-85. Retain both queue arrangements, all native controls and the existing task identity. Supply the complete task value to an equatable row. Its comparisons include the task ID, state, turn budget, owner, branch and objective. Keep the model reads on the child. SwiftUI can update an agent name, model position or branch without waiting for a new task value. This avoids caching a display string or an action tied to a position in the queue.

### 26 December 2026 · ShadowCode 3.0.2 build 1292

SC26-86. Bake the harness-selected private socket directory into the Unix debug binaries that need to communicate, including children started with a cleared environment. A runtime value cannot redirect the endpoint. Reject a mismatch, an unconfigured build given a test root, an alias, a directory that does not exist, inadequate permissions or a path too long for the socket. Ordinary unconfigured builds retain the normal endpoint. The optimized legacy desktop omits the test route.

SC26-87. The real-process tests on macOS now query the kernel for resident memory and descriptors and check that a process exists before testing its death. Linux retains its process filesystem with explicit errors. An unreadable sample, invalid PID or a possibly truncated list fails the relevant check. Descriptor counts refer to the entire process. An isolated process owns the attach and close loop.

### 27 December 2026 · ShadowCode 3.0.2 build 1293

SC26-91. Preserve task ID as the row identity. Include position in row equality and use it in multi-task accessibility labels. A single task retains its shorter wording.

SC26-92. Compare each existing restore target against the safety copy before installation. Use exclusive adjacent staging files, roll back in reverse order and report every failed recovery. Install SQLite last. Preserve a recovery directory through the database swap so a missing journal cannot silently become a new writable database. Inspect the previous backup and the recovery directory together before reopening. An unmatched journal must never be discarded to clear a warning.

SC26-93. A failed C compilation now fails the relay test. Linux keeps atomic close-on-exec socket creation. Other Unix hosts set close-on-exec on the single-threaded path before any fork. Confirm the command marker remains absent in both refusal cases.

### 27 December 2026 · ShadowCode 3.0.2 build 1294

A room with up to 512 tasks can read its committed rows on the writer while another room has a long history. A paused burst can extend one short global list, up to 512 new rows and 1,024 total. Compare row IDs, state, ordering, task updates and the SQLite data version. A mismatch discards the optimization. Do not defer checkpoints to meet the deadline. Cold long reads keep the separate display connection.

Each group of 32 Markdown blocks owns its views so retaining a slice cannot pin earlier complete arrays. Compare the actual code display state, including UTF-8 length, and verify the ordered accessibility text through changes at a group boundary. Measure idle work separately after the original assertions.

On quit, retire setup first, wait for checks and confirm that no agent record exists before discarding unconnected credentials. Drain startup before shutting down services and releasing the library lock. Sync all directories containing newly backed-up files before writing the manifest and sync its parent before using the backup. During profile restore, if syncing a renamed file's directory fails, roll back that file and the earlier swaps. The database still commits last with its own recovery directory.

### 27 December 2026 · ShadowCode 3.0.2 build 1295

Cancel an unfinished local listener as soon as quit begins. The coordinator still waits for startup to settle before releasing the library. Stop waiting after ten seconds if the listener provides no terminal update. Only the current listener can publish a port or accept work. A later start can retry without inheriting the failed listener.

When using the default backup folder, also sync the directory containing its entry. Do this even on retry because a previous failed attempt can leave the folder present. A failure stops the operation before live data can be replaced.

### 27 December 2026 · ShadowCode 3.0.2 build 1296

Scan a bounded UTF-8 buffer for line feeds. A line feed cannot occur within a multibyte character. Keep empty lines, NULs and the last segment, even after a final newline. Carriage returns and unavailable storage use Foundation splitting to preserve existing behavior. Each line owns its text. No pointer or slice escapes.

Changing group boundaries and hoisting the link handler each left a failing timing case. Keep the view hierarchy and link policy unchanged. Separate profiling from acceptance measurements because sampling changed observed costs.

### 27 December 2026 · ShadowCode 3.0.2 build 1297

Connect to loopback and read the actual temporary file with the normal clock. Advance Tokio time only after the client has written all three expected bytes. Keep the peer connected and the same download future alive. Bound the expected wait from before the last poll and after the file check so a slow disk read cannot move both deadlines. Preserve the real 60-second rule, the test identity and the existing platform selection.

### 27 December 2026 · ShadowCode 3.0.2 build 1298

A job can be running while its first request is still in transit. The ownership tests now wait up to four seconds for the local model to capture the exact foreground prompt. Both jobs must be queued before dropping the owner. The delayed server handles one connection at a time, so also check the terminal request count of each cancelled job. Preserve the original four-second cancellation limit and verify the foreground job stays alive.

### 27 December 2026 · ShadowCode 3.0.2 build 1299

The app can revisit a paused room just as its message and task lists cross 512 rows. For a complete, all-paused queue, reuse only the verified, fully materialized task snapshot in its original order. Check the connection's change counter and data version. A global list with completed work can omit older tasks from a particular room, so it is ineligible.

For this case read the committed conversation directly on the writer within one read transaction, up to 1,024 rows and 1 MiB of message bodies, artifact links and mentions. Longer or unverified reads use the display connection. The primary connection detects external commits and invalidates both readers’ incremental histories. A local append still decodes just the new row for a short room.
