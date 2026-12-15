# Improvement backlog (ordered)

1. UI milestone (kit migration, see report "kit conflicts"): sidebar to Rooms / Agents /
   Models / Activity (fold Tasks into Activity, Memory into the room inspector), Return to
   send, window minimum 760x560, Cmd+Shift+I inspector, Find, room lifecycle (pin, archive,
   duplicate, edit participants), drafts, @mention tokens, attachments, model detail.
2. Adapter boundary for ShadowACP: open agent identifiers and stored display metadata
   instead of the closed `AgentKind`; an endpoint type instead of `executable` (process,
   URL, bridge); use Hermes's advertised session/load and set_model.
3. Models & Accounts: cloud keys in the Keychain for explicit, opt-in remote providers
   (never a silent fallback), with honest usage.
4. Memory pressure: watch `memory_pressure`/swap while a large model runs; warn and offer
   to unload; consider 48K context only for agents that accept it (Hermes needs 64K).
5. Stop: show "Stopping…" and the 10-second fallback in the UI.
6. Quit with active work: confirmation sheet (kit S22).
7. Grok Build live reply once the owner allows using the account; DotBot when identified;
   OpenClaw (M5) through its Gateway; Muse Code once its protocol is supported.
8. Notarization when a Developer ID is available; DMG packaging.
9. Re-run the Rust suite with the CLI binary path fixed (KNOWN_ISSUES 2.x #2).
10. Decide whether 3.0 should read anything from 2.x data (currently nothing).
