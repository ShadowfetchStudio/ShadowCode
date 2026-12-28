## Build 1307 · Edited file paths and draft restoration

See [Evolution V2](24-EVOLUTION-V2.md) and the [1306 recovery test](23-1306-VERIFICATION.md). Tests used a temporary home, throwaway rooms, scripted agents and offscreen windows.

The initial filename case failed four assertions. A follow-up with multiline status text failed six. These tests inspect both the saved message and actual task IDs. Later runs of twelve routing checks and 33 routing and draft checks passed. The two first-run and retry fixtures cover a held read and an unreadable row. They keep input unavailable until a successful read. Find receives a separate test during loading.

One 57-method standard selection passed. The shipped-style run missed initial focus in the compact inspector test during a concurrent clean build. A serial repeat passed that case but lost focus during mention selection. The second failure rules out a competing compiler as the sole explanation. Both failures reported the window as first responder. The old code consumed a request even when the field had no window. A one-shot request now waits for attachment and checks Find when delivered. The new test delays attachment and confirms one delivery across removal and reattachment. Both 58-method selections passed with the original 1.2-second inspector deadline. The exact cause of each earlier miss was not instrumented.

A 60-method pass in both styles still left combinations untested. Combining a renamed file with a second heading or an adjacent slash command produced five assertions across two failing methods. Requesting the editor before opening Find and reopening Find after Done produced four more assertions in one method. The revised code matches the heading with its file row and uses the token at the most recent Find request. Ten focused methods in three suites then passed, including all four shortcut orders.

Independent review then identified an extra bullet appended to an unchanged list. An isolated test failed four assertions across two edits. Both the original and renamed list now consume following file bullets while allowing an unbulleted command to address another participant. The test verifies storage, task recipients and full objectives in both variants.

The final selection passed 60 methods in 11 suites under each style. Standard took 106.438 s. Shipped took 104.155 s with 60 discovered identities, 60 executed and no skips. These are local targeted checks. Run the complete hosted matrix before signing.

## Mac build 1306 · Runtime notices and distribution preflight

[Build 1305 Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52220262092) passed 10/10 on ef19584e. Engine discovery verified 866 executed and 30 skipped. Both app styles verified 374 executed and six skipped each, with no failures. The original pinned-message visibility limits remain intact. This is one hosted pass.

The clean 1305 distribution build compiled but could not find the Developer ID in the isolated test environment. A separate helper copy signed with a secure timestamp and passed strict verification in the normal signing environment. For distribution, set SHADOWCODE_BUILD_ROOT to the workspace scratch build folder and select the matching full Developer ID. Keep the normal signing home. Never launch that production bundle. Use the separate test environment for app runs.

The 1306 working tree passed test_build.sh, including both missing-text refusals, restoration and byte comparisons. The ad hoc test bundle and its ZIP extraction passed check-bundle.sh with 19 third-party texts. Both new files and NOTICE matched source after extraction. The fixture's stamp warning precedes re-signing. Await fresh Checks before repeating distribution signing. No notarization, independent Mac upgrade, live accessibility, endurance or board approval is inferred.

## Mac build 1305 · Clipped pinned messages

[Shipped-style job on 1304](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52216506930/job/161472246297) reported one issue across 380 tests. With Find and system following off, pinned text landed 19.10 points above the viewport. The local regression reproduced the missing negative correction. The single adjustment now leaves up to 48 points of space and clamps to both document edges. Both local macOS 27.3 styles passed 18 targeted tests each and a separate rerun of the expanded bounds test. Independent source review found no blocker and called for the bottom clamp check, now covered. Row geometry differs from text geometry. Both hosted macOS 15 styles still need to verify the original text limits.

## Mac build 1304 · Pinned navigation during streaming

[Standard app run on 1303](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52212281815/job/161458741146) compiled and reported one issue in 379 tests. Message text landed 380.96 points below the viewport top, exceeding 338. The shipped style passed. Local macOS 27.3 passed even before correction. On the older scroll path a message jump now measures just the destination row and permits one correction after 200 ms. New navigation, live scrolling, scroll keys and removal invalidate it. The original acceptance bounds are unchanged. A new test covers the recorded offset and cancellation. Both local styles passed 18 targeted methods. Verify on hosted macOS 15 before closing.

## Mac build 1303 · Palette test compilation

[Build 1302 app job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52211356806/job/161455794304) reported a closure signature mismatch between a macro expansion and a separate Details wait. The test now evaluates each wait before its assertion. Local Swift 6.4 passed seven palette methods in each control style, ten help checks and three recovery tests. No production source changed. Hosted Xcode 26.3 confirmation remains outstanding.

## Mac build 1302 · Hosted test toolchain

[Checks on 1301](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52210501179) stopped before Mac test execution. The engine, app and shipped-style jobs could not compile the subprocess assertions in RecoveryInterruptionTests. All three now select Xcode 26.3 on macOS 15 and print tool versions. Keep the original assertions, event verification and strict warnings. Check the new head before signing. Earlier build receipts remain specific to 1301.

## [Build 1301 · Evolution 20×20](22-EVOLUTION.md)

The candidate evidence, interrupted attempts and remaining checks are recorded separately from the 1300 runs below.

---

# Local correction checks before freezing build 1300

| Check | Before or failed attempt | Latest measured result | Limit |
| --- | --- | --- | --- |
| Three draft failures | Baseline 3 failed | 3 passed. Both existing-writer and injected rollback methods also passed later | Debug source copies |
| Mac core | f and g each 256 passed, 1 failed, 1 skipped. h2 had 141 passed, 1 failed, 1 skipped | i-kit-a 268 passed, 1 skipped. j-export-a separately passed that conditional export in 0.760 s test time | 25 suites in the main selection, no blanket suite credit |
| Mac UI | g-ui-a 167 passed, 14 failed with 22 issues. h2 link failed. i-quick-a terminated in the accessibility test helper | i-views-a 20/20. j-quick-a 17/17 including the 14 cases that had failed | No repeat of the entire 181-method selection here |
| Shipped control style | j-style-a 10 passed, 1 failed. The expected final roster title was missing from the allowlist | k-style-a 12/12 in 126.423 s, 6 suites, 0 skipped, stamp SDK 15.0. Checked 104 images structurally, 84 main and 20 supplemental | This is a targeted style check. See the [visual notes](06-UX-UI-REVIEW.md) for inspected frames |
| Web | sc1300web1 typecheck passed, 748 tests ran successfully, 8 worker startup errors, exit 1 after 822.515 s | sc1300web2 877/877 over 154 files in 60.381 s supervised, including all 129 missed methods. Vite build and bundle isolation passed | Both copies match all 460 UI files. Different storage and cache conditions. No customer speed claim |
| Rust | The first copy lacked two include files. The second passed formatting and 15 targeted tests | sc1300rust3 691 library passes and 8 ignored, 14 model quality and 14 remote passes. 719 passed and 0 failed. All 423 core files matched. | Ignore list covers separate loopback, keyrings, downloads, microphone, local speech model and disposable built tree. Does not represent every package |
| Build scripts | See baseline failures in earlier rounds | 52 Python checks, build-input fixture and pulse check passed | Pre-commit inputs |

The i and j manifests differ only in MarkdownView.swift. The j and k manifests differ only in SnapshotTests.swift. The 90-file k patch against 1299 excludes subsequent documentation and learning entries. The code and tests have local evidence. Fresh campaign artifacts must bind to the committed SHA. Receipts are in board97/evidence/sc/k13/changes-1300 and board97/evidence/sc/runs/sc1300*. No summing across overlapping selections.

---

## Correction diagnostics · 27 December · immutable copies

The three baseline draft failures in sc1300-red-b all passed on sc1300-f-red. The first f-list discovered 882 core and 358 app methods. In sc1300-f-kit the supervisor recorded 256 passed, one skipped and one failed out of 258. The g-functional-a copy reproduced this. The skip was exportBeyondOneHundredThousandKeepsEveryMessageInOrder, which requires the benchmark variable. The original nested write then passed in h2-kit-a. That run had 141 passes, one skip and one failed new method out of 143. Exact equality of a current Date before and after conversion to a Unix timestamp was not reliable. Repeat with representable fixture timestamps and keep the entire draft equality assertions.

g-ui-a ran 181 methods, including ten customer documentation failures due to inputs missing from the isolated macos copy. Additional failures included link activation, two draft comparisons and the deleted ID fixture. The full h2-link-a copy passed all ten documentation methods. Its separate link test still failed. i-quick-a terminated inside the test helper's direct accessibility action. i-views-a completed 20/20 methods in 11.674 seconds across four suites, including starter-room recovery, saved routine retry and scoped bridge tests. The preliminary Rust copy omitted NOTICE and TRADEMARKS.md and could not compile. Only evaluate the complete snapshot. All counts describe individual selections with overlapping cases. They carry no certification credit. Keep each receipt in board97/evidence/sc/runs or board97/evidence/sc/k13/changes-1300.

---

# Retest of the three Swift failures and two related methods

Both five-method retests passed with all original limits. See [performance measurements](07-PERFORMANCE-REVIEW.md). This comparison cannot replace the original 39-step attempt. The unchanged 1299 archive has zero clean passes.

Private runner revision 337a038 routes only serial Core fixtures to another verified external directory. Reproduction and failure-control checks in board97/evidence/sc/k13/changes-1300/runner-a passed 23 planning, 8 storage, 29 controller, 6 room, 10 reservation and 17 Bookmark tests. All six exited zero. This is runner verification only.

---

# Build 1299 · Rejected regression attempt 1

Board97 run sc_6f5e7957_f433_001 stopped at step 26, Core. Read evidence/sc/runs/sc_6f5e7957_f433_001-core/{result.json,observations.json,stdout.log,process.jsonl} in the private evidence project. The test process reported 2981.005 seconds. The supervisor measured 3075.045081 seconds. Swift reported 845 methods, 811 passed, 3 failed and 31 skipped. The skipped cases earn no pass. No credit for steps 27–39, no clean pass or endurance credit. The earlier steps remain observations only.

- CoordinatorLifetimeTests.swift line 104, started path missed 60 seconds. Total 179.612 seconds for three arguments.
- SchedulerTests.swift line 135, readiness failed for two overlapping agents. Method took 14.678 seconds.
- TwoCopiesTests.swift line 268, probe-enabled silent handshake missed the six-second shutdown limit. Total 17.634 seconds for two arguments.

The two stack samples in evidence/sc/k13/scq07-core-first were from separate tests. They show SQLite close and commit waits. Neither identifies the cause of one of the three failures. Retest the unchanged binary with private temporary directories on both external devices. All original deadlines and checks stand.

---

# First whole regression · Build 1299

Seed 271079, scope sc_6f5e7957_f433_001. All first 25 steps passed. The 870 UI passes include a warning about the outbound preview, tracked as SC26-125. Rust finished 95 suites, 1,522 passed, 20 ignored. All three additional Rust cases passed. The 15,435-entry cleanup prepared in 5.911 s, disposed in 9.267 s and left no original lane or quarantine. Independent inventory checks confirmed removal of the disposable 190,068,405-byte source copy.

Step 26 recorded a one-minute timeout in the started case of closedCoordinatorsReleaseTheirStores. Initialized and observed each reported zero retained stores and 16 file descriptors before and after. Three cases took 179.612 seconds together, compared with 18.821 on build 1298. A later thread sample showed a different test waiting in the SQLite close path. It cannot establish the cause of the earlier timeout. The complete attempt is ineligible for a clean pass.

Three separate original room trials passed with 2,300 sends and ten clean reopens each. Maxima 42.400, 43.014 and 42.129 ms. Keep the three wider diagnostic misses of 426.372, 208.732 and 81.151 ms separate. Two diagnostic scheduling gaps are disputed and excluded from scheduling conclusions. The before and after results for the earlier room-switch improvement are recorded below.

---

## ShadowCode · 25 December 2026 · test evidence

These are actual local executions unless a hosted run is identified. Each row is independent. A rerun, secondary control style or targeted subset is never added to the primary pass count. Names locate local command and result files in `scratch/board25/logs`. Swift Testing summaries include skips. Counts below separate individual pass lines and explicit skips.

| Exercise | Log | Actual result | Scope |
|---|---|---|---|
| Source baseline | `sc-baseline` | Swift Testing 973 listed, 936 passed, 37 skipped, 0 failed. exit 0 | Kit and App, normal controls, 705 and 268 listed |
| Corrected engine | `sc-core1` | Swift Testing 710 listed, 679 passed, 31 skipped, 0 failed. exit 0 | Final Kit sources, including migrations and bridge |
| First application pass | `sc-app1` | Swift Testing 275 listed, 267 passed, 6 skipped, 2 failed. exit 1 | Models instruction and disabled badge contrast. Ten assertions across two tests |
| First shipped style | `sc-shipped1` | Swift Testing 275 listed, 267 passed, 6 skipped, 2 failed. exit 1 | Same two regressions |
| Application recheck | `sc-app2` | Swift Testing 275 listed, 269 passed, 6 skipped, 0 failed. exit 0 | Final UI binary. No parallel tests inside this runner |
| Shipped recheck | `sc-shipped2` | Swift Testing 275 listed, 269 passed, 6 skipped, 0 failed. exit 0 | Runner stamped with macOS 15 controls |
| Storage and recovery | `sc-sre-final` | Swift Testing 41 listed, 41 passed, 0 skipped, 0 failed. exit 0 | 28 storage and 13 recovery tests. The earlier wrong rejection wording was corrected |
| Bridge | `sc-bridge` | Swift Testing 37 listed, 36 passed, 1 skipped, 0 failed. exit 0 | Includes stale ID, pagination and event persistence. Live T3 excluded |
| Workflow regressions | `sc-ui-check` | Swift Testing 7 listed, 7 passed, 0 skipped, 0 failed. exit 0 | Room undo, shortcut ownership, setup, model, approval and export |
| Workflow shipped style | `sc-ui-shipped` | Swift Testing 7 listed, 7 passed, 0 skipped, 0 failed. exit 0 | As above in stamped helper |
| Models and recovery | `sc-model2` | Swift Testing 15 listed, 15 passed, 0 skipped, 0 failed. exit 0 | Original light and dark guidance restored |
| Models shipped | `sc-modelstyle2` | Swift Testing 15 listed, 15 passed, 0 skipped, 0 failed. exit 0 | Checks retained |
| Agent status | `sc-tile2` | Swift Testing 2 listed, 2 passed, 0 skipped, 0 failed. exit 0 | Unsupported agents stay disabled without losing badge contrast |
| Agent status shipped | `sc-tilestyle2` | Swift Testing 2 listed, 2 passed, 0 skipped, 0 failed. exit 0 | Original contrast threshold retained |
| Baseline renders | `sc-images` | Swift Testing 2 listed, 1 passed, 1 skipped, 0 failed. exit 0 | 84 synthetic captures |
| Recheck renders | `sc-images1` | Swift Testing 2 listed, 1 passed, 1 skipped, 0 failed. exit 0 | 84 synthetic captures before last two copy and contrast adjustments. Subsequent targeted checks above |
| Large export | `sc-export1` | Swift Testing 1 listed, 1 passed, 0 skipped, 0 failed. exit 0 | Over 100,000 messages in order |
| Scripts | `sc-script1` | 14 tests. Clean install, refused backup and two replacements passed | Cache, checkout, licenses, signing, promotion, 1,000 swaps and isolated install tests |
| Python and startup | `sc-checks1` | 23 tests. OK | 23 Python tests plus check-start fixture |
| Test application | `sc-package2` | Exit 0 | Release configuration, ad hoc .test identity, signature, 17 notices, new library opened and stayed running |
| Recovery, 1,000 history | `sc-room1000` | Exit 0 | Cancel/quit, forced stop and verified reopen |
| Recovery, 10,000 history | `sc-room10000` | Exit 0 | Same checks. Timing gate missed |
| Scanner | `sc-secrets` | Exit 0 | Baseline tracked files and eight scanner test cases |
| Final scanner | `sc-secrets2` | Exit 0 | Updated tracked files and tests |

### Execution limits

The first SwiftPM sandbox attempts failed before compilation. Their isolated reruns used the host toolchain. Project homes, model data, synthetic media, caches and logs were confined to the review scratch area. Some runners overlapped. Wall times are observations under mixed load. Raw logs remain local because they can contain machine paths. Skipped opt-ins, live accounts, actual customer data, physical devices, assistive navigation and clean installations are excluded from successful coverage.

The older 2.x UI and packaging jobs passed on the intake SHA on GitHub. Neither a fresh cross-platform build nor a full Rust regression is certified here. Six narrow compatibility checks used existing test binaries, as detailed in record 19. Scripted agent responses do not establish live provider access. A worker exit trace after a successful suite summary is not a reproduction of SC-138.
### Additional execution checks

| Exercise | Log | Actual result | Scope |
|---|---|---|---|
| Final renders | `sc-images2` | Swift Testing 2 listed, 1 passed, 1 skipped, 0 failed. exit 0 | 84 PNGs from final test product. The separate setup suite was disabled in this invocation. |
| Concurrent workloads | `sc-mixed-final` | Swift Testing 5 listed, 5 passed, 0 skipped, 0 failed. exit 0 | Overlapping edits, local transfer and history reads. Approval and routing benchmarks |
| Supplemental shipped captures | `sc-captures-final` | Swift Testing 3 listed, 3 passed, 0 skipped, 0 failed. exit 0 | Setup, approval warnings and room interfaces enabled explicitly |
| Coordinator and gateway stress | `sc-stress-final` | Swift Testing 3 listed, 3 passed, 0 skipped, 0 failed. exit 0 | One minute per timed scenario plus the mixed-traffic storm. No live services |
| Process sample | `sc-trace-room` | Exit 0 | Diagnostic 500-send fills with a one-second sample of the first launch |

The immediate ABBA arms had one send over 50 ms in 920. The two settled arms had zero in 920. Every reopen in the comparison retained the same task and write invariants.

The normal app suite reported its summary at line 806, then the worker exit at 807. The shipped runner recorded the same sequence at 807 and 808. Both had exit status zero. The second snapshot run exercised the optional setup group separately with its dedicated environment variable. The build script logged a vtool warning when changing the fixture executable before signing. The final isolated package check passed. No Swift warning lines in the primary baseline or corrected suite logs.

Deep, strict signature checks passed on the isolated test application. The built bundle contained no Shadowfetch-Review or .ai-learning directories or review Markdown. The published original was checked separately.

In `sc-stress-final` one coordinator handled 1,002 synthetic rooms, 3,006 turns and 251 undos in 60 seconds. Three gateway endurance rounds served 273 requests with no wrong replies or open connections at the round checks. Footprint rose from 16.9 to 18.1 MiB over 67 seconds. The separate mixed run served 130 with 58 cancellations and finished with no open connections, active requests or queued work. These short runs do not establish hours of stability.

The supplemental capture exercises wrote 60 PNGs in total. Additional opt-in checks ran independently after the primary summaries. The skip totals describe those original invocations.

### Failed or interrupted attempts outside the primary results

SwiftPM sandbox setup stopped sc-base and sc-ui. sc-bridge-red failed to compile a draft NSEvent callback. sc-bridge-red2 stopped at the linker. Neither executed a red test. The rebuilt bridge and full suites ran afterward. sc-recovery caught a missing reassurance after rejecting a bad copy, fixed before sc-sre-final. A redundant lock waiter sc-sre-second was stopped. The sc-sre-bundles and sc-sre-rerun processes could not create the large checksum fixture in the sandbox. The host rerun passed the same checks. The two product UI failures in app1 and shipped1 are recorded above.

### Additional packaged checks

| Exercise | Log | Actual result | Scope |
|---|---|---|---|
| Draft | `sc-recheck-correct-clock` | Exit 0 | Text before autosave and a synthetic clock change |
| Delayed send | `sc-recheck-slow-send` | Exit 0 | Draft preservation, accessibility and interrupted submission |
| Recovery | `sc-recheck-stale-quit` | Exit 0 | Stale busy state, approval-free ordered resume |

The clock test reopened the draft. The delayed-send suite exercised seven interruption paths including two pending sends and recipient removal. Recovery retained 12 paused tasks and one interrupted task with no active approvals or writes. The stale-state trial explicitly resumed the 12 in order. These used the packaged test copy. No private library was opened.

### Explicit skips in the primary suites

**sc-core1**

`sendDuringOverlappingFileReviews()`, `gatewayStormRoundAfterRound()`, `writesReadsUpdatesAndDeletesInTheLoginKeychain()`, `sweep()`, `gooseRepliesEditsOnlyWithApprovalAndStops()`, `grokBuildHandshakeAndOneReply()`, `grokResearchesEditsWithApprovalAndStops()`, `hermesMakesADocumentAndReadsAPageThroughCards()`, `hermesAnswersInARoomAndAnApprovedEditLands()`, `nanobotRepliesAsksBeforeEditsAndCommandsAndStops()`, `theOfficialWheelInstallsWithItsLockedPackages()`, `openClawRepliesAndEditsOnlyWithApproval()`, `hermesAndOpenClawShareOneLoadedModel()`, `openCodeRepliesEditsOnlyWithApprovalAndStops()`, `openInterpreterRepliesEditsOnlyWithApprovalAndStops()`, `piRepliesEditsOnlyWithApprovalAndStops()`, `stoppingTheAgentThatStartedALoadKeepsItForTheNextAgent()`, `threeAgentsShareTheSlotAndEachGetsItsOwnAnswer()`, `connectsReadOnlyFollowsEventsAndMeasuresLatency()`, `eventLimitAppliesToOneEventAndReleasesQueueAfterOverflow()`, `timeNextAgentAfterMarker()`, `fillBehindAnApproval()`, `exportBeyondOneHundredThousandKeepsEveryMessageInOrder()`, `installsTheRealGooseRelease()`, `installsTheRealOpenInterpreterRelease()`, `installsTheRealPiRelease()`, `installsTheRealOpenCodeRelease()`, `sendDuringLocalDownload()`, `keepOneCoordinatorAliveAcrossRooms()`, `manyAgentsMixedTrafficLeavesNothingBehind()`, `sendWhileReadingToolsInAnotherRoom()`

**sc-app2**

`warningPictures(inbox:dark:)`, `roomInboxMemoryAndProjects()`, `comparisonsForABurstOfLargeApprovals()`, `compareRoutingCosts()`, `changedScreens()`, `mainInterfacesInLightAndDark()`


### Performance and recovery

Each debug measurement used the actual baseline or corrected test products and the same synthetic 10,000-message history. Two 230-send and two 500-send fills per revision, with other tests active. The unweighted mean of per-fill p99 values is not a pooled tail. These results do not establish a speedup.

| Build | Round | Sends | Fill ms | p99 ms | Slowest ms | Over 50 ms |
|---|---:|---:|---:|---:|---:|---:|
| basebench | 1 | 230 | 40.5 | 0.532458 | 2.164791 | 0 |
| basebench | 1 | 500 | 91.4 | 0.435125 | 3.177791 | 0 |
| basebench | 2 | 230 | 39.4 | 0.453166 | 2.259916 | 0 |
| basebench | 2 | 500 | 85.5 | 0.418292 | 2.605042 | 0 |
| afterbench | 1 | 230 | 80.6 | 1.966792 | 7.559792 | 0 |
| afterbench | 1 | 500 | 95.5 | 2.081667 | 2.444 | 0 |
| afterbench | 2 | 230 | 37.5 | 0.379083 | 2.148375 | 0 |
| afterbench | 2 | 500 | 110.8 | 2.378292 | 5.401417 | 0 |

The release-style window probe exercises main actor scheduling as well. Each mode enqueued 230 messages and tested cancellation/quit or forced interruption before reopening. A verified recovery requires 230 paused tasks, one interrupted task, no active approvals and no writes. In the first long-room run, coordinator work was below 0.3 ms for both slow sends. The UI returns took 56.59 and 53.92 ms.

| Instrumented run | History | Fills | Sends over 50 ms | Worst ms | Verified reopens |
|---|---:|---:|---:|---:|---:|
| room1000 | 1000 | 2 | 0 | 48.989 | 2 |
| room10000 | 10000 | 2 | 2 | 56.835 | 2 |
| instrumented-1 | 10000 | 2 | 1 | 51.771 | 2 |
| settled-build-1 | 10000 | 2 | 0 | 20.681 | 2 |
| settled-build-2 | 10000 | 2 | 0 | 11.540 | 2 |
| instrumented-2 | 10000 | 2 | 0 | 37.630 | 2 |

The extra comparison orders immediate, settled, settled and immediate. Only the scratch variant waited two seconds before beginning the fill. This does not change acceptance timing or the app. A separate 500-send diagnostic repeated twice at 10,000 messages (sc-diagnostic) showed five sends over 50 ms in 1,000, all during return. Worst 83.59 ms. Both recovered with 500 paused, one interrupted, no approvals or writes. The original stack capture was empty. A later, shorter capture succeeded as described below. Timing alone cannot identify the blocking function. SC-048 remains open.

#### Subsequent diagnostics

A shorter sample of the same disposable binary captured 598 main-thread samples in `child-room.sample`. The first 500-send fill had three slow UI returns and a separate 61.94 ms coordinator stall. The second fill had one slow return. The highest send time was 84.42 ms. Both reopens passed. Sampling changes execution and the aggregated stacks cannot locate a specific delayed send. These diagnostics are separate from the 230-send acceptance checks.

The mixed workload completed all assertions. Six overlapping reviews saw a maximum send of 6.04 ms. During a separate local 64 MiB download one of 230 sends reached 105.96 ms. Three more transfers on each of the original and revised Kit binaries saw no send above 50 ms in 690 per revision. Maxima were 1.69 ms before and 3.98 ms after (`sc-download-basebench-1..3`, `sc-download-verify-1..3`). The isolated result is a risk to investigate. This sample cannot establish a regression or prove a fix.

#### SQLite and slow sends

Two rounds each exercised quit and forced termination in a scratch copy of the reviewed source. The only instrumentation recorded system uptime around the existing hard-limit checkpoint and slow sends. No write limit, task ordering or timing target changed. These measurements include instrumentation overhead. The log is `sc-wal-room`, the diagnostic checkout is `scratch/board25/sc/trace-src`.

| Trial | Send | Send ms | WAL pages | Checkpoint ms inside send |
|---|---:|---:|---:|---:|
| 1 | 46 | 55.45 | — | 0.00 |
| 2 | 45 | 55.05 | — | 0.00 |
| 3 | 35 | 58.54 | — | 0.00 |

Of 3 wall-clock intervals over 50 ms, 0 overlapped an 8,000-page hard-limit checkpoint. The timing comparison can narrow investigation but cannot demonstrate that changing the limit or weakening durability would improve the user experience. Keep the durability bound. All 4 reopen checks retained the 500 paused tasks, the one interrupted task, zero approvals and zero writes.

#### Final rerun with other board jobs finished

The ordinary timing probe (`sc-idle-room`) ran four additional 230-send fills against 10,000 previous messages, with no diagnostic sleep, sampler, extra logging, builds or other board test runners. Two of 920 sends took over 50 ms. Both were send 35 in their respective fills, at 52.36 and 53.73 ms. Each spent under 0.3 ms in the coordinator and more than 52 ms returning to the UI. All four reopens preserved the queue and produced zero writes. Combining only the 230-send immediate fills at 10,000 messages on the same binary gives **5 of 2,300** over the limit. The 920 delayed sends and all 500-send diagnostics are excluded. SC-048 remains open. Measure the first transcript layout and UI updates around send 35 on this same fixture.

---

## Earlier board record

# Regression report · ShadowCode for Mac

Updated on 24 December 2026. It covers the corrections from tag `board1-before-fixes` to `fc80c2c8`, version 3.0.2.

**Every step of the complete check passed on the product version, `7ad464d2`,** on this Mac with macOS 27.3 on 23 December 2026. It is called `final29`. It lists 1,214 tests: 1,178 ran and passed, 36 were skipped, and none failed. **`final30` on `9568e8fb` and `final31` on `fc80c2c8`, the source of the published 3.0.2, passed every step too,** with the same numbers. In the app only the version number changed after `7ad464d2`.

**A local pass on macOS 27 does not stand for macOS 15.** `final18` and `final19` passed every step on commits whose app tests failed on GitHub's macOS 15. So did `final25` and `final27`.

**GitHub found faults on macOS 15 that no check here had shown,** first of all SC-117, a P1. **At `7ad464d2` all 10 jobs passed twice, and every job really ran twice.** One green run was not enough before: `80f1a50a` and `56372a6c` passed, and the same scrolling code or the next version failed. The runs are in "Runs on GitHub" below.

**The Chief's ruling for `7ad464d2`:** builds and tests on this Mac: met, with SC-138 open. GitHub: met. After any change to the scrolling code, both macOS 15 app-test jobs must pass twice, in runs that are really separate. For 3.0.2 she says that GitHub is met: all 10 jobs passed on `fc80c2c8`, and one macOS 15 pass is enough, because the scrolling code had not changed. If an app test fails in the run on `main`, she must see the log.

**The last round was not the last.** The first of the new corrections, `fbc0b89f`, brought three regressions: one P2, one P3 and one P4. `2690ef3f`, which corrected them, brought two small ones. Reviewers caught all five. The same round also found four older P2s on approval cards. `13-DEFECT-REGISTER.md` lists them. A sixth P2, SEC-C24, came to light after `dcbed274`. It is older and not a regression.

**Our corrections caused regressions. All that were rated P2 or P3 are corrected and verified. CX-R4-1, CX-R4-2, SC-121, SC-124 and SC-125 were checked by reading only. So were SC-132 and SC-137. Three later ones for macOS 15 have no number and no severity, and file 20 does not rule on them one by one. Five P4s remain.** The table is below.

The records officer ran nothing and read the totals from the run logs and records. "Engine" means ShadowCodeKitTests and "app" means ShadowCodeAppTests. Totals include opt-in tests that were skipped: 36 in the complete run at `314ca9bf`, and 33 in the baseline. In `final29`, 31 of the 684 engine tests were skipped, 2 of the 264 app tests, and 3 of the 266 in the shipped style. They are mainly tests with real agents, real downloads or the login Keychain, and long measurements. Two of the 31, the queue benchmark and the long export, ran as steps of their own and passed.

## Regressions that our corrections caused

Reviewers found these after the corrections were merged. Faults that engineers removed before anyone else saw them are in `15-CORRECTION-LOG.md`.

| Regression | Severity | Caused by | Corrected by | Status |
|---|---|---|---|---|
| **Unusual spaces.** Files such as screenshots counted as outside the project, and the card said so (PSE-R3-1) | P2 | SC-100, `7564dd7a` | `f1af426f` | Verified |
| **Unusual spaces, second fault.** One rare space mark let a read leave the project without a card (part of SC-022) | P2 | The correction above, `f1af426f` | `5a8b5a3c` | Verified |
| **Search speed.** Searching in other alphabets became about 130 times slower and held up saving (SC-105) | P3 | SC-059, `88fd4060` | `8b0178d3` | Verified |
| **Search results.** Whole words in Burmese, Kannada and Sinhala were missed (PERF-C9) | P3 | SC-105, `8b0178d3` | `e1c34487` | Verified |
| **Slow drive.** Opening a folder made every save wait for the slowest project drive (SRE-C8, CTO-C7) | P3 | CPO-C9, `75626722` | `10449dff` | Verified |
| **Link mix-up.** A link pointed elsewhere opened another folder's project and memories (CPO-C10) | P3 | CPO-C9, `75626722` | `68134c44` | Verified |
| Deleted rooms stayed in the new library copies, and the dialog did not say so (SC-102, SEC-C17) | P3 | SC-018 | `0f0cfebb` | Verified |
| Long code blocks were redrawn about 20% more slowly (part of SC-107) | P3 | SC-035 | `b2a26cc3` | Verified. Finished blocks keep the small extra cost |
| The inspector said commands are off when two agents can run them (SC-110) | P3 | SC-008 | `48804468` | Verified |
| Setup promised that a waiting agent connects, also after setup closed (SC-111) | P3 | The sentence came with SC-026. The fault is older | `13f2bb70` | Verified |
| Words lost contrast with Increase Contrast on (A11Y-R3-3) | P3 | SC-035's inks | `9999bd38` | Verified, with simulated settings |
| Locate was offered where it couldn't work (CX-R3-1) | P3 | SC-114, `58e3b4c0` | `7f7d0390` | Verified |
| The start check started a probe build (SC-088) | P3 | SC-062's new script | `9b11da42` | Verified |
| **"Replace all".** A card could show fewer changes than were requested (PSE-R4-2) | P2 | PSE-R4-1's first correction, `fbc0b89f` | `2690ef3f` | Verified |
| A request that named hundreds of files took seconds to check (PERF-C15) | P3 | `fbc0b89f` | `0e2ca9aa` | Verified |
| A preview of "replace all" became slower (PERF-C16) | P4 | `fbc0b89f` | `0e2ca9aa`, `2690ef3f` | Verified. It is now faster than before |
| An edit that named only where the file goes lost its warning (PSE-X2) | P3 | `2690ef3f` | `8a129e64` | Verified |
| A move of a file to its own name gave a needless warning (PSE-X3) | P4 | `2690ef3f` | `8a129e64` | Verified |
| A small request could load any amount of text for replaced files (part of PERF-C13, SRE-C9) | P3 | SEC-C18, `00c68ba3` | `fbc0b89f` | Verified. The same fault for deleted files is older |
| The release notes promised too much for nanobot (CX-R4-1) | P3 | UX-C9, `a0c2166a` | `fbc0b89f` | Verified by trace |
| On macOS 15 a growing reply was not followed. 3.0.1 followed it in another way, by Product's reading | Not rated | This branch, commit not recorded | `1690a8c8` | Its test passed on macOS 15.8.3 |
| The page was taken back from someone who scrolled up slowly | Not rated | `1e65397a` | `6f60f247` | Found by the Principal Engineer. A test covers it |
| Following stopped on macOS 15 | Not rated | `6f60f247` | `1690a8c8` | Found by GitHub, and passed there after the correction |
| **A scroll during a layout could make SwiftUI lay out a page forever** (SC-121) | P2 | `1e65397a` | `5deeb98b`, which left a second way: SC-132 | Verified by trace |
| **An automatic scroll together with a new message could do the same** (SC-132) | P2 | `5deeb98b` | `986f11f4` | Verified by trace |
| The way back undid a jump or the scroll to one's own message (SC-133) | P3 | `a9fb5169` | `986f11f4` | Verified |
| Small steps down were taken back while a reply grew (SC-134) | P3 | `48d150db` | `80f1a50a` | Verified |
| Crossed scrolls to the end stopped the following (SC-135) | P3 | The follower for macOS 15 | `e8b44c0a`, `e180b3fe`, `56372a6c` | Verified |
| The first small scroll up was taken back on macOS 15 (SC-136) | P3 | `e8b44c0a` | `e180b3fe` | Verified |
| One point up while a line was coming stopped the following on macOS 15 (SC-137) | P3 | `56372a6c` | `7ad464d2` | Verified by trace |
| Small steps up with the keyboard were taken back on the way used before macOS 27 (SC-125) | P3 | The follower for macOS 15 | `5deeb98b` | Verified by trace |
| A test's limit was too loose (SC-124) | P3 | `ac091a35` | `5deeb98b` | Verified by trace |
| An agent file that can't be run was reported as gone (CX-R4-2) | P3 | SC-039, `d8246619` | `fbc0b89f` | Verified by trace |
| Approval cards and long rooms wait for a running search (PERF-C10) | P4 | SC-105 | None | **Open** |
| An unfinished code block can lose its colour once (PERF-C11) | P4 | SC-107 | None | **Open** |
| A few Kannada and Sinhala words are still missed (PERF-C12) | P4 | SC-105 | None | **Open** |
| Reading the list of approvals takes 5 to 8 times as long (PERF-C14) | P4 | SC-071, `7b065800` | None | **Open** |
| The notice about a refusal gives no next step (CX-R4-4) | P4 | UX-C9 | None | **Open** |

UX-C9 is older and not a regression. PSE-R3-2 and PSE-R3-3 were gaps that SC-108 left open. No source calls them regressions.

## Complete runs

| Code | Engine tests | App tests | Result | Log |
|---|---|---|---|---|
| Baseline `92eb5ffc` | 483 | 89 | 1 engine issue, a test fault (SC-060) | `code-tests` |
| Documents and build, `f89cb632` | 515 | 99 | Passed | `fix-sc-docs-34019` |
| Setup, before `fcc31148` | 511 | not in this run | Passed | `fix-sc-setup-43637` |
| Setup, final code | not in this run | 113 | Passed | `fix-sc-setup-51573` |
| Storage and adapters, `0f8ddca7` | 551 | 89 | Passed | `fix-sc-data-59136` |
| Coordinator, `bd28687d` | 572 | 89 | Passed | `fix-sc-core-76123` |
| First merge on `review/board-1`, 11:57 | none | none | **The test build failed.** Corrected in `55355d32` | `fix-code-int-80623` |
| Coordinator, `f0f8ed1a` | 575 | 89 | Passed | `fix-sc-core-87297` |
| All branches merged, `b66504af` | 581 | 159 | Passed | `fix-sc-ui-7915` |
| Interface, about `a8187f53` | 581 | 166 | 1 app issue: the picture suite refused the plain runner, as SC-045 intends | `fix-sc-ui-5376` |
| Interface, `a8187f53` | 581 | 166 | Passed | `fix-sc-ui-17816` |
| Interface, `f765bb91` | 581 | 168 | **1 engine failure**, Approve against Stop (SC-079) | `fix-sc-ui-27604` |
| SC-079 before its commit | 586 | 168 | **Failed:** 4 engine and 12 app issues. The new check refused cards with no running task | `fix-sc-core-72816` |
| SC-079, `314ca9bf` | 586 | 168 | Passed | `fix-sc-core-98587` |
| Interface with SC-080, `adff15ec` | 600 | 174 | Passed | `fix-sc-ui-4709` |
| Isolation work, `ce0c3a22` | 615 | 192 | Passed | `fix-sc-core-7518` |
| **Round 2 version, `9ab34eae`** | 619 | 212, and 214 in the shipped style | Passed. The coordinator's complete check | Reports 05 to 11 cite it |
| Path, retry and memory corrections, `cc9f4693` | 642 | not in this run | Passed | `sc-core-final-kit` |
| Search and speed corrections, `b2a26cc3` | 637 | 216 | Passed | `fix-sc-data-93923` |
| Setup corrections, `be3790e4` | 636 | 241, and 241 in the shipped style | Passed. Product repeated the ordinary run | `fix-sc-setup-53450` |
| Path rule, `e8a46458` | 657 | not in this run | Passed | `r4-kit2` |
| Agents' own field names, `2bbd977f` | 669 | not in this run | Passed | `r6-kit` |
| **All branches but the last three changes, `49554e3e`** | 667 | 244, and 246 in the shipped style | Passed, with every script, both packages, the start check and the room probe. The check of the owner's folders was clean | `rehearsal-code` |
| **`dd54dc81`** | 673 | 244, and 246 in the shipped style | Passed, every step, as above. The check of the owner's folders was clean | `final-code` |
| UX-C9, `cb4a3862` | 676 | 20 selected | Passed. The coordinator's run | Report 06 cites it |
| **`ef06da3b`** | 676 | 244, and 246 in the shipped style | Passed, every step, as for `dd54dc81`. The check of the owner's folders was clean | `final2-code` |
| Approval cards, the sources of `8a129e64` before the commit | 683 | not in this run | Passed. The engineer's run | `fix-sc-data-17721` |
| **`dcbed274`** | 683 | 244, and 246 in the shipped style | Passed, every step: the scripts, the pictures, both packages, the start check, the queue benchmark, the long export and the room probe. The check of the owner's folders was clean | `final8-code` |
| **`52cb8547`** | 684 | 244, and 246 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final9-code` |
| The guide's tests on the texts of `c7cdc2a2` | 10 selected | not in this run | Passed | `c32` |
| **`dada19b4`** | 684 | 245, and 247 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final10-code` |
| `d940f244` | 684 | 248, and 250 in the shipped style | **1 app test failed** in the ordinary style: `aQuickDoublePressAnswersOneRequest`, a test fault on a busy Mac. Every other step passed | `final13-code` |
| **`6f60f247`** | 684 | 250, and 252 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final15-code` |
| **`1690a8c8`** | 684 | 250, and 252 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final16-code` |
| `3c30d5f8` | 684 | 259, and 261 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final18-code` |
| `68715032` | 684 | 260, and 262 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final19-code` |
| `e8b44c0a` | 684 | Plain: not finished. 266 in the shipped style | **Not a complete pass.** Every step reported success, but the plain app tests stopped after 55 tests, without a summary and without a failure (SC-138). The shipped-style app tests and every other step passed | `final24-code` |
| `e180b3fe` | 684 | 264, and 266 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final25-code` |
| `56372a6c` | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final26-code` |
| `cad1c172` | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final27-code` |
| `7ad464d2` | 684 | 264. Shipped style: not finished | **Not complete.** The shipped-style app tests stopped in `SnapshotTests`, without a summary and without a failure (SC-138). This time the check noticed it. Every other step passed | `final28-code` |
| **Product version, `7ad464d2`** | 684 | 264, and 266 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final29-code` |
| `9568e8fb`, 3.0.2 build 1213 | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final30-code` |
| **Published version, `fc80c2c8`**, 3.0.2 build 1214 | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final31-code` |
The checks `final3` to `final7`, on `fbc0b89f`, `0e2ca9aa`, `2690ef3f`, `94074667` and `8a129e64`, were stopped because the code changed. They are not results, although some of their steps had passed.

`final11` on `1e65397a`, `final12` on `ac091a35`, `final14` on `33c7123d` and `final17` on `5deeb98b` did not run to the end and are not results either. In `final11` one app test, `quickClicksAnswerOneRequest`, had failed. `final17` was stopped because `3c30d5f8` replaced `5deeb98b`, which was never sent to GitHub. So `5deeb98b` has no complete check of its own.

`final20` on `a9fb5169`, `final21` on `986f11f4`, `final22` on `48d150db` and `final23` on `80f1a50a` were stopped because the code changed. They are not results.

`review/board-1` at `650db6ca` has the same content as `b66504af`. No complete run on `review/board-1` itself is recorded after the failed build.

## Runs on GitHub

Pull request 2, merged on 23 December, on runners with macOS 15.8.3 for the Mac jobs.

| Commit | Run | Result |
|---|---|---|
| `46a5b9c9` | 51323425649 | **Both Mac jobs crashed** (SC-117): the tests, and the tool that draws the app's pictures while the Release app was assembled. The other jobs passed |
| `dada19b4` | 51331341711 | Assemble and start passed. The single Swift test job was cancelled at its 45-minute limit, so it gave no test result |
| `c27ac60d` | 51338652519 | Engine tests, assemble and start, ui, flatpak and packaging passed. **Both app-test jobs gave no result:** the coordinator cancelled the run at 13:35 UTC on 23 December because the shipped-style job had stood still for 30 minutes. See below |
| `162bf444` | 51349284446 | **6 app tests failed,** the same ones in both control styles. The other jobs passed. See below |
| `1e65397a` | 51373186123 | **2 app tests failed** in both styles: `aGrowingReplyIsFollowedOnlyFromTheEnd` and `oneMoreWordInALongReplyIsCheap`. The other jobs passed |
| `ac091a35` | 51387497555 | **1 app test failed** in both styles: `aRoomOpenedAtAnOlderMessageStaysThere`. The other jobs passed |
| `d940f244` | 51393866211 | All 10 jobs passed |
| `6f60f247` | 51407134774 | **1 app test failed** in both styles: `aGrowingReplyIsFollowedOnlyFromTheEnd`. The other jobs passed |
| `1690a8c8` | 51414611497 | **All 10 jobs passed.** App tests in each style: 252 listed, 246 ran and passed, 6 skipped. Engine tests: 684 listed |
| `3c30d5f8` | 51436066857 | **1 app test failed** in both styles: a new request moved the page by 27 points (SC-131). The other jobs passed |
| `68715032` | 51442350224 | **The same failure, with the same number,** in both styles. The first correction did not work. The other jobs passed |
| `a9fb5169` | 51451366330 | **2 app tests failed** in both styles: the same one, now 54 points off, and the new `anotherWindowHeightDoesNotPushWhatSomeoneReads`. The second correction did not work. The other jobs passed |
| `986f11f4` | 51455648688 | **The same 2 tests failed** in both styles, with the same rule. The other jobs passed |
| `48d150db` | 51456243462 | **1 app test failed** in the plain style: `messagesRightAfterEachOtherAreFollowed`, once, 540 points from the end (SC-135). The other 9 jobs passed. SC-131's tests passed in both styles |
| `80f1a50a` | 51459272772 | **All 10 jobs passed,** as reported by the coordinator |
| `e8b44c0a` | 51462514991 | **App tests failed** in both styles: `aSlowScrollUpIsNotTakenBack` (SC-136). In the shipped style also `aRoomOpensAtTheRequestAskedFor`, once, not explained. The other jobs passed |
| `e180b3fe` | 51465785720 | **1 app test failed in each style.** Plain: `messagesRightAfterEachOtherAreFollowed`, 510 points from the end (SC-135). Shipped: `whatArrivesDoesNotMoveSomeoneReadingBack`, 31 points from the end, limit 24, cause not proven. The other 8 jobs passed |
| `56372a6c` | 51470115919 | All 10 jobs passed. In a second attempt only the plain app-test job ran again, and it passed. The shipped-style result was carried over, so that style passed once |
| `cad1c172` | 51475713016 | **1 app test failed** in both styles: `messagesRightAfterEachOtherAreFollowed`, 541 and 390 points from the end (SC-137). The scrolling code is that of `56372a6c`. The other 8 jobs passed |
| **`7ad464d2`** | 51479829152 | **All 10 jobs passed in both attempts,** and all really ran twice. App tests: 266 listed in each of four jobs. Engine tests: 684 listed both times. `messagesRightAfterEachOtherAreFollowed` passed 20 times out of 20 |
| `bb0e7d7a` | 51489256435 | All 10 jobs passed, as reported by the coordinator. Only the checks and one README sentence had changed |
| `9568e8fb` | 51491961467 | **1 app test failed** in the shipped style: `anOlderScrollToTheEndDoesNotStopFollowing`, the case 0 (SC-139). The other 9 jobs passed |
| **`fc80c2c8`**, 3.0.2 | 51495175044 | All 10 jobs passed, once, as reported by the coordinator. Only that test had changed |
| `fc80c2c8` on `main` | 51498691735 | Passed: the six jobs that run there passed, with both macOS 15 app-test jobs, and three packaging jobs were skipped |

**A run without a summary.** From `a8df5cf1` the two app-test jobs fail if the test program ends without its summary. The engine tests, the queue benchmark and the long export do so only from `bb0e7d7a`. The engine logs of `7ad464d2` have their summaries.

**The app tests at `c27ac60d`.** Before it stood still, the shipped-style job showed that `avatarsAndLogosDoNotContainEachOther` passed on macOS 15.8.3. Then all four cases of `quickClicksAnswerOneRequest` failed, because no simulated click answered a request. `aDoubleClickInTheReviewSheetDoesNotReachTheCardBehindIt` never ended. The log of the other app-test job had no test output.

The likely cause is the tests' simulated click, not the app. A control can wait for the end of a click in an event loop of its own. The simulated click told such a control in the main window that the button came up outside it, and told one in a sheet nothing. SwiftUI's own buttons on macOS 27 do not wait that way, so nothing failed here. `ClickHarnessTests` has a button that always waits. On macOS 27 it failed in both kinds of window with the old click and passes with the corrected one. With the corrected click, `quickClicksAnswerOneRequest` no longer failed on GitHub.

**The six at `162bf444`.** `aGrowingReplyIsFollowedOnlyFromTheEnd` and `codeWordsReadOnTheirBlock` showed faults of the app on macOS 15. `findReadsTheMessagesOncePerChange`, `iconMenusSayWhatTheyAreFor`, `localAgentsWaitForAModelAndGrokAsksToSignIn` and `oneMoreWordInALongCodeBlockCostsLess` depended on the Mac, by the commit message of `1e65397a`. The slow code blocks behind the last one are SC-129.

The baseline `92eb5ffc` had passed on a macOS 15 runner on 22 December, with the loop already present. The Chief's explanation is that this run drew the pictures one at a time and skipped the picture suite. A passing job proves only what its tests draw.

## Intermittent failures

| Test or fault | Seen | Outcome |
|---|---|---|
| `approveAndStopAtTheSameMomentNeverWritesAfterStop` | Once in a complete run at `f765bb91`. Under load, 75 of 83 runs were flagged | A test fault, and a real gap beside it. Both were corrected in `314ca9bf`. After that, 300 runs under load had no failure |
| A room with one request opens blank (SC-077) | Now and then at 760 by 560 | Corrected in `ac332c9f`. 36 combinations drew |
| `oneMoreWordInALongReplyIsCheap` (SC-050) | Once, in UX's run in the shipped style on a busy Mac | It measures time. Alone it passed three times out of three |
| `findReadsTheMessagesOncePerChange`, `attachedFilesStayWithTheDraftAndMissingOnesAreMarked`, `thePaletteSpeaksResultsAndMoves` | With the load above 100, also on the starting code | They use fixed waits, so they can fail again on a very busy Mac. They passed at ordinary load |
| `quickClicksAnswerOneRequest`, `aQuickDoublePressAnswersOneRequest` | Once each on this Mac, at `1e65397a` and `d940f244` | On a busy Mac the presses came more than 0.75 s apart, so the app rightly took them as separate. The tests now have their own time (`ac091a35`, `33c7123d`). With the app's guard taken out they fail. QA read this and calls them test faults |
| `aRoomOpenedAtAnOlderMessageStaysThere` | Once in an app run before `5deeb98b`, and in 25 of 60 repeated runs by the coordinator's count | A fault of the app (SC-126). Corrected. QA saw 40 repeated runs that passed |
| `messagesRightAfterEachOtherAreFollowed` | On GitHub at `48d150db`, `e180b3fe` and `cad1c172` | Two faults of the app (SC-135, SC-137). Corrected. It passed 20 times out of 20 at `7ad464d2` |
| `aRoomOpensAtTheRequestAskedFor`, on the way used before macOS 27 | Once on GitHub, at `e8b44c0a`: the card was 311 points from the top, and the limit is 120 | **Not explained.** It passed in the plain job of the same run, in 14 other logs by the coordinator's count, and in every later log that was read |
| `whatArrivesDoesNotMoveSomeoneReadingBack` | Once on GitHub, at `e180b3fe`, 31 points from the end with a limit of 24 | **Not proven.** By QA's record a try that lands short is possible. It passed in every later log that was read |
| The app-test program ended early, without a failure (SC-138) | Twice on this Mac: `final24`, plain, during `aChangedFileAsksAndReturnLeavesItWaiting`; `final28`, shipped style, during `mainInterfacesInLightAndDark` | **Not explained.** It did not come back in 20 repeats in the shipped style, nor in `final29`, `final30` and `final31`. The record of who ends the program exists for that style only |
| `anOlderScrollToTheEndDoesNotStopFollowing`, the case 0 (SC-139) | Once on GitHub, at `9568e8fb`, shipped style | The Chief: a fault of the test, P4. The exact cause is not proven, and another reviewer should read the log. It passed at `fc80c2c8`, after the test was changed |

The interface engineer also cites a failure of the first test on `review/sc-core`, in `fix-sc-core-37976`. That log ends four minutes before the SC-002 correction was committed, and five other tests of that correction fail in it. It looks like the planned run on the old code, so it should not be counted as a second intermittent failure.

`15-CORRECTION-LOG.md` has the full account, and a list of faults that the corrections caused and then removed.

## Existing tests that were changed

| Test file | Change | Reason |
|---|---|---|
| AgentDirectoryTests | `recommendedModelFitsTheBudget` was replaced by `recommendedModelFitsTheMac` | The old test required a model to be offered even when it does not fit. That was the defect (SC-009) |
| GrokBotTests | Two checks required the room title. They now require that it is absent | SC-067 |
| OpenInterpreterTests | Compares the 300 characters that are logged, with a short and a long folder | SC-060 |
| SnapshotTests | Runs only in a runner stamped like the app. Eleven more screens | SC-045, SC-061 |
| HistoryTests, CrucibleR2AppTests, SessionPermissionTests | One line each, to match a changed function | SC-069, SC-041, SC-079 |
| CrucibleR21Tests | One check added | SC-080 |
| OnboardingTests | The stand-in agent was extended | Setup and agent corrections |
| InterfaceRoomTests | The limit for one more word in a long reply became a share of the time for the whole reply, and later got a fixed limit of 20 ms on macOS 27 again | It failed on GitHub's slower Mac. QA found the first change too loose (SC-124) |
| InterfaceRoomTests | The place kept after scrolling up may start elsewhere. The limit of 2 points is the same | It depended on when SwiftUI does its work |
| InterfaceRoomTests | `aSlowScrollUpIsNotTakenBack` also runs with the system's notice sent late | macOS 15 sends it that way (SC-136) |
| InterfaceRoomTests | `anOlderScrollToTheEndDoesNotStopFollowing` waits up to 0.5 s more for the page to reach the end | It failed on GitHub (SC-139) |
| SetupScreensTests | One check names 3.0.2 | The version changed |
| ApprovalKeyTests, InterfaceDetailTests, InkTests, InterfaceHarness | Quick presses have their own time, a menu may be another kind of control, code has its own ink, and the simulated click waits | See "Runs on GitHub" |

`approveAndStopAtTheSameMomentNeverWritesAfterStop` was new in SC-002. SC-079 changed its check from "any earlier Stop" to "a Stop in the same turn".

## Where the evidence is weaker

- **No failing result on the old code is recorded:** SC-031, SC-045, SC-046, SC-049, SC-051, SC-052, SC-061, SC-062, SC-064, SC-065, SC-074.
- **Only part was shown failing, or it was shown another way:** SC-010, SC-017, SC-018, SC-020, SC-027, SC-028, SC-030, SC-032, SC-037, SC-040, SC-066, SC-075, SC-077, SC-079, SC-080.
- **Parts with no test:** SC-065; the unreadable waiting task and the sidebar's deletion check in SC-075.

## Behavior that changed on purpose

A reviewer should check that these do not surprise people.

- Deny is Command-D, not Command-Delete. Command-Z no longer undoes a conflict decision.
- After an answer or a change in the list of requests, clicks on approval buttons wait 750 ms, or longer if the Mac's double-click time is longer.
- A key on a request that is out of view shows it first. A second press answers.
- OpenClaw can no longer read outside the project, which includes its own skill files.
- Grok Bot refuses a message over 20,000 characters.
- A retry asks again for commands, and for edits it can't confirm.
- Approving an edit whose file has changed asks first (SC-080).
- A second copy of the app does not open a library that is already open.
- A change with an odd file name, or with field names the agent's tool doesn't use, can only be denied or is declined without a card.
- A change can also only be denied when a path is too long to show, or when ShadowCode's own notes about its files don't fit on the card. A command that names two different folders can only be denied.
- One card shows at most 8 MB of existing files. Past that, it says why a file isn't shown.
- A request that is neither a command nor a change lists what the agent sent, and can only be denied if that doesn't fit. The gaps that are known are in `19-REMAINING-IMPROVEMENTS.md`.
- goose and Open Interpreter get settings meant to stop their own web requests from leaving this Mac, now also over plain http. A command that the person approves can still use the web.
- Code is one colour while it is being written.
- Agents have to be signed in again inside a test build.
- Release builds always start clean and take several minutes longer.
- A new message or request no longer moves the page for someone who is reading back.
- Jumps to a message or a request are not animated.
- Before macOS 27, a finished code block over 8 KB has no colours.
- Only the first waiting request's buttons name the keys.
- A room asked for something that isn't in the conversation shown there says so.

## The first start of the published 3.0.2

Done by the coordinator on 23 December 2026, after the publication and with the owner's agreement: one start, on the owner's Mac with macOS 27.3. The ZIP came from the public release page. The Chief read the record, compared the checksums and opened copies of the library from before and after. She did not see the app run. The evidence is in the coordinator's evidence folder outside the repository.

| Checked | Result |
|---|---|
| Package | The checksum is the published one, and the signature is valid |
| Start | It ran for about two minutes. The start, Agents, Models, Activity and Settings pages were looked at |
| Version | Settings shows 3.0.2 (build 1214) |
| Library | It was empty. The app wrote its own copy in format 7 first, then moved the library from format 7 to 8. Both are intact, with the same numbers of rows, apart from one new settings row |
| Quit | Through the menu. No process was left, and no crash report was found |

The owner's library was put back afterwards, and the installed 3.0.1 was not touched.

**Not covered:**

- What a person meets after a download with a browser. The ZIP had no download mark, so the "Open Anyway" step was not seen. The system's own check, `spctl`, rejects the app, as expected for one that is not notarized.
- A clean account or a second Mac.
- A library with content. No agent was started, no model was downloaded and no message was sent.
- A second start.
- Older versions with a library in format 8. What is said about them comes from reading the source (SC-140). That includes 3.0.1's button **Move Damaged Database Aside…** (SC-141): nobody ran it.

**Two corrections to the coordinator's first record.** It said that the 3.0.1 installed on the owner's Mac would refuse format 8, and that the release page said nothing about going back. The Chief corrected both. The installed 3.0.1 is build 985, not the public build 885. Its source already has format 8, so by reading it would open the library. The release page has warned about going back since the publication.

**After the publication** only documents changed, in `4e654060` and `9e597594` (SC-140). `HelpDocumentsTests`, 10 tests, passed at both commits on this Mac. No complete check was run for them.

## Not tested

- GitHub's Mac is a virtual one. Nobody tried macOS 26, a real Mac with macOS 15, or a real trackpad or VoiceOver there.
- The released 3.0.0 and 3.0.1 on macOS 15. They contain SC-117.
- The published 3.0.2 beyond one start with an empty library. See the section above.
- VoiceOver's output for agents' pictures after `dada19b4`. By reading, it is unchanged.
- Real agents, real VoiceOver, a real sleep, a truly full disk, a network drive and a real model download.
- goose and Open Interpreter with their new web settings. Both reach their local model over plain http and depend on the exception for this Mac. The Chief wants one reply from each before the owner relies on it, and before a release.
- Two packaged copies of the app side by side. The lock was tested with two processes that use the real engine.
- The complete Rust test suite. Five of its files were run in isolation for SC-095.
- A notarized build. The packaged test app was built, checked and started at `7ad464d2`, and the room probe passed. A release needs the real signature, Apple's approval and a checked first start.

## 26 December 2026 UTC · Selected local results through 03:38 UTC

The source window runs from `ccebf5fe` through `194ddf2e`. Each tag identifies `evidence/sc/runs/<tag>/` in the separate campaign package. Read `plan.json` for the starting commit and local changes, `result.json` for completion and `stdout.log` for failures. Selections overlap. A run with edits belongs to those inputs, even when a later commit contains the correction.

| Scope | Receipts and limits |
| --- | --- |
| Intake | `b0-discover` listed 710 Kit and 275 App methods. `b0-core` recorded 679 passes and 31 skips. `b0-history-events` exercised the long export. `ui-types1`, `ui-build1` and `ui-test1` completed, including 870 web tests. The two full App styles are pending. |
| SC-138 | `rcpt2-test_supervisor` passed 21 controls including early zero exit, nonzero exit, signal, timeout and truncation. `guard1-shipped` covered three methods. `b0-exit-parallel1` had 46 passes and two skips. No complete serial and parallel reproduction exists. |
| Bridge | `bridge-recheck-red1` failed 5 of 20. `bridge-recheck-green1` passed 51 with the revised grant and pagination checks. Synthetic connections only. |
| Recovery | `recover2-red1` failed 8 of 9. `recover2-broad1` passed 45. Further cases failed in `ownership-red1`, `journal-red2` and `journal-red3`. On edits based on `43f856fe`, `journals-green1` passed 58. `journals-green2` passed 75 including the two-commit restart and 30-second Undo boundary, with one long-export skip. `194ddf2e` excludes the unresolved model replacement fixture. |
| Interaction and privacy | `journeys-red1` failed 9 of 11. `journeys-green1` still failed a clipped approval case. `journeys-green2` passed 19 and `setup3-green1` passed 25 including Back, deselection and clipped quoted values. Keyboard events were synthetic. |
| Rust | `rust3-fmt`, `rust3-clippy` and `rust4-build` succeeded on earlier inputs. `rust4-investigate` at `b8ea00d7` reported five failures across four targets plus a separate nested-output parsing issue. Two focused timing checks in `prepare-trace1` cannot clear those failures. |

SC-048 uses ten fills of 230 sends with 10,000 earlier messages and a pending approval. The timer starts immediately before enqueue and stops on main-actor return. The historical misses were 56.834708, 54.219458, 51.771375, 52.355084 and 53.733917 ms. The original individual fast samples are unavailable. See `registers/history/INCIDENTS.md` and `evidence/sc/room/board25/original.json` in the campaign package. No new qualifying trial is recorded.

### Mac build 1275 · precommit evidence

On 26 December UTC, `publication7-red2` and `recovery8-red` exposed model replacement, countdown and recovery failures. After corrections, `publication8-green` passed all 53 selected Swift functions with no skips on the working sources committed through `eba765a0`. This was a focused run. The earlier Rust attachment and diagnostic controls passed, but the interrupted integration run supplied no final result. The campaign ledger records checks on the committed tree separately.

Build 1273 passed 17 named and 53 focused Swift functions in separate groups. Rust formatting, desktop build, Clippy, the attachment checks, worktree cases and integration suites passed with three opt-ins ignored across the worktree and integration groups. Those results apply to that revision only.

Independent follow-up exposed two gaps in the earlier checks. In `ownership9-red`, an edited download with its old modification date could be deleted or replaced after relaunch. A damaged salt word in a database log could hide Undo. The ordinary download update control passed. Build 1275 includes tests for both failure paths and the corresponding changes. Final results are recorded separately from this commit.

Build 1274 passed the four newly reproduced variants and the existing controls. A further test on those sources, `reset10-red`, found that clearing both salt words together could still expose a stale deletion. The separate SQLite RESTART control completed without an issue. Build 1275 checks the entire salt independently of the commit marker.

### 26 December · Local build 1278 · precommit evidence

On build 1275 the Kit run recorded 751 passes, 31 skips and one reopening conflict. Both late-write and approval-reopen controls failed before the first correction. The first patch passed 56 focused tests. Further review reproduced a retained log and repeated profile cleanup. A subsequent test macro failed compilation. The next two focused runs passed 24/27 and 25/27. Closing a WAL-format file without its log broke read-only access. Switching format through SQLite restored those reads while allowing pinned snapshots to finish.

The last focused run passed 27 of 28 functions, including all eleven two-copy cases. It failed the idle checkpoint drain assertion with 1,146 pages outstanding. A separate isolated execution passed in 8.504 seconds overall. No deadline changed. Record both outcomes. The last product patch digest was b66805f559ac835cc5ec96913c8034e87b4cfcaa2b7522d3141201164b080ea1 before documentation. No full-pass or score credit.

For SC-138, 32 verifier tests passed. Both verifiers correctly rejected 12 malformed controls and accepted three valid samples. If both records omit the same argument consistently, the Swift discovery record alone cannot identify the omission.

### 26 December · Local build 1279 · precommit evidence

On 1fc81f6e, sc4local-parallel passed 46 with two skips. sc4local-core ran 791 methods with 755 passed, 31 skipped and five failed. The independent completion verifier rejected it. The restart tests and the conflict journal hit integrity refusals, the approval deadline expired early and the writer test made only 16 attempts. No loss was reported.

Before the lifecycle correction, k5start-red passed nine and failed four of 13 methods. Both stop modes left a starting helper alive. A stale release, an uncached session and both wizard operations failed their checks. The child-exit tests passed, including no automatic replay and exactly one successful explicit retry.

After correction, k5start-fix passed 57 of 57 across 11 suites, with zero skips. The log drained from 1,146 pages to zero in 0.600 seconds after snapshot release. There were 102 attempts during the initial 1.5 seconds, 103 overall, ten saves and 20 reported files retained. The selected run used an incremental build on external storage. No new clean streak, customer workflow score, endurance or hosted credit. Production remains paused.

### 26 December · Local build 1280 · precommit evidence

On the 1279 continuation, k6profile-red passed only the pinned-reader reopen. Six checks failed across shared profiles, bot transport and wizard cancellation. The first attempted correction failed compilation because it looked up the owner on an unwrapped session. With the cached record preserved, k6profile-red2 passed the original seven controls and exposed three additional failures in deferred cleanup, deletion and saved connection state.

After correction, k6profile-fix2 passed 176 with no failures and one opt-in export skip. k6overlap-red then reproduced quit overtaking deletion during a suspended close. With the final guard in place, k6overlap-fix passed 50 of 50, including two nonvisual wizard checks. All fixtures used test profiles, local helpers or synthetic transports. The selected runs overlap and use a shared incremental compiler cache. They earn no full-run or endurance credit.

### 26 December · Local build 1281 · precommit evidence

Build 1280 passed 15 record tests, 43 script tests and a 1,768-file scan. The separate export check preserved all 100,001 rows. The parallel attempt was deliberately stopped at 175.49 seconds after tracing the blocked launch to SessionPermissionTests. No completed run summary was captured and the supervisor rejected the attempt. The corrected k7permission group passed 17 with the long-lived coordinator endurance opt-in skipped. The delayed opening test passed in 0.703 seconds. No complete pass credit.

### 26 December · Local build 1282 · precommit evidence

The four-byte line control received both five-byte records. The removal control lost its agent and failed the second turn. Discovery delayed quit by 20.085 seconds and launched two helpers. The silent handshake control already passed for a room and an unsaved probe. The new checks use disposable profiles and local stand-ins.

Both validators accepted 20 malformed approval matrices before correction. Each now rejects all 20 and accepts four valid orderings across the two methods. The product verifier passed 18 unit tests. No visible window, provider session or endurance result is inferred.

All ten focused Swift methods passed on the corrected working tree with no skips. The discovery test finished in 1.713 seconds including setup and reopening. Only one version helper started. Both keep and delete choices worked on idle profiles. The byte test also exercised an exact-limit emoji, an oversized UTF-8 line and an oversized unfinished line.

### 26 December · Mac build 1283

Cancelling program discovery from the caller stopped one synthetic helper, preserved the connection and kept the library open. Two room changes opened an extra session without a prompt. A program switch and a revoked global grant allowed a scripted prompt. After validation changes 72 focused methods passed and two opt-ins skipped. Two more controls reproduced incorrect status after replacement during a launch or check.

After protecting connection records, 101 methods passed across seven suites with only the export and endurance opt-ins skipped. The unchanged program recovered after launch, the replacement kept its own status, and changing instructions left the pending request intact. The tests use isolated scripted adapters. No live account, production action, new score or qualification credit.

### 26 December · Mac build 1284

Local development checks against the changes above 1283. Discovery listed 818 Kit and 288 app methods. Before correction, observing room activity reported an unnecessary change. Six simulated clicks held onto their handlers. The scripted stop and concurrent retry case already passed for both a pending file edit and a live reply, including prompt order, one dispatch per accepted retry and no edit on cancellation.

After correction the focused plain run passed eight methods and skipped the opt-in warning pictures. The stamped run with pictures enabled passed eleven of eleven. Both exercised all twelve changed and unchanged approval routes. The two runs respectively returned from 34 and 38 synthetic clicks. The stamped run produced 108 PNG files, including all four changed-file warnings. An earlier interrupted run lacked a supervisor exit receipt and receives no credit. Both complete runs exited on a worker. The trace was enabled for diagnosis.

Before the activity change, a 16-condition diagnostic over small and large rooms, immediate and settled views, active and idle streams, tracing on and off, recorded nine sends over 50 ms out of 7,360. All 32 reopens passed. After the change a separate immediate, large, traced diagnostic over six fills recorded 1,380 sends. Median 0.074250 ms, p95 0.179833 ms, p99 20.622292 ms. Both misses occurred at send 40, taking 52.165250 and 50.013833 ms. Each spent less than 0.3 ms inside the coordinator. All six reopens passed. The different workloads cannot establish a speedup. Neither result qualifies the candidate.

### 26 December 2026 · ShadowCode 3.0.2 build 1285

The archived ccebf5fe checkpoint had 1,743 source files and 985 test methods. The ordinary app set passed 269 and skipped six. The shipped control style passed 273 and skipped two. The 151 pictures and tests belong to the historical comparison.

For this local series the first window run failed three methods. The fairness check failed seven of fourteen. An independent challenge failed both new Kit checks, including 647 losses during model progress. Four of five app checks failed, including stale Pause and wrong foreground and background plans. Thirteen Kit checks passed after correction. A later focused selection passed 14 Kit and 11 app checks. Final test harness work came after those checks.

SC-138. The new offscreen native click and nested event loop comparisons each ended on the main thread with status zero after only one of four methods. The outer loop stopped 525 and 581 ms after the last recorded window close. Both incomplete runs were rejected. Direct command dispatch and the final SwiftUI control each completed four methods and eight cases on a worker. The latter covers pointer, keyboard and accessibility paths. The caller in the two historical incidents remains unknown.

SwiftUI re-enabled a manually disabled fixture. The initial disabled-delivery diagnosis is withdrawn. Checking the role on its owner broke alert commands and passed only three of seven methods. Separate controls exposed the actual failure. An enabled native command ran once and returned false. The disabled command stayed at zero. The same two-method comparison passed after checking the exposed element.

The shipped-style run then passed 66 of 67 methods. Expires changed and saved the expected date despite the accessibility return. The focused switch and command selection passed three of three. With the same 67 methods and arguments, the repeat passed all 67 with no skips and completed on a worker. The 130 main and 20 setup captures have verified file digests. Discovery found 831 Kit and 298 app methods. All 50 script tests passed. These focused results cover engineering changes. A frozen full run, endurance, timing and independent scoring are still outstanding.

Eight separate ordinary-style workers completed the identical five-job method against prebuilt tests and isolated profiles. Both executable sets, unchanged fixture and corresponding source identities were checked before and after. See Product Excellence for the relaunch comparison.

### 26 December 2026 · ShadowCode 3.0.2 build 1286

After one compiler rejection of a private fixture type the first new selection ran 12 methods and failed ten. Withdrawal while reading and cancellation before publication already passed. The correction passed a 28-method selection and then 55 in the expanded ordinary style.

The second challenge exposed three failing methods out of five. Both the original three-announcement priority control and actual project memory refresh passed. After the corrections, all 36 selected tests passed, including both variants of the completed older task. In the shipped control style all 33 selected methods passed with 39 parameter cases and no skips. Both sets were drawn from the same 1,142 methods, with 835 Kit and 307 app. The new pointer cases used independent agent IDs named Ada and verified both proposed edits against the bytes of a single file. Recorded bytes, banner text, activity and the synthetic announcement matched the chosen proposal.

The 44 image files passed structural and digest checks. The inspected dark compact and light default states showed the kept edit and an Undo action. Measure the smaller text in the resolved inspector next. These tests are focused checks. The two earlier selections cover different source revisions. None is a full candidate pass.

### 26 December 2026 · ShadowCode 3.0.2 build 1287

The four-method challenge on the prior implementation failed two methods with three issues. The two resumed cases restored the wrong history. Standard light contributor text missed the contrast floor. Plans delivered during a read and before a deferred room load remained correct.

After removing the temporary startup trace, discovery found 1,144 methods. The focused ordinary run passed 43 of 44 methods with 16 parameter cases. The SDK 15 control style passed 8 methods with 10 parameter cases and produced 36 PNGs. The stamped selection had no skips. The ordinary run skipped the opt-in coordinator lifetime method. The first supplemental selection used an end anchor that matched no tests in Swift. The supervisor rejected its zero exit. A separate 60-second run selected the method by its name, verified the one expected identity and passed with 723 rooms, 2,169 turns and 181 successful undos. Both interface selections exercised the update and clear after reversed dispatch order. Both captions cleared 4.5 to 1 in standard and increased contrast in light and dark modes.

For SC26-73 the native comparison's first attempt stopped at a sidecar check. The corrected fixture requested nonpersistent WAL on both writers and checked the standalone main file after each close. All 12 profiles passed the read, write rejection, marker and integrity controls. Median first write was 123.379 ms with the current policy and 138.313 ms with the alternate close. Preserve the unfavorable first attempt. This comparison gives no full regression, endurance or acceptance credit.

### 26 December 2026 · ShadowCode 3.0.2 build 1288

On the previous code the five-method challenge produced six history failures and four contrast failures across two methods. Three control methods passed. Both update and clear were tested with 199 intervening submissions in this room or elsewhere, leaving exactly one of the original pair on a 200-task page.

Discovery found 1,145 methods. The focused ordinary selection passed 53 with 64 parameter cases. The SDK 15 selection passed 9 with 14 parameter cases and saved 36 PNGs. Neither selection had skips. The two captions and four headings cleared 4.5 to 1 in light and dark, with and without increased contrast, in both styles. These are development receipts, separate from full clean regression, endurance and qualification.

On the preceding 1287 Release diagnostic, all 1,380 sends were accepted in order, with no duplicates and six successful reopens. Median, p95, p99 and maximum were 0.077, 0.192, 13.149 and 76.365 ms. Four sends exceeded 50 ms. The trace and the trial size both differ from the final required workload.

### 26 December 2026 · ShadowCode 3.0.2 build 1289

Discovery found 1,146 methods. Across the inspector change, the standard controls passed 18 focused methods with 31 parameter cases. The SDK 15 style passed 19 with 31 parameter cases, including 36 room and navigation images, four compact inspector images, four sidebar images and two window sizes. Neither selection skipped a test. The new challenge starts open and closed, switches rooms with the inspector hidden, delivers a plan, tests presentation mode and checks for stale information after returning.

Six instrumented fills per variant held 10,000 prior messages and 230 immediate sends per fill. The closed inspector change had one late call at 51.620 ms. Removing the explicit message ID saved no measurable first-draw CPU. The rejected shared editor timed out and its repeat recorded late calls at 50.907, 52.633 and 57.337 ms. Each completed set of six fills reopened six times. An incomplete checkpoint span prevents a full timing analysis of the editor repeat. No experiment qualifies the final workload.

### 26 December 2026 · ShadowCode 3.0.2 build 1290

A Swift 6 fixture compiled the actual probe file in isolation. Its synchronized background worker exercised both boundaries, a complete interior checkpoint, an unsuccessful checkpoint and an invalid second finish. Nine span checks and all 23 room verification tests passed, including rejection of the original unfinished span. The release configuration of the private app built and verified with the diagnostic flag. The standard distribution excludes this code.

With recording off, 1,380 immediate sends across six new large rooms and six verified reopens returned a median of 0.074 ms, p95 of 0.190 ms, p99 of 26.337 ms and maximum of 70.489 ms. There were two late calls at 52.220 and 70.489 ms. In both, application return to the main actor took over 50 ms. Recording on for a further 460 sends and two reopens gave a 43.640 ms maximum with both boundary snapshots present in each trace. All eight fills delivered in order. Different loads and sample sizes preclude attributing the difference to tracing. Neither workload earns qualification credit.

### 26 December 2026 · ShadowCode 3.0.2 build 1291

The application change alone completed 1,380 immediate sends without tracing and another 1,380 with tracing. All 12 rooms reopened in order. For the untraced calls the median, p95, p99 and maximum were 0.074, 0.172, 24.154 and 46.275 ms. With recording enabled these were 0.077, 0.190, 25.417 and 48.670 ms. Median observer CPU on busy first draws was 26.107 ms across two controls and 25.679 ms across six changed fills. Median time from selection to the end of that observer was 96.869 and 98.973 ms. These diagnostics do not establish the final 2,300-send result.

Adding the control challenges brought discovery to 1,148 methods. The standard controls passed 20 methods with 33 parameter cases, and the SDK 15 style passed 21 methods with 33 parameter cases, including the extra picture fixture. There were no skips. The stamped selection produced all 42 expected images. A visual check of the compact light approval capture showed two task rows with separate Stop buttons and an unobstructed message field. Full clean passes, endurance, hosted evidence and reviewer votes remain outstanding.

### 26 December 2026 · ShadowCode 3.0.2 build 1292

An independent source review checked the Unix socket path length and directory checks, and verified the available Darwin APIs in the dependency pinned by the lockfile. A further test now checks a missing or mismatched compile-time root when the test environment requests one. All four changed sources passed Rust 1.95 formatting both on isolated copies and after applying the same bytes in the review checkout. The offline build, compiler warnings, process tests and full regression catalog require a clean local commit for their isolated source snapshot. Their results remain pending at this checkpoint. No live service, ordinary desktop profile or paid model was used.

### 27 December 2026 · ShadowCode 3.0.2 build 1293

Build 1292 serial diagnostic, 45 completed groups, 1,111 matched successes, one failed, 15 ignored and 404 unmatched of 1,531 planned identities. No streak credit. Rechecking the original binaries on the external SSD gave 6/6 configuration and 17/17 recovery passes. Configuration took 4.58 s and recovery 59.75 s inside the test harness.

Working revision for build 1293, strict C compilation, absent proxy and occupied port refusal checks passed. Both returned 125 without starting the command. Rust formatting and Swift parsing passed. No Rust or Swift behavioral coverage is inferred. Require both queue presentations, full engine recovery, both inventories, complete clean regressions, continuous endurance and fresh independent reviews. See [the project learning history](../.ai-learning/BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1294

The 1293 shipped-style run recorded 309 passes, two benchmark skips and two failures in 313 methods. The two failures were the room burst and long-reply timing. Earlier 1294 trials also retained failures, including an unsuccessful checkpoint deferral experiment that was removed.

The final 1294 working Swift inventory contained 840 library and 318 app methods. The selected groups passed 93 executions covering 74 distinct methods. The seven launch and library methods included quit during a pending listener bind. All three lifetime paths released their stores with the file descriptor count returning to 10. Four long-reply medians were 18.206, 16.423, 17.237, 17.258 ms. The original comparison against one eighth of a full render and the 20 ms threshold both applied. No idle CPU cost was deducted.

Seven final Rust data tests and 20 selected recovery integration cases passed, including directory sync failures and preservation of an omitted original. The command-line recovery case requires a matching desktop build. The full workspace run remains pending. These diagnostics carry zero certification credit. See [Bookmark](../.ai-learning/BOOKMARK.md) for the retained mistakes and the next checks.

### 27 December 2026 · ShadowCode 3.0.2 build 1295

Build 1294 passed 316 app methods with no failures. The two skipped comparison benchmarks passed in Release. All 318 identities were reconciled. The original room case observed both lists in about 53 ms. Long-reply updates met both timing limits. The supervisor matched 139 app pictures and 20 setup pictures to their recorded digests. These results remain attached to that build.

Working build 1295 discovered 1,160 Swift methods. The launch and lifetime group passed 10 methods, gateway and scheduler checks passed 23, and setup and credential checks passed 23. Rust data tests passed eight unit and 20 selected integration methods. The command-line recovery method needs a matching desktop binary. No streak, endurance or review credit. See [Bookmark](../.ai-learning/BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1296

On build 1295, the full 318-method app check had 315 passes, one failure and two skips. Both skipped benchmarks passed separately in Release. The full check failed the 20 ms limit with a 21.322 ms median and a 36.279 ms maximum. Whole-reply time was 216.793 ms.

On the 1296 working sources, discovery found 842 kit and 320 app methods. The last 45 focused executions covered 24 distinct methods. All passed. Seven long-reply medians ranged from 12.279 to 19.243 ms. The largest individual sample was 34.101 ms. No idle subtraction. Thresholds and timer boundaries stayed unchanged. The two added methods compare 196 input pairs, large unfinished and completed Unicode code blocks, and the full ordered accessibility text of a scrolling 313-paragraph reply. These checks provide no certification credit.

### 27 December 2026 · ShadowCode 3.0.2 build 1297

On 1296 the Debug and both Release listings matched at 1,162 Swift methods. The full customer-style app run passed 318 with two skips. Both benchmarks passed separately in Release. The long-reply median was 15.930 ms. Each original 2,300-send trial had zero misses with maxima of 45.510, 42.592 and 42.532 ms. Broader diagnostics still recorded late sends.

Seed 271003 completed 22 of 39 steps on 1296. Rust ran 95 suites with 1,522 passes and 20 ignored. The matching desktop and command-line recovery test and the separate built-project cleanup passed. The stalled download test failed at step 23. Zero clean passes.

On the working sources, six original repeats failed before body receipt. The revised test passed its direct cargo run and 12 isolated repeats. Separate local copies with body timers changed to 58 and 62 seconds failed at the early and late assertions respectively. The saved-page parser passed in the initial diagnostic. After preparing the offline web interface, formatting, bundle validation and full workspace lint passed on the final patch. These diagnostics have no qualification credit. See [Bookmark](../.ai-learning/BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1298

Build 1297 matched all 1,162 Swift names. The customer-style app run passed 318 methods and skipped two benchmarks that passed separately in Release. The three original 2,300-send trials passed with maxima of 41.446, 46.466 and 42.242 ms. The broader workload still had delays. Seed 271013 stopped after 20 completed steps. The ownership test expected one model request and observed zero.

A separate diagnostic on 1297 ran all 95 Rust suites with 1,522 passes and 20 confirmed ignored tests. Six repeats of the original ownership group passed. An isolated one-second delay before accepting the local model connection reproduced the original failure. The revised method passed with the delay. The six ownership methods passed with and without the delay. Formatting, focused lint, stalled download and saved-page parsing passed. The delay was confined to the diagnostic copy. No clean streak or endurance credit. See [Bookmark](../.ai-learning/BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1299

Build 1298 cleared the Rust workspace in both attempts with 1,522 passes, no failures and 20 ignored. In the first attempt the built UI cleanup exceeded the 30-second inspection limit. In the second, a verified disposable copy on the external SSD allowed the same test to inspect 15,435 entries in 6.156 s. The stalled download and saved-page cases passed. The 870 web UI tests passed. Of 1,162 Swift methods, the core run passed 811 and skipped 31. Plain app passed 314 and skipped six. The SDK 15.0 run passed 317, skipped two and failed one. Both attempts remain failed.

The failure left no messages on return to the first room. In the same 24-method customer-style selection on the same executable, the burst failed on Scratch in 9.868 s including the wait and passed on the external SSD in 0.270 s. Instrumented repetitions passed. A pinned-reader test exposed dependence on the long reader. The first new cross-connection fixture stopped at the library protection check. Opening both stores before the burst exposed a stale pin on the short path and then on return to the regular reader.

Build 1299 listed 1,165 methods. On the final working patch three focused checks passed, then all 62 selected storage and lifecycle checks including those three. Both 24-method room-model selections passed. The 113 executions cover 86 unique methods. The switch-back checks preserved the five-second wait, required the selected room, compared all 514 task IDs and verified every message in order. A 1 MiB reply and a 1,025-row history used the separate reader. These checks carry no full-pass, endurance or board credit.
