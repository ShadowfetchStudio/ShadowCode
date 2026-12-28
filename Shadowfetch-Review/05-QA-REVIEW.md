# Build 1299 · QA · Initial independent review, 27 December 2026

Rebecca Lawson gave **62/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/04/ with SHA-256 `e87b5a99facbcfb052afc3fcf20af94293ff49c5e8ed9017832b50022518becb`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode 3.0.2 (1299) · Independent QA review

**Rebecca Lawson · 04 · QA Director**
Private initial round, 27 December 2026 · **62/100 · BLOCKED**

**Hold this build.** The active Kit log records a test failure on the started-coordinator lifecycle path. The full run remains open. There is no proof of a leak. The best positive evidence is recovery of queued work. All 80 instrumented fills reopened with 230 paused items, one interrupted edit, no pending approval and no file write. The principal limit is where that evidence ends. The probe kills the process **after** the queue settles. Ordinary startup, in-flight interruption, real agent connections, the complete native test sweep and customer operation of the delivered app remain unqualified. Keep production paused. Preserve these initial findings for challenge and assess any later evidence separately.

## Candidate and method

| Item | Independently checked |
|---|---|
| Source | `projects/shadowcode-board97`, clean `review/board97-sc`, HEAD `6f5e79574318a3016e974d0062c5f4f386e1cabd`, revision count 1299 |
| Archive | `evidence/sc/bundle/scq07-zip/test-only.zip` · SHA-256 `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec` |
| Rules | `RUBRIC.md` · SHA-256 `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`. Five direct judgments in role order. No normalization or correction credit. |
| Scope | Saved macOS 27.3.1 arm64 results, Swift 6.4, test identifier `com.shadowfetch.shadowcode.test`. Portable 2.3.1 source and local Rust, desktop build and web UI results. No alternate OS execution established. |

I inspected source, launch and test scripts, product instructions, manifests, event streams, stdout, raw room logs, timings and six selected images. I ran read-only verification and in-memory challenges. I launched no app, test, benchmark or service and used no accounts. No prior testimony enters the score. I weighted durable outcomes and actual input delivery more heavily than a rendered state. This is my QA judgment. I assigned no points for aesthetic preferences.

### Five initial marks

| Check | Raw | Basis and deductions |
|---|---:|---|
| Regression design | 23/30 | Four Swift discovery outputs agree. Stamped events match 318 completed and two skipped functions. Seven focused selections add distinct Kit coverage and the two Release benchmarks. Portable listing and outcomes reconcile by target and name. Deduct 5 for missing complete Kit and ordinary App runs and 2 for the PreviewPanel fixture accepting failed outbound transport (QA04-02). |
| Workflow coverage | 18/25 | All five jobs ran for new and returning app models. Cases exercise stale recipients, queued task identity, covered approvals, conflict undo, search, memory, settings and exports. Deduct 4 for unverified system entry points and integrated workflows, 2 for incomplete offline and real provider paths and 1 for locale and input-method coverage. |
| Failure handling | 14/20 | Verified 40 Cancel/Quit and 40 forced-stop fills with separate reopens. Tests cover draft failure, rejected copies, duplicate retry and interrupted siblings. Deduct 2 for missing in-flight cut points and packaged resume, 2 for incomplete full-volume and upgrade recovery, 1 for short stress evidence and unresolved first-send latency (QA04-01), and 1 for the failed lifecycle deadline (QA04-03). |
| Delivery validation | 7/15 | Archive integrity, executable identities, helper metadata, extraction parity and isolated build, promotion and start fixtures are supported. Deduct 3 for no candidate install, update and rollback cycle, 3 for absent distribution signing, notarization, Gatekeeper and hosted qualification, and 2 for unexecuted target OS and portable package tests. |
| Current customer journey evidence | 0/10 | No current human first-use or returning sessions on the candidate with steps, switches, errors, elapsed times and accessibility outcomes. The five-job fixture uses direct coordinator calls, synthetic approvals and two scripted adapters. All 10 points withheld. |

## Evidence reconciliation

Below, paths beginning with a run name are under `evidence/sc/runs/`. **A** means `opt-scq07-sc-shots/stdout.log`, **N** means `scq07-named/stdout.log`, **L** means `sc_6f5e7957_f433_001-` plus the indicated suffix. Line numbers refer to stdout unless a source file is named. Product paths are relative to the frozen checkout. App and Kit test file names expand under `macos/Tests/ShadowCodeAppTests/` and `macos/Tests/ShadowCodeKitTests/`. The companion JSON binds the underlying board files.

* I hashed all freeze references and the archive result's declared files. ZIP CRC reads succeeded. All 38 payload files matched size, SHA-256 and mode against the original manifest, excluding Apple metadata from the payload count. The extracted manifest matches the original. The main executable `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484` matches the room build and trial records. I checked the room harness and scripted agent digests against source. Plan and result SHAs, clean status and listed digests matched the completed run evidence used here.
* **Swift.** Raw discovery in `scq07d-discover`, `scq07r-discover`, `scq07r-discover-relist` and L discover gave the same 1,165 distinct names (320 App, 845 Kit). I matched declared functions to starts, ends and skips by full test ID, checked case pairs, run boundaries and issue events, then joined to inventory without the trailing file location. A lines 1, 826, 863, 1002–1017 give the SDK 15.0 runner stamp and summary. There were 318 completed methods, 231 parameter cases within 75 methods, two skips and no failure. The two skipped methods completed in Release `opt-scq07-sc-bench` lines 73 and 101. They remain skips in A.
* **No double counting.** N 17, queue-select 4, queue-shipped 4, bench 7, queue 1, export 1 and stress 4 give 38 executions and 34 distinct identities. The two queue runs repeat the same four methods. Fourteen of the 34 already completed in A. The combined union is **338/1,165** across configurations, comprising 320 App and 18 Kit. The 827 remaining Kit identities have no completion credit here. This is a count of methods, never an estimate of line coverage. The full ordinary App run is separately outstanding per `macos/TESTING.md:34–45`.
* **Open run.** At the evidence cutoff, L core had a Kit-only plan and no result receipt. Its first 49,082 stdout bytes ended at line 635 with the length-72 case of `CoordinatorReviewTests.swift:7–34` starting (prefix SHA-256 `53dd41ea79fc3b8960c6c81a805e6475807bb9ea7ed28bd2d52537b88592b04f`). Process samples continued through at least 16:24:57 UTC. The log later advanced through that case. Separately, it already contained the explicit lifecycle failure preserved below. I gave no credit for partial results. The plan is stable. The growing log is excluded from immutable references.
* **Portable.** I matched each Rust target and name across L rustlist, rustignored and legacy. All 1,542 identities reconcile to 1,522 ok, 20 ignored, zero failed across 95 summaries. L loopback, savedpage and builtui ran three different ignored tests separately, leaving 17 without execution here. The built-UI case tests cleanup of a disposable project. It does not drive the desktop. L ui reports 870 passes in 154 files, independently summed from 154 unique file rows. The happy-dom run has two console errors discussed below. L scripts has 50 individual successes and scannerfixture has eight. The compiler, typecheck, bundle check and scanner are separate controls. I did not add them to test totals.
* **Screens.** The A plan points to `scratch/b97/board97/sc/work/opt-scq07-sc-shots/{shots,setup-shots}` under the workspace. All 139 and 20 PNGs had valid headers, distinct digests within each folder and modification times inside its run window. SHA-256 of sorted lines `<hex digest>  <filename>\n` was `c23cdbf826cb23c8b26a27e25b14a957ce679f62516964ba083802e275b25da1` and `6871320edca516ea4c764b4dceb567e0bcc58279361655183a8ba0bc397bf4cc` respectively. These are my current fingerprints. The stamped summary supplies counts, not an original signed image manifest. I viewed setup-connect-failed, setup-model-8gb, work-compact-dark, failure-compact-light, room-mention-list-compact-light and window-760. Retry, low-memory guidance, the overlay, failed tasks, mention choices and uncovered action buttons are visible. SetupSnapshotTests.swift:31–43 injects the network loss and memory state. The images cannot establish actual failure recovery or keyboard completion.

## QA matrix

“Observed” means a completed check in its stated environment. A model, hosted view, fixture or source-only observation leaves the customer step in the final column open. The menu and keyboard inventory follows `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift:298–386`. Finder registration is in `macos/Resources/Info.plist.in:15–42`.

### Five jobs, new and returning

A 327–335 records `CrucibleR6AppTests.swift:10–130,140–216`. These times in seconds measure app-model calls with scripted agents, a reused settings object and in-memory secrets. A returning launch reconstructs the model in one process. Job 1 measures opening a project on first use and restarting the model on return. Job 2 measures connection then rechecking. Job 5 measures sibling outcomes. The separate retry took 0.1941295 s and failed again as induced. These clocks cannot measure a person's effort.

| Job and control | New / returning seconds | Observed assertion | Still to run through visible controls |
|---|---|---|---|
| J1 · File → Open Project Folder, ⌘O | 0.029245833 / 0.277087208 | Room created, same ID and one workspace restored | Cancel selection, deny access, reconnect a missing volume. Reopen once without duplicating the project. |
| J2 · Set Up Agents, Add Agent, Participants | 0.207818292 / 0.127178042 | Both fixture agents connected, identities and room membership restored | Check install, cancel, reconnect and remove for each supported adapter. No silent enablement or spurious connection after Skip. |
| J3 · @mention, Return, Activity | 0.070200583 / 0.06881275 | Two directed coordinator sends succeeded, new task IDs after restart | Verify visible routing, intended owner and reply content through keyboard and pointer, including one renamed agent. |
| J4 · Review, resolve, Undo | 0.143576542 / 0.148666292 | Injected requests, second edit kept, unrelated edit survived Undo | Drive actual competing proposals. Compare bytes after an external save and restart. Verify only the intended change is undone. |
| J5 · Stop, Retry, reopen | 0.131613708 / 0.1377075 | One scripted crash left its sibling successful. Concurrent retries shared one child. | Interrupt during a save. Recover the broken agent, retry once to success, verify exactly one child and unchanged sibling output. |

For each job record first completion, actions, context switches, repeated work, wrong turns, assistance and elapsed time with a clean profile and on a subsequent launch. Repeat keyboard-only and with VoiceOver. No current observations of people completing this sequence were supplied.

### Native controls and states

| ID · entry / transition | Evidence and scope | Negative case and required outcome still open |
|---|---|---|
| M01 · Welcome → Choose → Model → Connect → First Room, Back, Skip | A 733–757, 996–1000. OnboardingTests.swift:8–27,86–138 checks a scripted reply, prefill and zero sent messages. | Skip during discovery, reopen via File and hit Return once. No late registration, surprise download or double delivery. |
| M02 · Agents, Add, Locate, Check Again, Remove | A 907–923 and N 47. Moved program, wrong selection, cancelled check and explicit removal choice exercised. | Swap a program between Locate and Check Again. Require fresh confirmation and preserve an unselected profile. Verify preview labels against actual availability. |
| M03 · Models, import, Download Again, memory limit and unload | A 75, 783, 887–903, N 41. Low-memory and unknown-file branches, file-only progress and recovery. AppModel.swift:1620–1642. | Go offline during transfer and verification, restart, retry a damaged same-size file. Keep the old model usable. Test cached inference offline with no cloud fallback. |
| M04 · Finder / Dock, folder and GGUF, ⌘N | A 63, 75 test model paths. ShadowCodeScene.swift:10–18 guards on the delegate model. ShadowCodeMain.swift:35–38 assigns it in a view task. | Deliver both URLs on a cold start and while running. Require one selection or explicit rejection per item, including a slow volume. Early loss remains a hypothesis. |
| M05 · Projects, pin, archive, duplicate, restore, delete, Undo | A 73, 507, 530–540, 719 covers selection, state text, removal refusal, folder preservation and multiple undos. | Repeat long-name duplicates, archive with tasks, reopen and restore. Preserve distinct titles and project files. A state label alone cannot certify the action. |
| M06 · Composer, attachments, participants, Quick Chat | A 495–497, 709–715, 761–773. ParticipantTests.swift:7–288 exercises stale recipients, switched rooms and simultaneous failures. AppModel.swift:1194–1255 separates submissions. | Race a delayed Return with a new draft and Quick Chat, then quit. Preserve both originals for recovery. No silent rebroadcast or attachment reuse in a different room. |
| M07 · Stop / Resume, versions, pause, queue holder | A 77, 785–792, 858. Both queue-select and queue-shipped ran counts 1, 3, 4, duplicate prompts and large queue checks. QueueAndInboxTests.swift:90–238. | Change agent name, branch and model holder during a keyboard action in a large room. Ensure stable task ID and at most one dispatch. |
| M08 · Inbox / room, Approve Once, Deny, Review, Escape | A 127–188, 251–271, 725, 739. ApprovalWarningTests.swift:93–190 and CompactWindowTests.swift:135–259 cover stale files, key repeat, covered controls and fresh action. | Expire a request while its review sheet crosses the 1,040-point inspector boundary. A held key must never apply to its replacement. |
| M09 · Inspector, conflict review and Undo | A 520–530, N 37. Matching names distinguish edits. Failed restore retained draft and undo. | Crash between file replacement and journal finalization. Reopen, inspect both edits and verify one consistent undo with original bytes intact. |
| M10 · ⌘F, ⌘K, room switch, older messages, presentation | A 493, 532–544, 761–775. InterfaceRoomTests.swift:125–198,488–562 covers growing transcripts and scroll position. | Search during incoming tokens, toggle presentation and switch rooms. Never show prior room content or lose focus when returning. |
| M11 · Remember, Memory, project picker, expiry | A 532–536, 715–725, 844. Expiry, save failure and project-specific refresh checked. | Revoke or expire a record offline. After restart, inspect what each agent is actually sent. Exclude expired, unapproved and foreign records. |
| M12 · Settings, Permissions, Privacy, Help, diagnostics | A 346–354, 867–885, 925–956. Store isolation, launch choices, command disclosures, build display. | Deny access, change an override mid-turn, save diagnostics to an unavailable target then retry. Compare preview to file with seeded private markers. Verify actual help destinations privately. |
| M13 · Menu bar, global shortcut, notification, closing last window | A 287–313, 544, 988–992 and N 39. Planner and conflict checks ran. Probe suppression is deliberate in SystemPresenceTests.swift:9–44. | Test allow and deny, disabled shortcut, notification after room deletion and close versus quit. Confirm focus, correct destination and no orphan work. |
| M14 · Connect T3 Code, scope, Mission Control, Disconnect | A 218–226, N 8–21. BridgeModelTests.swift:52–86 uses a fake server. Rejected sessions, stalled pagination and polling covered. | Withdraw scope during an outage. Reconnect or disconnect with expired consent. Check stale rows disappear and no action is sent. Real browser and credential lifecycle remain pending. |
| M15 · Export JSON / Markdown, save, retry | A 338–342, 741. Debug export lines 5–8 and RoomLifecycleTests.swift:300–327 verify every body in 100,001 equal-time JSON rows. | Repeat at scale in Release in both formats. Remove destination or room during save, retry and compare all bytes. Leave prior file unchanged on failure. |
| M16 · Quit, Cancel, recovery banner, Resume Paused | A 242–244, 334, 769–771. RecoveryOrderTests.swift:7–63 resumes twelve seeded tasks in-model. Packaged probes below verify reopening. | Cut before and after durable commit, then invoke the banner twice. Resume only eligible work once per owner and branch. No replay of a dispatched edit. |
| M17 · Startup failure, Restore Copy, Move Aside, alternate copy | A 800–805, 960–984, N 25–29, 63. Locked, damaged, newer and full conditions and stale repair refusal. ShadowCodeScene.swift:89–118,149–180. | On disposable media inject constrained space or removal during migration. Compare database and sidecars, verify incomplete repair guidance and recover through a second restart. |
| M18 · Language, accessibility, layout and appearance | A 251–283, 485–489, 515, 542, 931–936. Hosted compact/light/dark, contrast, labels and focus. Archive development region en, no packaged .lproj or .strings found. | Exercise RTL, long text, composed characters, IME Return, alternate keyboard, time zone and daylight change. Preserve exact draft, expiry, readable actions and predictable fallback. No translation promise inferred. |

### Installation, compatibility and portable 2.x

| ID · entry / transition | Evidence and scope | Remaining test and acceptance condition |
|---|---|---|
| D1 · Source build, ZIP, first launch | Build receipt, original and extracted manifests, Mach metadata, L buildfixture / startfixture / swapfixture. Promotion self-test covers 1,000 swaps and refuses symlinks. | Rehearse the full install script, wrong identity, occupied backup, launch during staging and interrupted replacement. Keep a runnable previous copy. `macos/scripts/install.sh:26–67` and `test_install.sh:35–59` describe separate paths. No completed full installer receipt here. |
| D2 · Help → Download Updates, replace, revert, remove | Help text and recovery behavior only. README.md:125–150,269–302 describes separate 2.x data and backup retention. | Upgrade from supported prior copies with old preferences, sidecars, paused work and co-resident 2.x data. Restore from the matching pre-upgrade backup. Verify no legacy mutation, explicit data removal only, and newer-schema refusal. |
| D3 · Distribution and OS | All three Mach binaries arm64. Minimum 15.0 in plist. Ad hoc, no team, fake ACP resource. ShadowCodeMain.swift:19–24,47–49 selects a special boot path. | Test minimum macOS 15, macOS 26 and current supported Apple silicon systems including low memory. Validate clean download, signature, helpers, quarantine, hardened runtime, notarization, stapling and Gatekeeper on a separately identified distribution artifact. No Intel claim. |
| P1 · Portable accounts, picker, Compare, remote, automation, worktrees and voice | L ui 12–61, 100–126, 166–185. Local component evidence. L legacy 20–60, 138–163 checks approval and cancellation logic. | Exercise packaged Tauri keyboard and pointer paths, expired account, offline compare, voice denial, parallel cancellation, remote disconnect and restart. Preserve the successful lane and limit approval to its intended action. |
| P2 · Offline downloads, data recovery, updates | L legacy 215–224, 263–279, L ui 107–108, 126. `native/core/src/data.rs:1906,2060,2090`, `local_downloads/tests.rs:392,501` and `endpoints.rs:269` under the same core source. | Drop connection, corrupt partial, restart and verify retry integrity. Interrupt installed upgrade and verify snapshot recovery in the real package. Live download remains ignored. |
| P3 · Preview, Pick element, attach | L ui 66–93. Component assertions pass with outbound errors. See QA04-02. | In each target webview verify hello, ready, pick, cancellation, reload and one chip tied to the current frame. |
| P4 · Windows and Linux installation, update, display | L desktop and binary verify local build evidence. L legacy 2139–2156 and `src-tauri/src/window_size.rs:675–701,837–945` exercise modeled screens. L webcheck confirms no test transport in the web bundle and warns about chunk size. | Run authenticated Windows and Linux install, upgrade, rollback and uninstall on supported packages. Exercise WebView2, X11 and Wayland at fractional scaling, small screens, native permissions and sandbox fallback. Reject wrong-platform updates. No machine installation performed. |

## Interrupted work and raw timing checks

I joined all 22 named subtrials to `evidence/sc/room/scq07-{q,m,r}/result.json`, matching SHA, binary, build receipt, run log, per-trial result and listed artifact digests. For each profile I checked mode log, ordered marker, 230 timings, accepted/returned/queued/visible counts, duplicate and error fields, and separate verify output. Quit logs contain both Cancel and Quit. All 16 streamed fills report chunks and cancellation. The harness checks persisted rows, owners, transcript links and dispatch order (`macos/scripts/room-quit.py:79–112`). I replayed logs, without independent access to the disposable databases.

| Group | Conditions | Quit / kill / reopen | Sends over 50 ms / total | Worst send ms | Largest tick gap ms |
|---|---|---:|---:|---:|---:|
| q | Three acceptance runs, 10,000 short history rows, immediate, idle, no trace | 15 / 15 / 30 | 0 / 6,900 | 43.013834 | 49.975667 |
| m | 16 diagnostics varying history, warm-up, stream and tracing | 16 / 16 / 32 | 2 / 7,360 | 426.372042 | 215.151209 |
| r | Three diagnostics, 0, 1,000 and 10,000 rows, longer bodies for nonempty histories | 9 / 9 / 18 | 1 / 4,140 | 81.151417 | 63.153833 |

`macos/Sources/ShadowCode/RoomProbe.swift:36–47,80–126,163–247` uses a scripted adapter, in-memory secrets and no model server. The timer wraps coordinator submission, bypassing the normal composer. The kill follows settlement and stream cancellation. `RoomProbeTiming.swift:78–106` checks ordered model records. “Visible” is model membership, without a rendered-frame guarantee. The probe's verify branch leaves items paused. The explicit resume branch requires another mode. The final counts are 18,400 sends, 80 separate reopens, 80 interrupted edits and zero reported writes. This does not cover loss of power.

The separate Debug queue log at lines 6–8 shows a 98.202292 ms send at 273 of 500 in one round. The Release stress log lines 6–14, 76–85 records 272 requests in three gateway rounds, 565 rooms, 1,695 turns, 142 undos and a separate mixed test with 150 ok, 39 cancellations and zero wrong. Its one-minute settings leave the multi-hour checks in `macos/TESTING.md:249–251` open.

## Confirmed findings

### QA04-01 · P3 low · Delay on first queued send in diagnostic workloads

* **Steps and expectation.** In the frozen test probe hold the edit approval, use 10,000 short earlier messages, wait two seconds with no stream, enqueue 230 and inspect the first admission with tracing off and on. Compare to the runner's zero sends over 50 ms criterion (`scq07-m-lwit/room-tool.py:376–395`). These are diagnostics. Only accept mode enforces the criterion through exit status.
* **Actual and impact.** In `scq07-m-lwiu/room-hghj3grs-kill.log:6–7` and `scq07-m-lwit/room-bxzi_09h-kill.log:7–8` item 1 took 426.372042 and 208.731542 ms. Two of four warm, long-history, idle fills missed. `scq07-r-1000/room-7hly4sjo-kill.log:6–7` shows 81.151417 ms on item 1 with 1,000 longer messages. All three delays precede the kill. They can delay admission feedback. There is no demonstrated wrong result, lost task or measured user-visible freeze.
* **Localization and correction.** RoomProbe.swift:10–22,170–199,228–233 splits the phases. In the traced slow fill, send 1 spans `commit.begin` at 2,069,967,791 ns to `commit.end` at 2,277,994,833 ns, **208.027042 ms** around `macos/Sources/ShadowCodeKit/Persistence/SQLite.swift:357–375`. The other two have long coordinator intervals without the same trace. Storage, scheduling and checkpoint causes remain unresolved. Separate first admission from steady state. Measure commit, file sync and maintenance together before changing checkpoint scheduling. Keep durability guarantees. Verify repeated warm/cold pairs in both orders with and without tracing, matched storage load and normal composer latency. Require zero late admissions under the agreed condition and unchanged recovery invariants.

### QA04-02 · P3 low · Portable preview test loses two outbound commands

* **Steps and expectation.** Follow `ui/src/components/PreviewPanel.test.tsx:40–47,69–81,106–159` using the detected server, frame load and Pick. The fixture should verify correctly targeted hello and pick requests and accept a solicited response without unexpected console failures.
* **Actual and cause.** L ui lines 66–70 and 80–84 record two happy-dom SecurityErrors from `PreviewPanel.tsx:151–155,215–219,358`. The fixture opens about:blank with a null recipient origin, then supplies synthetic ready and picked events. Its three tests pass at line 93. The test does exercise inbound filtering. It could still pass with broken outbound delivery. This finding is confined to regression protection. A shipped preview failure is unverified.
* **Correction and verification.** Capture the outgoing command and exact target in the component fixture before emitting a matching response. Fail unexpected console errors and retain negative origin and unsolicited-pick checks. Confirm that dropping either command fails its test. Repeat using a private origin-matched local frame in each packaged webview, checking one attachment and no console error. Keep production origin checks intact.

### QA04-03 · P2 medium · Required coordinator lifecycle regression failed

* **Evidence boundary.** L core is in progress. Its log contains an explicit terminal failure for this method and suite. The excerpt below is the exact UTF-8 content of `evidence/sc/runs/sc_6f5e7957_f433_001-core/stdout.log` lines 599–607 including final LF, 857 bytes, SHA-256 `c54dccdd91089de8ed6cebcc7f67f787b815a7f5d6b85a0f1a2496b3705add38`. It is preserved here because the full log can grow. No completion or credit is assigned to the enclosing run.

```text
◇ Test closedCoordinatorsReleaseTheirStores(path:) started.
◇ Test case passing 1 argument path → .initialized to closedCoordinatorsReleaseTheirStores(path:) started.
RETAIN path=initialized openStores=0 fd=16->16
◇ Test case passing 1 argument path → .started to closedCoordinatorsReleaseTheirStores(path:) started.
✘ Test closedCoordinatorsReleaseTheirStores(path:) recorded an issue with 1 argument path → .started at CoordinatorLifetimeTests.swift:104:6: Time limit was exceeded: 60.000 seconds
◇ Test case passing 1 argument path → .observed to closedCoordinatorsReleaseTheirStores(path:) started.
RETAIN path=observed openStores=0 fd=16->16
✘ Test closedCoordinatorsReleaseTheirStores(path:) with 3 test cases failed after 179.612 seconds with 1 issue.
✘ Suite CoordinatorLifetimeTests failed after 189.960 seconds with 1 issue.
```

* **Steps and expectation.** Use L core's isolated Debug, no-parallel, Kit-only plan. In `CoordinatorLifetimeTests.swift:69–113` run .initialized, .started and .observed with 16 fresh sessions each. The started path bootstraps and shuts down without subscribing. The case must finish within 60 seconds, with weak references to store, coordinator, gateway and bridge released. Reference implementation in `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift:188–233,242–290`.
* **Actual and impact.** The .started case exceeded the limit. Only its two neighbors reported zero open stores and unchanged descriptor counts. The 179.612 seconds covers the entire parameterized method. The failure prevents certification of bounded lifecycle cleanup. No proof identifies a leaking object, a deadlock or a specific slow shutdown step. Severity reflects a failed required regression, without a claim of customer data loss.
* **Correction and verification.** Retain this first failure. Record per-iteration initialization, bootstrap, shutdown, release and cleanup times with a timeout sample, free space and competing I/O. Run the same case alone and in the full original sequence. Fix the measured wait, or isolate demonstrated fixture overhead while preserving an explicit teardown deadline. Require all three paths to finish on repeated isolated and full runs, zero retained references and stable descriptor counts. Simply raising the limit cannot settle the cause.

## New adverse checks and open risks

1. **Completed offline, identity substitution.** I copied A's events in memory, replaced the approval test end at line 480 with the different end at 482 and retained the total and final summary. My per-ID start/end comparison rejected it and accepted the original. This tests my recount's sensitivity only. No saved file or project runner was changed.
2. **Completed offline, a fast tail hiding a slow admission.** I compared nearest-rank p99 and individual durations by fill and position. All three >50 ms misses are item 1. A p99-only screen would miss all three. In the traced slow case p99 was 0.592166 ms while item 1 was 208.731542 ms. Separately 14 diagnostic fills had no late sends yet a tick gap above 50 ms. The 215.151209 ms gap in `scq07-m-lwat/room-6akopvf2-kill.log:8` accompanies a 4.072375 ms maximum send. The sampling interval includes settlement and cannot prove a dropped frame.
3. **Designed, not launched.** Hold the first warm submission during the 200 ms delayed-indicator interval, switch to Quick Chat for the same room, remove the first recipient, type new drafts and quit. Reopen after a failed save. Verify one event per admitted send, no substitute recipient and distinct recoverable originals before quitting. This joins M06, QA04-01 and AppModel.swift:1194–1255, which the coordinator timing loop bypasses.
4. **Designed, not launched.** Open a folder and a same-size invalid GGUF together while startup is delayed by a library lock. Unlock and retry once. Check that a previously known project appears once, invalid bytes cannot replace a model and the refusal is explicit. Inspect routing before delegate assignment, M03–M04. Unverified risk only.

## Initial disposition and evidence needed

Keep this score and its failed and incomplete evidence intact. First resolve QA04-03 and reconcile complete ordinary Kit, App, shipped-style, opt-in and package runs on identified inputs. Retain every skip with scope, plus sanitizer, hosted and full-duration endurance results. Retest QA04-01 and QA04-02 against the specific missed outcomes. Then qualify the M and D recovery, offline and target-system paths and P1–P4 on supported platforms. Collect current first-use and returning user observations, including keyboard and assistive operation. Live provider, secret storage, permission and real download tests require separately authorized isolated environments. Any production artifact needs its own identity and verification. This initial review gives no release approval.

---

# ShadowCode · 25 December 2026 · QA · Rebecca Lawson

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

## Rebecca Lawson · QA verification · working diff on 2b883589

**84/100, up from 73. VERIFICATION INCOMPLETE.** Regression design 29/30 (+2 for cancellation and failed-write probes), workflow coverage 23/25 (+2 for two control styles), failure handling 19/20 (+2 for captured input and recovery), delivery validation 10/15 (+2 for the ad hoc launch and engine run, reduced by UI failures), current customer journeys 3/10 (+3 for isolated Mac workflows). Scores reflect the evidence at this checkpoint.

- **SC25-09 verified at component level.** Under macos/, Sources/ShadowCodeApp/Views/SettingsView.swift:515–521,553–565,591–634 cancels on disappearance, owner window resignation, close and deactivation. Only the owning key window can consume input. Finish removes the monitor and observers once. Tests/ShadowCodeAppTests/BoardWorkflowTests.swift:40–81 passed in sc-ui-check:13–14 and sc-ui-shipped:8–9, seven workflows in each run. The test calls handle directly, injects notifications and disables OS registration. InterfaceHarness.swift:77 simulates key status. Physical tab switching, actual global hotkey restoration and VoiceOver remain open.
- **SC25-15 verified.** README.md:52–54 and macos/Resources/Help.html:31 agree with SettingsView.swift:304–310 and Coordinator.swift:2028–2031,2103–2104. The default is 15 minutes. OpenClawAdapter.swift:173,253 caps the wait at 580 seconds and a shorter user setting wins. A five-minute setting yielded 300 seconds (sc-ui-check:23–24, sc-ui-shipped:18–19). README verified by inspection.
- **Release hold.** sc-core1 finished successfully with opt-ins skipped and sc-package checked and launched a .test bundle. The changed Models recovery text failed in both app runs. Restoring the tested phrase passed sc-model2 and sc-modelstyle2 (15 tests each). The initial disabled tile implementation dimmed the status text. InkTests.swift:621 measured AutoGPT and OpenHands badge contrast at 2.04 light and 3.08 dark in sc-app1:418–454 and 1.97 and 2.85 in sc-shipped1:404–440. The new AgentTileStyle in OnboardingView.swift:134–140,178–180 retains disabled semantics. sc-tile2:40 passed both badge and selection tests. sc-tilestyle2 also passed both in shipped controls. Repeat both entire app suites on final source.
- **Challenge to reliability.** sc-sre-final:32,111–120 supports the scoped recovery claims. LibraryBackup.swift:129–135 skips absent or inaccessible sidecars using fileExists. The injected move failure cannot establish recovery after directory access changes or forced termination. Inspect retained main, WAL and SHM files and the actual alert after such a fault before claiming complete recovery. Historical CI, real device upgrades, signed distribution and live integrations remain open.

## Independent intake

# 04 · Rebecca Lawson · Quality assurance · ShadowCode

1. **Summary.** The native Mac harness checks delivery order, file approval and crash recovery. Leaving shortcut setup mid-recording exposes a gap between control tests and whole-window behavior.
2. **Initial score 73/100.** Fixed rubric for both rounds. Regression design 27/30 for explicit stale-edit and replay assertions, workflow coverage 21/25 for both control styles but incomplete window transitions, failure handling 17/20 for persistence checks and missing recorder teardown, delivery validation 8/15 for bundle guardrails and a completed debug build, current customer journey evidence 0/10 pending. A QA judgment, separate from test counts.
3. **Areas inspected.** Main `2b883589`, macOS scene commands, Settings, Quick Chat, CI, installation, approval tests and quit probe. See matrix for boundaries.
4. **Evidence.** `macos/scripts/room-quit.py:32–94` checks the database before startup repairs. `macos/Tests/ShadowCodeAppTests/ApprovalWarningTests.swift:66–155` exercises both approval surfaces. `.github/workflows/ci.yml:43–64,78–99` checks completion and invokes the alternate runner. Coordinator log `sc-base` ended at sandbox setup. Retry `sc-baseline:90` reached build completion in 80.57 s. Test execution still pending at this snapshot.
5. **Confirmed deficiency, P2, static.** In `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:141,506–575`, starting shortcut capture unregisters Quick Chat and installs a local app-wide key monitor. Only explicit cancel or completion removes it. Neither leaving General nor losing the key window cancels capture. An unrelated bare key returns nil and is consumed, Delete saves off and a modified key can replace the binding. See `Model/HotKey.swift:28–36` and `Views/Companion.swift:210–230` under the same app source root. Existing `CompanionTests.swift:112–136` checks registration and copy, leaving lifetime unproven.
6. **Concern to verify.** Arm capture, mouse-click another tab, room or close button, then type an ordinary letter, Delete or a chord. Expect uninterrupted typing and the original preference. The missing cleanup is visible in source. Frequency and window-specific effects have no runtime result here.
7. **Correction.** Cancel once on disappearance, window loss and app deactivation. Pass unrelated events through. Restore registration only when system integration is allowed.
8. **Required tests.** Use two isolated windows with synthetic events and system integration disabled. Cover repeated start, Escape, Delete, valid binding, tab/window change, activation loss, close and reopen. Check event delivery, stored preference and monitor cleanup, then rerun Swift and shipped style.
9. **Unverified.** Full run, all opt-ins, signed installation and rollback, real agents, system shortcut conflicts, VoiceOver, OS and display matrix, legacy desktop clients. No live accounts or customer files used.
10. **Recommendation.** Reject pending correction and independent verification. VERIFICATION INCOMPLETE.

---

## Earlier board record

# ShadowCode: quality assurance review

Reviewer 04: Rebecca Lawson, Director of QA. Round 1.

## 1. Executive summary

ShadowCode handles failure well. Queues, forced termination, damaged databases and competing file saves have specific tests, and those tests pass. The weak area is ordinary use that no one anticipated: a long room name, a corrected mention, or two rooms deleted in a row.

I confirmed seven issues: two P1, three P2 and two P3. One is a test fault rather than a product fault. The worst is that duplicating a room with a long name locks up the app's coordinator permanently. The second sends work to an agent the customer has just removed from the message.

**Initial score: 77 / 100. Recommendation: reject for release until QA-C1 and QA-C2 are fixed.**

## 2. Scoring criteria and initial score

These criteria are locked for later rounds. Checks the owner removed carry no weight. None of my criteria depended on them, so no weight moved.

| Criterion | Weight | Score | Justification |
| --- | ---: | ---: | --- |
| Core workflow correctness | 25 | 19 | Main paths pass. Editing a message can run the wrong agent (QA-C2), and an expiry date can be discarded (QA-C4). |
| Boundaries and unexpected input | 20 | 12 | Damaged data and mangled requests are well covered. A permitted room name hangs the app (QA-C1). |
| State, persistence and recovery | 20 | 17 | 230 queued turns survived Quit and a forced kill. Undo and attachments are lost in ordinary navigation (QA-C3, QA-C5). |
| Automated coverage and regression protection | 15 | 13 | 572 tests. All six product defects sit in conditions with no test. One test depends on its folder path. |
| Empty, loading and error states | 10 | 9 | Startup failure, setup and empty states have tests and renders. |
| Localization and window sizes | 10 | 7 | Compact and dark renders exist. Message search is case-insensitive only for ASCII letters. |
| **Total** | **100** | **77** | |

## 3. Areas inspected

Rooms, duplication, archive, deletion and undo; composer, drafts, mentions and message editing; memory; search; onboarding; startup failure; export; queues; approvals; persistence; test suites, skipped tests and the packaged-app probe.

## 4. Evidence collected

- Read `code-tests.log`, `code-package.log` and `code-window.log`.
- Built a small program against the compiled baseline modules, with a temporary library and home folder and no agents. It ran the real `Coordinator` and `AppModel` for QA-C1, C2, C3 and C6.
- Viewed three rendered screens: the compact light room, compact dark Inbox and compact light recovery screen.
- Compared 572 test names with the features they cover.
- Ran the Open Interpreter suite three times (16 tests passed each time) and the gated gateway storm suite once (4 passed).

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Evidence type |
| --- | --- | --- | --- | --- |
| QA-C1 | P1 | Hang | `ShadowCodeKit/Coordinator/Coordinator.swift:309-318` | Executed |
| QA-C2 | P1 | Wrong recipient | `ShadowCodeApp/Model/AppModel.swift:921-923` | Executed |
| QA-C3 | P2 | Broken undo | `ShadowCodeApp/Model/AppModel.swift:216, 1101-1109` | Executed |
| QA-C4 | P2 | Setting not saved | `ShadowCodeApp/Views/WorkspaceViews.swift:23-43` | Complete trace |
| QA-C5 | P2 | Lost input | `ShadowCodeApp/Views/Composer.swift:171`, `RoomView.swift:17` | Complete trace |
| QA-C6 | P3 | Localization | `ShadowCodeKit/Persistence/Store.swift:836-843` | Executed |
| QA-C7 | P3 | Test reliability | `ShadowCodeKitTests/OpenInterpreterTests.swift:257` | Executed |

Paths are relative to `macos/Sources` or `macos/Tests`.

### QA-C1: Duplicating a room with a long name hangs the app's coordinator

- **Evidence:** a 40-character title copied three times in under a millisecond each. An 80-character title never finished its first copy, and a 76-character title never finished its second. Each run was stopped after 15 seconds.
- **Reproduction:** name a room with 80 characters, which is allowed, and choose Duplicate Setup. With 75 to 79 characters, do it twice.
- **Expected:** a copy with a unique, shortened name.
- **Actual:** an endless loop inside the coordinator actor.
- **Impact:** the actor that handles sending, approving and stopping never returns, so none of those can proceed. The customer must force-quit.
- **Root cause:** the loop appends " 2", " 3" and so on, then cuts the result to 80 characters. The cut removes the number, so the candidate never changes.
- **Smallest complete correction:** build the suffix first, shorten the source title to leave room for it, then join them.
- **Regression test:** duplicate titles of 74 to 80 characters, including multi-byte characters, three times each. Require unique names within the limit.

### QA-C2: An edited message still goes to the agent that was removed

- **Evidence:** I sent "@Ada review the plan", then edited it to "@Bob review the plan". Tasks were created for **both** Ada and Bob. After Ada left the room, editing the message to "@Bob only you" failed with "A selected agent left this room. Review the recipients before sending again."
- **Expected:** the edited text decides the recipients.
- **Actual:** the original recipients are always added. If one has left, the message can never be edited, and the edit sheet offers no recipient control.
- **Impact:** an agent the customer deliberately removed does the work and may ask to change files.
- **Root cause:** `editMessage` passes the stored `message.mentions` unchanged. The composer filters its mentions against the text, but the edit path does not.
- **Smallest complete correction:** keep only stored mentions whose agent name is still in the new text, using the same filter as the composer.
- **Regression test:** edit A to B, remove the only mention, and edit after A has left.

### QA-C3: Deleting a second room removes Undo for the first

- **Evidence:** deleting A and then B replaced A's banner with B's. Undo restored only B, and no banner remained for A.
- **Expected:** each deletion can be undone for 30 seconds, as the confirmation promises.
- **Actual:** A can no longer be restored from the interface and is then purged.
- **Impact:** permanent loss of a conversation inside the promised recovery period.
- **Root cause:** a single `pendingDeletion` value holds the undo state.
- **Smallest complete correction:** keep a list of pending deletions and show the newest, returning to the previous one after Undo or expiry.
- **Regression test:** delete two rooms, then undo twice and require both back.

### QA-C4: A memory's expiry date can be shown but not saved

- **Reproduction:** edit a memory, turn on Expires, leave the suggested date and save.
- **Expected:** the visible date is stored.
- **Actual:** nothing is stored and the memory never expires.
- **Evidence:** the date picker's getter supplies "30 days from now" when no date exists. Only moving the picker writes a value. Save clears the date when the switch is off but never fills it when on, and `saveMemory` adds no default.
- **Impact:** information the customer meant to expire continues to be shared with agents.
- **Smallest complete correction:** assign the default date when the switch turns on.
- **Regression test:** turn the switch on, save without touching the date, reopen and compare.

### QA-C5: Attachments disappear when the customer leaves the room

- **Reproduction:** attach a file, type a message, open Inbox, then return.
- **Expected:** the text and the attachment both remain.
- **Actual:** the text returns and the attachment does not.
- **Evidence:** attachments live only in the composer's view state, which is discarded with the view. The saved draft holds only text and mentions. I found no note of this in the user guide or known issues.
- **Impact:** the message can be sent without the file it refers to.
- **Smallest complete correction:** store attachment references in the draft and mark any that have since gone missing.
- **Regression test:** save and reload a draft with two files, one deleted in between.

### QA-C6: Message search ignores case only for ASCII letters

- **Evidence:** for the message "ÜBERSICHT der Änderungen", searching "ÜBERSICHT" found it, but "übersicht" and "änderungen" found nothing. Room search found "Ärger" from "ärger".
- **Impact:** customers writing in German, French, Spanish, Greek or Russian are told that nothing matches.
- **Root cause:** SQLite's built-in `LIKE` folds only ASCII case.
- **Smallest complete correction:** register a Unicode-aware comparison function, or search a stored folded copy of the text.
- **Regression test:** the four queries above.

### QA-C7: One test fails when the temporary folder has a long path

- **Evidence:** the full suite exits 1 because of this test alone. It expects the whole folder path in the activity log. The app deliberately shows the first 300 characters. The baseline's temporary folder prefix was 270 characters, and the test adds about 70 more. With a shorter temporary folder, the same test passed three times out of three.
- **Impact:** the suite reports failure when the product is correct, which hides real failures.
- **Smallest complete correction:** compare against the same 300-character prefix.
- **Regression test:** run the test with short and long temporary folders.

## 6. Concerns needing verification

- **Sidebar rendering:** in offscreen images, the selected row is a black block without visible text, and dark-mode sidebar text is nearly invisible. The offscreen renderer may be the cause, so check a real window.
- Opening a project may select an archived room, because the first room is chosen without checking its state.
- Opening an existing project that has no rooms may try to add the same folder twice.
- A room title containing "/" may give an unexpected file name in the save panel.

## 7. Preferences and P4 enhancements

- Allow a message that contains only an attachment.
- Offer a way to remove a project from the list.

## 8. Required tests

1. A regression test for each of QA-C1 to QA-C6, and the assertion fix for QA-C7.
2. An app update over an existing library, checking rooms, drafts and settings.
3. Real-window captures of the sidebar in light and dark, with a contrast check.
4. The timed session and endurance tests on a fixed schedule. The storm test passed in my run.
5. Opening a project whose only room is archived.

## 9. Unverified areas

App update and uninstall, non-English region formats, the real login Keychain, long sessions and the real-window sidebar appearance. QA-C4 and QA-C5 are complete code traces; I did not click through them.

Out of scope: real agent accounts, microphones, a second or older Mac, power loss, drive removal, a spoken VoiceOver review and first-time users.

## 10. Initial release recommendation

**Reject.** Fix QA-C1 and QA-C2 first, then QA-C3 to QA-C5. All five corrections are small and local, and the recovery work beneath them is strong. I will rescore against the same criteria once the regression tests run.

## Round 2 (final)

Version `9ab34eae`, 22 December 2026, compared with `111b4ca0`. Same criteria and weights as Round 1.

**Score: 96.5 / 100. Recommendation: approve on quality grounds.** All 18 corrections assigned to me hold. I found two new P3 defects. Both are in older code; no correction caused them.

| Criterion | Weight | Round 1 | Final | What is still missing |
| --- | ---: | ---: | ---: | --- |
| Core workflow correctness | 25 | 19 | 24 | QA-C8 |
| Boundaries and unexpected input | 20 | 12 | 19.5 | QA-C9 |
| State, persistence and recovery | 20 | 17 | 19.5 | No filled library from each older format was updated |
| Automated coverage and regression protection | 15 | 13 | 14 | No GitHub run of this version (0.5); test gaps (0.5) |
| Empty, loading and error states | 10 | 9 | 10 | |
| Localization and window sizes | 10 | 7 | 9.5 | Other region formats were not tried |
| **Total** | **100** | **77** | **96.5** | |

### Remaining deductions

| Points | Reason | What would restore them |
| ---: | --- | --- |
| 1 | QA-C8: opening a known folder can make a second project | The correction and a test |
| 0.5 | QA-C9: Remember fails on a message whose first line is blank | The correction and a test |
| 0.5 | Updating a filled library from each older format is not tested | One stored sample per format, opened by the current app |
| 0.5 | This version has not run on GitHub, because it has not been pushed. That is the owner's decision; with it settled and green the score is 97 | One green run |
| 0.5 | No test opens a known project that has no active room. The confirming click of Delete Template is not tested. The isolation guard exempts whole files, not single lines | Three small tests or changes |
| 0.5 | No screen was checked with another region's dates and numbers | One interface run with a non-English region |

### Results

My runs: the main suites (213 tests), the setup and isolation suites (150 tests), and the approval, Stop, changed-file and two-copy suites (37 tests) five times in all. One of those was with 24 extra busy processes, at a load of up to 27. No test failed. One of three simultaneous runs ended with an error because I had started three builds in one folder; its 37 tests passed. Every run left the owner's folders clean.

| ID | Result | Evidence |
| --- | --- | --- |
| SC-002 | Verified | The table of endings passes. The end is recorded before anything is awaited, and every early return expires its card |
| SC-004 | Verified | A to B, an agent that left, and a renamed agent all pass |
| SC-005 | Verified | Remember, search and the project picker pass. The picture shows the second project's note |
| SC-006 | Verified | 21 files with the last one outside, for both routes, can only be denied. 21 inside files are all shown |
| SC-029 | Verified | Two and three deletions all come back, also after the banner is closed |
| SC-030 | Verified | The test turns the switch on, saves without touching the date and reads it back |
| SC-031 | Verified | Draft files survive. My program also kept a draft that holds only a file |
| SC-040 | Verified | Rooms, memories and conflict records go, the folder stays, and a busy project is refused |
| SC-041 | Verified | The sheet stays open with its text when saving fails |
| SC-053 | Verified | An old message can be remembered. A neighbouring case fails: QA-C9 |
| SC-059 | Verified | My program found accented German in its other Unicode form, Greek and Russian in the other case |
| SC-079 | Verified | Five runs, one under load. No approval reached an agent after Stop |
| SC-080 | Verified | Second agent, manual change, deleted, created and changed again after the warning. In the room and in the Inbox, by click, key and review sheet |
| SC-081 | Verified | The complete check ran 214 app tests in the shipped style and all passed. The CI step runs the project's own script. By reading, it fails on a failed test, an early stop and no tests; I ran its exit-status line alone and it kept the failure. The GitHub step itself has not run |
| SC-087 | Verified | The documented setup clears every live variable in bash and zsh. The person's own home needs a separate consent |
| SC-090 | Verified | Node gets PATH and a temporary home only. The shared folders are left out of the tests. The app still looks there |
| SC-091 | Verified | The listener is bound to this Mac and checked before it starts |
| SC-092 | Verified | The second copy is refused. The first copy's task keeps running and its waiting card can still be approved. My program and a killed holder confirmed the lock |

### New defects

**QA-C8 (P3): opening a known project folder can make a second project, or open an archived room.** `ShadowCodeApp/Model/AppModel.swift:1179-1187`. Round 1 listed both as unverified concerns. Both are now executed.
- Delete the only room of a project, then open its folder again. The app then has two projects with the same name and folder. The approved memory of the first is not shared in the new room, and no message says so.
- With an older archived room and a newer active one, opening the folder shows the archived room.
- Root cause: a known project is reused only if it has a room, and the first room is taken whatever its state.
- Smallest correction: look for the project by folder first. Open its first active room, or make a room in that same project. Setup's folder step (`OnboardingModel.swift:312`) needs the same lookup; that part is from reading.

**QA-C9 (P3): Remember fails when a message's first line holds only spaces.** `ShadowCodeKit/Coordinator/Coordinator.swift:2547`. The message "  ⏎Plan: ship it" gives "Title can't be empty.", although the customer was never asked for a title. Replies are stored without trimming, so an agent can cause this. Nothing is lost, and the note can be typed by hand. Smallest correction: trim the message before taking its first line.

### Not checked

- Real agents and accounts, the login Keychain, and two packaged copies opened side by side.
- An update over a library made by each earlier release, uninstall, and drives that cannot lock.
- Other region formats.
- The GitHub workflow, and the older compiler it uses.
- The speed of non-English search in a very large library.
- I read the coordinator's complete check but did not repeat it. I did not click through the packaged app.

## Final check

Added from the reviewer's own record on 23 December 2026. This score replaces the one above.

Tested at `a0c2166a`, 23 December 2026, in my own copy. `cb4a3862` and `ef06da3b` came during this review. I read `cb4a3862` but did not run it.

**Score: 98/100 (96.5 in Round 2), 98.5 once GitHub passes. Recommendation: approve on quality grounds, if the final complete check passes.**

### Verified

| Item | Result | Evidence |
| --- | --- | --- |
| QA-C8 (SC-103) | **Closed** | After its only room was deleted, the folder kept its project. I opened it with a trailing slash, through `..`, in the other Unicode form, in capitals and through a link: one project and one room each time. An archived room is skipped |
| QA-C9 (SC-104) | **Closed** | Six of my own messages that start with blank lines, direction marks, form feeds or 5,000 invisible characters all give "Plan: ship it" |
| SEC-C20, `ChangeNamesTests` | **Good tests** | With the check for foreign names removed, four of its tests fail |
| `ExistingFileCardTests` | **Pass** | By reading they cover files that are not text, too large or locked, and folders, for OpenClaw, Pi and Open Interpreter |
| UX-C9, `DeclinedChangeTests` | **Works, one gap at `a0c2166a`** | One notice per turn, nobody blamed, a secret in the title is hidden. The agent's reply is kept |
| Helper change in `ApprovalConsentTests` | **Honest** | `reply` now skips ShadowCode's own notices. It still requires the agent's exact answer, and an absent answer fails |

I also put five faults into my copy, one for each correction. Each made at least one of the new tests fail.

- **Gap at `a0c2166a`:** Open Interpreter's refusals still didn't appear in the room. `cb4a3862` corrects it, and tests the case of a request for a whole folder. I found no test for its other refusal, "Change files".

### New findings (all P4, no points taken)

1. **A test can hang instead of fail.** When I removed the refusal, `aChangeThatCannotBeShownIsDeclinedNotAsked` got a card and waited for an answer forever. A real regression would stop the whole run without saying why. Give it a time limit, or stop at the first card.
2. **Titles of an agent's tool calls are stored and shown without hiding secrets.** The approval card, the activity log and the new notice hide them. `Store.recordToolCall` doesn't. Older than these commits. I saw it with a made-up key in a title.
3. **Opening a known folder twice at once makes two rooms** when it has no active room. The project stays one. Older.

### Score

| Criterion | Weight | Round 2 | Final | Missing |
| --- | ---: | ---: | ---: | --- |
| Core workflow correctness | 25 | 24 | 25 | |
| Boundaries and unexpected input | 20 | 19.5 | 20 | |
| State, persistence and recovery | 20 | 19.5 | 19.5 | No filled library from each older format is updated in a test. Format 7 to 8 is |
| Automated coverage and regression protection | 15 | 14 | 14 | No GitHub run (0.5). Small gaps (0.5): the confirming click of Delete Template, an isolation guard that exempts whole files, and finding 1 |
| Empty, loading and error states | 10 | 10 | 10 | |
| Localization and window sizes | 10 | 9.5 | 9.5 | No screen checked with another region's formats |
| **Total** | **100** | **96.5** | **98** | |

### Complete checks (read, not repeated)

- `49554e3e`: every step passed. 667, 244 and 246 tests.
- `dd54dc81`: every step passed. 673, 244 and 246 tests.
- `ef06da3b`: still running when I last looked, no failure so far.

**For the score to hold:** the complete check passes on the final version, including `cb4a3862`. Any product change after that needs its own check.

**Not checked:** real agents and accounts, the packaged app by hand, and how the plain-text notices look.

## Addendum: ef06da3b to 2690ef3f

Added from the reviewer's own record on 23 December 2026. The check it speaks of was stopped because the code changed. The sections after it cover the later commits.

**Score: 98/100. Approve on quality grounds, if the complete check of `2690ef3f` passes.** By reading only. I found no new P0 to P2 and no regression.

### Would the tests catch each fault again?

| Correction | Answer | Why |
| --- | --- | --- |
| PSE-R4-1: a move may replace a file | **Yes** | Exact sentence for Open Interpreter, OpenClaw and ACP, with a text file, a picture, a locked file and a folder. ACP also in 18 combinations of diff, places and input. A free name, a change of capitals and a place outside the project must give no warning |
| PSE-R4-2: "replace all" by exact bytes | **Yes** | The old Swift replacement misses a line feed after a carriage return and part of an emoji. Both are tested byte for byte |
| PERF-C13, SRE-C9: too much text on one card | **Yes** | Repeated files, 40 files of 2 MB and a growing "replace all" are held to the limit, for OpenClaw and Open Interpreter. The reason on the card is checked too |
| PERF-C15: one look for each source | **Yes, by time** | 400 moves must take under 3 seconds of processor time. The complete check needed 0.35 seconds in all. The engineer's note gives over 10 seconds for the old way. I didn't repeat that |
| My finding: a test that could hang | **Closed** | `aChangeThatCannotBeShownIsDeclinedNotAsked` now has a limit of one minute |

### Small gaps (P4, no points taken)

- The move warning for a request of the kind "edit" has its own rule and no test. All ACP cases use "move".
- The limit for one card isn't tested through ACP itself. The shared code is.
- The new message "ShadowCode can't run its program at …" has no test.

### Complete check

Still running when I wrote this. Its ten script checks and the first group of 680 tests passed, including the four new tests. It is **not** counted as passed.

### Score

The half point for small gaps stays. The hanging test is corrected, but the confirming click of Delete Template and the isolation guard's exemptions remain.

| Result | Score | Meaning |
| --- | ---: | --- |
| Complete check passes | 98 | Approve |
| GitHub passes too | 98.5 | |
| Complete check fails | 97 or lower | No approval until it is explained and a full check passes. Severity decides |

## Final: 2690ef3f to dcbed274

Added from the reviewer's own record on 23 December 2026.

**Score: 98/100. Approve on quality grounds.** By reading. I built nothing and found no new P0 to P2.

### Complete check

Every step of `final8` passed on exactly `dcbed274`, and the owner's folders were unchanged. A skipped test is not a pass, so the real numbers are:

| Suite | Listed | Skipped | Ran and passed |
| --- | ---: | ---: | ---: |
| Core | 683 | 31 | 652 |
| App, plain | 244 | 2 | 242 |
| App, in the shipped style | 246 | 3 | 243 |

The skips are tests with real agents and accounts, real installs, the login keychain, long loads and timing measurements. The app tests in the shipped style skip only two timing tests and the setup pictures.

### No test was weakened

Six older expectations changed. Each still compares the whole text and now also requires the line about the folder. Nothing was removed, loosened or newly skipped in the four commits.

### Would the tests catch each fault again?

| Correction | Answer | Why |
| --- | --- | --- |
| SEC-C21: a very long name could show another file | **Yes** | Both sides of the length limit, for OpenClaw, Pi and Open Interpreter, relative and full |
| SEC-C22: ShadowCode's own notes could be cut off | **Yes** | 300 moves can only be denied. 10 or 20 stay approvable with the warning visible. A long reason from the agent may still be cut |
| SEC-C23, CTO-C8: which folder a command runs in | **Yes** | Whole card text for ACP, Pi and Open Interpreter: inside, outside, home, another machine, not said, two folders, not text |
| The move warning for the kind "edit" | **Yes** | My gap from last time is closed. A file moved to itself gives no warning |

### Small gaps (P4, no points taken)

- An ACP command request that has only the agent's own description, and no command ShadowCode can read, can still be approved without the line about the folder. The refusal without any text is older and still there.
- Notes that are too long are not tested through ACP itself. The shared rule is.
- "ShadowCode can't run its program at …" still has no test.

### Score

| Missing | Points |
| --- | ---: |
| No GitHub test run of this commit. The branch runs none | 0.5 |
| Small test gaps: Delete Template's confirming click, the isolation guard's exemptions | 0.5 |
| No filled library from each older format is updated in a test | 0.5 |
| No screen checked with another region's formats | 0.5 |

It becomes 98.5 when GitHub's checks pass on this code.

## SEC-C24: 9ccffd78 and 52cb8547

Added from the reviewer's own record on 23 December 2026. `final9` ended after it was written, and every step passed on `52cb8547`. So the condition is met and the 98 holds.

**98/100 holds if `final9` passes on `52cb8547`.** By reading. I built nothing. No new P0 to P2.

### Would the tests catch each part again?

| Part | Answer | Why |
| --- | --- | --- |
| Only the cut title was shown | **Yes** | The whole address must be on the card, also when a user name hides the server. An address too long for the card can only be denied |
| The CISO's point 1: a field hidden because its value was shown elsewhere | **Yes** | `query` and `to` with the same value both appear |
| Point 2: extra fields beside a command or a change | **Yes** | `url` and `cmd` beside a command, `url` beside a change, `args` sent as text, and text sent with a delete |
| Point 3: places and content that isn't text | **Yes** | Each has its own exact text, and so has "sent no details" |
| Plain http open for goose and Open Interpreter | **Yes, as a setting** | All six proxy names must point to the closed port |
| Open Interpreter's folder must be text | **Yes** | A number can only be denied, with the reason |

### Older expectations

None was weakened.

- **ApprovalConsentTests (CPO-C14):** the meaning changed, and the new one is more truthful. The card says that the agent didn't name a folder and lists the location by itself. The warning about a place outside the project is still required. A second case covers a location inside the project.
- **GooseTests:** "no `HTTP_PROXY`" became "`HTTP_PROXY` is closed". The old line required the fault.
- **OpenInterpreterTests:** two names became six.

### Still untested (P4, no points taken)

1. **The proxy change with the real goose and Open Interpreter.** Their local model is reached over plain http, so they now depend on the exception for this Mac (`NO_PROXY`). The tests check the setting, not that the programs follow it. If one didn't, it would get no answers at all. Nanobot already uses the same settings. One reply from each through the gateway would settle it.
2. **A change whose diff the agent attached itself.** Other input fields are deliberately not listed on that card, and no test records this. The guide's sentence covers only requests that are neither a command nor a change.
3. **Text sent with a move**, and extra fields of a "fetch" request. The shared rule is tested in other cases.

### Score

| `final9` | Score |
| --- | ---: |
| Passes | 98. The missing points are the same four halves as before |
| Fails | No approval until it is explained and a full check passes. Severity decides |

When I last looked, its ten script checks had passed and the Swift tests were running. It is not counted as passed here.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met. In run 51470115919 on `56372a6c` only the plain app-test job ran twice. The shipped-style result of the second attempt was carried over from the first. So the words "whose second macOS 15 run did pass" hold for the plain job only.

### Re-score: `52cb8547..1690a8c8`, macOS 15

**Score: 97.5/100. Approve on quality grounds.** No open P0 to P2 found. By reading; nothing was built.

My 98 for `52cb8547` was too high. That version had a P1, SC-117, which no test on macOS 27 could show. I had counted "no GitHub run" as half a point.

#### Checked by me

**The split jobs leave no test out.** The two filters are exact opposites, and there are only two test targets. I compared the names in all logs.

| Suite | Local: listed, skipped | GitHub: listed, skipped | Names |
| --- | --- | --- | --- |
| Engine | 684, 31 | 684, 30 | Same. GitHub also runs the login keychain test |
| App, plain | 250, 2 | 252, 6 | GitHub also lists two picture tests that the local step leaves out |
| App, shipped style | 252, 3 | 252, 6 | Same |

- **"252 of 252" in the brief is not exact.** On GitHub 246 ran and passed and 6 were skipped, in each style. Four of the six draw the app's screens for review and need a switch. They ran only on macOS 27.
- GitHub tested the merge with main. Main is an ancestor of this commit, so the content is the same.
- **SC-117:** its test passed on macOS 15 in both styles. A search of the view sources for types that contain themselves finds `AgentAvatar` and `DirectoryLogo` in the old version and no view in the new one. The search is by text and can miss cases.

**Changed expectations.** No test was removed or newly switched off.

| Change | Judgment |
| --- | --- |
| Simulated click | Better. It has its own test with a button that waits |
| Quick clicks and the quick double press use their own time | Better. They now use the real pause, and `keys-off.log` shows all three tests failing without the guard |
| Find | Fair. "One search for quick typing" is still exact |
| Place kept after scrolling up | Fair. The start may differ, the 2-point limit is the same |
| Menu role, code ink, memory of the Mac | Fair |
| **Long reply, one more word** | **Weakened.** See QA-C10 |

#### The intermittent failures

| Failure | Cause | Correction |
| --- | --- | --- |
| Quick clicks (`1e65397a`) and quick double press (`d940f244`), once each | On a busy Mac the presses came more than 0.75 s apart, so the app rightly took them as separate | Good. It removes the cause and hides no failure |
| Find, once | The spoken result came later than the fixed wait | Good |

They were test faults, not app faults. The corrected tests passed in two complete local checks and on GitHub.

#### Findings

| ID | Severity | What |
| --- | --- | --- |
| QA-C10 | **P3**, new | `oneMoreWordInALongReplyIsCheap` lost its force. The limit was 16 ms. It is now an eighth of the time for the whole reply: 32 and 57 ms in the last local check, where the result was 10 and 8 ms. The fault it guards (SC-050) cost about 31 ms, so its return could pass. The way of measuring changed too, so only putting the fault back would prove it. Suggested: keep 16 ms on macOS 27 and use the ratio on older systems |
| Inbox link opens the last request | **P3**, older | Agreed, not new. The likely cause, by reading: the request is on the page before the messages are, so `show` clears the target. Then the messages arrive and `onChange(of: messages.count)` goes to the end. The old code did the same. Suggested: keep the target until the messages are read |
| Long code block is slow on macOS 15 | P3, older | Agreed. 0.31 and 0.32 s for one word while it grows, about 4 s finished, on a virtual Mac |
| Search result from another version | P4, new | Agreed |
| The pause is measured when the app handles a press, not when the person made it | P4, older | If the app stalls for over 0.75 s just after a new request appears, a press made before could count for it. Not shown, and the tests' own time can't show it. The time in the event itself would settle it |
| Four picture tests never run on macOS 15 | P4 | The crash was of this kind. Worth switching on in the GitHub job |

#### Score

| Criterion | Weight | Score | Missing |
| --- | ---: | ---: | --- |
| Core workflow correctness | 25 | 24.5 | Inbox link (P3) |
| Boundaries and unexpected input | 20 | 20 | |
| State, persistence and recovery | 20 | 19.5 | No filled library from each older format |
| Automated coverage and regression protection | 15 | 14 | 0.5 for QA-C10. 0.5 for small gaps: Delete Template's click, the isolation guard, pictures on macOS 15 |
| Empty, loading and error states | 10 | 10 | |
| Localization and window sizes | 10 | 9.5 | No other region's formats |
| **Total** | **100** | **97.5** | |

GitHub's half point is now earned. The Inbox link and QA-C10 cost half a point each.

**From the brief, not checked:** contrast 4.96, that 3.0.0 and 3.0.1 crash in normal use, and the two wrong corrections on the way. Not tried by anyone: macOS 26, a real Mac with macOS 15, a real trackpad.


### Re-score: `1690a8c8..5deeb98b`

**Score: 98.5/100 when `final17` and GitHub both pass on this commit. 98 with only `final17`.** By reading. No new P0 to P2.

GitHub counts here because the scrolling code for macOS 15 changed again, and two earlier corrections of it were wrong. When I last looked, `final17` had passed its ten script checks, and the pull request's checks had not run on this commit.

#### Closed

- **QA-C10.** I agree with 20 ms. The old fault took about 31 ms by the record, and 38 ms or more in slow local runs. A normal result is 3.5 to 14 ms in the logs. It is processor time, so a busy Mac matters less. 80 ms for growing code is a wide limit, but the comparison with a finished block (0.7) is still there.
- **Inbox link.** The target now waits until the room's messages are read. That removes the cause.
- **Search result from another version.** The app says so and forgets the target.
- **The intermittent failure in `aRoomOpenedAtAnOlderMessageStaysThere`.** The correction is in the app, not only in the test, which is right: a person could have landed 144 points off. The logs show 40 passing runs of 3 tests. The 25 failures in 60 are from the message, not checked.

#### The seven new tests

| Test | Judgment |
| --- | --- |
| `aJumpWhileThePageGrowsArrives` | **Strong.** Exact places, before and after one more line, with a time limit |
| `whatArrivesDoesNotMoveSomeoneReadingBack` | **Strong.** Place within 2 points, and what the person sends is shown. It doesn't check that the reply or request is on the page |
| `aMessageOfAnotherVersionIsNotSilentlyMissed` | **Good.** Both ways, with a message that does exist as the opposite case |
| `onlyTheFirstCardNamesTheKeys` | **Good** |
| `aRoomOpensAtTheRequestAskedFor` | **Weak (QA-C11).** It asks for the second of six requests but checks only "more than 250 points from the end". It catches the old fault. It would also pass at the wrong request or at the first message |
| `aRoomJumpsWhileAReplyGrows` | **Weak (QA-C11).** "More than 1,000 points from the end" may also be true if the page never jumps: it stops following, and the reply itself grows by 6,000 characters. The time limit does catch the endless layout |
| `smallStepsWithTheKeyboardAreNotTakenBack` | **Fair, but the name promises more.** It says "a scroll key was pressed" itself, so the real key codes and the one-second limit are untested |

**QA-C11, P4, no points taken.** For the two weak tests, check that the chosen request or message is at the top of the view, as `elements()` and `frame(of:)` already allow.

#### Small new point (P4)

If the request behind an Inbox link has just been answered, or a memory's message was deleted, the app says "This message isn't in the version of the conversation shown here". That is the wrong reason. By reading.

#### Score

| Criterion | Weight | Score | Missing |
| --- | ---: | ---: | --- |
| Core workflow correctness | 25 | 25 | |
| Boundaries and unexpected input | 20 | 20 | |
| State, persistence and recovery | 20 | 19.5 | No filled library from each older format |
| Automated coverage and regression protection | 15 | 14.5 | Delete Template's click, the isolation guard, pictures on macOS 15 |
| Empty, loading and error states | 10 | 10 | |
| Localization and window sizes | 10 | 9.5 | No other region's formats |
| **Total** | **100** | **98.5** | 14 instead of 14.5 for coverage until GitHub passes |

If either check fails: no approval until it is explained and both pass. Severity decides.

Still open, no points: the pause that counts from handling (P4), and the slow long code block (P3, now in the guide's known problems).


### `3c30d5f8`: GitHub failed, so I object for now

**GitHub run 51436066857 on this commit has ended: eight of ten jobs passed, both app-test jobs failed.** The brief was written before that. I read the results from GitHub.

**1. Wrong in my field**

- **QA-C12, P3, release gate.** `whatArrivesDoesNotMoveSomeoneReadingBack` failed once in each style, with the same arguments (`.request`, `system: false`) and the same number: the scroll position moved by exactly **27 points** when a request arrived. The limit is 2. The same number twice means a repeatable effect of macOS 15, not chance or load. The other 260 tests had no failure.
  - Not known: whether the text in view moved, or only the position because something above it changed its height. The test measures only the position.
  - The same case passes on macOS 27, so the simulated older system doesn't show this. The test is new since `1690a8c8` and had never run on macOS 15.
  - Don't widen the limit to 27. First measure where a visible message lies before and after. If it stays, let the test check that. If it moves, correct the app, or the CHANGELOG sentence "a new reply or request no longer moves the page" is not true on macOS 15.
- **P4:** the 20 ms limit for a long reply is close. The last local check had 15.8 ms in the shipped style. It may fail one day without a fault. On GitHub the ratio had 35.5 ms against 43.
- **P4:** what a person sends is shown only if its message is less than 10 seconds old when it appears. On a stalled Mac the page could stay where it was.

**2. Earlier items**

| Item | State |
| --- | --- |
| QA-C11, two weak tests | **Closed.** Both now find the chosen card or message on the page. The wide range for the message is explained |
| Wrong reason in the note | **Closed** |
| Slow long code block on macOS 15 | **Closed.** One more word: 322 to 6 and 9 ms on GitHub. Finished 32 KB: about 4 s to 0.3 and 0.4 s |
| QA-C10, Inbox link | Still closed |

No test was weakened. The limit for growing code went from 80 to 60 ms and now holds on every system.

`final18` passed every step: 684, 259 and 261 tests, owner check clean.

**3. Score**

| | Score |
| --- | ---: |
| All ten GitHub jobs pass on the final commit | 98.5 |
| As it is now | 97.5: half a point for QA-C12, half for GitHub |

**4. Object**, until QA-C12 is explained and all ten jobs pass. It is a small fault, not a reason to doubt the rest.

#### Second correction of QA-C12, commit a9fb5169

**Object for now.** The correction works for the reader it was made for, but it can undo a jump or the scroll to someone's own new message (QA-C13, below).

**What I ran:** the shipped page-place code, copied unchanged into a small window program of my own, built for macOS 15 and run on this Mac (macOS 27). It ran 15 cases, two or three times each, with the correction on and off. Off is the comparison. I imitated macOS 15's push with hand-made scrolls, so whether macOS 15 sends events in this order is not proven. I did not run the app's own test suite.

| Case | Correction off | Correction on |
| --- | --- | --- |
| One row in the task strip while reading back | pushed 27 points | stays |
| Own message and a row in the same update | at the end | **417 points from the end** |
| A row and then a jump, same update | arrives | **back at the old place** |
| A jump and then a row, same update | arrives | **back at the old place** |
| Own message or jump 20 to 50 ms after the row | arrives | arrives |
| Jump, row 100 ms later | 27 points off | 27 points off |
| Key step, row 100 ms later | 27 points off | 27 points off |
| Key step just after a row | kept | kept |
| Live scrolling with a row on the way | same path | same path |
| Resize by hand, 40 quick steps of 4 points | pushed 160 | pushed 151 |
| 12 rows, 0.6 s apart | pushed 108 | drifts 3 |

**QA-C13 (P3, new, caused by the correction).** The way back is a task that runs after the jump was asked for and replaces it. `leave()` cancels only a task that already exists. `showEnd()`, used for a message the person just sent, tells the page place nothing. Sending can add a task row in the same moment, so this is an ordinary path before macOS 27. Remedy tried in my copy: both record the jump and cancel the task, and `pushed` forgets `before` and returns nothing for half a second after a jump. All three cases then passed and no other case changed. It needs a test with a jump and an own message in the same update as a row.

**P4:** the half-point nudge adds up: 1 point after 2 rows, 3 after 12. Rows and hand resizing within half a second of a jump or key step are still not corrected; that is as before.

**Read only:** the coordinator's logs. The six new cases fail on 68715032 (12 issues) and pass on a9fb5169, plain and shipped style, so the test has teeth. The limit is still 2 points. The GitHub logs of 68715032 show one failure per app job, the same 27 points.

| Score | |
| --- | ---: |
| All ten GitHub jobs pass, QA-C13 open | 98 |
| All ten pass, QA-C13 corrected and checked | 98.5 |
| Not all pass, QA-C13 open | 97 |

#### Commit 48d150db: QA-C13 and the new rule

**QA-C13 is closed. I object because of a new fault, QA-C14.**

**What I ran:** the shipped page-place code in my own window program, built for macOS 15 and run on macOS 27, with the correction on and off. Pushes and key steps were hand-made scrolls. I did not run the app's own tests.

| Case | Off | On |
| --- | --- | --- |
| The order in the GitHub trace (22 shorter, then 27 up) | pushed 27 | stays, within 1 |
| Own message or jump in the same update as a row (3 cases) | arrives | arrives |
| Edge dragged in 40 quick steps | pushed 160 | stays, within 1 |
| Edge dragged up and down again | stays | stays, within 1 |
| Live scroll with a row on the way | same path | same path |
| Row, then a reply that grows every 0.1 s, then 5 steps down of 10 points | moves 50 | **0 of 5 kept** |
| The same with 5 pages down in 12 frames each | moves until it follows the end | **0 of 5 kept, moves 0** |
| Row above measured 20 higher, page moved along, with a task row | text stays | **text moves 20** |
| 12 rows, 0.6 s apart | pushed 108 | drifts 6 (3 before) |

**QA-C14 (P3, new).** `before` lives on as long as changes come less than 300 ms apart. A growing reply sends them all the time, so the old, higher window is still the measure long after the task row came. Each step down is then taken for the push. `scrollKeyIsRecent` knows Page Up, Home and the up arrow only. Real key events did nothing in my hidden window, with the correction on or off, so the key itself is not shown here.

Remedy tried: compare with the later of `before`'s start and the last change of the window's height, and not with the last change of any kind. The downward steps then behaved as with the correction off, and all other cases as in the shipped code. It needs a test.

**QA-C15 (P4).** A legitimate shift that comes with a row is taken back when it is at most 1.5 times the row. Whether macOS 15 makes such a shift is not known.

**P4, drift.** Half a point a row, 2 points after 4 rows. The test stops at 3.

| Score | |
| --- | ---: |
| All ten GitHub jobs pass, QA-C14 open | 98 |
| All ten pass, QA-C14 corrected and checked | 98.5 |
| Not all pass, QA-C14 open | 97 |

#### Commit 80f1a50a: QA-C14

**QA-C14 is closed. No objection to the code.** Approval still needs all ten GitHub jobs on 80f1a50a.

I ran the new page-place code in my window program, with the correction on and off (hand-made scrolls, macOS 27; not the app's own tests).

- Steps and pages down while a reply grows, starting more than 0.3 s after a row: the same as with the correction off.
- The same starting 0.02, 0.1 and 0.2 s after a row, with the key check answering yes for the first two frames only: also the same as off.
- A row that comes and leaves while a reply grows: the place is kept. The order seen on macOS 15: 1 point off.
- The other earlier cases that finished did not get worse. The run stopped at my time limit before the last seven, among them the edge drag in one direction, live scrolling and the drift over 12 rows.

**QA-C16 (P4):** a move down that is neither a listed key nor a reported scroll (Space, an assistive tool) is still taken back when it starts within 0.3 s of a row. It works after that.

| Score | |
| --- | ---: |
| All ten GitHub jobs pass on 80f1a50a | 98.5 |
| Not all pass | 97.5 |

#### Commit e180b3fe: scrolls to the end that cross

**Objection.** GitHub run 51465785720 failed in both app-test jobs; the other eight passed.

**1. Plain job, `messagesRightAfterEachOtherAreFollowed`, 510 points from the end: explained (QA-C17, P3).** The trace shows the app going to 1230, then 1290, and the page then falling back to 1230. `crossed` compares with the last target only (1290), so the older one counts as a person leaving.

I repeated it by hand in my window program. Thrown back to the target 1, 2 or 3 before the last, following stops: 180, 210 and 240 points from the end after five lines. With all targets of the last half second remembered, all three end at the end, and the 16 slow scrolls, 4 crossed-scroll cases and the key step still pass.

**2. Shipped-style job, `whatArrivesDoesNotMoveSomeoneReadingBack(.request, system: false)`, 31 points from the end, limit 24: not explained.** It fails at the check before anyone scrolls back, and that check prints no events. `showEnd()` does not record its target, which is a possible cause and no more than that.

**Rerun on e180b3fe:** slow scrolls (notice first and late, reply still and growing), edge drags, QA-C13 and QA-C14 cases are as they should be. The known P4 cases are unchanged.

80f1a50a passed all ten jobs, but it has the same weakness: 48d150db failed in the same way. Its green run is not proof that the fault is absent.

| Score | |
| --- | ---: |
| As it is now, e180b3fe | 97 |
| QA-C17 corrected, second failure explained or not seen again, all ten jobs pass | 98.5 |

#### Final confirmation: 56372a6c

**Approved, on condition that the second macOS 15 app-test run passes.** GitHub run 51470115919 passed all ten jobs the first time. On the second attempt the shipped-style job passed and the plain job was still running at 00:35 UTC.

I ran the new page-place code in my window program (hand-made scrolls, macOS 27, not the app's own tests).

- **QA-C17 is closed.** Thrown back to the target 1, 2 or 3 before the last, the page follows on to the end.
- 16 slow scrolls up, 4 crossed-scroll cases, the key step, and the drag, QA-C13 and QA-C14 cases: as they should be. The known P4 cases are unchanged.

**QA-C18 (P4, new): the retry can take back a person's first small step.** 120 starts up from the end, 0.02 to 0.25 s after a new line, in steps of 2, 5, 12 and 40 points:

| The system's notice comes | 56372a6c | e180b3fe |
| --- | ---: | ---: |
| 10 ms late | 34 of 40 kept | 40 of 40 |
| 50 ms late | 28 of 40 kept | 40 of 40 |
| 130 ms late | 22 of 40 kept | 40 of 40 |

It happens when a step of up to 24 points falls just before the look at 100 ms and its notice comes after it. Only that first step is lost; in every run of six steps the other five stayed. Steps of 40 points were always kept. It does not block.

The cause of the 31-point case is still unproven, and so is the 311-point case on e8b44c0a.

**SC-117:** I support closing it. The macOS 15 app tests that used to crash now run to the end. 3.0.0 and 3.0.1 still contain the fault.

| Score | |
| --- | ---: |
| The second macOS 15 run passes | 98.5 |
| It fails | 97.5, objection until explained |

#### Commit 7ad464d2: one point up is not a person

**Read only. No new fault found in the correction; no approval before clean macOS 15 runs.**

My last approval was for 56372a6c, whose second macOS 15 run did pass. cad1c172 has the same code, moved to its own file, and failed in both app-test jobs. So two clean runs did not prove that the fault was gone. I relied on that too much.

**Cause.** The traces support it: gap 30, then 31, and the room stops following. Two details differ from the coordinator's reading:

- The point is the app's own. It asked for 1169.5 (and 1469.5) because every other catch-up aims half a point lower, and macOS 15 landed on 1169 (1469). That came with 56372a6c. `crossed` misses it, because the page was only half a point below that target.
- The line did not arrive in the same reported step. The old height in that event is already the new one. The line's own event is missing from the trace.

**QA-C19 (P4, by reading).** Because that event is missing, nothing starts a new catch-up for the line. The step of one point does not start one either. The room then depends on the second or third try of the earlier catch-up, or on the next line. If that was the last try, the page stays 31 points short until something else changes.

**A person's slow scroll (P4, by reading).** New: when a line has just arrived and the notice is late, a first step of up to 1.5 points no longer counts at once, and the page goes to the end. From the notice on, every step counts again. No test covers this: in `aSlowScrollUp` the 1-point case gets its line only after the 90th step.

**The test** fails on the old code in both styles (one-o1, one-o2) and passes now. It shows that one point up with a line pending does not stop following. It does not show the half-point target, and its line does report its own event, unlike on macOS 15.

| Score | |
| --- | ---: |
| Two clean macOS 15 runs on 7ad464d2 | 98 |
| Without them | 97, objection |
