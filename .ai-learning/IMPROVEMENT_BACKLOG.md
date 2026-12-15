# Improvement backlog (ordered)

1. UI 1.5b: activity center, full Inbox (mentions, failures, filters), memory explorer,
   menu bar extra, quick chat, notifications. Then 2.5: artifacts and attachments.
2. Adapter boundary for ShadowACP: open agent identifiers and stored display metadata
   instead of the closed `AgentKind`; an endpoint type instead of `executable` (process,
   URL, bridge); use Hermes's advertised session/load and set_model.
3. Models & Accounts: cloud keys in the Keychain for explicit, opt-in remote providers
   (never a silent fallback), with honest usage.
4. Memory pressure: watch `memory_pressure`/swap while a large model runs; warn and offer
   to unload; consider 48K context only for agents that accept it (Hermes needs 64K).
5. Stop: show "Stopping…" and the 10-second fallback in the UI.
6. Quit with active work: confirmation sheet (kit S22).
7. Grok Build live reply after the owner runs `grok login`; ShadowACP with Muse Code and
   DotBot (DESIGN_DECISIONS D21); OpenClaw (M5) through its Gateway.
11. Diff view: full-width line backgrounds, word-level highlights, side-by-side for wide
    windows.
8. Notarization when a Developer ID is available; DMG packaging.
9. Re-run the Rust suite with the CLI binary path fixed (KNOWN_ISSUES 2.x #2).
10. Decide whether 3.0 should read anything from 2.x data (currently nothing).
