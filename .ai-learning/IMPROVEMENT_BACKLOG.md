# Improvement backlog (ordered)

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Repeat the capture of sends over 50 ms on a less busy Mac and an older supported system. Separate the first 25 sends, the steady stream and the final repaint. Keep the old writer durability, ordered transcript and closed-store checks as controls. Have a new user find an agent, correct a stale path and recover a delayed draft. Listen to VoiceOver in both appearances and verify Reduce Motion with a user. Run live-agent recovery only with the appropriate user and provider permissions.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). Run the 4-hour gateway soak with concurrent conflict reviews and an external editor. Time the five jobs on an idle machine with the same interleaved method.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). Race a separate editor against publication on a disposable project. After restart compare the latest disk bytes with the decision history and available Undo actions.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). Resolve two edits that were both already approved, then relaunch. Confirm the review closes and stays closed until Undo.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). Interrupt persistence after a successful replacement in a disposable project. Confirm the review and Undo history agree with the file on relaunch.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Race a separate fixture editor against the final write and test interrupted persistence after a successful file change. Preserve the last independent edit, leave approvals recoverable and verify the next Undo.

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). [Five follow-up experiments](LEARNING_LOOP.md) include a decision check for each pass. A full agent restart, conflicting edits and offline transcript recovery remain open.

[Continuous review](LEARNING_LOOP.md) · Run `python3 -B .ai-learning/loop.py` for the current priorities, evidence and next experiments.

0. Roadmap after M2 (owner, 2026-12-15; replaces the ShadowACP-next and Connector-next
   notes): M3 "Real work" = Grok Build fully verified as "Grok"; an Actions toolbox for
   Grok/Hermes/OpenClaw (PDF/document made natively and shown in the room, web research for
   local agents, social posts through the owner's Buffer account via the official Buffer
   MCP), each consequential action behind an approval card; end to end "@Grok research X
   and make me a PDF" then "@OpenClaw post a summary" (real posts need the owner's go-ahead
   per run). Then 3.5 files/image studio, 3.6 DotBot/Nanobot/Goose; Connector (MCP server
   for personal bots) and ShadowACP coding agents optional, later. ShadowBridge stage 2
   (supervised delegation through T3 Code) waits for the owner's OK.
15. ShadowBridge: when T3 Code adds a thread-started event or a failure reason, use them
    (KNOWN_ISSUES 28-29); offer "Open in T3 Code" deep links if T3 documents a URL scheme.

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
12. Shared model: keep each agent's prompt cache between turns (llama-server slot
    save/restore or a second slot only for KV, measured against memory); today every turn
    change re-reads the next agent's whole prompt (PERFORMANCE_BASELINE 1.6).
13. OpenClaw: exercise commands (exec ask mode through ACP) live; offer a clearly labelled
    download (source and checksum shown) when no archive is at hand.
14. Context budget per room as well as per agent; show the measured prompt size of each
    agent's last request next to its budget.
