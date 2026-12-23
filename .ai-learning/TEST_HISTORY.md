# Test history

[Crucible R23](CRUCIBLE_2026-12-20_R23.md) · Build 977 passed 527 tests with 33 skipped and no failures. Both targeted sanitizers passed 51 tests each. Eight queue recoveries passed across loaded and quiet trials.

[Round 20](CRUCIBLE_2026-12-19_R20.md#reviewing-changes-at-the-end-of-a-file) · 516 tests passed, 33 skipped in the default Swift driver. The new suite covers complete comparisons, overlap navigation, cancellation, active transfers and interrupted partials. See [Mac test steps](../macos/TESTING.md#review-the-end-of-a-long-file).

[Round 20](CRUCIBLE_2026-12-19_R20.md#making-room-for-the-next-decision) · divided970 passed 505, skipped 32. All 12 sends in `eFinal` finished during overlapping comparisons or inbox reads. See [how to repeat](../macos/TESTING.md#send-during-a-file-comparison). The interrupted run is excluded.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-while-the-inbox-refreshes) · [Hosted 968](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50561613300) passed the original file replacement race and three forced orders. The separate two-room window fixture then found ten slow sends in ten attempts.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-while-another-editor-is-writing) · The approval ordering test reported six issues before the fix. Three sets of 100 deterministic handoff, equal-timestamp and rename cases failed on the respective previous implementations. All 300 passed after the changes. See the review for the paired race counts and skipped tests.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-file-comparisons) · A forced, uncommitted denial changed the previous review result. The new test checks rollback, a stale preview across a committed denial and the absence of a file write or Undo entry. The app test also switches rooms and waits for card and comparison updates without an explicit reload.

[Round 20](CRUCIBLE_2026-12-19_R20.md#restoring-the-sidebar-and-inspector) · The instrumented test window missed 10 of 14 checks at 890 and 1,240 points. All 14 menu and preference checks passed after the change. Three startup recovery cases passed on 963. Earlier 961 passed all three leak scans but missed five sidebar deadlines.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-tool-updates) · Three failed assertions in two snapshot tests passed after the reader change. The app test covers a burst of 200 notifications and a room switch. In two orders, all 48 measured large-room sends on the new path finished before their overlapping tool read. The small-room control had no overlap.

[Round 20](CRUCIBLE_2026-12-19_R20.md#measuring-long-session-delays) · A second early six-hour run ended with correct counts but had a 16.57-second cycle. Five session report checks and a 60-room trace passed. The optimized checkpoint comparison recorded 51 → 10 sends above 50 ms across both orders, with 96 sends on each path.

[Round 20](CRUCIBLE_2026-12-19_R20.md#compact-library-recovery) · The local compiler accepted 962 and the hosted compiler rejected it. After moving initialization, 69 focused tests passed with 2 skips. The compact recovery rendering passed in a 40-image run. Three disposable window profiles passed on the UI trial.

[Round 20](CRUCIBLE_2026-12-19_R20.md#short-drafts-and-long-transcripts) · Build 961 passed 483 local Swift tests with 29 opt-ins skipped. The new pinned display test failed on text and recipients before the change. The six revised suites passed 62 tests with one skip and zero warnings. All 24 paired libraries passed integrity and foreign key checks.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-the-library-cannot-grow-or-open) · The old capacity test lacked a next step and an interrupted backup left a missing source file. In the revised focused run 34 Swift tests passed, one large export was skipped and none failed. The four startup cases used synthetic paths and an in-memory secret store. Logs `capRed`, `capGreen`, `rollbackRed`, `rollbackGreen` and `spaceTestsB`.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-a-file-while-working) · Two synchronous saves delayed the window pulse by about 1.8 seconds. All four revised trials stayed below 26 ms. The diagnostics retry saved the original preview. Full suite 474 passed and 29 opt-ins skipped.

[Round 20](CRUCIBLE_2026-12-19_R20.md#exports-and-draft-reads) · Build 955 passed hosted Checks. The export limit failed three expectations, a split draft transaction failed four, and the note test failed two. The revised code passed 471 regular tests, skipped 29 opt-ins, passed six focused Release tests and retained all 100,001 messages in both files.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-a-selected-agent-leaves) · Six new expectations failed when a participant left. All 22 targeted tests and 467 local tests passed after the fix, with 28 opt-in skips in the full suite. The test checks that the other participant gets no task or message.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Build 953 passed 466 local Swift tests, with 28 opt-in skips. Thread Sanitizer and Address Sanitizer each passed 93 tests. Eighteen blocked-write trials included 12 Quit requests and 75 accessibility observations. Both recovery actions survived. Hosted Checks and clean extraction of the Apple-notarized ZIP passed. See [candidate details](CRUCIBLE_2026-12-19_R20.md#candidate-953).

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Build 952 passed 15 delayed-write trials and 44 other window observations. Two simultaneous failed sends then exposed a missing copy action. A new model test also failed before the change. Two modified window trials each presented both actions and kept both later drafts.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Build 950 passed six paused quits. An active room then missed the warning. A timeout closed the window before text recovery. Both failed first in isolated optimized windows. Both passed with the fix, along with 20 focused Swift and eight fixture checks. See `runningRed`, `runningGreen`, `quit-guard` and `quit-fixture1`.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · The delayed-save fixture failed to find the status in the original design and in two prototypes. A timed-out writer later exposed a missing recovery action. The 948 room-switch replay left two tasks and an empty draft. The new model passed 20 focused tests and 12 more runs of the switched-room case. The test app passed four double switches and four timeout/retry trials with 48 accessibility checkpoints. Seven Python recovery tests reject changed transcripts, task links, dispatches and lost drafts. See [Mac verification](../macos/TESTING.md).

[Round 20](CRUCIBLE_2026-12-19_R20.md) · The hard-limit and uncommitted-state fixtures failed before their fixes. Long-history traces showed 68 → 0 sends over 50 ms in 24 fills per variant. Added a hosted queue-order check with prior history. The stronger recovery checker caught all three changed transcripts. The direct agent setup test failed on the original gallery and passed on the corrected sheet. After the workflow changes, the local suite passed 453 tests with 28 opt-in skips, and the packaged fixture passed 14 accessibility checkpoints. The next focused run passed 65 with one opt-in skip, including four shared-deadline cases and a two-second timeout with an open approval. The duration assertion failed before the wording change. The hosted observation test caught an equal assignment on 941. Added checks for a closed handshake with no prompt and for edit history on both sides of an interrupted index change.

[Round 19](CRUCIBLE_2026-12-19_R19.md) · Corrected R18 from 443 to 441 passes after excluding two run summaries. R19 repeated 441 passes and 28 skips, verified 32 packaged recoveries across 928 and 929 and added four synthetic regression tests.

[Round 18 · build 929](CRUCIBLE_2026-12-19_R18.md) · `GatewayConnectionLimitTests` fail-first tests (`oversizedHeaderBlockInOneChunkIsRejected`, `duplicateMismatchedAndSignedContentLengthAreRejected`) failed on 928 (`200 OK` on 35 KB header, timeout on conflicting `Content-Length`) and pass on R18 (`11/11` with `ProtocolFuzzTests`). Full local suite: `441` passed, `28` opt-in skipped, `0` failed (`469` registered). TSan `31/31` (`3.526 s`, `0` warnings); ASan `31/31` (`3.079 s`, `0` warnings). Release `QueueFillBenchmark`: 230-msg median `28.3 ms`, 500-msg `63.1 ms`, `over50ms=0`. Verified 928 hosted CI (`50424858567`).

[Round 17 · build 927](CRUCIBLE_2026-12-18_R17.md) · `CheckpointTests.aBlockedIdleCheckpointRetriesAfterTheReaderFinishes` failed on 926 (`1128` pages uncheckpointed, WAL `4,655,632` bytes) and passes on R17 (`5/5` in `CheckpointTests`). Interleaved Release `QueueFillBenchmark` (`3` ABBA blocks, `n=18+18`, 924 vs R17): 230-msg median `187.9 → 59.6 ms`, p90 `347.6 → 88.0 ms`; 500-msg median `402.5 → 127.1 ms`, p90 `708.3 → 264.4 ms`; sends >50 ms `41 → 0`. Full local suite: `441` passed, `28` opt-in skipped, `0` failed (`467` registered). TSan `40/40` in `5` suites (`0` warnings); ASan `40/40` in `5` suites (`0` warnings). Verified 926 6-hour soak (`verdict: passed`), hosted CI (`50367774416`), and notarized archive.

[Round 16](CRUCIBLE_2026-12-18_R16.md) · CheckpointTests failed on 924 (log restarted mid-burst) and pass on R16, 4 of 4. Endurance verdicts checked with SIGTERM, SIGKILL and an undisturbed run. Interleaved queue fills (12 per size and build): 230 messages 111.3 → 29.4 ms median, sends over 50 ms 25 → 0 across 230 and 500. Full run: 438 passed, 28 opt-in skips (466 registered). Thread Sanitizer: 39 tests in 5 suites.

[Round 15 · build 924](R15_FOLLOWUP.md#recognizing-complete-replies--build-924) · The local suite passed 440 with 21 skipped. Thread Sanitizer passed selections of 139 and 49. Address Sanitizer passed 171, then the initially skipped benchmark separately. The mixed-ending test failed two cases before the fix and passed all four afterward.

[Round 15 · build 923](R15_FOLLOWUP.md#local-model-completion--build-923) · A synthetic server reproduced a blocked queue and a truncated response counted as success. With the fix, the next request after the delayed close took 2.94 ms at the median. Local tests passed 438 with 21 skipped. Thread Sanitizer passed selections of 139 and 46, and Address Sanitizer passed 170.

[Round 15 · build 922](R15_FOLLOWUP.md#live-queue-order--build-922) · A paused adapter received 1, 2, 3, 4 when 1, 4, 3, 2 was required. Individual and group actions now match their respective expected orders. Local suites passed 435 with 21 skipped. A separate Thread Sanitizer selection passed 139.

[Round 15 · build 921](R15_FOLLOWUP.md#queue-order-and-version-recovery--build-921) · On 920 a local adapter received a withdrawn version. Twelve resumed tasks also arrived in reverse order. On 921 the instrumented Mac app recovered 12, 230 and 500 messages with deliberately stale quit lists. A further ten natural runs passed, with transitions checked independently from SQLite. Extended local pass with the listener repair included 431 passes and 21 skips. Thread Sanitizer passed 135 selected tests. No lifetime probe retained its store.

[Round 15 · build 920](R15_FOLLOWUP.md) · Cached SELECT and failed INSERT statements retained bound values. Four 8 MiB inputs left 33,563,968 extra bytes in prepared statements on 919. After releasing inputs, 9,536 extra bytes remained. The 920 local suites recorded 419 passes and 23 skips. All 111 selected cases passed under Thread Sanitizer.

[Round 15 · build 919](R15_FOLLOWUP.md) · A paused test adapter exposed old grants on reuse, a message after Stop or Quit during startup and a permission change during launch. Malformed database rows exposed three unsafe command overrides and an incorrect acknowledgment of a competing draft. After repairs, 411 local cases and 99 Thread Sanitizer cases passed. 24 full-suite cases were skipped.

[Round 15 · build 918](R15_FOLLOWUP.md) · The 917 model lost fresh text after both a cleared and a nonempty draft dated one hour ahead. The packaged control lost text after the cleared draft. On 918 the two cases passed, as did conflict recovery, ten packaged cycles, 403 local tests and 42 Thread Sanitizer cases. There were 24 explicit skips.

[Round 15 · build 917](R15_FOLLOWUP.md) · On 916 the staged upgrade and clean installation passed. All 24 immediate draft quits, 12 approval interruptions across three sizes and 100 additional restarts passed. GitHub’s macOS runner failed during compilation. See the follow-up for the exact job and the 917 retest.

[Round 15 · build 916](R15_FOLLOWUP.md) · The three focused failures and the packaged immediate-Quit failure reproduced before the fixes. Afterward the packaged check passed 8/8. The full suite passed 401 tests with 24 skips and 40 focused cases passed under Thread Sanitizer. Sixteen matched workflow runs completed with no reported issues.


[Round 15 · build 915](R15_FOLLOWUP.md) · 398 executed local tests passed and 24 were skipped. 37 targeted tests passed under Thread Sanitizer. The two-room test reproduced five bad states before the fix, then passed after switching between 96 sends.

[Round 15 · build 914](R15_FOLLOWUP.md) · The injected second-write failures, stale recipients, failed revisions, overlapping names and delayed draft writes now have regression cases. See the linked report for executed, skipped and sanitizer counts.

[Round 15 · build 913](R15_FOLLOWUP.md) · 388 local tests passed, 23 skipped. Twelve passed under Thread Sanitizer. The paired 30, 230 and 500 turn stress runs verified all 48 restarts with no writes.

[Round 15 · build 912](R15_FOLLOWUP.md) · 386 local tests passed with 23 skipped. Eight delayed recovery trials per build cut the median incremental peak from 69,681,152 to 491,520 bytes. The initial integration run exposed a partial copy during a slow write.

[Round 15 · build 911](R15_FOLLOWUP.md) · Two interleaved 908/910 blocks completed at 230 queued turns. In 911 the five returning workflows passed after a failure with echoed history. The full local run passed 383 executed tests with 23 skips.

[Round 15 · build 910](R15_FOLLOWUP.md) · The optimized gap replay went from 100 misses in 100 attempts to zero. The two-descriptor case failed on the intermediate implementation and now saves both. The full local suite passed 382 executed tests with 23 skips.

[Round 15 · build 909](R15_FOLLOWUP.md) · 380 local tests executed and 23 skipped. Sixteen packaged restart checks passed at 30, 230 and 500 waiting turns. The coordinated quit-during-resolution fixture reopened and undid exactly the recorded bytes.

[Round 15 · build 907](R15_FOLLOWUP.md) · The two hosted failures on build 906 prompted a parent-alias reproduction. It failed locally before the fix. The 23 focused cases passed after it.

[Round 15 · build 905](CRUCIBLE_2026-12-17_R15.md) · Four new unlocked-writer cases failed with seven issues on build 904 logic. With the fix, 342 kit and 44 app tests passed (24 skipped entries, including the opt-in benchmark) and 27 tests passed under Thread Sanitizer. The race and 30-turn queue tests passed five extra times.

[Round 14 · build 904](CRUCIBLE_2026-12-17_R14.md) · A held approval with two more prompts failed four assertions before the fix. The corrected behavior passed 45 selected tests and the 20-test Thread Sanitizer run.

[Round 14 · build 903](CRUCIBLE_2026-12-17_R14.md) · The locked writer and hard link tests failed on the original implementation. Both now pass along with permission and stale-byte checks. See the run record for sanitizer results and skips.

[Round 13 · build 902](CRUCIBLE_2026-12-17_R13.md) · Both full local runs reported 330 kit tests and 44 app tests with passing suite results. The final log lists 23 skipped test entries, including live integrations and snapshots. The final 15-case Thread Sanitizer selection passed, including the approval case, the blocked helper and broken pipes. Five additional sanitized runs of the three new tests and two OpenClaw session cases passed. Each run raced close against 32 queued writes in 24 subprocesses, exercised a full pipe and rejected both write paths after close. No sanitizer report appeared. The original crash occurred on GitHub and was not reproduced locally.

**[Round 13 opening pass](CRUCIBLE_2026-12-17_R13.md)** · 34 tests across seven suites passed, including conflict recovery after relaunch, external editor saves and terminating grandchildren that ignore TERM. That last case passed in 1.756 s. The stop-after-EOF median was 13.2 ms. The earlier [failed run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50159452873) was superseded by [passing checks for build 900](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50162016140). Build 899 predates the watchdog correction.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). 327 kit tests and 44 app tests passed, including six new regression tests. Twenty conflict and process tests passed with Thread Sanitizer. The new external-save and journal tests failed with 14 issues and unbounded growth on unchanged code, and the stop-latency test failed with a 305.3 ms median against the round 11 watchdog.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). 321 kit tests and 44 app tests passed. Focused conflict and recovery suites passed with Thread Sanitizer. Local adapters, synthetic data and an in-memory secret store avoided live accounts.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). All 320 kit and 44 app tests passed. Eight focused tests passed with Thread Sanitizer. The Release test bundle passed ad hoc signature verification and the secret scan found nothing. No endurance run this round.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). All 317 kit and 44 app tests passed. Five focused tests passed with Thread Sanitizer and across 25 fresh profile runs. The ten-minute gateway endurance run used synthetic local clients.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Swift passed 317 kit and 44 app tests. Five focused tests also passed under Thread Sanitizer. The 25 repeat runs covered the conflict grid, file protection, saved approvals, retry history, app-model workflows and light and dark offscreen rendering. The isolated test build passed signature verification. The secret scan reported no findings. No production app, live accounts or paid models were used.

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). The local gateway completed an hour of synthetic concurrent requests and queue checks.

Local tests now use a memory store for the credential lifecycle. A disposable macOS CI runner also exercises the login Keychain. See [round 4](CRUCIBLE_2026-12-16_R4.md) for the staging checks and open risks.

**ShadowCode 3.0.1 build 890 · source candidate · December 16, 2026.** [Round 4 evidence](CRUCIBLE_2026-12-16_R4.md). Public distribution remains blocked. No change to existing release downloads. Build 888 handles invalid memory settings and agent EOF. Twelve serial focused checks passed following the hosted failures. Build 887 moves the gateway connection binding before its first capture. The local gateway and profile check passed 42 tests.

Run `swift macos/scripts/promote.swift --test` to repeat publication checks. The 1,000-swap trial and rejection cases passed.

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
Must not be repeated: the Keychain for these runs was made with the `security` command,
which changes the owner's own keychain list. Use an in-memory store ([rule](LEARNINGS.md)).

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

### Re-run after the owner's `grok login` (owner-approved, 2026-12-15 09:36 EST)
Same scope and rules: Grok Build **1.0.112** (87734434fd21) [stable], `LiveGrokTests` with
HOME = the owner's home only for the probe, working folder and ShadowCode files in
`scratch/shadowcode-build/live/`; no tools, no edits; ShadowCode read no credential and did
not call `authenticate`.
- Connection check (`initialize`): **passed**, 1.6 s.
- One synthetic reply (`session/new` + `session/prompt`): **passed**, 2.9 s; reply
  "ShadowCode connection check OK"; steps Start / Get a reply / Check the reply all passed.
- `✔ Test run with 1 test in 1 suite passed after 4.521 seconds.` No `grok` process left.
  Log (no credentials in it): `scratch/shadowcode-build/logs/live-grok-2026-12-15-rerun.log`.
- Grok Build is now live-verified for connection and a reply. Not exercised: tools,
  approvals, edits, cancellation.

## UI milestone 1.5a (2026-12-15)
Swift: **88 kit tests in 18 suites + 15 app tests in 6 suites passed** (12.99 s + 0.50 s)
after the verification fixes. New suites/tests this milestone: History (tombstones,
changed files), RoomLifecycle, Conversation (branches, pins, search), ProfileAndModel
(profile validation, read-only autonomy, approval expiry, avatar normalisation, benchmark
timings), Storage (report, diagnostics redaction), MentionQuery, RoomDeletionText.
Rust: not re-run; nothing under `native/`, `src-tauri/`, `ui/` changed since the baseline.

Live (Release `.test`, isolated HOME/data/Keychain, real Hermes + Qwen3 4B):
(Must not be repeated: a keychain made for the run changes the owner's own keychain list.
Use an in-memory store, see the [rule](LEARNINGS.md).)
- ⌘K search "calc" → message results; ↓ and Return jumped to the message.
- ⌘N sheet → "Review room" created; Room › Pin Room put it first.
- @ list, Return inserted "@Hermes"; Shift-Return newline; draft kept across rooms (SQLite).
- Edit request → inline approval card with a 14:59 countdown and the diff; ⌘R Review sheet;
  Deny there → recorded denied, calc.py unchanged.
- Regenerate (message "…" menu) → new task with `revision_of`, "2 of 2"; ⌘⌫ denied the new
  request; "Previous version" showed "1 of 2" with the first reply (`shots/s15-revision-1`).
- Profile: role and model changed and saved. Measure Speed on Qwen3 4B (numbers in
  PERFORMANCE_BASELINE). Load Now / Unload.
- Bug found live and fixed: autocorrect rewrote "calc.py" to "calculate.py" in a sent prompt.
- Screen matrix (`shots/matrix/`, 74 images): room, Inbox, Activity, Agents, Models,
  Projects, Memory, ⌘K palette, new-room sheet, profile sheet, Add Agent wizard, in light
  and dark at 760×560, 1200×760, 1440×900; Settings tabs light and dark. Found and fixed:
  sheets taller than a 560-pt window (buttons off screen).
- Accessibility audit (`ax_driver audit`): every screen above 0 unnamed controls after the
  fixes (first pass: Settings Permissions 2 and Agents 4 unnamed; re-run 0 on all 6 tabs).
- Keyboard-only: ⌘N, ⌘K + arrows + Return/Escape, ⌘F + Return/Shift-Return/Escape, ⇧⌘I,
  ⌘0, Return/Shift-Return, mention list ↑↓/Return/Tab/Escape, ⌘R/⌘⌫/⌘Y on the first card,
  ⇧⌘A wizard, ⌘, Settings, ⌘W.
- Not driven in the UI: choosing a picture (the open panel runs out of process and shows
  the real user's folders; covered by unit tests), room export save panel (same reason;
  export text covered by tests), dictation (needs the user's microphone).

## 1.5b: doubled Hermes replies (2026-12-15)
- Live capture (Hermes 1.0.1 + Qwen3 4B, edit request denied with ⌘⌫), trace
  `scratch/shadowcode-build/logs/acp-traces/acp-1797344076995.jsonl`: 37 streamed
  `agent_message_chunk`s ("\n\nFailed", " to", …) with messageId …ce2ed642, then one chunk
  "\n\nFailed to add … applied.\n\n⚠️ File-mutation verifier …" with the same messageId,
  then the `session/prompt` result. Cause: Hermes (see LEARNINGS), not the Coordinator
  (each chunk was appended once).
- Fix: `ReplyAssembler` (Coordinator and the wizard check). Tests: ReplyAssemblerTests (5),
  `aRestatedReplyIsStoredOnce` with a fake agent that replays the captured shape; that
  test fails with the reconciliation disabled and passes with it.
- Live after the fix: same request, Hermes again sent the restating chunk (trace
  `acp-*` second file), stored reply shown once (`shots/s16-restatement-fixed.png`).

## UI milestone 1.5b (2026-12-15)
Swift: **105 kit tests in 23 suites + 26 app tests in 9 suites passed** (13.94 s + 0.50 s)
at the final commit; before 1.5b: 88 kit + 15 app. New: ReplyAssemblerTests (5) and
`aRestatedReplyIsStoredOnce` (Hermes duplicate paragraph; proven to fail without the fix),
ActivityCenterTests, SessionRecoveryTests, MemoryReviewTests, ResourceMonitorTests (kit);
NotificationPlannerTests, ShortcutTests (including macOS refusing a taken hot key),
CompanionModelTests (polling only while shown) (app). Rust: no Rust changes in 1.5b.
- Live (isolated data, Hermes 1.0.1 + Qwen3 4B Metal): task Working → Waiting (approval in
  Inbox with the diff) → Deny from the Inbox card → Done; calc.py md5 unchanged
  (07ab02f5…); Remember → Awaiting review → Approve → history v1/v2 → Show Source Message;
  Quick Chat reply streamed ("6 times 7 is 42"); resource monitor: model 7.56 GB,
  33.7 tok/s since load, 57.8 tok/s now; quit with open work → confirmation → failed with
  reason → Inbox → Dismiss; kill -9 mid-task → banner "1 task was interrupted and not
  re-sent" → Inbox. The new 9:51 Hermes reply was stored once (duplicate fix holds live).
- Matrix: `shots/matrix-15b/` 66 shots + 2 recovery shots (Activity ×5 tabs, Inbox, Memory,
  Memory detail, Models, room activity popover at 760×560, 1200×760, 1440×900; menu bar
  popover, Quick Chat, Settings › General; light and dark). AX audits: 0 unnamed controls
  on every audited screen after fixing 2 Settings toggles (`logs/matrix-1.5b*.log`).
- Keyboard: ⌥⌘1/2/5 open Inbox/Activity/Memory; Quick Chat opens with focus in the
  message field, Return sends, Escape closes. The global hot key itself was not pressed by
  automation (posting it system-wide would reach the owner's apps); registration is unit
  tested.
- Not exercised: notifications (permission prompt is the owner's), Memory export panel
  (NSSavePanel is out of process; exporter unit tested).

## Milestone 1.6 (2026-12-15)
Swift (before 1.6: 105 kit + 26 app): stage 1 117 kit + 26 app; after stage 2
**132 kit tests in 31 suites + 29 app tests in 10 suites passed** (`logs/swift-test-16-a.log`;
the count includes 4 opt-in live tests that report as skipped without their environment).
Final run at aa66d05: **132 kit tests in 31 suites + 30 app tests in 11 suites passed**
(14.6 s + 0.7 s, `logs/swift-test-16-final.log`). New: FairQueueTests,
SchedulerGatewayTests, SchedulerCoordinatorTests, OpenClawInstallTests, OpenClawProfileTests,
OpenClawPreviewTests, OpenClawSessionTests, `aClientClosingAfterItsReplyIsNotACancellation`
(fails without the fix: proven by reverting it), ModelQueuePresentationTests,
ReplyInterruptionTests. A scheduler test that cancelled a request while the fake model was
still loading was made deterministic. Rust: no Rust changes.

Live (isolated data; models named per run):
- OpenClaw 2026.12.8 from the owner's archive (Node 24.24.0), `LiveOpenClawTests.
  openClawRepliesAndEditsOnlyWithApproval`: Qwen3 4B passed twice (41 s, 101 s); Muse
  Glimmer 30B passed once (465 s): reply, approved edit lands (Glimmer's first edit was
  malformed, the card showed exactly that, and a second approved edit fixed it), denied
  edit byte-identical (sha256 ba1a531f…), every Gateway listener 127.0.0.1/[::1], no
  established non-loopback connection, no survivors after shutdown. In the Glimmer run the
  model retried the denied edit 5 more times until the turn limit; the deny reason now
  tells it not to retry (live UI run: one try, then it waited).
- Shared room, `hermesAndOpenClawShareOneLoadedModel`: Muse Glimmer run 1 failed only the
  process-count check (`pgrep -f` counted the watchdog); run 2 passed (1 llama-server,
  OpenClaw then Hermes, Hermes waited behind). Qwen3 4B passed (27.8 s).
- UI (`.test` app, Qwen3 4B): Add Agent › OpenClaw › Set Up from Archive (env hook instead
  of the open panel) → Found → Check Connection passed (16 s) → Qwen → Send Test Reply
  passed (40.6 s) → added to the room; overlapping requests showed "Waiting for the local
  model (1st in line, behind Hermes)" in Activity, the room strip, Models and the menu bar;
  Stop on the waiting OpenClaw task freed the line (Hermes went on, queue Idle after);
  "Stopped" and "Interrupted" labels; OpenClaw edit card with the diff → Approve Once →
  calc.py changed exactly as shown; second card → Deny → calc.py sha256 unchanged
  (9ca79be8…). Gateway listeners loopback only (lsof). Quit left no processes.
- Matrix: `shots/matrix-16/` Inbox, Inbox filtered (empty state), Models, agent profile with
  context budget, wizard OpenClaw step, setup panel and refused-folder state, light and
  dark at 760×560, 1200×760, 1440×900; AX audits 0 unnamed on all 14 audited screens
  (`logs/matrix-1.6.log`, `logs/matrix-1.6-setup.log`).
- Keyboard: ⇧⌘A opens Add Agent; Escape closes the wizard and the profile; Return sends
  from the composer (all driven as key events). Not driven by keyboard this run: the
  wizard's Continue (it is the default button) and the segmented Inbox filters (driven
  through Accessibility).
- Not exercised live: OpenClaw with commands allowed; memory pressure (unit tested; not
  induced on the owner's Mac).
- Release: `dist/ShadowCode-3.0.0-1.6.zip` (14.5 MB), SHA-256
  f19dac2f06dd5596f8a503da935e18b30facf2bff45ea2eb75231b551260b7ee, CDHash
  fa155026522155d64aacdd39fca1c8584996f435; `codesign --verify --deep --strict` passes
  (team MJ53Q33F9P, hardened runtime). Not launched (real bundle id). check-secrets: no
  secrets in 1,459 tracked files.

### 1.6 follow-up: gateway served/cancelled race (coordinator's independent run)
- Found: `aClientClosingAfterItsReplyIsNotACancellation` failed once in the coordinator's
  full-suite run (passed alone 8/8). Cause: `served` was counted only after the last write,
  and a client that hung up on `data: [DONE]` could be seen as disconnected while the
  gateway still waited for the upstream stream to end, so the disconnect handler cancelled
  the connection's work and counted a cancellation.
- Fix (951e1d1): `markDelivered` before the final bytes are written; delivered connections
  are never cancelled by a disconnect, an agent's Stop or Stop All.
- Test made deterministic: fake server "LINGER" (stream stays open after [DONE] with a
  comment line); waits for `openConnections == 0` instead of sleeping. Old gateway: failed
  5/5. New: 10/10 alone; full suite 5/5 under a parallel release build (load average
  14-22 on 12 cores): each run "132 tests in 31 suites passed" (13.9-14.4 s) and "30 tests
  in 11 suites passed" (`logs/swift-test-16-race-1..5.log`).
- Release rebuilt: `dist/ShadowCode-3.0.0-1.6.zip`, SHA-256
  6c6f30d3fef0b205768bce72b4d297e1587e2f7ea48a0eca2b9785cab2e899be, CDHash
  bea530ce1d5534d0ca5fc29361779f0a41d7e292 (supersedes f19dac2f… / fa155026…).
- Live re-run after the fix with Qwen3 4B (`logs/live-openclaw-qwen-5.log`): both
  LiveOpenClawTests passed (approve/deny 92 s; shared room 23.3 s, one llama-server, Hermes
  waited behind OpenClaw); gateway served 6, cancelled 0; no survivors.

## Milestone 2: ShadowBridge stage 1 (2026-12-15)
- New: `BridgeTests.swift` (20 tests, 4 suites: read model and fixtures recorded from T3
  Code 0.1.16, sign-in and least privilege, monitoring, stage-2 design) against
  `Fixtures/fake_t3_mcp.py`; `BridgeModelTests.swift` (4 app tests: guided connection to
  Mission Control, bad address, status/evidence text, filters/grouping/model assignments);
  `LiveT3BridgeTests.swift` (opt-in, isolated T3 Code server).
- Bridge suites alone, 8 consecutive runs: 20 tests in 4 suites passed each (2.75-3.12 s).
- Full suite three times after the last change (`logs/swift-test-m2-1..3.log`): each
  "153 tests in 36 suites passed" (13.9-14.0 s; opt-in live suites skipped: Hermes, Grok,
  OpenClaw, T3) and "34 tests in 12 suites passed" (0.69-0.73 s). Before M2: 132 + 30.
- Live against the isolated throwaway T3 Code 0.1.16 server (127.0.0.1:47913, own data
  folder and auth, no provider CLIs; fake ACP agent): `LiveT3BridgeTests` passed 3/3
  (`logs/live-t3-bridge-1..3.log`): official OAuth with Read only, granted scope
  `orchestration:read`, token only in the secret store, one project shared, live link,
  `t3_thread_launch` refused by T3 Code (`capability_denied`), three threads started with
  T3 Code's CLI each reached the bridge by `thread.run_settled`, disconnect revoked the
  token in T3 Code (the old token then fails). No model was involved (fake agent only).
- UI: `ui/matrix-m2.sh` light and dark at 760×560, 1200×760, 1440×900 against the isolated
  server (`shots/matrix-m2/`), the connect flow driven through the app's sheet with the
  approval made through T3 Code's decision endpoint; AX audits 0 unnamed controls on every
  audited screen (Mission Control 7, thread 9, connect sheet 11, Settings › ShadowBridge 17).
- UI disconnect (`shots/matrix-m2/settings-disconnect-confirm-light.png`,
  `after-disconnect-light-1200x760.png`): Settings › ShadowBridge › Disconnect… › Disconnect
  removed the sidebar item; afterwards `security find-generic-password` finds no
  `t3bridge.token` for the `.test` service, and `bridge_threads` and `bridge.%` settings
  are empty in the data folder.
  (Must not be repeated: do not run `security` to check a test. With an in-memory store
  the check is made on the store itself, see the [rule](LEARNINGS.md).)
- Release built from 65f1080: `dist/ShadowCode-3.0.0-m2.zip` (15,008,697 bytes), SHA-256
  bde40917687a53a5378528e47c3fb697cf4b02ecc08e02b0ed9f5ff930d7c8ea, CDHash
  973a3f87f1e36277c0c3f2da2bb74da1774b5dd4, team MJ53Q33F9P; `codesign --verify --deep
  --strict` passes.

## Milestone 3 (2026-12-15, in progress)
### Grok Build verified (809a3dc)
- `LiveGrokToolsTests` (opt-in, the owner's Grok login, grok-4.7): run 1 failed (edit card
  had no diff: Grok sends only rawInput), fixed; runs 2 and 3 passed (29-32 s each:
  research, approved edit, denied edit with the file unchanged, cancel then "still here").
- ACPSessionTests + CoordinatorTests + OpenClaw suites: 45 tests in 9 suites passed.

### Onboarding and agent directory (stage 1)
- `swift test` twice: ShadowCodeKitTests 160 tests in 38 suites passed (13.9 s);
  ShadowCodeAppTests 37 tests in 13 suites passed (1.0 s). New: AgentDirectoryTests (4),
  OnboardingTests (3). Logs `swift-test-onb-1.log`, `swift-test-onb-2.log`.
- UI matrix (`ui/matrix-onb.sh`, test app, temp HOME with the real Hermes, Qwen3 4B
  Instruct 2507 Q4_K_M through the gateway), light and dark: welcome and choose at
  760×560, 1200×760, 1440×900; a real Hermes connection through onboarding ("It replied in
  47.0 s" cold, 18.4 s in the second run's dark pass); room step; "Open First Room"
  created the room with Hermes and the starter prompt as a draft, 0 messages sent,
  `onboarding.completed=1`. AX audit 0 unnamed on every audited screen (the project
  picker was unnamed in run 1; fixed). Agents directory light/dark at 1200×760 and
  760×560. Quit with the onboarding sheet open exits (no process left).

### Grok Bot adapter (stage 2)
- `swift test` twice after the change: ShadowCodeKitTests 169 tests in 39 suites passed
  (13.7-13.8 s); ShadowCodeAppTests 38 tests in 13 suites passed (1.2 s). New: GrokBotTests
  (9: webhook validation; check passes only on a returned result; only the person's message
  and room name sent, no cookies; untrusted results filtered (wrong type, fake PDF, wrong
  nonce, result.md as a link); Stop says Grok Bot may still finish; 401/404/429 and the
  200/300 an hour limiter; coordinator setup → round trip → room message without the
  project path, key absent from the database, removal forgets the key; link policy;
  detection by app presence only), OnboardingTests +1 (setup sheet round trip; abandoned
  setup forgets the key). Logs `swift-test-grokbot-1.log`, `swift-test-grokbot-2.log`.
- First fixture run hung: `waitUntilExit()` in the fixture's deinit (fixed with `waitpid`).
- UI matrix (`ui/matrix-grokbot.sh`, run 3), light and dark: welcome (no header strip) and
  choose (all 11 tiles visible without scrolling at 1200×760 and 1440×900) at three sizes;
  Grok Bot chosen through AX; Hermes connected for real alongside (23.3 s light); Grok Bot
  setup sheet at 1200×760 and 760×560; Cancel leaves no Grok Bot settings. AX audit 0
  unnamed. Found and fixed: AX press on a tile did nothing (`children: .ignore` dropped the
  press action). Run 2 failed because the scratch test keychain had auto-locked (see
  LEARNINGS); recreated under a new name with no timeout.
  (Must not be repeated: no keychain is made for a run any more, see the [rule](LEARNINGS.md).)
- Live Grok Bot round trip: not run (needs the owner's routine).

### OpenCode adapter and Install (stage 3)
- Live, Qwen3 4B Instruct 2507 (Q4_K_M) through the gateway, OpenCode 2.5.1 from the
  official zip (`LiveOpenCodeTests`): run 1 failed only because the test looked for an
  option ID containing "allow" (OpenCode's IDs are `once`/`always`/`reject`; the test now
  chooses by kind). Runs 2 and 3 passed (20.6 s, 21.5 s): check 5.8 s; reply "2 + 3 equals
  5." in 3.6 s; no non-loopback connection from OpenCode; approval card with the diff
  after 3.2-3.4 s, file unchanged until approved, then fixed; denied edit byte-identical
  (SHA-256 before = after); Stop cancelled in 0.024-0.026 s, then "still here"; no
  `opencode acp` left after quit. The planted permissive project `opencode.json` was
  ignored (edits still asked). Logs `live-opencode-1..3.log`.
- `RuntimeInstallTests` (6 + 1 opt-in): pinned release is an HTTPS GitHub asset; matching
  archive installs into `Runtimes/opencode/bin` and is found by detection; wrong checksum
  installs nothing; a new archive that doesn't report its version leaves the old install
  byte-identical; download from a loopback server verifies and installs and removes the
  archive; wrong size installs nothing; plain HTTP to another host refused. Opt-in with
  the real 2.5.1 zip: installed and detected in 2.1 s. `OpenCodeProfileTests` (3).
- UI (`ui/matrix-opencode.sh`), light and dark: OpenCode chosen through AX, Connect shows
  "Install (118.3 MB)" and "Use My Archive…" (AX audit 11 controls, 0 unnamed); Use My
  Archive (test build names the official zip) installed it and OpenCode connected for real
  8 s after the press (reply 5.0 s), Hermes alongside (22.3 s / 16.6 s); install.json has
  the pinned SHA-256; no partial or old folders. Shots `shots/matrix-opencode/`.
- `swift test`: the first full run hung in `FakeT3.deinit` (BridgeTests), which called
  `waitUntilExit()` on a cooperative thread; fixed with `waitpid` there and in
  BridgeModelTests. Then twice: ShadowCodeKitTests 180 tests in 42 suites passed (13.7 s);
  ShadowCodeAppTests 38 tests in 13 suites passed (1.2 s). Logs
  `swift-test-opencode-3.log`, `-4.log`. Secrets check: no secrets in 1510 tracked files.

### Pi adapter (stage 3)
- Manual RPC probe first (scratch, llama-server direct): reply 2.8 s; the edit stopped at
  the gate with `shadowcode-approval:<toolCallId>`; after "Allow once" the file was fixed.
  Outside read: `read ../outside.txt` asked; after Reject Pi got only the refusal (no
  contents). (Asked for `/etc/hosts`, Qwen3 4B declined to try.)
- Live, Qwen3 4B Instruct 2507 through the gateway, Pi 1.10.0 (`LivePiTests`): passed on
  both runs (16.8 s, 15.3 s). Check 4.3 s; reply 1.7 s; no non-loopback connection; card
  "Edit calc.py" with the diff after 2.1 s, file unchanged until approved, then fixed;
  denied edit byte-identical; Stop cancelled in 0.021-0.023 s, then "still here"; the
  planted `.pi/extensions/planted.js` never ran; no `pi --mode rpc` left after quit.
  Logs `live-pi-1.log`, `live-pi-2.log`.
- `PiTests` (7, `Tests/Fixtures/fake_pi_rpc.py`): approved edit with diff and usage;
  rejected and withdrawn edits leave the file; unrelated dialogs cancelled; unannounced
  call refused; Stop aborts within 5 s and the session answers again; model failure
  reported; private profile (one provider, token not on disk, no `_API_KEY` vars, gate and
  flags; bash only with permission); detection ignores a non-Pi `pi`.
  `RuntimeInstallTests` +2 (kept-folder tarball; opt-in real Pi tarball installed and
  detected as 1.10.0 in 1.5 s).
- UI (`ui/matrix-pi.sh`), light and dark: Pi chosen through AX; Use My Archive installed
  the real tarball and Pi connected 5 s after the press (reply 2.9 s), Hermes alongside;
  AX audit 11 controls, 0 unnamed; no leftovers. Shots `shots/matrix-pi/`.
- `swift test` twice: ShadowCodeKitTests 190 tests in 44 suites passed (13.7-13.9 s);
  ShadowCodeAppTests 38 tests in 13 suites passed (1.2 s). Logs `swift-test-pi-1/2.log`.

### goose adapter and Open Interpreter decision (stage 3)
- Open Interpreter rust-v0.0.71 source read (no live run): ACP permission requests carry
  only title and reason, so Not supported (D36). AgentDirectoryTests checks the reason.
- Live, Qwen3 4B Instruct 2507 through the gateway, goose 1.63.0 `goose-acp`
  (`LiveGooseTests`), four passes (17.9 s, 13.0 s, 14.2 s, 14.5 s). Check 4.3-4.7 s; reply
  0.81-0.89 s; no established non-loopback connection; card "edit · calc.py" with the diff
  after 1.37-1.42 s (options allow/reject once/always); approved edit applied; denied edit
  byte-identical; Stop cancelled in 0.021-0.026 s, then "still here"; nothing in
  `~/.config/goose`; no survivors. Runs 1-2 found goose's models.dev catalog (7 MB) in its
  data folder: goose fetches it at every start-up. After closing HTTPS (D36), runs 3-4
  showed `models_dev_catalog_fetched=false`. Logs `live-goose-1..4.log`.
- `GooseTests` (4): environment (approve mode, private root, no keyring, gateway as OpenAI
  host and path, only one `_API_KEY`, HTTPS closed with loopback excepted); goose
  `before`/`after` and `content` inputs become diffs; detection finds `goose-acp`.
  `CoordinatorTests` goose-style asks (kind "other": edit gets its diff, shell is a
  command, file unchanged after Reject). `RuntimeInstallTests` opt-in real goose tarball:
  installed and detected in 0.68 s.
- `swift test` twice: ShadowCodeKitTests 196 tests in 46 suites passed (60.1 s cold, then
  14.2 s); ShadowCodeAppTests 38 tests in 13 suites passed (1.3 s). Logs
  `swift-test-goose-1/2.log`.

### Open Interpreter adapter (stage 3, D37)
- Probe (rust-v0.0.71, scratch, temp HOME and CODEX_HOME, Qwen3 4B through a local
  llama-server): `untrusted` rejected, the qwen-code and local harnesses' tools fail over
  Chat Completions, unknown models get no apply_patch tool. Fixed by `harness = ""`, a
  model catalog entry (freeform apply_patch) and `on-request`. A logging deny-proxy saw 0
  outbound requests at start-up.
- Live, Qwen3 4B Instruct 2507 through the gateway (`LiveOpenInterpreterTests`), three passes
  (17.05 s, 17.07 s, 18.57 s). Check 5.0-5.8 s; reply 0.75-0.77 s; no established
  non-loopback connection; a read of a file beside the project refused by the sandbox (marker
  never returned); card "Edit calc.py" after 1.67-1.73 s with the whole file before and after
  (Allow once / Reject); approved edit applied; denied edit byte-identical (SHA-256 e4c26d94…
  before and after); Stop cancelled in 0.021-0.025 s, then "still here"; a planted project
  `.codex/config.toml` (never, danger-full-access) ignored; no `.codex`, `.openinterpreter` or
  `.agents` in the test HOME; no survivors. Qwen's patch kept a stray leading space it wrote
  itself, and the card showed exactly that. Tokens reported 0 (KNOWN_ISSUES 45). Logs
  `live-oi-1..3.log`.
- `OpenInterpreterTests` (12, `Tests/Fixtures/fake_app_server.py`): approved edit with the
  whole-file diff, usage and token counts; rejected and withdrawn edits byte-identical; an
  undescribed change declined without a card; commands declined unless allowed, then the
  exact command shown; permission and input requests get nothing; two-hunk and stale diffs;
  Stop interrupts within 5 s and the session answers again; a failed turn is reported and
  the session survives; UnifiedDiff placement; private profile (token not on disk, private
  CODEX_HOME and HOME, read-only no-network profile, HTTPS closed, 0600 config); TOML
  escaping; detection. `RuntimeInstallTests` opt-in real tarball: installed and detected as
  0.0.71 in 2.27 s. AgentDirectoryTests: Open Interpreter Supported via app-server.
- `swift test` twice: ShadowCodeKitTests 214 tests in 49 suites passed (13.7 s);
  ShadowCodeAppTests 38 tests in 13 suites passed (1.2 s). Logs `swift-test-oi-1/2.log`.
  Thread Sanitizer on OpenInterpreterTests, PiTests and AgentDirectoryTests: 25 passed,
  0 warnings (`tsan-oi.log`).

### Open Interpreter follow-up (coordinator review of 3170bf1)
- A fileChange approval with a non-empty `grantRoot` is now declined without a card and
  logged "Declined: asked for blanket write access to <root>" (before: a card, then
  "accept"). `OpenInterpreterTests` +3: the decline (file byte-identical, the log entry), a
  sandboxed read-only command listed as a tool call with its output, and both reaching the
  coordinator's Activity log ("OI: Run cat calc.py", "OI: Declined: …"), no cards.
- `swift test` twice: 217 tests in 49 suites and 38 in 13 passed (14.0 s, 1.2 s). Logs
  `swift-test-oi-grant-1/2.log`.

### Stress check of 24228b8 (2026-12-15, coordinator; detached worktree in scratch)
- Thread Sanitizer, full suite: 180 + 38 passed, 0 warnings.
- Address Sanitizer, full suite plus the stress tests: 182 + 38 passed, 0 errors.
- Full suite 10 times in a row under CPU load: 10/10 passed (about 2,180 test runs, no
  flaky test).
- Gateway storm (8 agents x 30 random steps: plain, stream, abandon mid-stream, linger,
  cancelAgent), 4 runs, one under TSan: 0 wrong replies, 0 unexpected statuses; afterwards
  open connections, active and waiting all 0. About 135-146 served and about 50 cancelled
  (by design) per run, 46-57 s each.
- Leaks: idle test app 0 leaks, flat at 112 MB for 8 minutes. Two scans of the test process
  mid-storm: 18.9 then 19.0 MB. One 112-byte object in Apple's CFNetwork (ephemeral
  URLSessionConfiguration cookie store), not growing, not ours.
- One real bug: requests that arrived while LlamaServerProvider restarted a crashed model
  got an immediate 502 (with the fake server, 2 failures before the first 200 at about
  0.42 s, three runs alike). KNOWN_ISSUES 43.

### Restart-502 fix (8ec4b84)
- Before the fix, the stricter `modelCrashMidTrafficRecovers` reproduced it: the request the
  runtime died on got 502; during the restart `[429, 502, 502, 502, 502, 502, 200]` (the
  429 was the single test agent's own line limit; the burst now comes from four agents); a
  restart that gave up answered 502 at once.
- After: three runs alike. The request the runtime died on got 503 with Retry-After 1; all
  five requests sent during the restart got 200 (first at 0.49-0.51 s); one restart
  (two "started"); a restart that gives up answers 503 with Retry-After 30 after 0.42 s.
- Storm (`SHADOWCODE_STRESS=1`), after the fix: 53.2 s, 144 served, 56 cancelled, 0 busy,
  0 other, 0 wrong, open/active/waiting 0. Log `stress-storm-fix.log`.
- Full suite: 199 tests in 47 suites + 38 in 13 passed (`swift-test-restart-fix.log`).
  Under `--sanitize=thread`: the same counts passed, 0 TSan warnings
  (`tsan-restart-fix.log`).

### Cancellation during a restart (follow-up to 8ec4b84)
- New `aRequestCancelledDuringARestartLeavesAtOnce` (fake server `slow-start`: 3 s to come
  up). Before: the slot was still held 2 s after the client left (restart loading). After,
  three runs: freed in 0.02 s while the provider still showed "Restarting".
- Gateway, scheduler and stress suites 3x: 31 tests passed. Storm: 56.6 s, 148 served, 45
  cancelled, 0 wrong or other, open/active/waiting 0 (`stress-storm-cancel.log`).
- Full suite 200 + 38 passed; under `--sanitize=thread` the same, 0 warnings
  (`swift-test-cancel.log`, `tsan-cancel.log`). The coordinator's ASan run of 8ec4b84:
  199 + 38 passed, 0 errors.

### Gateway forwards request bytes (D38, KNOWN_ISSUES 46)
- Diagnosis with the nanobot probe (Qwen3 4B Instruct 2507 Q4_K_M, llama-server b13331
  with the gateway's flags): the reply-then-edit prompts straight to llama-server gave a
  correct `apply_patch` and an "Edit calc.py" card; through a loopback proxy that re-encoded
  bodies with `sort_keys=True`, garbled calls like live runs 2-4 (keys in schema order
  `action, path, old_text`, `"old_text": "return a - b\n”, "`, no `new_text`) until the
  probe's 20-tool-call limit ended the turn (`max_turn_requests`, 76 s).
- New `GatewayTests.forwardsTheAgentsBytesWithOnlyModelAndCapChanged` (fake server
  `ECHO_BODY` returns the body it received) failed on the old forwarding and passes now;
  `JSONObjectEditTests` 4 passed. Gateway, process and stress suites: 30 tests passed.
- Full suite after the change: one failure, `overlappingAgentsAreQueuedOnOneLoadedModel`
  (model started twice). Not caused by it: with HEAD's gateway and fixture the scheduler
  suite failed 3 of 8 runs the same way. Cause and test fix in KNOWN_ISSUES 47; 10 of 10
  passed after.
- A full-suite run also hung at `BridgeMonitoringTests.externalThreadIDsSurviveARestartAndShowWhileOffline`
  (sampled: blocked in `Process.waitUntilExit()` on a cooperative thread, the same hang as
  the Grok Bot fixture). It now uses `waitpid`, as the fixtures' deinits do.
- Full suite twice after both fixes: 234 tests in 52 suites + 38 in 13 passed (60.7 s with
  another agent's TSan run on the machine, then 14.2 s; `swift-test-d38-1.log`, `-2.log`;
  the working tree also held the uncommitted nanobot work).

### nanobot adapter (stage 3, D39)
- Probe (scratch, stdlib ACP client): plain `nanobot acp` ran every tool without asking.
  With the gate, straight to llama-server: reply, outside read refused, "Edit calc.py" card
  with the whole file approved and applied, "Run ls -la" card; memory kept out of the
  project. Gate start with a missing function: exit 3, nanobot not started.
- `LiveNanobotTests` (Qwen3 4B Instruct 2507 Q4_K_M, llama-server b13331 Metal, through the
  gateway): runs 1-4 failed at the edit step (run 1 the model ended without a tool call;
  2-4 garbled `apply_patch` arguments, refused by the gate with no card). Cause: the
  gateway's sorted keys (D38). After 6c17a05, 5 of 5 passed: 26.4, 23.7, 22.8 s, then on the
  final gate 26.2 and 35.6 s. Each: check passed; reply "5" (1.1-2.2 s); no non-loopback
  socket; approved edit card with the whole file, file equal to the card's new text;
  denied edit, SHA-256 unchanged; outside read refused, no card; command card
  `$ touch ran.txt` with its folder, rejected, no file; Stop cancelled in 0.02 s, then
  "still here"; gate log "installed", 0 blocked; no process left. Logs `live-nb-5..9.log`.
- `LiveNanobotInstallTests` (opt-in, online): the official wheel installed with the 108
  locked packages from PyPI into a scratch venv in 43.5 s; `nanobot-ai 0.5.1` on 3.15;
  detected; the gate attached to it (`live-nb-install-1.log`).
- `NanobotTests` (11, system Python 3.9, no nanobot) passed.
- Full suite twice: 235 tests in 53 suites + 38 in 13 passed (14.3 s, 14.0 s;
  `swift-test-nb-1.log`, `-2.log`). Under `--sanitize=thread`, the nanobot, gateway,
  JSONObjectEdit, scheduler, directory and bridge-monitoring suites: 54 tests in 11 suites
  passed, 0 TSan warnings (`tsan-nb.log`).
- Follow-up (coordinator): the workspace identity file moved into the profile. Live runs 10
  and 11 passed (25.4 s, 20.4 s), project entries exactly `["calc.py"]`, the identity files
  under `nanobot/workspace-ids/`; the install test passed again (34.4 s), the gate attaching
  to the real install (`live-nb-10.log`, `-11.log`, `live-nb-install-2.log`).

### ShadowCode's tools for agents (D40)
- `ActionToolboxTests.swift`: 26 tests in 5 suites (WebFetcher 8, DocumentMaker 4,
  ActionToolbox 4, ActionBroker 3, ActionCoordinator 7) against `Tests/Fixtures/fake_web.py`
  (loopback; the fetcher's policy allows only its port) and the fake ACP agent's `MCPCALL`.
  Covers public-address rules, refused addresses, the default fetcher refusing this Mac,
  HTML to text, the size cap, non-text refused, a redirect to another address refused, no
  cookies kept or sent, Markdown blocks, PDF pages/text/metadata/paper, no overwrite,
  call checks and cards, Wikipedia-style search, MCP answers, reserved and revoked tokens,
  and through the coordinator: approved fetch, denied document (no file), approved
  document, search, no tools for read-only agents or adapters without the capability,
  wrong/missing token 401, foreign Origin 403, token revoked when the session closes.
- `LiveHermesActionsTests` (Hermes 1.0.1, Qwen3 4B Instruct 2507 Q4_K_M, llama-server b13331):
  run 1 failed: Hermes connected to the tool server while answering `session/new`, before
  the token was registered, got 401 and parked the server ("I don't have access to a
  create_document tool"). Fixed by reserving the token first; regression test
  `anAgentThatConnectsDuringSessionNewKeepsItsTools` (fails without the fix). Runs 2 and 3
  passed (39.7 s, 44.7 s): "Make the document “Fruit list”" card after 10.2/9.9 s, approved,
  `Fruit list.pdf` and `.md` saved for the room, reply linking the PDF; "Read 127.0.0.1"
  card after 4.2 s, approved, reply "The page title is “Test & page”". Gateway: 11 served,
  0 rejected. Logs `live-hermes-actions-1..3.log`; rendered page `shots/actions/`.
- Full suite twice: 262 tests in 59 suites + 38 in 13 passed (60.7 s, then 15.2 s;
  `swift-test-actions-1.log`, `-2.log`). TSan on the tool, gateway and coordinator suites:
  84 tests in 14 suites passed, 0 warnings (`tsan-actions.log`).
- In the app (Release `.test` build, isolated data and HOME, Hermes + Qwen3 4B): the document
  card appeared 27 s after Send, but Hermes gave up on the call after 30 s (its fixed limit
  for MCP servers from `session/new`) while the card stayed up; approving it afterwards
  recorded "approved" and nothing ran (reply: "the tool call timed out after 30 seconds").
  Fixed: cards for Hermes run out after 27 s; a card whose call ends unanswered is withdrawn
  (expired). Regression tests `aCardIsTakenDownWhenTheAgentStopsWaiting` (fails without the
  fix: card still pending, task stuck) and `theCardExpiresBeforeTheAgentGivesUp`.  Full suite twice after the fix: 264 tests in 59 suites + 38 in 13 passed (60.9 s, then
  14.9 s; the first run after each build takes ~60 s, also before this change;
  `swift-test-withdraw-1.log`, `-2.log`). TSan on the tool and coordinator suites: 60 tests,
  0 warnings (`tsan-withdraw.log`). LiveHermesActionsTests run 4 passed (41.3 s), card
  windows at most 27 s (`live-hermes-actions-4.log`).
- UI matrix (`ui/matrix-actions.sh`, Release `.test` build, isolated data and HOME, Hermes +
  Qwen3 4B), shots `shots/matrix-actions/`. Run 1: in light, after the document, Hermes
  answered "the web_fetch tool is not available" twice: it had hidden ShadowCode's tools
  behind its `tool_search` step and Qwen3 4B searched and missed them (dark passed). Fixed by
  turning `tool_search` off in ShadowCode's Hermes profile (the tool set is small);
  LiveHermesTests and LiveHermesActionsTests then passed together (59.5 s; fetch card 2.0 s
  after Send instead of 4.2 s; `live-hermes-ts-off-1.log`). Run 2, light and dark: document
  card 8-9 s after Send (1200×760 and 760×560; at 760×560 the card's buttons are below the
  fold until the room is scrolled), Review… sheet, approved, reply links "Fruit list.pdf",
  PDF rendered (`document-pdf-*.png`); fetch card for example.com 3 s after Send, denied
  (nothing fetched), Hermes said it was declined. AX audits: 0 unnamed controls on every
  audited screen (18-22 controls). No processes left after Quit.
  Not as planned: in light, the search card I meant to leave unanswered (to show expiry)
  was approved 4 s after it appeared by a click the script didn't make (the app was in
  front; most likely a person at the screen). One Wikipedia search ("Swift") went out. The
  expiry path is covered by `theCardExpiresBeforeTheAgentGivesUp` instead; no expiry
  screenshot.

### Watchdog missed a quick program's exit (KNOWN_ISSUES 50)
- Reported by the coordinator: under TSan on 3170bf1, `installsAMatchingArchiveIntoItsOwnFolder`
  hung for over 2 hours at 0 % CPU. Probe (`kq_probe.py`, scratch): a kqueue `NOTE_EXIT`
  watch set on a child that already ended fails with ESRCH and reports nothing; the
  watchdog ignored that result. The install test alone under TSan: 20 of 20 passed before
  the fix (idle machine; the race needs load).
- `ProcessTests.aProgramThatEndsBeforeItIsWatchedIsStillReported` (`/usr/bin/true` exit 0,
  `sh -c "exit 3"`; the watchdog's test-only `--test-delay-ms 300` makes the program end
  first): the old watchdog with only the delay added hung in both cases (killed at 10 s);
  the fixed one reports 0 and 3.
- After the fix: full suite twice, 265 tests in 59 suites + 38 in 13 passed (60.6 s, 15.0 s;
  `swift-test-watchdog-1.log`, `-2.log`). Full suite under `--sanitize=thread`: 265 + 38
  passed, 0 TSan warnings (`tsan-full-watchdog.log`). RuntimeInstallTests and ProcessTests
  under TSan 20 times in a row: 20 of 20 passed, none hung (`hang-after-*.log`).

### M3 close-out (d1a7ba9)
- Release built from d1a7ba9: `dist/ShadowCode-3.0.0-m3.zip` (15,714,884 bytes), SHA-256
  b8c71551ec7436ce18400134f5f73fa22a2ede6cbb4b89fd344f5f9507bdb00d, CDHash
  b067779782ddabbb74806b295d40a044d18e5a7b, version 3.0.0 (854), team MJ53Q33F9P, hardened
  runtime; `codesign --verify --deep --strict` passes on the app and on a copy unpacked from
  the zip. Not launched (real bundle id).
- Measurements in PERFORMANCE_BASELINE ("Milestone 3 close-out").


### Crucible 2026-12-16 (branch crucible/2026-12-16 from 0f44e20; report CRUCIBLE_2026-12-16.md)
Work folder `scratch/crucible/work/shadowcode/` (logs in `logs/`). Shared machine: `uptime`
beside each timing.
- Baseline at 0f44e20 (9:04, load 7.7-9.9): build 18.95 s; full suite twice 265 + 38 passed
  (15.2 s, 15.3 s); TSan 265 + 38 passed, 0 warnings (48.7 s); ASan passed (46.4 s).
- Proofs before each fix: 300-deep JSON decoded off the main thread ended the test process
  (signal 10); `BrokenPipeTests` on the old code ended it with signal 13; `RunawayLineTests`
  got the line's tail as a message; HTML "<" x 32,000 13.3 s, "<!--" x 8,000 8.8 s,
  "<script>" x 4,000 2.45 s; Markdown heading of 16,000 spaces 4.3 s; 300 half-sent
  gateway connections all open after 11 s (`probes/d6-before.txt`); the three
  stop-during-load tests failed (two loads, status failed); `aRequestWithoutARefusal…`
  failed (4 issues).
- Live (model.lock, Qwen3 4B, 9:42-9:44): `LiveSchedulerTests` 2 passed; the
  stop-during-load test on the pre-fix provider and gateway: 2 loads and "didn't start:
  CancellationError", after: 1 load, no failure (three runs). `LiveOpenCodeTests` (21.6 s),
  `LivePiTests` (15.4 s), `LiveGooseTests` (17.3 s), `LiveOpenInterpreterTests` (18.0 s),
  `LiveNanobotTests` (21.2 s; install test skipped) passed.
- Stress: `SHADOWCODE_STRESS=1 --filter StressGatewayTests` 4 passed (storm 51.0 s, 142
  served, 0 wrong, 0 left open; crash recovery first success 0.46 s), 9:35, load 5.6.
- Fuzz/property (`ProtocolFuzzTests`, 6 tests): see the report for counts.
- Release candidate at ea1b323: `build-app.sh` and `--test` built and verified; zip
  `artifacts/shadowcode/ShadowCode-3.0.0-870-crucible-arm64.zip`, SHA-256 aba22b5e…ab95;
  installed into `work/shadowcode/install`, launched with `env -i` and a fresh home: window
  0.78 s first, 0.33/0.40/0.38 s warm, idle 0.0 % and 44-45 MB, SIGKILL then relaunch ok,
  `PRAGMA integrity_check` ok, no helpers left (10:03, load 9.6-14.2; `logs/launch-check-final.log`).
- Final at ea1b323 (10:04-10:06, load ~8): full suite twice 299 tests in 72 suites + 39 in
  14 passed (15.6 s, 16.0 s; 22 opt-in tests skipped, 18 at baseline); Thread Sanitizer
  299 + 39 passed, 0 reports (39.8 s wall); Address Sanitizer 299 + 39 passed, 0 reports
  (26.3 s wall), both under `heavy.lock`. After 1b04f1f (test folders removed at exit):
  full suite 299 + 39 passed (10:15), 0 `sc-tests-*` folders left behind.
- Fuzz/property counts (`ProtocolFuzzTests`, seeded): 3,000 JSON round trips; 6,000
  random or mutated inputs to the decoder (357 accepted, all re-encode equal); 3,000 random
  objects through `JSONObjectEdit` equal to decode-and-set; 6,000 mangled objects (605
  edited, 518 checked); 2,000 MCP bodies (200: 524, 202: 1,001, 400: 435, 401: 40); 300
  mangled HTTP requests to the gateway, all answered.
- Endurance (`scripts/endurance.sh`, nice 10, no lock): 30 min (9:40-10:11) passed, 47
  rounds, 4,523 replies, 0 wrong, none left open; 60 min (10:12-11:11) passed, 89 rounds,
  8,487 replies, 0 wrong, none left open, footprint 15.0 to 18.7 MB (0.76 MB/h after the
  first quarter). A first 30-min attempt (9:32) died after 8 clean rounds with no issue
  and no crash report (KNOWN_ISSUES 63). 4 h and 8 h not run.
- Memory probes (temporary tests, kept in `work/shadowcode/probes/`): see KNOWN_ISSUES 65.
- `node scripts/check-secrets.mjs`: no secrets in 1,551 tracked files.

### Release 3.0.0 prep (2026-12-16, branch release/3.0.0 from f971aac)
Work folder `scratch/release/work/shadowcode/` (logs in `logs/`). Only docs changed
(CHANGELOG, README, MAC_PARITY, the in-app Help.html); no Swift source.
- `swift test` at 80691cc under `heavy.lock` (lock 16:22, load 5-21; `TMPDIR` and
  `--scratch-path` in scratch): 299 tests in 72 suites + 39 in 14 passed (16.1 s), 0
  failures, no warnings; 22 opt-in tests skipped (live, stress, endurance, snapshots, real
  release archives). Log `swift-test-1.log`. No live agent test was re-run for this release.
- `node scripts/check-secrets.mjs`: no secrets in 1,552 tracked files.
- CI's packaging-script tests run on this Mac: `test-check-secrets`, `test-build-apt-repo`
  (4 skipped), `test-native-packaging-env`, `test-native-source-fetch` passed;
  `test-native-release-auth` (31 of 59), `test-llama-build-inputs` (1, Metal found where
  the test expects CPU), `test-install-auth` (32 of 40) and `test-install-appimage.sh`
  failed for Linux-only reasons (macOS bash 3.2 has no `declare -A`, no dpkg). They target
  ubuntu-24.04, read none of the changed files, and `Checks` passed on main at f971aac.
  The `ui` job needs `npm ci` (a download) and wasn't run; `ui/` is unchanged.
- Build 877 (06212e9) was packaged and checked, then superseded by the Grok Bot Preview
  change below; it is not the release build.
- Grok Bot Preview (KNOWN_ISSUES 66, D41; Swift source changed): `swift test` at f92cdbb
  under `heavy.lock` (lock 16:34, load 5-7, same `TMPDIR` and `--scratch-path`): 300 tests
  in 72 suites + 40 in 14 passed (16.1 s and 1.2 s), 0 failures, no warnings; the same 22
  opt-in tests skipped. New: `previewEntriesAreConnectableAndSayPreview`, and
  `onlyAgentsWithAVerifiedRouteAreSupported` now ties each Supported entry to its Live*Tests
  file; `aPreviewAgentCanBeChosenAndSaysPreview` (onboarding tile badge, help, VoiceOver
  label, selection). Log `swift-test-2.log`. Not looked at on screen (no window launched for
  it; the tile and card text is checked by the tests).
- The release ZIP is built from the tip of release/3.0.0 after this entry; its checks and
  SHA-256 are in the release notes.
- 2026-12-17 R12 CI follow-up: watchdog grace measured by clock, not by counting sleeps; ProcessAndGatewayTests 3/3 locally plus the stop test under background throttling.
