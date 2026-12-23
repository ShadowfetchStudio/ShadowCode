# Learnings

[Round 20](CRUCIBLE_2026-12-19_R20.md#reviewing-changes-at-the-end-of-a-file) · Test the text in the visible rows. A control can report success while showing the wrong lines. Profile tree traversal separately from activating a control. Defer diagnostic writes until the timing window closes.

[Round 20](CRUCIBLE_2026-12-19_R20.md#making-room-for-the-next-decision) · An external library can depend on free space on the system disk if SQLite sorts whole edits. Compare the same query with and without room for temporary files. Check every result, including equal timestamps and more than 200 completed items.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-while-the-inbox-refreshes) · A fast decision can still trigger a slow display read. Keep the real event listener active, verify its final cards and measure what happens to sends in the other room.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-while-another-editor-is-writing) · A fast send during review says little about saving that review. Time reading approvals, comparing the selected path, entering the journal, replacing the file and Undo. Report which sends really overlapped the operation. Check the data in both files and the journal.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-file-comparisons) · Put the send inside a measured comparison. A 200-line fixture finished before every send and would have missed this delay. Keep small-room controls, reversed run orders and the actual overlap counts.

[Round 20](CRUCIBLE_2026-12-19_R20.md#restoring-the-sidebar-and-inspector) · Check that the previous layout actually returns. Counting successful menu actions alone missed preferences changed while controls were invisible. Time the menu lookup and the resumption after an action independently.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-tool-updates) · For a long tool log, start a send partway through a read and verify actual overlap. Separate the cost of building the per-reply index from recurring lookups. Repeat on small rooms to measure the price of the extra query.

[Round 20](CRUCIBLE_2026-12-19_R20.md#measuring-long-session-delays) · Batch medians hide waits. Keep the last partial batch, distinguish the send from the time to drain maintenance and require agreement between elapsed time, phases and final counts. Compare both orders on the same disk.

[Round 20](CRUCIBLE_2026-12-19_R20.md#compact-library-recovery) · An accessibility action can return an error even when a system dialog closes. Verify resulting window state and original bytes as separate checks. Validate both a live window and a compact rendering.

[Round 20](CRUCIBLE_2026-12-19_R20.md#short-drafts-and-long-transcripts) · Measure short reads behind long reads as well as behind writes. Pin a read snapshot for a deterministic check. For timing, reverse both build order and the starting build, verify actual overlap and include the first open cost.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-the-library-cannot-grow-or-open) · Force the storage engine to reject a write with a tiny test-only page limit. Distinguish transaction rollback from visible recovery guidance. Test each failed rename and a second failure during restoration. Keep free-space guards on build tools even when all requested output paths are external.

[Idle work in Round 20](CRUCIBLE_2026-12-19_R20.md#idle-maintenance-on-its-own-connection) · A late operation may do real work even when its result is discarded. Test a second write after releasing the blocked maintenance task. Check the actual log growth as well as the stored values.

[Round 20](CRUCIBLE_2026-12-19_R20.md#following-a-commit-in-the-window) · Trace the transaction as well as the actor call. A send can wait for a checkpoint after its last SQL statement. Buffer the timestamps and include a separate file writer. Count the wait to return to the UI separately. A healthy command-line queue can still leave the window behind.

[Round 20](CRUCIBLE_2026-12-19_R20.md#exports-and-draft-reads) · Queued reads can inherit the writer’s full stall even if their own SQL is cheap. Use a held-writer release signal to distinguish queue dependence from slow storage.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Halving the page size used fewer WAL bytes but raised the number of frames and made all four checkpoint workloads slower. An occasional large paste also slowed admission. A shorter WAL alone is insufficient evidence to change the on-disk format.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · A clean shutdown and intact next drafts can hide loss of a failed submission. Match each failed message against its own recovery action. Compare startup both outside and inside the app. The process interval includes work before the first app marker.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Do not infer a disk stall from the elapsed time of a window action alone. Of 35 delayed sends in one packaged trace, 33 spent the most time returning to the main actor. All five in a separate heavy-load kit trace spent over 99% of the delay in COMMIT. The display and the writer need separate evidence. Moving to the longest refresh interval sooner made the window slower. A progress overlay that looked correct removed the button from accessibility. Keep the native button, its label and the negative test.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Use both rapid turnover and long sessions. One coordinator with a pause stayed small while a faster replay accumulated scheduling storage. Check retained blocks after the original deadline and vary the deadline itself before calling growth a leak. Measure saving, waiting to draw, and final visibility separately. A responsive queue in a library test can still leave the interface behind.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). A save by another program during a conflict resolution or Undo is put back instead of overwritten. The conflict journal keeps full text only for the 20 decisions Undo can reach, and closing an agent session no longer waits a fixed 300 ms.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). A resolved pair of already approved edits stays closed after relaunch. Undo makes that exact review available again.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). ShadowCode saves each conflict resolution before it replaces the file. Undo now survives a relaunch, and a resolution that cannot be recorded puts the original file back.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). ShadowCode checks that a conflict still exists before writing. A stale review left open across Undo can no longer replay a closed pair of pending edits.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Conflict resolution and Undo now refuse unreadable or conflicting changes and preserve the Undo record on failure. Retrying an older job finds its existing successful retry even after hundreds of later jobs.

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). The local gateway completed an hour of synthetic concurrent requests and queue checks.

[Continuous review](LEARNING_LOOP.md) · Run `python3 -B .ai-learning/loop.py` for the current priorities, evidence and next experiments.

- The engine already supports macOS: Seatbelt shell sandbox, Keychain via
  `security-framework`, kqueue die-with-parent watchers, libproc process
  trees, `openpty` terminals, `F_GETPATH`/`renameatx_np` worktree cleanup,
  `hw.memsize`, and a Metal path in `scripts/build-llama.cpp.sh`
  (`docs/MACOS_PORT_ESTIMATE.md`). Apple silicon was never tested upstream.
- Leaf modules that lift cleanly into another crate: `redaction.rs`,
  `gguf.rs`, `approvals/shell.rs`, `cli_agent/lines.rs`, `mcp/transport.rs`.
- Vendor adapters are pure line state machines behind `trait CliAdapter`;
  recorded transcripts in `tests/fixtures/vendors/` replay them without
  accounts.
- Engine events are durable SQLite rows; the broadcast channel is only a
  wake-up and clients read by cursor. Keep this model.
- A rustup install with 1.95.0 (minimal) already existed on this Mac before
  this session; stable was added rather than reinstalling rustup.

## 2026-12-15, M1 (native Mac app)
- SwiftUI `List(selection:)` rows are selectable only when `.tag(T)` is the outermost
  modifier and matches the selection's non-optional type; a `.badge` or `.contextMenu`
  after `.tag`, or an Optional tag, silently breaks selection (reproduced in a minimal app).
- State read only inside a `Binding(get:)` closure is not tracked by Observation for the
  view's body; read it in `body` first, or programmatic changes won't re-render.
- A `Menu` in the toolbar is announced by its SF Symbol name unless it has an explicit
  accessibility label.
- Two-axis `ScrollView`s centre short content; use `.defaultScrollAnchor(.topLeading)`.
- `NSOpenPanel` can't be driven by AX keystrokes from another process; supporting
  `application(_:open:)` (Finder Open With, Dock drop) gives a real feature and a test path.
- Under a temporary HOME the login Keychain refuses ("Unable to obtain authorization").
  Do not work around that. Never run the `security` command for a test or a UI run: do
  not make, unlock, list, reorder or read a keychain. A temporary HOME does not separate
  the Keychain. macOS keeps the list of keychains per user, so such a command changes the
  owner's own list. Use an in-memory store instead: `MemorySecretStore` in tests, and for
  a UI run the `.test` build made with `SHADOWCODE_ROOM_PROBE=1`
  ([Mac verification](../macos/TESTING.md)), which keeps its secrets in memory. Only the
  disposable CI runner uses the login Keychain (`SHADOWCODE_TEST_LOGIN_KEYCHAIN=1`).
- Hermes Agent 1.0 starts a detached gateway daemon, writes a cross-profile host lock under
  `$XDG_STATE_HOME`, fetches models.dev and checks for plugin updates on start; all must be
  configured per profile for an isolated, offline embedding.
- Hermes advertises ACP loadSession and session fork/list/resume and implements
  set_session_model (hermes-agent 1.0.1 `acp_adapter/gateway_server.py`).
- llama.cpp maps weights from the file for Metal; `phys_footprint` excludes them. Report
  footprint + weight file size, or a 12.8 GB model shows as 1 GB.
- Sliding-window models (Muse Glimmer: 39 of 52 layers windowed at 2,048) make long
  context cheap: 64K costs about 0.46 GB of q8_0 KV.
- `[[ cond ]] && echo …` as a script's last line makes `set -e` scripts exit 1 when the
  condition is false.
- macOS 14+ `NSImage` renders SVG files natively (`_NSSVGImageRep`), so official SVG
  marks can ship as-is without rasterising.
- NSTextView's automatic spelling correction is on by default and silently rewrote
  "calc.py" as "calculate.py" in a live prompt; turn correction/completion off for any
  field that carries code, paths or names.
- SwiftUI `.textSelection(.enabled)` text takes the right-click (system text menu) before a
  `.contextMenu` on its container; put row actions in a visible menu too.
- SwiftUI `Picker`/`Toggle` in a grouped `Form` can reach AX without a title; give each an
  explicit `.accessibilityLabel` and check with `ax_driver audit`.
- `AXPress` on a SwiftUI `DisclosureGroup` triangle inside a grouped Form didn't expand it;
  a Toggle that reveals the rows is simpler and accessible.
- Context and pop-up menus hang off the application AX element, not the window; search
  from the app element to find their items.
- `Text(timerInterval:countsDown:)` gives a live countdown without re-rendering the view
  every second (no timer, no idle CPU).
- Hermes Agent 1.0.1 (ACP, `acp_adapter/gateway_reply.py` `_final_remainder`) can restate a
  whole reply: its streamed text keeps the model's leading "\n\n", the final reply is
  trimmed, so `text.startswith(streamed)` fails and it sends "\n\n" + the full final text
  under the same `messageId` (captured live, `logs/acp-traces/`). Clients must reconcile by
  `messageId`; ShadowCode's `ReplyAssembler` replaces a same-message restatement.
- `SHADOWCODE_ACP_TRACE=<folder>` makes ACPSession write the raw, redacted JSON-RPC stream
  (development only); it is the fastest way to see what an agent really sent.
- Never put `@AppStorage` on the SwiftUI `App` struct: AppKit's own defaults writes during
  layout (window frames, split views) re-evaluate every scene and can loop. Measure CPU right
  after launch on every build; the loop showed only as 98% CPU and a stuck "Opening…".
- A `Text` with `.fixedSize(horizontal: false, vertical: true)` next to a `Spacer` inside a
  `safeAreaInset` was measured at a tiny width and grew hundreds of points tall, pushing the
  whole window's content up. Give such text `maxWidth: .infinity` and a line limit.
- `screencapture -l` of a window that is off the active Space or behind another app returns
  stale content; move it on screen first (`ax_driver resize` places it at 60,60).
- A status item's popover is a child of the app's `AXExtrasMenuBar`, not one of its windows;
  `ax_driver` now includes it in tree/audit and `extras` presses the item.
- llama-server's `/metrics` counters give honest tokens/s with no extra request; the
  since-load ratio is a valid first figure before a polling interval exists.
- After a crash (kill -9) the managed llama-server stops at once (watchdog); Hermes's own
  `gateway run --idle-exit` child exits by itself about 30 s later.
- OpenClaw (1.6): `openclaw acp` relays only exec approvals; file tools run unasked unless a
  plugin's `before_tool_call` hook blocks them. Its default hook timeout is 15 s (blocks on
  timeout); raise it per plugin (`hooks.timeouts.before_tool_call`, max 600000) for a human.
- OpenClaw's bridge pairs as a local device; with `gateway.nodes.pairing.autoApproveLocal`
  false it fails with "device pairing required". The shared Gateway token is what makes the
  silent local pairing safe.
- OpenClaw's Gateway rewrites its process title; `ps` (same user) then shows its environment.
- `bind: loopback` (and `custom` + 127.0.0.1) listens on both 127.0.0.1 and [::1].
- A model told only "denied" retried the same edit six times until the turn limit; tell it
  not to retry and to ask the user instead.
- `pgrep -f llama-server` also matches the watchdog whose arguments name it; count
  processes with `pgrep -x`.
- Compare install paths after `resolvingSymlinksInPath()` on both sides: a symlinked data
  folder otherwise reads as "OpenClaw isn't where it was".
- Mark a gateway reply delivered on the actor, with no suspension, *before* writing its last
  bytes (`[DONE]` or the body); a client can only react to bytes it has received, so a later
  disconnect can't be mistaken for a cancellation. Marking it after the write (or after the
  upstream stream ends) leaves a window the full suite under load does hit.
- T3 Code (0.1.16) runs headless and isolated: its Electron binary with
  `ELECTRON_RUN_AS_NODE=1` runs `app.asar/apps/server/dist/bin.mjs serve --host 127.0.0.1
  --port N --base-dir DIR --no-browser`; with HOME and T3CODE_HOME in scratch and a PATH
  without provider CLIs it uses no subscriptions. Its own CLI (`auth pairing create`,
  `project add`, `thread start --provider … --json`) works against the same `--base-dir`.
- A provider for tests: an `acpRegistry` provider instance in the throwaway server's
  settings.json pointing at `fake_acp_agent.py --strict` (T3's ACP client rejects any
  non-JSON line on stdout).
- T3's MCP Events extension needs protocol 2026-07-28 (stateless: `server/discover`,
  `_meta` per request, MCP-Protocol-Version/Mcp-Method/Mcp-Name headers); under 2025-06-18
  `events/*` is "Method not found".
- `t3_thread_launch` takes `modelSelection {instanceId, model}` and a required `title`; the
  thread ID is derived from `clientRequestId` (`mcp:launch:<sha256>`), which makes launch
  idempotent for stage 2.
- The person's approval on T3's sign-in page is `POST /oauth/mcp/decision` with
  `{authorization, decision:{_tag:"pairing-code", access, code}}`; tests use exactly that.
- In Swift Testing, `#expect([a, b] == [1, 2])` with Int arrays can be ambiguous against
  Foundation's `IndexSet ==`; give the array a type first.
- `.onExitCommand` needs focus inside the view; with a List that isn't focused, Esc does
  nothing. A visible button with `.keyboardShortcut(.cancelAction)` works and is
  discoverable.

## 2026-12-15, M3 onboarding
- `NSApp.terminate(nil)` called from a `Task { @MainActor in … }` can deadlock when the
  delegate answers `.terminateLater`: `_shouldTerminate` runs a nested run loop in a mode
  that doesn't drain the main dispatch queue. Call it from a `Timer` (a run-loop source).
- SwiftUI's default Quit menu item doesn't reach `applicationShouldTerminate` while a
  `.sheet` is up; own the command with `CommandGroup(replacing: .appTermination)`.
- `.disabled(true)` on a tile also dims images inside it; to show "not available" without
  hurting a third-party logo, keep the tile enabled and state it in words.
- To wait for a real connection in UI scripts, poll the database row the app writes after
  the check passes, not the accessibility tree (static text isn't in `audit`).

## 2026-12-15, M3 Grok Bot
- `.accessibilityElement(children: .ignore)` on a SwiftUI `Button` removes its AXPress
  action: VoiceOver and the AX driver "press" it and nothing happens. Use
  `.accessibilityLabel` on the button directly.
- `Process.waitUntilExit()` inside a test fixture's `deinit` can hang forever when the
  deinit runs on a cooperative thread (no run loop to deliver the exit). Use
  `waitpid(process.processIdentifier, …)`.
- The same mistake in `FakeT3.deinit` (BridgeTests) hung a full `swift test` run for
  minutes on 2026-12-15 (found with `sample <pid>`: the stack ended in
  `-[NSConcreteTask waitUntilExit]`). Every fixture deinit now uses `waitpid`.
- A polling loop with a fixed 5-second wait overshoots short deadlines; wait
  `min(step, deadline - now)`.
- UI-run keychain (2026-12-15, withdrawn): the early UI runs gave the test app a keychain
  made for the run. When it locked, the app's gateway-token write failed ("User canceled
  the operation") and sheets were dismissed. Making that keychain also changed the
  owner's own keychain list. Must not be repeated: the rule above replaces this method.

## Learning loop (2026-12-15)
- Every bug gets a regression test that fails before the fix, plus an entry here and in
  KNOWN_ISSUES (marked fixed with its commit). The restart-502 bug (KNOWN_ISSUES 43) was
  invisible to the unit tests: `crashedBackendIsRestartedWithBackoff` waited for the
  restart before sending again. Test the window, not just the end state.
- Before each milestone install, run Thread Sanitizer, Address Sanitizer and the stress
  harness (commands in SESSION_HANDOFF, "Stress check"). Give the sanitizer builds their own
  `--scratch-path` so the normal build stays usable.
- A restart in progress needs one owner: let one task relaunch and have callers wait for
  it. A second launch from a caller both doubled the runtime and reset the crash count.
- Closing a door is a test: "loopback only" sampled with lsof missed goose's start-up
  HTTPS fetch; a file the fetch left behind showed it. Check side effects on disk too.
- Watching a process with kqueue (`EVFILT_PROC`/`NOTE_EXIT`) is a race if the watch is set
  after the process starts: a process that already ended can't be watched (ESRCH), so its
  exit is never reported. Check `kevent`'s result, and after setting the watch reap with
  `waitpid(WNOHANG)` (blocking if the watch failed). The watchdog ignored the result; a
  quick `ditto` under TSan hung an install for 2 hours (KNOWN_ISSUES 50). Set signal watches
  before starting the child for the same reason.
- A lost wakeup shows as 0 % CPU with no frames of ours: look at the helper processes too
  (`pgrep -fl watchdog`), not only at the hung test's threads.

- An app doesn't ignore SIGPIPE. A `FileHandle.write` to a pipe whose reader has gone (a
  helper that just exited) ends the whole process with signal 13, between the exit and the
  moment ShadowCode notices it. Set `F_SETNOSIGPIPE` on every pipe's write end (sockets:
  `SO_NOSIGPIPE`; Network.framework already does) so the write throws EPIPE instead.
- Decoding untrusted JSON with a recursive `Decodable` on a cooperative thread (512 KB stack)
  overflows at a few hundred levels of nesting, which ends the app. Check the depth with a
  linear byte scan before decoding (`JSONValue.maxDepth`).
- Regexes with lazy `.*?` spans or optional groups over input that may never close (an
  unclosed comment, tag or script; a heading of spaces) backtrack quadratically. For
  anything an agent or a web page supplies, use a linear scanner, and keep the old regex as
  a differential oracle on well-formed input to show the behaviour didn't change.
- Shared work (a model load) must not live inside the request that started it: give it its
  own task, let each waiter cancel only its own wait, tie waiters to that piece of work (an
  id), and decide explicitly when nobody needs it any more.
- Every listener needs a read deadline and a connection cap. An app's open-file limit is 256
  by default; 300 half-sent requests to the gateway were all still held after 11 s.
- Offscreen rendering with `NSHostingView.cacheDisplay` on macOS 27 needs the window ordered
  in (a borderless one placed outside every display) for lists to draw; even then the
  toolbar is missing, a selected sidebar row is a solid bar and dark appearance leaves the
  detail background light. Light shots are usable evidence; dark needs a person or another
  capture path.
- `swift test` output redirected to a file can stay empty until the run ends; watch an
  endurance run through its sampler, not its log.
- Memory growth in a long test: read `malloc_zone_statistics` (size and blocks in use) as
  well as the footprint, and wait at least 60 s idle before reading it. Each closed
  `NWConnection` keeps 7-8 KB for 40-60 s, and the footprint keeps the high-water mark,
  so a burst looks like a leak until the in-use figure comes back down (KNOWN_ISSUES 65).
- `swift test` reports a test process that died by a signal only as "Some test targets
  reported failures", with no issue and often no crash report (SIGPIPE, SIGKILL): keep the
  exit status and the last lines, and suspect a signal when the summary line is missing.
- Test folders from `FileManager.default.temporaryDirectory` landed in the user's
  temporary folder even with `TMPDIR` set for `swift test`; remove what tests make
  (KNOWN_ISSUES 64).
