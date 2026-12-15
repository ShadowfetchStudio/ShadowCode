# Test history

## Rust engine (`cargo test -p shadowcode-core`, macOS arm64, Rust 1.100.1)
- Baseline 2026-12-15 (recovered 2.3.1, before any change): **1,472 passed, 6 failed,
  20 ignored**. Log: `scratch/shadowcode-build/logs/rust-baseline-test.log`.
  Failures (all need the Tauri `shadowcode` binary at `../../target/debug/shadowcode`, which
  the tests locate relative to the repo and so miss with `CARGO_TARGET_DIR` outside it,
  `KNOWN_ISSUES` 2.x #2; or Linux listener discovery):
  `the_command_line_backs_up_restores_resets_and_repairs`,
  `finds_background_urls_and_project_listeners_but_not_others`,
  `real_engine_sigkill_reattaches_without_replay_or_duplicate_events`,
  `real_engine_kill_during_active_task_marks_interrupted_and_does_not_replay_write`,
  `real_engine_reattach_cycles_keep_history_and_resources_bounded`,
  `copy_review_rejects_symlinks_changed_contents_and_excludes_non_git_files`.
- After M1: not re-run. No file under `native/`, `src-tauri/` or `ui/` changed
  (`git diff --stat fbc9ed2..HEAD -- native src-tauri ui` is empty).

## Swift (`cd macos && swift test`, strict Swift 6, warnings as errors)
| Run | Result |
|---|---|
| 1-3 | development runs while building ShadowCodeKit (logs `swift-test-1..3.log`) |
| 4 | 51 kit tests in 8 suites passed (LiveHermes skipped) + 1 app placeholder |
| 5 | 56 kit tests in 9 suites + 9 app tests in 3 suites passed |
| 6 | 57 kit tests (1 skipped: live) + 11 app tests in 4 suites passed |
| 7 (final) | **59 kit tests in 10 suites passed (LiveHermes opt-in, skipped) + 11 app tests in 4 suites passed**, 22.1 s |

Suites: Foundation (paths, hashing, redaction, path guard, limits), Store (migrations, task
state machine, restart recovery), ProcessAndGateway (watchdog kills orphans, restart with
backoff, gateway auth/queue/cancel/no-fallback against a scripted llama-server), ACPSession
(streaming, permission with diff, cancel, agent exit), Coordinator (connect needs a passing
check, streamed replies, approval gating and denial, outside-project refusal, stop, budgets,
pause, crash, mentions, memory provenance, restart recovery, room deletion guard, model
import by reference), HermesProfile (isolation, offline settings, gateway clean-up),
AdapterProfile (profiles as data, support levels), App (first launch, open folder, delete
room, unknown model file, pause, deletion text, icon, official agent art).

LiveHermesTests (opt-in: set `SHADOWCODE_LIVE_HERMES`, `SHADOWCODE_LIVE_LLAMA`, `SHADOWCODE_LIVE_MODEL`): real Hermes + llama-server;
passed with Qwen3 4B on 2026-12-15 in 68.4 s, check reply 50.5 s (`logs/live-hermes-1.log`). Not re-run with Muse Glimmer;
the Muse Glimmer live run was done through the UI (below).

## UI end-to-end (Release `.test` build, temp HOME, isolated data and Keychain, ax_driver)
Light run 1 (Qwen3 4B), screenshots `scratch/shadowcode-build/shots/light-01..37`:
first run welcome, models, download consent, checksum verifying, installed; Add Agent
wizard (choose, Muse not installed, Hermes find, check handshake 29.6 s, model, finish,
real reply 42.0 s, Finish enabled only after it); open project folder through Finder open;
room question answered by Hermes; edit request → approval card with diff → Approve → file
changed; Stop; memory editor and list; Activity; Agents; Settings (6 tabs); pause/resume.
Dark run: room, command palette, approval card → **Deny → file unchanged (md5 identical)**,
Hermes reports the denial; Agents, Models, Tasks, Activity, memory.
Muse Glimmer run (owner's model): import by Finder open (17 s checksum, linked not copied),
Use for Agents, Remove Hermes (confirmation), Add Agent with Muse Glimmer, handshake 15.0 s,
**real reply 96.9 s**, Finish, add to room, edit request → approval → Approve → `mul`
added, task succeeded (9 turns). Official avatars light/dark (`light-51/52`, `dark-05..07`).
After every quit: no `hermes_cli`, `llama-server` or `shadowcode-watchdog` process left.
Hermes isolation: the new profile has no models.dev cache; the owner's
`~/.local/state/hermes/gateway-locks` files were last written 07:11 (before the fix).
Accessibility audit (`ax_driver audit`, room view): 16 interactive controls, 0 unnamed.

## install.sh (INSTALL_DIR in scratch only)
- First install into an empty folder: exit 1 although installed → **bug fixed**
  (`[[ … ]] && echo` as the last line); re-run: exit 0.
- Second install keeps `ShadowCode.app.previous`; signature verified after the swap.
- `--test` install, launched from the install folder (temp HOME): install refused with
  "Quit it first, or pass --force"; `--force` installed and kept `.previous`.

## Grok Build live check (owner-approved once, 2026-12-15 08:10–08:15 EST)
Scope agreed: one connection check and one minimal synthetic reply on the owner's own
sign-in; no tools, no edits. Grok Build **1.0.112** (87734434fd21) at `~/.grok/bin/grok`.
Ran `LiveGrokTests` with HOME = the owner's home (so the CLI could use its own sign-in),
working folder and ShadowCode files in `scratch/shadowcode-build/live/`. ShadowCode read no
credential; `~/.grok/auth.json` was only checked for existence (absent).
- `initialize` (handshake): passed. ACP v1; capabilities loadSession, session
  list/resume/close, prompt image + embedded context, MCP http/sse; one auth method
  `grok.com` ("Sign in with Grok"). No agentInfo name/version.
- `session/new`: **auth_required** (JSON-RPC -32000 "Authentication required"), twice.
  The CLI isn't signed in on this Mac. ShadowCode did not call `authenticate` (it would
  start Grok's browser sign-in, which the rules forbid).
- Reply test: **not reached**. Grok Build stays **Available (needs sign-in)**, not Verified.
- No `grok agent` process left afterwards. Log: `scratch/shadowcode-build/logs/live-grok-2026-12-15.log`.
- Fix from it: ACP auth_required now reaches the user as "The agent isn't signed in …" with
  a next step (was a generic process failure); fixture test `ACPAuthTests`.
