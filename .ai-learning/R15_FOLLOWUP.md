# Crucible 15 follow-up • ShadowCode for Mac

This continues the [build 905 review](CRUCIBLE_2026-12-17_R15.md). All local trials use disposable projects and memory-only test secrets. The separate Shadow Studio repository owns media workflows.

## Keep a concurrent editor's version discoverable

Build 906 added a Reveal in Finder action to the error and Activity log. A kept copy and the activity link are recorded together in the existing schema. A room cannot claim another project's file. A removed copy, a new file at the same name and links to another file all fail closed.

A writer may keep a descriptor open across an atomic replacement. The coordinator watches the last 32 displaced files for up to 30 seconds, polling every half second and checking again at quit. The monitor retains file descriptors, not complete file bodies. It cannot recover every late write. Examples include writes after expiry and a process killed before a poll. Build 909 addresses equal-length writes that restore the modification time. A separate copy never silently replaces the reviewed version.

Build 906 passed locally, but [the hosted run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50211635005) failed two reveal tests. An aliased ancestor reproduced the local denial. Build 907 checks the original leaf with lstat, resolves the parent within the selected project and verifies that the canonical leaf still names the same regular file. Only that relative path and file identity are kept. A new test retargets the alias, tries a symlink in place of the saved file and attempts a path outside the project. The combined local development tree passed 23 focused tests, including this previously failing case. A successful lookup in a test does not establish Finder or VoiceOver usability.

## Queue boundary • build 908

At 231 turns, the oldest approval and 30 queued turns fell outside a 200-row history window. Tests exposed missed work in Pause, Stop All and Quit. Reading only pending approvals also missed two of 202 cards. After 201 decisions the final pending card disappeared from the default list.

The coordinator now selects every outstanding turn or pending request plus at most 200 completed records for display. Room actions and agent checks use the open set. Quit and restart settle turns, approvals and partial replies in one transaction with separate reasons. A failed settlement leaves the running marker set. Unsent turns wait for Resume. Dispatched turns do not replay. The direct storage query with a caller-specified limit still returns exactly a history page.

- All 77 focused tests across 10 suites passed after the changes. In the 231-row local debug fixture, shutdown took 155.6 ms before the fix and missed work. After the change it took 1.96 and 1.93 ms in two runs and the next recovery had nothing left to repair. These are observations under concurrent load, not a general speed ratio.
- An instrumented release-mode test bundle exercised Cancel then Quit and SIGKILL in a real Mac app process with a local scripted agent, disposable homes and memory-only secrets. Four 30-turn and six 230-turn launches reopened with one interrupted turn, every unsent turn paused, no outstanding approval, no project edit and no lingering fixture process. The final two large trials also checked the WAL before launch repair. The four initial 230-turn fills took 8,138–9,425 ms.
- To reproduce from macos, point SHADOWCODE_BUILD_ROOT, HOME, CFFIXED_USER_HOME, TMPDIR and SHADOWCODE_HOME to disposable workspace folders. Build with SHADOWCODE_ROOM_PROBE=1 bash scripts/build-app.sh --test. Then run python3 -B scripts/room-quit.py "$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test.app" "$TMPDIR" --count 230 --rounds 2. Production bundles omit this entry point and the fixture.

## Busy rooms and delayed saves • build 909

Reproductions used the same disposable local agent and an unanswered permission to edit note.txt. The test never grants this permission. Queued sends, app relaunch, Quit and deliberate termination were exercised in the separately identified arm64 test bundle. Screenshots are of this process's own window.

| Trial | Outcome |
| --- | --- |
| 230 waiting, before | Four queue fills took a median 8,890 ms, peak sampled RSS 281.2 MiB. |
| 230 waiting, candidate | Six fills took a median 2,918.5 ms, peak 186.3 MiB, with only event-driven updates. |
| 30 and 500 waiting, candidate | Six fills at 30 took a median 433 ms. Four at 500 took a median 5,583.5 ms. |
| Relaunch | At each size, exercised Cancel then Quit and forced termination equally often. All 16 restarts found the exact paused count, one interrupted request, zero actionable stale approvals and zero writes. |
| Compact layout | Resizing from a light 1180 × 760 window to a compact dark window clipped an approval. With a 230-message burst a sequence of animated jumps sometimes stopped several rows early even at full width. Edge-based positioning passed the visible-end checks at both widths. After navigating into history a resize did not return to the end. |

Sampling includes other work on this Mac. Queue fills are elapsed time to submit and observe work with a local fixture. They exclude agent inference. The before and after samples differ in load, so the magnitude is indicative. The transcript and revision switchers share a read, obsolete room loads cannot publish late, and the task list only draws visible rows. The transcript uses [SwiftUI scroll positioning](https://developer.apple.com/documentation/swiftui/scrollposition) to follow the bottom without a new animation per token.

An equal-length write with the original mtime restored escaped detection. The proposed bytes are now rechecked before reporting success. After unlink, the monitor checks size, mtime and ctime and uses a content digest to distinguish real edits from metadata changes. Ninety-six sequential saves with outstanding writers yielded exactly 96 recoveries, at most 32 extra directory handles, and zero remaining handles after shutdown. A quit requested at the file-replacement boundary left a matching journal and file. Reopening and undoing restored the original bytes. This protection is bounded. A full disk or loss of access can still prevent a recovery copy.

Run the two Mac test products serially. The local run selected 403 tests, executed 380, skipped 23 and saved 36 visual samples. Review skips separately. For the packaged check, add SHADOWCODE_PROBE_SHOT=1 and SHADOWCODE_PROBE_PASSIVE=1 to the room-quit invocation above and repeat at counts 30, 230 and 500. A manual reload would conceal a missed event.

## Writes during the last comparison • build 910

[Hosted checks on build 909](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50220463774) caught a lost token in the unlocked writer test. The run attempted 1,853 exchanges, acknowledged 121 and reported 673 saved copies. Four writes happened after release and one earlier write was unaccounted for. Treat this as a release blocker. The random test alone had passed locally.

The old file was checked before reading the proposed file. A writer could use its earlier descriptor during that second read. An optimized replay at precisely that boundary reproduced a missed or misreported edit in 100 of 100 attempts on the previous algorithm. The candidate rechecks the displaced file after the proposal check, using size and both modification and change time to decide when to reread. All 100 replays preserved the other edit. This reproduces a real gap in the algorithm. The hosted trace cannot identify the precise instruction where the token changed.

A second forced ordering held the old file and the proposal open through a compensating exchange. Initially only one late write was recoverable. Now both are recoverable, each in its own copy. Recovery inspects the oldest descriptor before eviction even if one operation retired multiple versions. Report generation no longer suspends the coordinator between descriptor handoffs.

| Check | Local result |
| --- | --- |
| Original randomized race, unchanged assertions, after final comparison fix | 30 runs, 86,581 attempts, 3,630 acknowledged, 34,114 reported copies matched 34,114 on disk |
| After also monitoring the compensating exchange | 15 runs, 42,581 attempts, 1,815 acknowledged, 16,600 reported copies matched 16,600 on disk. Five writes arrived after the standalone guard released its file. Zero unexplained losses under the test's definition. |
| Room-level burst and cleanup | 96 distinct recoveries, peak 32 monitored folders, zero retained after drain |
| Two local Swift test products | 360 + 45 selected, 382 executed and passed, 23 skipped. Saved 36 isolated interface images. |

Run swift test --no-parallel --filter 'EditConflictTests|UnlockedWriterTests' in macos with the disposable environment described above. The standalone randomized guard has no background monitor. The room-level tests exercise the additional 32-file, 30-second monitor. Neither protects arbitrary writes after the app exits, permanently open handles or a full recovery volume. Repeat hosted checks and keep these limitations explicit before certification.

## Relaunch and repeated work • build 911

**Conditional readiness.** [Build 910 passed the hosted suite](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50224082832), including the unlocked save case that failed in 909. The known local reproductions and the repeated race passed. Continue to track the finite recovery limits described above.

### Comparison first

[Conductor’s workflow guide](https://www.conductor.build/docs/concepts/workflow) is the reference for the collaboration review. The documentation judge assigned 9/10 for finding the work, seeing progress, correcting mistakes, verifying results and returning to the task (2, 2, 1, 2, 2). This judges the documented path only. No timing, security, reliability or user-trial credit was awarded from vendor material.

### Returning workflow

The original returning test checked restored state and an interrupted retry. Extending it to repeat all five jobs exposed three new task failures after the deliberate crash. A local ACP agent echoed the earlier prompt marker. The next session then included several copies of that marker in its history. The test agent read a historical instruction to exit as part of its new job. A second focused test reproduced this with a pasted message and an independent agent, without a relaunch.

Prior messages now occupy individually quoted lines. Room context and recovery notes precede a single current-request boundary, and a literal copy of that boundary in metadata is escaped. The original objective and the stored conversation are unchanged. A message-only transport still gets just the message. This addresses ambiguity in replay. It is not a guarantee that a language model will ignore an instruction embedded in data.

| Job | New project, ms | Returning, ms |
| --- | ---: | ---: |
| Open the project or relaunch into its room | 22.5 | 3.5 |
| Check two local agents and connect or reuse | 252.6 | 168.8 |
| Send a distinct job to each, wait for both | 112.9 | 84.3 |
| Review two overlapping edits, choose, undo, preserve another edit | 115.5 | 73.9 |
| Crash one agent and finish the sibling task | 118.6 | 130.6 |

These are one debug run's app-model timings with local fixtures, offscreen conflict sheets at two widths in light and dark, and real project/store I/O. They exclude human decision time. The new and returning runs use different files. Both require that the first file remains intact. The duplicate retry check runs separately and requires exactly one dependent retry. Six live-provider cases in the filtered run were skipped. The complete rerun executed and passed 383 tests with 23 skips, including the new message-boundary case, and wrote 36 interface images. Use the ConversationTests and CrucibleR6AppTests filters.

### Contention and restart

Two interleaved 908/910/910/908 blocks, with normal Quit and forced termination per step, exercised eight fills and eight fresh-process reopen checks per version. The test executables used the same event-driven 230-turn timing harness. The archived 908 source used the newer observer in test code, without the viewport-only assertion unavailable on that revision. Each run observed the newest message, task counts and unanswered approval without forcing a refresh. It verified the exact paused count after launch, zero granted edits and no lingering fixture processes.

| Median | 908 | 910 |
| --- | ---: | ---: |
| Queue fill, ms | 8,076.5 | 3,109 |
| Fill process CPU, s | 9.43 | 3.94 |
| Fill process peak RSS, MiB | 261.85 | 157.95 |
| Verification process elapsed, s | 1.36 | 0.69 |
| Verification process peak RSS, MiB | 288.45 | 148.25 |

These measurements include test helpers in the workflow but per-process resource numbers cover the application itself. They do not measure provider latency. Twelve additional 910 launch pairs at 30, 230 and 500 turns included the visual checks on normal Quit. All passed.

A full run then stalled in the orphan-process test. Sampling showed Foundation waiting in a run loop at HardeningTests.swift after the fixture shell had disappeared. The harness now bounds both its PID handshake and exit check, requires SIGKILL status and checks all descendant PIDs. Twenty consecutive repetitions and the complete rerun passed. No production helper behavior was changed for this test.

Local evidence keys include room-bench, code-910-*, r15-return-first, history-before, r15-history, code6.sample, orphan-repeat and code-full7.

## Three concurrent saves and larger files • build 912

**Conditional readiness.** [The hosted 911 checks passed](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50227000115). The release assessment still needs the extended endurance run, independent distribution check and a repeat of the packaged workflows.

### Destruction and reconstruction

During a compensating exchange, three uncooperative writes left the newest bytes in place and two retained files on disk. Before this change, a fresh coordinator saw one Reveal action. The error from the inner save was lost. The same regression now checks two actionable copies, exact bytes for all three writers and no project path in the activity text. Recovery stops after one compensating swap. If recording the paths fails, the error still lists the copies.

The initial integration stress run also caught two Activity entries for one large write when a background poll landed before the writer finished. Automatic observations now require a stable interval. The final check at quit, eviction or expiry proceeds immediately. A separate test polls after truncation and after every byte, then checks one complete copy on both normal inspection and quit. The watch still covers the last 32 displaced descriptors for up to 30 seconds. Longer holds and writes arriving after the final read remain outside that protection.

### Acceleration and verification

An isolated byte-for-byte benchmark used a disconnected descriptor and 67,109,888 bytes, a warm-up per revision and four A-B-B-A blocks. Each invocation ran in a fresh Swift test process. Measuring the descriptor directly separates copying from the polling race. The 911 source was taken from 268176c with the identical benchmark added. RSS is the difference in the process high-water mark across that call.

| Median across eight runs each | 911 | 912 candidate |
| --- | ---: | ---: |
| Incremental peak RSS, bytes | 69,681,152 | 491,520 |
| Copy and digest, ms | 41.30 | 35.94 |

Reads stop at the length observed for that inspection. File growth is picked up on the next observation. The delayed-write recovery hashes and writes 256 KiB at a time. A metadata-only change yielded no additional copy. The in-memory edit and the exceptional synchronous rollback path still hold file contents. This benchmark covers the delayed writer.

- The first nested-recovery fix passed 24 additional unlocked-writer runs with 68,027 replacement attempts, 27,597 reported copies and the same number observed. The final package run separately counted 2,767 attempts and 1,139 reported and kept copies.
- The final local suites reported 364 kit and 45 app tests. With 23 skipped, 386 executed and passed, including both paths through the three-writer and periodic-save checks. The app suite rendered 36 snapshots. All five local jobs completed in new and returning sessions. No provider or login Keychain access.
- The preceding 909 gateway test completed 123 rounds in 4,507.456 seconds, serving 11,801 requests. Open files held at 27. The measured warm RSS slope was +0.58 MiB/hour. This is comparison evidence. The longer 912 run is separate.

Local evidence keys include restoration-before, restoration-after, race-restore, recovery-ab/4-B2, recovery-single, late-memory-final, code-full9 and code-soak3.

## Room membership and keyboard review • build 913

**Conditional readiness.** [Build 912 passed on GitHub](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50230237760). The [product review](PRODUCT_EXCELLENCE_R15.md) grades the documented Conductor workflow first, then compares builds 910 and 913 on the five jobs. Its score moved from 70 to 85. This is independent of the engineering rubric.

### Destruction and reconstruction

Two participant selections made before the menu refreshed could both start with the same room revision. The second change failed with a stale edit error and only one selection persisted. The regression reproduced all three symptoms, including the wrong revision count. A single membership change now reads and updates the current room in one store transaction. The wizard, toolbar and sidebar share this operation. Duplicate requests do nothing. A renamed room keeps its title. The full editor still refuses stale edits. Unknown or removed agents cannot be added.

The new concurrent test added 16 agents twice and removed each twice. The original participant stayed first. Exactly 32 changes committed across 64 requests. All 12 participant, lifecycle and workflow tests passed under Thread Sanitizer. The full local Swift run reported 365 kit and 46 app tests. Excluding 23 skipped, 388 executed and passed. The snapshot suite generated 36 images.

### Acceleration

Four runs of each workflow per build used a private store and local agents. Returning jobs 3 and 5 failed in all four runs of 910. Both passed all four times on 912 and all four on the 913 candidate. The original failures took about 5.9 seconds to surface. Job 3 took 66.49 ms and job 5 took 126.10 ms on the candidate. See the product review for the other medians and the scope of the timings.

Two old/new/new/old blocks at each size compared release-optimized test bundles with screenshots disabled. Each of 24 rounds included a normal quit, a forced kill and verification after each restart. The new setup also forms an empty room and attaches its participant. Times span process startup, fixture work and exit. Verification below measures the separate restart process. This is a stress comparison on a shared machine.

| Queued | Normal total seconds, 912 → 913 | Peak MiB, 912 → 913 | Kill total seconds, 912 → 913 | Restart seconds, 912 → 913 |
| ---: | ---: | ---: | ---: | ---: |
| 30 | 1.670 → 1.706 | 156.50 → 156.95 | 1.026 → 1.009 | 0.492 → 0.545 |
| 230 | 3.703 → 3.592 | 160.75 → 161.10 | 2.923 → 2.932 | 0.487 → 0.512 |
| 500 | 6.322 → 6.329 | 165.85 → 165.55 | 5.652 → 5.666 | 0.496 → 0.508 |

In all 48 restarts, the existing request expired, the interrupted work stayed failed and every unsent turn was paused. No file was written. Peak memory stayed within one MiB on these medians. The short restart samples were 12 to 53 ms slower, so these data cannot support a general speedup.

### Refinement

The live test app exposed the toolbar menu as “Person With A Plus Badge” even with a label on the menu. Naming the image fixed the actual accessibility title. In an empty room, the first agent setup is now one action away. When agents exist the same space offers Choose Participants. In the 230-turn run the test found 14 controls in each empty state, 34 in the light room and 30 in compact dark. No required action was missing and no app button lacked a name. Standard macOS window and scroll controls were excluded by subrole. The test only queries its own window. The 30-turn keyboard check opened the full review with Command-R, returned with Escape and verified the original pending request. No event went to another application.

### Certification checkpoints

This is a local, provisional engineering judgment. The previous full rubric was [build 905](CRUCIBLE_2026-12-17_R15.md). No points for the second distribution step have been assumed.

| Crucible | 905 | 913 candidate | Evidence or remaining limit |
| --- | ---: | ---: | --- |
| Reliability | 25 | 24 | New checks for concurrent recovery and forced restarts. The recovery watch is bounded to 32 files and 30 seconds. |
| Performance | 14 | 17 | Lower temporary memory during the 64 MiB copy, measured queue cost and repeated room workflows. Some small jobs took longer. |
| Workflow | 15 | 18 | Direct first action, retained copies in Activity, ten timed app-model scenarios. Independent first use remains open. |
| Regression | 14 | 14 | Reproduction, 388 executed and 12 sanitizer cases. Live-provider skips remain. |
| Security | 10 | 10 | The earlier access control, metadata and denied-write checks are retained. The isolated fixture wrote nothing across forced exits. |
| Distribution | 3 | 3 | Release-mode test bundles exercised. Exact Developer ID archive and clean verification still pending. |
| Visual and accessibility | 4 | 4 | Native tree and keyboard checks in the package. Spoken verification remains open. |
| Total | 85 | 90 | Conditional candidate. The extended load result and distribution receipt will be recorded separately. |

Repeat with isolated HOME, CFFIXED_USER_HOME, TMPDIR and SHADOWCODE_HOME. Build the test app using SHADOWCODE_ROOM_PROBE=1 and scripts/build-app.sh --test from macos. Run scripts/room-quit.py with the test app, a separate temporary parent and --count 30, 230 or 500. SHADOWCODE_PROBE_SHOT=1 adds window-only screenshots and keyboard checks. SHADOWCODE_PROBE_PASSIVE=1 checks delivery without a manual reload. Local evidence includes participant-before, participant-after, code-full10, tsan913, route-compare, abba/sc-axreport, code-axreport-230 and code-axkey-30.

## Build 914 · December 18, 2026

### Destruction

The [913 hosted checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50235835025) passed. Apple accepted the 913 archive. Signature, ticket and extracted bundle checks passed locally. The SHA-256 of that ZIP started with `1b4f69e68d9f84a8`. Further testing blocked that archive. It was never promoted in this run.

- Three cases produced 18 failed expectations. Removing a selected agent rerouted a request to the rest of the room. Refusing the second task in SQLite committed part of a group request. A failed edit or regeneration switched the visible branch.
- Removing a paused recipient still allowed dispatch on resume. Refusing the second resume left an inconsistent room and queue. Both failed separately.
- Delayed autosave could overwrite a newer draft. A second round of testing reproduced resurrection after explicit deletion and after sending, even at equal timestamps. Overlapping names, paths and email addresses could select other responders.

### Reconstruction

Validate the revision, active branch and membership inside the write transaction. Commit a branch, message, all requested tasks, their initial states and the matching draft clear together. Start work only after commit. Apply the same all-or-nothing rule to the pause flag and waiting queue. Recheck the selected recipient at dispatch. This cannot undo a request a provider has already received.

The composer binds a send to its room. The responder parser sees the typed message separately from the attachment list. On failure the edit sheet stays open and an ordinary composer keeps the text and mentions. File references remain in memory only. The room history is shared. A mention directs replies and does not make a message private. Quick Chat does not own a persisted draft.

The clear removes the body and mentions while retaining the timestamp in the existing row. The two extra tests first failed when deleting the entire row allowed an earlier write to recreate it. A new draft with a later timestamp wins. System clock changes are untested.

### Regression and refinement

The final focused run passed 31 checks. All 32 cases passed under Thread Sanitizer including the five new and returning workflows. Earlier in this change the opt-in snapshot suite exercised 36 appearance and size combinations. Keep the keyboard, spoken review and clean-machine checks separate. Reproduce the storage failures with the triggers scoped to the temporary databases in ConversationTests. The normal test run uses synthetic providers.

Local log keys include sc-txn-before, sc-paused-before, sc-resume-before, sc-draft-before, sc-word-boundary-before, sc-autosave-before, sc-autosave-after, sc-914-clearfull and tsan914clear.

The full local rerun registered 373 kit and 48 app tests. Of these, 397 executed and passed, and 24 were skipped. The earlier 90-point assessment describes the prior candidate before discovery of the delivery failures. Hold certification for the revised bundle and its distribution evidence.

## Build 915 · December 18, 2026

### What changed the decision on 914

[GitHub checks for 914](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50243966738) passed. The package installed and replaced an isolated test copy. A modified property list failed signature verification without disturbing the installed test copy. The packaged probe recovered after all 12 exits with screenshots, all 48 paired exits across 913 and 914 and an additional 100 exits on the installed test build. Every test project retained the pending work and reported zero writes. Apple accepted the production archive. Its extracted bundle passed signature, ticket and Gatekeeper checks. ZIP SHA-256 `ab9fe4310ec4586a5678d3b5e125e44ff5cd345f82165958e6e2efa216454226`.

Moving to the next room before its read completed left the previous transcript, task list and search match available under a different title. Quick Chat showed the same problem when following the main window and when changing its own selection. All five checks failed on 914. Hold that archive despite the receipt. No evidence here establishes a cross-user disclosure or a request to an unintended recipient.

### Room selection and burst handling

Clear room state immediately, invalidate earlier reads and recheck the identity of the room or workspace after asynchronous reads. Quick Chat checks the actual room even when its pinned room no longer exists. The new test sends 96 prompts while switching rooms, waits for the final queue and checks both rooms without manually reloading.

A profile during a 500-turn burst showed repeated SwiftUI layout and database reads. Keep the first refresh immediate, then space repeated snapshots by 16, 32, 64 and at most 80 ms until the burst subsides. Incoming tokens and approval cards take separate paths. The release-optimized test comparison below covers only this scheduling change against 914. Two interleaved A-B-B-A blocks per size used eight fills and eight recoveries per version and size. The larger tests ran alongside other workloads.

| Waiting turns | 914 median fill | Trial median fill | 914 process CPU | Trial process CPU | 914 / trial peak memory, median |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 30 | 509.5 ms | 477.0 ms | 1.397 s | 1.268 s | 155.5 / 157.2 MiB |
| 230 | 4,291.0 ms | 879.5 ms | 5.303 s | 1.838 s | 158.25 / 160.3 MiB |
| 500 | 9,668.0 ms | 1,939.0 ms | 11.248 s | 2.882 s | 160.4 / 163.4 MiB |

All 48 recoveries passed. The small increase in memory needs to be weighed against lower CPU use. Reopen medians changed by +44, −45 and +19 ms. Recheck the final candidate and record the settling time after commit separately. Do not extrapolate this burst result to individual sends.

### Verification

The final local suite registered 373 kit and 49 app cases, with 398 executed successfully and 24 skipped. 37 targeted cases passed under Thread Sanitizer. Local evidence includes sc-room-before, sc-room-after, sc-915-full, tsan915, 914queue.sample, abba/sc-batch, sc914-restarts and artifact-sc914. The release score remains conditional pending the final package. Real providers, independent participants and a spoken accessibility review are still open.

## Build 916 · December 18, 2026

### Revisit the decision on 915

[The hosted run for 915](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50248188854) passed. Xcode notarized the archive, the stapled ticket validated and Gatekeeper accepted a fresh extraction. Nevertheless **hold 915**. The initial 93/100 conditional judgment predates the unsent text failures below. Data loss overrides that number.

The build 915 test package completed 50 normal quits and 50 forced exits. Each reopened with 30 paused turns, one interrupted turn, no approvals and no file edits. The final queue comparison used eight runs per size per build in alternating order. The median fill at 30, 230 and 500 turns changed from 611, 3,289 and 6,469 ms on 914 to 573.5, 783 and 1,063 ms on 915. At 500 turns the median sampled peak rose from 162.45 to 165.65 MiB. All 48 restores passed. Separate keyboard trials kept approval review reversible.

The previous 150-minute gateway test used the build 912 gateway implementation. It served 20,943 requests in 218 rounds, with zero wrong replies or round-end open connections. Descriptors started and finished at 27. Physical footprint rose from 14.3 to 17.6 MiB with a 0.30 MiB/hour slope after warm-up. This run cannot verify the later composer changes.

### Protect text that has not reached the queue

1. The original selection guard prevented a send to the wrong room. The disappearing composer also skipped its own save because Send held the draft. The original room had no text to recover. A 32,001-character message and a paste containing a null and two emoji exposed two further failures. The former was rejected without saving. The latter lost every byte from the first null onward.
2. The first native field test inserted text and quit in the same turn of the run loop. Exit status was zero. A read before relaunch found zero draft rows, zero messages and zero tasks. Looking only for unintended work had missed this failure.
3. Capture the edit timestamp and latest unsaved draft when the field changes. Save on idle, before deleting a room and before normal termination. Retry a failed save without discarding the in-memory copy. Clearing an earlier send cannot remove the same words typed again later. Store and retrieve SQLite text by byte count. Apply the message limit when dispatching.
4. The retest passed eight immediate exits. Every database check and every reopened field matched. An injected SQLite failure refused to save one of two rooms. The quit preparation threw, both drafts remained available and retry saved both after the failure was removed. Clearing one preserved the other. The blocked-send, stale-room, same-body and Quick Chat isolation tests passed.
5. The full local run registered 375 kit and 50 app cases. 401 passed, 24 skipped. Thread Sanitizer passed 27 kit and 13 app cases. Logs include draft-916-before, check-draftbefore, check-draftafter, draft-916-retry, sc-916-full and tsan916. The final signed archive and fresh hosted results require a committed source revision. Keep readiness conditional pending those checks and independent workflow and accessibility trials.

To repeat the early Quit test, build a release-mode test bundle with SHADOWCODE_ROOM_PROBE=1 and scripts/build-app.sh --test in the isolated Mac environment. Run scripts/room-quit.py with that bundle, a disposable scratch parent, --draft and --rounds 8. Run again without --draft for the separate approval, forced-exit and recovery checks.

## Hosted compatibility · build 917

The locally packaged 916 test app upgraded a staged copy of 915 and installed in a second, empty directory. Both signatures verified. All 24 immediate Quit trials restored the typed draft. Both exit modes restored the expected paused count, one interrupted operation, zero approvals and zero writes in all 12 trials across 30, 230 and 500 queued messages and another 100 trials at 30.

The [Swift 6.1.2 job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50253351825/job/154993842908) crashed before it could run those unit tests. Its IR generator requested an impossible SmallVector capacity while emitting a generated String setter conversion for Composer.swift. Build 917 passes an explicit closure to Binding.set, preserving synchronous editing and all quit behavior. Require a fresh hosted build and rerun the packaged checks before distribution.

## Clock correction and competing drafts · build 918

**Do not distribute 917.** Its [hosted jobs](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50254776695) passed, and the notarized archive verified after extraction. The 24 immediate draft quits, 112 interruption cases and 24 matched queue trials passed. The next adversarial case found a different loss. A successful signature or test run cannot override it.

### Destruction

A disposable database had either a previous text or a clear marker dated one hour ahead of the next edit. This simulates a clock correction without changing the Mac. Both model trials lost the fresh text on Quit, with four failed checks across the store and app. Rebuilding the 917 app with only the new probe reproduced the cleared-draft failure. The native field accepted the replacement and the process quit normally. The closed database lacked the new text.

### Reconstruction

The SQL condition correctly rejects a late autosave after a Send. The app incorrectly treated a zero-row update as success and released its pending copy. Keep the stale-write protection. Read the latest stored edit or clear when starting, then assign increasing SQLite seconds values to genuine edits. The native field uses that exact revision. A send of restored text uses the saved revision. An ignored, different write keeps the pending copy available and prevents Quit. After review another edit can save a new version.

### Acceleration and refinement

Sixteen interleaved model workflows compared 917 and 918. All completed, including the interrupted retries. See [product measurements](PRODUCT_EXCELLENCE_R15.md). A separate 917 study of 30, 230 and 500 queued turns measured median reopen times of 412, 425 and 473 ms. The matching 915 medians were 409, 422 and 477 ms. Concurrent work and small samples preclude a speed claim.

### Certification

The two clock inputs, same-tick edits, a delayed clear, a competing save and review all passed. The isolated instrumented candidate completed ten four-launch cycles. Each typed three drafts with immediate Quit, checked each closed store, and reopened the final field. The full local suite registered 375 kit and 52 app tests. 403 passed with 24 skipped. The sanitizer run passed 27 kit and 15 app tests. Historical logs include clockcode-before, check-proof917, clockcode-extra, check-pre918, sc-918-full and tsan918.

Use a release-mode test app built with SHADOWCODE_ROOM_PROBE=1. Pass the test bundle, a disposable directory, --correct-clock and --rounds 10 to macos/scripts/room-quit.py. The script never changes the system clock. Repeat --draft and the separate approval checks. Final hosted and archive results must refer to the committed revision. Keep the product and release judgments separate.

## Command access and startup cancellation · build 919

**Hold build 918.** Its [hosted checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50258833497), archive validation, 24 immediate quits, 12 clock cycles, 100 interruptions and 12 larger queue checks passed. The subsequent permission failures override its provisional 93/100 release score. The installed application and public downloads were left alone.

### Destruction

A test adapter paused while opening. A pending message reached it after Stop and after Quit. A warm session also retained its old command grant on a later turn, and reducing access during startup could still deliver the prompt. The adapter logged grants and prompts in memory. It ran no commands. In a disposable database, a fractional override was truncated and damaged text or binary overrides could inherit an enabled global setting. A competing draft could report success for different UTF-8 bytes. The tests used synthetic files and no real agents.

### Reconstruction

Cancel pending dispatch at launch boundaries, close late sessions and verify the active session before sending. Check membership, autonomy and effective command access together after assembling the history. Reconnect on a stale grant. When the grant changes during startup, keep the turn available for review and retry. Already dispatched work requires Stop. Read command overrides as explicit integers, reserve inheritance for NULL and fall back to read-only for unknown autonomy. Use exact integers and finite dates, guard pin order overflow and compare stored draft bytes.

### Acceleration

Eight matched pairs completed five new and five returning tasks per build. First workspace setup took 22.49 ms on 918 and 20.65 ms on 919. Returning connection checks took 112.73 and 113.66 ms. Small changes went in both directions. See [all task medians](PRODUCT_EXCELLENCE_R15.md). This is local simulated work, with no claim about external service latency.

### Refinement

The Mac permission panel explains when a change applies and how to end current work. A startup conflict asks the user to review the message before retrying. No additional action is required on an unchanged turn. A damaged pin order gives recovery guidance.

### Certification

From macos, run swift test --no-parallel. The two targets registered 383 and 52 cases, with 411 passes and 24 skips. The Thread Sanitizer selection passed 84 kit and 15 app cases. It included SessionPermissionTests, StoreTests, CoordinatorTests, ConversationTests and the controlled workflow checks. Reproduce the storage cases explicitly with swift test --filter StoredValuesTests. Historical logs include sql-before, sql-policy-before, sql-stop-before, sql-late-before, sc-919-full and tsan919.

| Crucible | 905 | 919 local | Limit |
| --- | ---: | ---: | --- |
| Reliability | 25 | 24 | Local cancellation and storage recovery. Packaged rerun pending. |
| Performance | 14 | 18 | Eight matched pairs. Recheck the larger packaged queues. |
| Workflow | 15 | 18 | New and returning fixtures. Independent first use remains open. |
| Regression | 14 | 14 | New failure reproductions and sanitizer coverage. Skips remain. |
| Security and data integrity | 10 | 10 | Permission transitions and damaged rows exercised with a simulated adapter. |
| Distribution | 3 | 3 | Hosted and notarized evidence must match the new commit. |
| Visual and accessibility | 4 | 4 | Prior keyboard and layout evidence. Spoken review pending. |
| Total | 85 | 91 | Conditional, pending the packaged, hosted and distribution checks. |

A blocking finding overrides this judgment. Do not use a prior notarization or a gateway soak on an earlier build as proof of this candidate.

## Setup and statement lifetime · build 920

Build 919 reached **93/100 conditional**. Its [hosted checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50266842784) passed. Apple accepted the signed archive and the extracted application passed local signature and distribution checks. Build 919 survived 24 immediate quits, 12 clock corrections, 100 restarts and 12 larger queue interruptions. It passed 24 accessibility checks including six keyboard review cycles. In a second set of 40 runs per build with 230 queued turns, median fill took 323 ms on 918 and 332.5 ms on 919. The older permission blocker still rules out distributing 918.

### Destruction

On 919, cached statements retained the previous bound values after a read or failed insert. A missing argument could insert a partial row into nullable columns. A fresh workspace directed users to a model download even for agents with a provider account. After skipping setup the welcome screen had no direct way back. Setup also overstated what a local model keeps on this Mac. A late search result could restore a deselected agent or leave Continue blocked after proceeding without agents. Both symptoms reproduced in a local test with scripted adapters.

### Reconstruction

Reset the prepared statement and clear its parameters on every exit. Require the exact number of parameters before binding. Cache column names per statement and refresh them when SQLite recompiles it. [Storage tests](../macos/Tests/ShadowCodeKitTests/StatementLifetimeTests.swift) cover retention, reuse after a failed insert, missing and extra values, a renamed column and an added column. [Setup tests](../macos/Tests/ShadowCodeAppTests/WorkspaceSetupActionTests.swift) check fresh, removed, disconnected, local and provider configurations.

[Setup regression tests](../macos/Tests/ShadowCodeAppTests/OnboardingTests.swift) check that results arriving after an explicit choice leave that choice alone. Begin discovery only on opening the list. A first-run test app used its own accessibility controls to open Choose Agents and press Skip Setup. The start, welcome and returned screens exposed 8, 10 and 8 named controls. The sheet opened before discovery and skipping added no agents or models.

### Acceleration

A release-mode in-memory test read 10,000 rows per workload. Four balanced runs per build gave these medians. Four additional statements each received an 8 MiB value for a length query. The memory delta measures SQLite statement storage only. It does not measure the app's entire memory use.

| Measurement | 919 | 920 |
| --- | ---: | ---: |
| Single-row batches | 48.002 ms | 45.923 ms |
| 100-row batches | 8.568 ms | 5.486 ms |
| 500-row batches | 8.249 ms | 5.154 ms |
| Extra prepared statement bytes after four large inputs | 33,563,968 | 9,536 |

The [two sets of whole-job comparisons](PRODUCT_EXCELLENCE_R15.md) were mixed. In both, the new agent connection was slower. Concurrent tests varied the load. Do not infer an end-to-end speedup from the database results.

### Refinement

Choose Agents returns to setup. Get a Local Model remains available. A disconnected provider can be reviewed directly. The sidebar opens the project folder picker without a trip to another pane. Setup describes provider use and possible tool traffic. Offscreen checks generated 36 views in light and dark at two sizes. The compact welcome view showed both setup buttons and Open a Project Folder. The instrumented app rendered its own views with AppKit. Its first queue and compact checks found no unnamed buttons. Command-R and Escape kept the request pending. Offscreen rendering cannot establish the active-window appearance or spoken output.

### Certification

The local build ran 419 passing tests with 23 skipped. A separate Thread Sanitizer pass completed 111 selected cases with no reported races. Test agents were local fixtures. A separate 45-second trial kept one coordinator open through 335 rooms, 1,005 synthetic agent turns and 84 undo operations. It changed the command grant between turns, restored drafts, exported each transcript and checked session closure. The six-hour gateway run began on 915 and cannot certify the 920 database or coordinator.

| Crucible | 919 verified evidence | 920 local | Limit |
| --- | ---: | ---: | --- |
| Reliability | 24 | 24 | Storage and cancellation regressions passed. Repeat packaged interruption checks. |
| Performance | 18 | 18 | Lower statement retention. Agent timings mixed. |
| Workflow | 18 | 18 | Direct setup paths and ten measured task states. Independent use remains open. |
| Regression | 14 | 14 | Live providers and the login Keychain remain outside this isolated run. |
| Security and data integrity | 10 | 10 | Failed writes, permissions and schema changes covered. |
| Distribution | 5 | 3 | Verify a fresh hosted run and matching archive. |
| Visual and accessibility | 4 | 4 | Keyboard, layout and accessibility checks. Spoken review pending. |
| Total | 93 | 91 | Conditional pending packaged, hosted and archive results. |

## Queue order and version recovery · build 921

**Hold 919 and 920.** Build 920 passed [hosted checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50275458192), 24 immediate draft exits, 12 clock cases, 100 restarts and 12 larger interrupted queues. Those checks stopped at reopening. The next action exposed an unintended delivery. The same paths exist in 919. Neither build is suitable for distribution. The earlier 91/100 on 920 is superseded.

### Destruction

- Pause a room, edit an unsent prompt and resume the room. The local adapter received both versions, including text the editor had withdrawn. A separate restart sent 12 messages from newest to oldest. The adapter did not execute a command or contact a provider.
- After all 230 messages completed, the first instrumented app stayed open until the harness timed out at 90 seconds. One of seven follow-ups detected a stale quit confirmation after completion. A visible list can also be stale in the other direction.
- At a later point in the same process, the pre-fix full suite retained 135 database files, 119 write-ahead logs and 104 shared-memory files. Isolating the cause took three batches of 16. Initialization alone released everything. Starting and shutting down left 16 gateways and stores alive, and another 16 remained after running with an event subscriber.

### Reconstruction

A turn queue stores waiting IDs in submission order per room and agent. A membership set prevents duplicate waiting entries while a paused active turn unwinds. The app checks the version before dispatch, validates the session again before delivery and never carries a warm agent conversation into another version. Recovery checks the selected IDs against committed state inside a transaction. It preserves other pauses. A retry and Inbox change commit together. A rejected retry leaves the original available for review.

Quit checks the committed count instead of a display snapshot. A failed check asks before ending work. Stream termination callbacks use weak references, subscriptions finish with their owners and the coordinator cancels its observers on shutdown. An observer joining after shutdown also finishes.

### Acceleration

Six alternating comparisons used local adapters, a debug test build and one warm-up per room count. Each room result is the median across runs of the 20 measured turns. The queue cases append batches while a first turn is held. Queue times exclude execution.

| Work | 920 median ms | 921 median ms |
| --- | ---: | ---: |
| One turn with 1 room | 2.187 | 2.171 |
| One turn with 101 rooms | 2.175 | 2.162 |
| One turn with 1,001 rooms | 9.018 | 2.188 |
| Append 100 | 56.49 | 50.78 |
| Append 500 | 398.24 | 300.72 |
| Append 1,000 | 604.38 | 589.80 |
| Append 2,000 | 1,684.30 | 1,323.54 |

The slowest 2,000 item batch increased from 2.83 to 3.14 seconds. These comparisons preceded the listener fix. See the [eight paired workflow runs](PRODUCT_EXCELLENCE_R15.md#build-921-follow-up) for mixed everyday results. The direct lookups mainly benefit large workspaces.

On the isolated lifetime check the descriptor count went from 12 to 109 before repair and from 12 to 13 after repair. All 48 probes released their owners after repair. At the first lifecycle sample in the broader suite, the runner held 384 descriptors at 85.564 MiB before repair and 28 at 28.657 MiB after. The runner also contains unrelated fixtures. This is a process-lifetime result, not a claim that an installed app saves the same memory.

### Refinement

**Open Version** in Activity and the inspector lets the user check earlier text before choosing Resume. While another version is working, the app asks the user to let it finish or stop it. The recovery banner reports skipped messages. The Mac guide distinguishes room resumption from an explicit single-task resume.

### Certification

- Local suite with the optional mixed-traffic, guarded-save, 64 MiB recovery and short session fixtures enabled passed **431** and skipped **21**. The separate Thread Sanitizer run passed **135** selected tests without a report. The short run completed 128 rooms, 384 turns and 32 undos. Real account, login Keychain and external service tests remain outside this run.
- An injected failure at the third recovery transition preserved the entire selected set. Other cases exercised inactive versions, a change during agent startup, a failed retry, cancellation, 4,096 waiting IDs and unloading a coordinator with observers.
- Before the final listener change, a release-mode test app passed the real recovery button at 12, 230 and 500 items with deliberately stale lists. Seven natural runs at 230 and three at 500 checked every dispatch transition, including the interrupted first task. The harness checked zero pending cards or unintended file writes. One natural run still showed 56 items in the view just before Quit. The decision used the committed count.
- Reproduce the longer local test with `SHADOWCODE_SESSION_SECONDS=21600 swift test --no-parallel --filter keepOneCoordinatorAliveAcrossRooms` from `macos`. It alternates ordinary and paused starts, changes command access on a warm session and checks draft, export, delete and undo behavior. The initial long run began before the listener fix. A completed run against an earlier build cannot certify this build.
- For restart checks, build the separate `.test` app using `SHADOWCODE_ROOM_PROBE=1 bash scripts/build-app.sh --test`. Run `python3 -B scripts/room-quit.py "$TEST_APP" "$SCRATCH" --resume --count 230` with the test app path and a disposable directory. Repeat with `--stale-quit` to simulate both stale states. The production build excludes the probe.

| Crucible | 920 before follow-up | 921 local | Limits |
| --- | ---: | ---: | --- |
| Reliability | 24 | 24 | Regression and restart checks passed. Longer current-source checks remain open. |
| Performance | 18 | 18 | Better large-room median and lifetime. Mixed short jobs. |
| Workflow | 18 | 18 | Both user profiles measured. Independent use still pending. |
| Regression | 14 | 14 | Local fixtures include rollback, permissions, observers and queue order. |
| Security and data integrity | 10 | 10 | Version selection, cancellation and expiry checked in isolation. |
| Distribution | 3 | 3 | Repeat packaged checks, hosted CI and signed archive verification. |
| Visual and accessibility | 4 | 4 | Keyboard and in-process accessibility evidence. Spoken review remains open. |
| Total | 91 superseded, blocked | 91 conditional | No general-release recommendation from this score. |

## Live queue order · build 922

### Destruction

**Hold build 921.** An agent was still starting when the user paused 2 and 3, then resumed 3 before 2. The adapter received 1, 2, 3, 4. Every message succeeded. The wrong order matters when later instructions depend on earlier ones.

The [hosted checks for 921](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50287106182) passed before this failure was found. Its isolated test app passed fresh install, upgrade, 100 restarts, 12 larger queue interruptions, 42 accessibility inspections, six keyboard reviews, 24 immediate draft exits and 12 clock changes. The real recovery control restored 12, 50, 230 and 500 held messages. These results apply to 921 only.

### Reconstruction

The former queue stored a task ID once, even when Resume gave that task a different place in line. Use its committed transition number as well. Discard older positions as the queue advances and compact obsolete entries while the agent is busy. Check the latest transition in the same transaction as dispatch. This closes the gap between reading a waiting message and sending it.

The optional lookup index on task transitions does not change schema version 8. A pre-index database kept its queued message and transition history when reopened. A separate query plan check used the covering index. The application still refuses a newer unsupported schema.

### Acceleration

See the [paired workflow measurements](PRODUCT_EXCELLENCE_R15.md#build-922-follow-up). The biggest median delay in the five jobs was 9.97 ms. A separate adapter run covered 4,096 distinct waiting IDs, repeated resumes and an obsolete callback. The suite registered 36 offscreen images. Offscreen sidebar selection and color artifacts prevent using these alone to certify visual contrast.

A mixed local gateway run served 148 correct responses, recorded 46 cancellations and drained the queue. Its recovery check succeeded 0.26 seconds after a simulated server exit. In a separate process the first ten requests after contention had median 3.1 ms and maximum 623.4 ms. The second set had median 3.4 ms and maximum 4.3 ms. Both sets held 23 open files after settling. The slowest observation is also the reported p95 for ten samples. Investigate the delayed end of a test stream before claiming a performance improvement.

### Refinement

The guide distinguishes the two commands. With the same first turn held, individual Resume now gives 1, 4, 3, 2. Bulk recovery gives 1, 4, 2, 3. Each prompt arrived once. An obsolete dispatch could neither start the new turn nor set its dispatch date. The current turn succeeded and its duplicate claim failed.

### Certification

Local tests passed 435 with 21 skipped. Thread Sanitizer passed 139 selected cases without a report. The short lifecycle check finished 133 rooms, 399 turns and 34 undos. No store remained retained in the three ownership paths. A six-hour run began from the same source. Do not count it until completion. Packaged behavior, hosted checks, signing and notarization are separate gates.

| Crucible | 921 before discovery | 922 local | Evidence or limit |
| --- | ---: | ---: | --- |
| Reliability | 24 | 24 | Account for both queue orders. Long run pending. |
| Performance | 18 | 18 | Paired timings mixed. Investigate the 623 ms tail. |
| Workflow | 18 | 18 | Existing actions and five scripted jobs. |
| Regression | 14 | 14 | Stale callbacks, rapid resumes, old database, Thread Sanitizer. |
| Security and data integrity | 10 | 10 | Transactional dispatch, version and permission checks. |
| Distribution | 3 | 3 | Hosted and signed package checks pending. |
| Visual and accessibility | 4 | 4 | No new controls. Spoken use pending. |
| Total | 91 superseded, blocked | 91 conditional | No distribution recommendation. |

## Local model completion · build 923

### Destruction

**Hold 922.** The [hosted checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50297360571) and isolated fresh and upgrade installs passed. The test app reopened after 50 normal exits, 50 forced exits and 12 larger interruptions. Checks covered 24 immediate draft exits, 12 clock changes, 42 accessibility inspections, six keyboard reviews and explicit recovery of 12, 50, 230 and 500 held messages with no pending approvals. These covered recovery from app exit. They missed an error between live agents sharing a model.

The reproduction kept the upstream connection open after its last event. The next agent was still waiting one second later. In the opposite case a server closed halfway through a token. The gateway sent incomplete bytes and recorded success. Both tests failed on the original code.

### Reconstruction

Recognize the [Chat Completions end marker](https://developers.openai.com/api/reference/resources/chat) on a complete [server-sent event](https://html.spec.whatwg.org/multipage/server-sent-events.html#event-stream-interpretation). Bound the buffer for each event. Forward complete events unchanged. A prefix, comment or one field of a multiline answer cannot finish a turn. Mark delivery before writing the final event to avoid a disconnect race. Cancel the upstream read when done. On premature connection loss, omit the unfinished event, send an error and leave the success count unchanged.

### Acceleration

Four alternating pairs used a synthetic loopback server and a second request immediately after the marker. Each run included a warmup and eight measured replies. The gateway source was identical in builds 921 and 922. Every run checked five streamed tokens, eight follow-up responses and 17 total successes including warmup.

| Server behavior | Samples per version | Stream median before / after | Next median before / after | Next maximum before / after |
| --- | ---: | ---: | ---: | ---: |
| Normal close | 16 | 290.31 / 287.19 ms | 2.91 / 2.87 ms | 3.37 / 3.60 ms |
| Hold 600 ms after completion | 16 | 288.38 / 287.89 ms | 621.50 / 2.94 ms | 622.93 / 3.33 ms |

The improvement applies to time spent waiting for a completed stream to close. No model was loaded. See the [separate paired workflows](PRODUCT_EXCELLENCE_R15.md#build-923-follow-up).

### Refinement

Match the cancellation identity to the token actually in use. Rotate through the same five request types and enforce the same latency bound on both waves. Each served 64 with no wrong replies. The maximum of ten immediate follow-ups in each wave was 3.0 and 6.5 ms. Another run served 125 with 62 cancellations, no wrong or unexpected responses and zero waiting, active or open connections after draining. The first successful response after a simulated provider crash came at 0.28 seconds.

### Certification

Local tests passed 438 with 21 skipped. Two Thread Sanitizer selections passed 139 and 46 cases. Address Sanitizer passed 170. These selections overlap. A short session completed 121 rooms, 363 turns and 31 undos. No store survived the three repeated ownership tests. The six-hour gateway run is in progress. A live model, signed artifact and independent spoken navigation remain separate checks.

| Crucible | 922 before discovery | 923 local | Evidence or limit |
| --- | ---: | ---: | --- |
| Reliability | 24 | 24 | Interrupted replies fail visibly at the protocol boundary. Endurance pending. |
| Performance | 18 | 18 | Removed a controlled queue delay. Whole-app variation remains. |
| Workflow | 18 | 18 | No new action, five paired jobs. |
| Regression | 14 | 14 | Truncated and lingering streams, matched cancellation and both sanitizers. |
| Security and data integrity | 10 | 10 | Per-event bound, no replay after a partial reply. |
| Distribution | 3 | 3 | Package and hosted results pending. |
| Visual and accessibility | 4 | 4 | No new UI. Spoken review pending. |
| Total | 91 superseded, blocked | 91 conditional | No distribution recommendation. |

## Recognizing complete replies · build 924

### Destruction

**Hold 923.** The [checks for 923](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50301593866) passed. Its signed and stapled archive matched the source revision, passed Gatekeeper and raised the earlier local judgment to 93. The packaged debug app reopened in 50 normal and 50 forced exits, plus 12 larger checks. Draft, clock and queue checks passed. These results predate a newly reproduced defect.

Two of four local gateway cases lost a valid final event. A line ending in LF or CRLF followed by an empty line ending in a lone CR could leave the completed reply waiting for more bytes. The client saw an interruption and the gateway missed a success. A separate fixture exercised the extracted parser with 240 constructed streams. It missed 16 valid markers and reported no false successes.

### Reconstruction

Follow the [event-stream line rules](https://html.spec.whatwg.org/multipage/server-sent-events.html#parsing-an-event-stream). A carriage return ends a line immediately. Forward it as CRLF and consume a following LF only once. Ordinary LF and CRLF output is unchanged. The bound applies to the converted event. All four local gateway cases passed. The separate parser check found zero discrepancies after accounting for CR conversion.

### Acceleration

Eight alternating groups covered 16 requests per case and revision. Medians in milliseconds include the time to fetch the first reply and then the next agent's response.

| Loopback fixture | 923 first | 924 first | 923 next | 924 next |
| --- | ---: | ---: | ---: | ---: |
| Ordinary close | 286.55 | 287.00 | 3.02 | 3.00 |
| Connection held 600 ms | 285.85 | 292.30 | 3.31 | 3.08 |

The second agent still starts promptly. The first result under delayed close was 6.45 ms slower in this sample. Two other waves served 64 requests apiece with p95 latencies of 4.2 and 5.6 ms. [Five paired workflows](PRODUCT_EXCELLENCE_R15.md#build-924-follow-up) were mixed. No real model or network service participated.

### Refinement

The guide distinguishes a misleading interruption from an oversized event. One 4 MiB event plus further complete events succeeded. One extra byte inside a single event failed without forwarding the oversized payload. The next request succeeded on the same gateway. All tests used isolated homes and local fixture programs.

### Certification

Local tests passed 440 with 21 skipped. Thread Sanitizer passed selections of 139 and 49. Address Sanitizer passed 171 with one benchmark skipped, then all eight timing measurements in that benchmark passed separately under Address Sanitizer. Selections overlap. A short coordinator check completed 126 rooms, 378 turns and 32 undos. All three ownership paths released their stores. A separate storm served 147 replies with 48 cancellations and ended with no wrong replies and an empty queue.

The older 915 baseline completed 536 rounds over 360.26 minutes, with 51,517 successful replies and no residual connections. After warmup the footprint slope was +0.03 MB/hour. This cannot clear its draft issue or establish 924 endurance.

| Crucible | 923 before discovery | 924 local | Evidence or limit |
| --- | ---: | ---: | --- |
| Reliability | 24 | 24 | Valid final events retained. Candidate endurance in progress. |
| Performance | 18 | 18 | Matched replies and five jobs. Mixed medians. |
| Workflow | 18 | 18 | Existing paths preserved. A real agent can display errors differently. |
| Regression | 14 | 14 | Size boundary, mixed terminators, cancellation, both sanitizers. |
| Security and data integrity | 10 | 10 | Limits checked after conversion. No retransmission of started replies. |
| Distribution | 5 | 3 | Candidate packaging and hosted checks pending. |
| Visual and accessibility | 4 | 4 | Light and dark test views. Spoken review pending. |
| Total | 93 superseded, hold | 91 conditional | No public release or installed-app change. |
