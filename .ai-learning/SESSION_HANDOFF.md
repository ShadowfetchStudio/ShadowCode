# Session handoff (2026-12-15, end of UI milestone 1.5b)

1.5b done (local commits 54c80cd..): Hermes duplicate-paragraph fix (ReplyAssembler),
Grok Build live-verified after the owner's login (1bb4d16), activity center, full Inbox,
memory explorer with review/versions/export, menu bar item with measured resources
(NSStatusItem + popover), Quick Chat with a global shortcut, notifications (off until
enabled), quit/crash recovery. Verification: matrix light/dark at three sizes, AX audits 0
unnamed, live Hermes + Qwen3 4B flows, perf (PERFORMANCE_BASELINE).

Next: owner tries notifications once (Settings › General) and the ⌃⌥⌘Space shortcut;
then M2 ShadowBridge / ShadowACP (Muse Code, DotBot). Open items: KNOWN_ISSUES 17-21.

UI runs: `ui/ctl.sh start|shot|pshot|ax|quit`, `ui/matrix-15b.sh`,
`ui/matrix-15b-panels.sh`, `perf/perf-15b.sh`. Move the window on screen before
capturing (`ax resize`), or captures can be stale.

---

# Previous handoff (end of UI milestone 1.5a)

1.5a done (local commits after bee4589 up to the docs commit): navigation, rooms lifecycle,
native composer, branches, approvals with expiry, agent profiles, 7-step wizard, measured
model speed, Privacy & Storage. Verification: screen matrix light/dark at three sizes,
AX audits 0 unnamed, 1,000-message transcript measured (PERFORMANCE_BASELINE). Muse Code
and DotBot corrected to "via ShadowACP" (D21).

Next: 1.5b (activity center, full Inbox, memory explorer, menu bar extra, quick chat,
notifications), then M2 ShadowBridge / ShadowACP. Grok needs the owner's `grok login`.

---

# Previous handoff (end of M1)

Done (M1, local commits only):
- Native app `macos/` (SwiftUI/AppKit, Swift 6 strict): rooms, Add Agent wizard with real
  checks, Hermes over ACP with isolation, local gateway with llama.cpp Metal, durable tasks,
  approvals with diffs (approve and deny verified live), budgets, pause/stop, memory with
  provenance, activity, command palette, settings, official Hermes/OpenClaw avatars.
- Live Hermes verified with Qwen3 4B and with the owner's Muse Glimmer 30B IQ3_M.
- Release build signed (Apple Development, hardened runtime) and zipped; install.sh tested
  in scratch only.
- Docs: `.ai-learning/*`, `docs/MAC_PARITY.md`, README Mac section, CHANGELOG 3.0.0,
  `AGENTS.md`/`CLAUDE.md`, `macos/THIRD_PARTY_NOTICES.md`.

Waiting on the owner: see the M1 report (leftover `~/.local/state/hermes` lock files,
Grok go-ahead, DotBot identity, Muse Code protocol, Muse Glimmer in the public catalog,
installing into /Applications).

Next: the UI milestone (IMPROVEMENT_BACKLOG 1) before M2 ShadowBridge.

How to resume UI runs: `scratch/shadowcode-build/ui/ctl.sh start [light|dark]`, `ax …`,
`shot <name>`, `quit` (temp HOME `ui/home` with its own keychain, data `ui/data`).
