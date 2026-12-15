# Failed approaches (and what replaced them)

- Driving `NSOpenPanel` through accessibility keystrokes (⇧⌘G, typing a path) from the
  AX driver: the panel ignores synthesized input from another process, and it showed the
  owner's real files. Replaced by Finder "Open With"/Dock open (`application(_:open:)`)
  and `open -a`.
- Clicking sidebar rows with `AXPress`/posted mouse events: rows don't select that way.
  `AXSelectedRows` on the outline works (`ax_driver select-row`), once the tag bug was fixed.
- Computer-use clicks for UI runs: background clicks didn't select rows and full control
  took the owner's screen. Replaced by `ax_driver`, menus and `open -a`.
- Running Hermes with the user's HOME: it wrote a lock into `~/.local/state/hermes`.
  Replaced by an explicit HOME and per-profile XDG folders.
- Measuring the local model with `phys_footprint` alone (1 GB for a 12.8 GB model).
  Replaced by footprint + mapped weight size.
- Using the brief's `/private/tmp/.../scratchpad` for build output: the system disk had
  under 10 GB free. Moved to the NVMe scratch folder (DESIGN_DECISIONS D13).
- MLX as the inference backend: slightly faster, but 1.6x the memory and a 466 MB Python
  runtime (DESIGN_DECISIONS D5).
- SwiftUI `MenuBarExtra(.window)`: `AXPress` on its status item (VoiceOver's action and UI
  automation) never opened the window on macOS 27. Replaced by `NSStatusItem` + `NSPopover`
  (`MenuBarController`), which opens on AXPress and exposes the popover to AX.
- `@AppStorage` on the `App` struct (to bind `MenuBarExtra(isInserted:)`): every defaults
  write re-evaluated all scenes, AppKit writes window/split-view frames to defaults during
  layout, and the main thread spun at ~98% CPU before the workspace even opened. Settings
  that scenes read now live on `AppModel`.
- OpenClaw with `gateway.nodes.pairing.autoApproveLocal: false` (to be strict): the ACP
  bridge could not pair ("device pairing required"). Kept the default true; the random
  Gateway token is the gate.
- OpenClaw `bind: custom` with 127.0.0.1 to avoid [::1]: it still listened on [::1]. Using
  `bind: loopback` and asserting every listener is loopback instead.
- Relying on OpenClaw's ACP permission relay for file edits: it only relays exec; edits
  landed without a question. Replaced by ShadowCode's guard plugin.
- T3 Code MCP: `notifications/initialized` sent as a request (-32601) and `events/list`
  under protocol 2025-06-18 ("Method not found"). The Events extension is 2026-07-28 only.
- Reading the MCP URL from `t3 status --json`: it isn't there. The person pastes it from
  T3 Code › Settings › Sharing & access.
- Mission Control: Esc through `.onExitCommand` to leave a thread (no focus, no effect).
  Replaced by an "Overview" button with the Esc shortcut.
