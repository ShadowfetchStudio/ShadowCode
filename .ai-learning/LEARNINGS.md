# Learnings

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
- Under a temporary HOME the login Keychain refuses ("Unable to obtain authorization");
  create a keychain in that HOME and make it the default for UI runs.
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
