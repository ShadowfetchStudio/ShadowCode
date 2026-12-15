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
