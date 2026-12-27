# Build 1299 · Principal Engineer · Initial independent review, 27 December 2026

Alexander Hayes gave **79/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/02/ with SHA-256 `beeda79d30b42befad54a1b803a83be0d613327c238fce9b3f20c42f096057d1`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode 3.0.2 (1299) · Private initial review

**Alexander Hayes · 02 · Principal Engineer · 27 December 2026**

## Executive summary

**BLOCKED · 79/100.** An edit in a long room can silently exclude the only prior instruction from the new branch and a fresh agent’s prompt. The portable retry handler can fail during duration conversion before its wait limit applies. The Mac command palette can open a result for an earlier query. These findings follow from the frozen implementation. I did not launch ShadowCode.

The strongest positive evidence is the exact test binary’s ordered queue and reopen behavior across 80 fills, including forced exits. It does not establish that startup and shutdown release all services within the test deadline. The live core log records a timeout for that path. I found no evidence that the branch issue deletes stored rows or that the timeout establishes a memory leak.

## Candidate and method

| Binding | Verified value |
| --- | --- |
| Branch | `review/board97-sc` |
| Commit | `6f5e79574318a3016e974d0062c5f4f386e1cabd` |
| Test-only ZIP SHA-256 | `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec` |
| Mac executable SHA-256 | `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484` |
| Frozen rubric SHA-256 | `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64` |

I checked Git status and HEAD, the product instructions, role brief, rubric, handoff schema, freeze references, archive bytes, plist and all 38 manifest file hashes in the ZIP. The original and extracted manifests agree. The bundle receipt records an ad hoc signature for `com.shadowfetch.shadowcode.test`. I matched the executable hash and clean compiled revision to each of the 22 room subtrials. I compared 23 selected source files with the current inputs manifest. The captured room environment was arm64 macOS 27.3.1 with 24 GiB of memory. The package targets macOS 15 or later.

I reviewed the candidate diff, Swift persistence and lifecycle code, task queues, observers, search, editing, history, export, the affected tests, Rust model retries, React preview handling and build logs. Source references below are relative to `projects/shadowcode-board97`. In Swift references, Kit means `macos/Sources/ShadowCodeKit`, App means `macos/Sources/ShadowCodeApp`, and test names refer to `macos/Tests`. Run references are under `projects/board97/evidence/sc/runs`. The prefix `001-` denotes `sc_6f5e7957_f433_001-`.

## Five judgments in frozen order

### 1. Correct outputs and typed inputs · 24/30

Domain/Models.swift:423–443 rejects illegal task transitions. Store.swift:1458–1497 rechecks room, membership and branch in the transaction. SQLite.swift:252–273,328–336 preserves explicit lengths. The ordered 100,001-row export and 18,400 ordered probe sends support those specific outputs. The 50,000-row window can silently remove an edited branch’s entire prior context (AH-01). Unknown stored task states can also disappear through compactMap (Store.swift:1252–1254,1393–1395). Recovery from such a row is unverified.

−6 correct outputs. Four for silently missing shared branch history at the row boundary and two for the unverified handling of malformed persisted states where decoders omit or substitute values.

### 2. State and concurrency · 16/20

TurnQueue.swift:1–44 identifies admissions by transition. Store.swift:1083–1123,1347–1395 validates snapshots and falls back. AppTests.swift:425–464 and opt-scq07-sc-shots/stdout.log:55–57 agree on 514 messages and tasks on return. Both queue styles exercise stopping a duplicate prompt. CommandPalette can act on stale results (AH-02). I found declarations but no completed core receipt for the three new cross-reader and boundary checks.

−4 state and concurrency. Two for stale palette selection and two for missing completed evidence on pinned-reader, external-change and writer-boundary cases.

### 3. Bounded failures and cleanup · 15/20

All 80 probe reopen logs report 230 paused, one interrupted, zero pending approvals and zero writes. Named rollback and gateway overflow cases completed. The started-lifetime case timed out before a release observation. Retry delay conversion precedes the limit check (AH-03). Whole-export memory and first-send latency under less favorable conditions remain unbounded by the available measurements.

−5 bounded failures and cleanup. Two for unchecked portable retry conversion, one for inconclusive release of the started coordinator, one for whole-export memory exposure and one for observed first-send outliers.

### 4. Separation and clarity · 13/15

Package.swift:4–34 enforces Swift 6 and warning errors and keeps UI dependencies out of the kit. TurnQueue and CoordinatorUpdates isolate ordering and observer policy. Branch reconstruction and row limits are spread across Store, Models and Coordinator, while command and room search enforce different request ownership rules. Each duplication has a visible consequence in AH-01 or AH-02.

−2 separation and clarity. One for duplicating the branch-window policy across history paths and one for separate, inconsistent publication rules for asynchronous search.

### 5. Reproducible regression protection · 11/15

Four inventories agree on 1,165 identities. I reconciled 318 stamped executions, two skips covered separately in release configuration, and 38 focused executions across 34 identities. Portable receipts show 1,522 Rust successes, 20 ignored in that run, three distinct follow-ups, and 870 UI tests. The open core run contains a timeout. Full ordinary-style Mac coverage, the new adverse cases and the remaining platform-dependent paths lack complete evidence.

−4 regression protection. Two for incomplete full native suite evidence with a recorded timeout, one for missing adversarial boundary tests and one for uncovered portable and real-platform behavior.

The raw sum is 24 + 16 + 15 + 13 + 11 = **79**. The historical role weight has no effect on this result. Deductions reflect my judgment of impact and coverage. I assigned no points for hypothetical fixes, number of features or subjective preferences about file length or presentation.

## Confirmed implementation defects and fresh adverse cases

### AH-01 · P2 medium · Mac branch correctness and agent context

**Locations.** Kit `Coordinator/Coordinator.swift:1176–1189,1260–1268,1945–1954,2103–2107`, `Persistence/Store.swift:968–973,1011–1014,1024–1038,1068–1074,1135–1142` and `Domain/Models.swift:386–405`. The small-room contract is explicit in `ShadowCodeKitTests/ConversationTests.swift:227–254`.

**Steps and expectation.** Use a settled room with 50,000 chronological main-branch messages. Give the first row a short, relevant instruction and the second a user prompt with a different correlation. Edit that second prompt before adding any more rows. The new branch should contain the first row and the edited prompt. A fresh history-enabled session should receive the instruction and none of the superseded tail.

**Actual result by source analysis.** The edit forks after row 1 and adds row 50,001. The newest 50,000 rows across all branches start at row 2. The absent fork ID resolves to −1, the same value used for a branch from the beginning. Filtering removes the entire parent. The new prompt is excluded from its own prior context, leaving an empty history with `shortened == false`. The earlier instruction is absent from the visible conversation and agent context with no shortening notice. This is a projection error. The stored original survives.

**Independent check.** I ran an in-memory Python row-index calculation using the source limit and ordering, with ascending ordinal IDs, the retained suffix, parent cutoff and current-correlation exclusion. With 49,999 original rows the retained range starts at 1, cutoff is 0 and visible IDs are [1, 50000]. With 50,000 originals the range starts at 2, cutoff is −1 and only [50001] remains. This checks the arithmetic independently. I did not execute Swift or the UI.

**Correction and verification.** Resolve the branch ancestry and fork positions in one read snapshot. Page by creation time and row ID within eligible branch ranges before applying the visible-row or prompt limit. Distinguish a missing ancestor from an intentional empty parent. Reuse the same projection for display, Quick Chat and session history. Test both counts, a nonempty parent with tied timestamps, a nested edit and switch-back. Compare the visible IDs and the exact prompt captured by a scripted non-REST adapter. Preserve the original and exclude subsequent sibling text.

### AH-02 · P3 low · Mac command palette state

**Locations.** App `Views/WorkspaceViews.swift:70–78,107–128,133–139,174–185,201–205`, Kit `Coordinator/Coordinator.swift:1283–1300`. Compare App `Model/MessageFinder.swift:24–42` and `ShadowCodeAppTests/InterfaceDetailTests.swift:566–579`.

**Steps and expectation.** Let a search for “Atlas” settle on an Atlas room. Replace it with “Birch” and press Return within the next 150 ms. Only a current result should open. Also consider clearing the search while an old message scan is outstanding.

**Actual result by source analysis.** The nonempty query path resets the highlight while retaining the previous results throughout the debounce. Both queries have at least two characters, so the first room still comes from the earlier result. Return executes that row and dismisses the palette. An old search can also assign its completion after cancellation because the final cancellation check guards only the announcement. The consequence is wrong navigation and potentially confusing spoken feedback. This is a static event sequence. I did not execute a keyboard test.

**Correction and verification.** Bind each result batch to its normalized query and request generation. Exclude stale rows from rendering and submission immediately. Publish a local result only after checking cancellation and generation following the await. Preserve immediate commands. Use a controlled delayed search, replace the query and press Return before completion, then release an older query after clearing or replacing it. Assert the room, active entry and spoken feedback. The recorded palette test waits 0.9 seconds after one query and cannot settle this case.

### AH-03 · P2 medium · Portable retry input and failure handling

**Locations.** `native/core/src/models.rs:659–669` and `native/core/src/retry.rs:13–16,155–166,206–218,280–312`.

**Steps and expectation.** In a unit test, compare a normal wait, a delay over the two-minute policy and a finite numeric delay outside the representable duration range, including the milliseconds path. The caller should receive a bounded refusal for an excessive delay while preserving the provider error.

**Actual result by source analysis.** The non-success response path reads the header before constructing the model failure. The parser filters negative and nonfinite values but performs an unchecked `Duration::from_secs_f64` conversion before `plan` checks the 120-second ceiling. A finite number can exceed the seconds field’s range, causing a panic and interrupting normal error handling. Process-level effects are unverified. This was static range analysis only. No external request or executable test ran.

**Correction and verification.** Check the converted seconds against the policy first and use a fallible duration conversion. Keep “too long” distinct from “header absent” so the planner cannot substitute an ordinary retry. Retain milliseconds precedence. Exercise zero, fractions, the limit, just over it, a finite out-of-range value and nonfinite input. Assert ordinary refusal without panic or excess retries. The existing tests cover an already constructed long duration and ordinary header values separately.

## Independent evidence replay

### AH-04 · First sends under different room conditions

I re-read the duration arrays from each `run.log`, matched them to the corresponding fill and counted observations above 50 ms. I compared per-fill acceptance, return, queue and visibility counts, order, duplicates, errors and reopen lines. I verified the 176 artifact hashes declared by the 22 subtrials. This was an offline replay. No benchmark was launched.

| Room set | Fills | Sends | Over 50 ms | Maximum ms | Reopens |
| --- | ---: | ---: | ---: | ---: | ---: |
| `scq07-q` immediate acceptance | 30 | 6,900 | 0 | 43.013834 | 30 |
| `scq07-m` diagnostic matrix | 32 | 7,360 | 2 | 426.372042 | 32 |
| `scq07-r` diagnostic histories | 18 | 4,140 | 1 | 81.151417 | 18 |

Each fill had 230 ordered sends, no duplicates and no reported cycle errors. The 40 quit and 40 forced-exit verifications each report 230 paused, one interrupted, zero outstanding approvals and zero writes. The probe calls `timedEnqueue` directly behind an approval, so these are coordinator round trips including main-actor return, without human typing or a live provider. See `macos/Sources/ShadowCode/RoomProbe.swift:10–23,161–199,214–228`.

I challenged whether the outliers occurred as the queue grew. All three were send 1 of a fill subsequently ended by force. The 18,320 sends after the first in each fill were within 50 ms. The later termination does not explain an earlier delay. The two warm 10,000-history fills were `scq07-m-lwiu` fill 2 (`run.log:29–35`, 426.372042 ms) and `scq07-m-lwit` fill 2 (`run.log:30–37`, 208.731542 ms). The third was `scq07-r-1000` fill 6 (`run.log:111–117`, 81.151417 ms).

In `scq07-m-lwit/room-bxzi_09h-trace.json`, zero-based events 1222 and 1390 bracket COMMIT on thread 4867. The difference was 208,027,042 ns elapsed and 1,293,834 ns thread CPU. Event 1389 reported 14 WAL pages, below the inline checkpoint threshold of 8,000. See Kit `Persistence/SQLite.swift:95–99,367–376,381–400`. This locates one wait. It cannot establish a device failure, an actor deadlock or the cause of the other two waits. Separately, `opt-scq07-sc-queue/stdout.log:6–8` records a 98.202292 ms maximum for a 500-item benchmark at index 273. I excluded that workload from the room totals.

### Native receipts, state and lifetime

- The debug, release, release relist and current debug inventories contain the same 320 app and 845 kit identities. `opt-scq07-sc-shots/stdout.log:55–57,541–544,826,863,1016` records the 514-row return, single-query palette and Quick Chat checks, and two skips. I matched the two skipped names to `opt-scq07-sc-bench/stdout.log:73,101`. Shipped controls are exercised by the stamped test runner. The release benchmarks ran separately. The 139 general and 20 setup PNG headers agree with the receipt counts. No visual or accessibility approval follows.
- I matched focused method names against the correlation files. There are 38 executions across 34 unique identities, including 18 kit identities. `scq07-queue-select` and `scq07-queue-shipped` exercise the same four methods. `scq07-named/stdout.log:8–37,63–64` records rejected replies, stalled cursors, partial rollback, failed format change, preserved undo and draft, and recovery from an unreadable copy.
- `opt-scq07-sc-export/stdout.log:5–8` covers the all-branch export path. `ShadowCodeKitTests/RoomLifecycleTests.swift:300–328` verifies every row in the 100,001-entry JSON export with tied timestamps. That path uses a dedicated reader and bypasses the display limit. It does not exercise AH-01.
- `opt-scq07-sc-stress/stdout.log:6–14,77–82` records 272 served across three short rounds, overflow recovery, 565 rooms, 1,695 turns and 142 undos, then 150 mixed requests with 39 cancellations and zero active, waiting or open at the end. This is short-run cleanup evidence.
- **Open core run.** The debug plan uses serial execution and excludes app tests. In `001-core/stdout.log:594–607`, line 603 records a 60-second limit exceeded for `closedCoordinatorsReleaseTheirStores(path: .started)`. Lines 601 and 605 show zero retained stores and unchanged 16 descriptors only for initialized and observed paths. The method reports one issue at 179.612 seconds. I froze the SHA-256 of the first 607 lines including line endings as `49a90af7bc9f75b44c8116c2ec276c66551ecc5e5b5a470a822933e2038243a0` here because the full log may grow. I inspected the growing log at 16:26 UTC on 27 December. The stable plan is included in the evidence list. No final receipt was present at inspection. I count no individual successes from this open run.
- `ShadowCodeKitTests/CoordinatorLifetimeTests.swift:69–114` uses weak probes for four objects, opens 16 sessions per path and polls for release for up to three seconds within the deadline. Kit `Coordinator/Coordinator.swift:178–233,242–317` starts observers, drains pending startup, stops services and retires the writer. The timeout does not distinguish slow setup from slow teardown or retained services. Keep the deadline and record per-iteration startup, shutdown, weak-release and descriptor observations. Repeat the original serial suite and the isolated case on the same bytes.

### Portable checks and warning review

The saved workspace test receipt and Rust observations agree on 1,522 successes and 20 ignored over 95 suites. `001-legacy/stdout.log:408–410` covers retry classification, normal headers and backoff. `001-rustignored` lists tests only. I matched the three separate `001-loopback`, `001-savedpage` and `001-builtui` successes to distinct ignored names. The latter reports removal of both disposable copies in 9.266641584 seconds. The other 17 remain unverified here.

The recorded locked desktop build, formatting, Clippy with warnings denied, TypeScript check and production bundle check completed. I found no compiler deprecation diagnostic in the sampled build logs. `001-ui/stdout.log:66–81,202–203` shows 870 tests across 154 files and two origin errors in the preview test environment. `ui/src/components/PreviewPanel.tsx:151–168,212` targets the proxy origin and checks source and origin on receipt. The simulated frame has a null origin. Verify with a correctly bound frame and an outbound message assertion while retaining origin checks. This output alone establishes no live preview failure. `001-webbuild/stdout.log:47–52` warns about a 616.72 kB minified chunk. Measure the cold load before splitting it.

## Unverified concerns and decision

- Kit `Persistence/Store.swift:1252–1274,1393–1395` drops an unrecognized task state and defaults several missing fields. I did not establish that such a row can enter a supported library. Check a disposable migration fixture for an explicit diagnostic and preserved work before changing decoder policy.
- Kit `Persistence/Store.swift:977–997`, `Coordinator/Coordinator.swift:633–639` and `Domain/RoomExporter.swift:58–85` retain projected rows and then encode a whole output. Memory scales with content even though row iteration avoids a second SQL result set. Measure peak memory and cancellation with large bodies in both formats before considering a streaming change.
- The writer’s special paused path checks 1,024 rows and 1 MiB across three columns. The ordinary path up to 512 rows uses a count probe. See Kit `Persistence/Store.swift:335–340,1094–1111,1500–1514`. Compare 512 and 513 rows with large bodies under concurrent saves. The pinned-reader, second-connection and size tests in `ShadowCodeKitTests/DisplaySnapshotTests.swift:348–466` are source evidence only here.
- The observer queue caps ordinary events at 256 and coalesces updates under a mutex, with wakeups after unlocking (Kit `Coordinator/CoordinatorUpdates.swift:11–49,108–177`). Ticket compaction and bounded observer scans are justified by the queue design. I recommend no replacement without a measured bottleneck.

**Initial recommendation.** Hold acceptance. Correct the branch projection and checked retry handling, close the palette race, obtain a conclusive lifetime result, and retain all three timing exceptions for matched reruns. Complete ordinary Mac app and kit coverage and the remaining candidate-specific platform, sustained workload, recovery, provider, hosted and distribution checks through the coordinator. No release credit is assigned. The priorities and point deductions are my own engineering judgments. No cosmetic preference affected them.

---

# ShadowCode · 25 December 2026 · Engineering · Alexander Hayes

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

## Alexander Hayes · Independent verification · ShadowCode

**Final engineering score 92/100, up from 78.** Correct outputs and typed inputs 28/30 (+6 for request correlation), state and concurrency 18/20 (+2 for preserving the live session and stored projects), bounded failure and cleanup 19/20 (+4 for cursor and page limits), separation and clarity 14/15 (unchanged), regression protection 13/15 (+2 for positive, negative and persisted-state tests). The scope-change race and live integration still need evidence.

- **SC-AH-1 / SC25-03 verified.** ShadowBridge.swift:367–386 checks cancellation, cursor validity and an independent 200-page ceiling. My original counting stub stopped on call two with a malformed cursor, previously stopped by the stub on call eight. The board's sc-bridge log records separate passing cases for a repeat, a longer cycle and 200 distinct cursors. They assert unchanged memory and storage. Two-page traversal, archived exclusion and cancellation passed.
- **SC-AH-2 / SC25-05 verified.** MCPClient.swift:189–208 matches numeric IDs before processing errors or accepting replacement session headers. My compiled loopback retest accepted the matching reply and rejected ID 900 and a missing ID. The board additionally tested JSON and SSE session retention on unrelated errors and successes.
- **SC25-06 verified in the fixture.** ShadowBridge.swift:350–357 preserves the usable capability mode. The legacy and missing-event tests in sc-bridge passed, including reopening and zero streams. LiveT3BridgeTests was explicitly skipped.
- **CTO challenge, SC25-07 verified for argument handling.** A Swift stub could establish identity selection only. build-app.sh:13–16 now aborts before selecting an identity. I repeated empty, misspelled and duplicate flags and obtained usage and exit 2 each time. sc-script1 also passed the trailing-argument case. This does not establish production signing or receipt durability.

Evidence is in scratch/board25/hayes/second/{mcp,pages}.log and scratch/board25/logs/{sc-bridge,sc-script1}. The board's filtered command exited 0. The app runner printed an exit trace after passing results. A delayed manual refresh concurrent with scope change or disconnect remains untested. **Verification incomplete. Hold release.**

## Independent intake

# 02 · Alexander Hayes · Principal software engineer · ShadowCode 2b883589

1. **Executive summary.** Require changes. The client bounds discovery of tools but can loop indefinitely fetching projects and trusts unrelated JSON replies.
2. **Initial score 78/100.** Acceptance criteria fixed for both rounds. Correct outputs and typed inputs 22/30 (JSON size and depth checked, inconsistent reply identity), state and concurrency 16/20 (locked session fields, state committed before validation), bounded failure and cleanup 15/20 (gateway body limit, project paging gap), separation and clarity 14/15 (clear UI and kit boundaries, inconsistent adjacent paging implementations), reproducible regression protection 11/15 (existing loopback test, no coverage of these failures).
3. **Areas inspected.** macOS package graph, strict Swift settings, recent gateway, ordered JSON rewriting, bridge requests, event streams, scope changes, session cleanup, fixtures and tests.
4. **Evidence collected.** In scratch/board25/hayes, compiled the four unmodified Swift sources for MCPClient, T3Types, JSONValue and ShadowError under Swift 6 with warnings as errors. Ran probe.swift against mcp.py on loopback. Also compiled the unchanged listProjects function extracted into pages.swift against a counting stub. Both test executables used isolated homes.
5. **Confirmed deficiencies.** Paths relative to macos/Sources/ShadowCodeKit.
   - **SC-AH-1 · P2 · Project discovery.** Bridge/ShadowBridge.swift:343–345,365–375,439–442. Return empty projects and nextCursor 100 repeatedly. The stub stopped request eight after seven identical pages. The only limit counts successfully parsed projects, so connection checks and refresh can wait forever. Expect bounded termination with a useful error. Compare Bridge/MCPClient.swift:243–261 and macos/Tests/ShadowCodeKitTests/CrucibleR31Tests.swift:103–154.
   - **SC-AH-2 · P2 · Request correlation.** Bridge/MCPClient.swift:184–205. Request one got its own tool list. Request two accepted ID 900 and request three accepted no ID. Both surfaced the unrelated lists as successful. Only SSE checks identity. A session ID is stored before either body is validated. Expect a malformed reply error and unchanged session on mismatch.
6. **Potential concerns.** Verify whether an in-flight manual refresh can repopulate old threads after disconnect or scope change at Bridge/ShadowBridge.swift:386–415,439–451. This interleaving was not exercised.
7. **Recommended corrections.** Reject repeated project cursors and enforce an independent page budget. Check matching response ID for both reply types before mutating session state. Preserve the existing tool policy and gateway limits.
8. **Required tests.** Valid two-page result including archived projects, repeated and alternating cursors, endless distinct empty pages, cancellation, matching and mismatched JSON and SSE replies, rejected response with a session header, delayed refresh across disconnect. Rebuild and run package and shipped-style suites.
9. **Unverified areas.** Two targeted reproductions only. No full app build, user session, live T3 environment, concurrency sanitizer, shipped UI or legacy Linux and Windows run in this pass.
10. **Initial release recommendation.** Reject pending both corrections and independent retests. Verification incomplete.

---

## Earlier board record

# Principal engineer review: ShadowCode

Reviewer 02, Alexander Hayes. Round 1. Baseline commit 92eb5ffc. Mac app only (`macos/`).

## 1. Executive summary

**Score: 72 / 100. I would not approve this baseline.**

The foundation is strong: Swift 6 strict concurrency, warnings treated as errors, no third-party packages, careful file replacement and few unsafe escapes. The defects are in the coordinator's less-travelled paths. Three are P1:

- Duplicating a room whose name is at the 80-character limit hangs the whole coordinator.
- Stopping a task while its approval card is open leaves a card nobody can answer, or marks the task Failed with an internal error message.
- Retry treats "you approved it" as "it finished", so an approved change that was never written can't be applied by retrying, and the log says it completed.

I reproduced each of these against the built code with the scripted test agent. All have small, local fixes. None needs a new abstraction.

## 2. Scoring criteria and initial score

These criteria are locked for later rounds. The checks the owner removed carry no weight here. No criterion depended on them, so no weight moved.

| Criterion | Weight | Score | Why |
|---|---:|---:|---|
| Correctness of the core logic | 30 | 18 | Three P1 and three P2 defects in room, approval, retry and conflict logic |
| Concurrency and lifecycle | 20 | 15 | Reentrancy is mostly handled with care. Stop and the time limit each miss a path |
| Error handling and honest reporting | 15 | 11 | Errors are rarely swallowed. The log claims an action completed when it did not, and an internal state error reaches the user |
| Type, memory and compiler safety | 10 | 9 | No forced casts, one `try!`, 12 `@unchecked Sendable`, no build warnings |
| Structure, readability, dead code | 10 | 8 | Clear names and useful comments. `Coordinator.swift` is 2,282 lines, with a little dead code |
| Regression protection for risky paths | 15 | 11 | 572 tests ran. Stop with an open card, time limit against an uncooperative agent, and name limits have no outcome test |
| **Total** | **100** | **72** | |

## 3. Areas inspected

- **Read in full:** Coordinator, TurnQueue, DeadlineScheduler, Store, EditConflict, ShadowBridge, Gateway, HTTPConnection, ManagedProcess, and the ACP, app-server, Pi, Grok Bot and action sessions.
- **Read in part:** AppModel, ModelScheduler, InferenceProvider, MCPClient.
- **Also checked:** package manifest, selected tests and fixtures, and counts of unsafe constructs.

## 4. Evidence collected

- Baseline build: succeeded with 0 warnings.
- Baseline suite: 483 tests ran with 1 failure, and a second set of 89 passed.
- The failure is `activityShowsSandboxedCommandsAndBlanketAccessDeclines`. It is a test assumption, not a product fault. The code shortens the folder shown to 300 characters and the test expects the full path. The review folder made that path about 342 characters. After the harness moved to a short path, the test passed in three reruns of its group (16 tests each). The full suite had not been rerun when I finished.
- A standalone program linked to the built `ShadowCodeKit`, with an isolated home and the project's scripted agent, reproduced C1 to C7. C8 is a code trace.

## 5. Confirmed deficiencies

| ID | Severity | Location | Defect |
|---|---|---|---|
| PSE-C1 | P1 | `Coordinator.swift:309-318` | Duplicating a room with a name near 80 characters loops forever |
| PSE-C2 | P1 | `Coordinator.swift:1050-1070`, `1463-1484` | Stop with an open approval card leaves a dead card or reports a failure |
| PSE-C3 | P1 | `Coordinator.swift:992-1048`, `1613-1635` | Retry blocks an approved action that never finished and says it completed |
| PSE-C4 | P2 | `Coordinator.swift:1524-1536` | After the time limit, an agent that ignores cancel blocks its queue |
| PSE-C5 | P2 | `Coordinator.swift:820-842` | Regenerating a reply that made an approved edit auto-denies the same edit |
| PSE-C6 | P2 | `EditConflict.swift:222-245` | An edit built on another agent's applied edit is shown as a conflict |
| PSE-C7 | P3 | `Coordinator.swift:2039-2041` | "Remember" fails on messages older than the latest 500 |
| PSE-C8 | P3 | `GrokBotSession.swift:72` | Messages to Grok Bot are cut at 20,000 characters without notice |

All files are under `macos/Sources/ShadowCodeKit`.

### PSE-C1. Duplicating a long-named room hangs the coordinator (P1, reliability)

- **Reproduce:** create a room with an 80-character name and duplicate it.
- **Expected:** a copy with a shortened, unique name.
- **Actual:** the call was still running after 5 seconds and had used 4 seconds of CPU. A name of 75 to 79 characters reaches the same loop on a later copy.
- **Impact:** the coordinator is an actor, so sending, stopping and quitting all wait behind it. The user must force quit.
- **Root cause:** the number is added and then the whole string is cut to 80 characters. The number is cut off, so every candidate is identical and already taken.
- **Smallest fix:** shorten the base name to leave room for the suffix, then add the suffix.
- **Regression test:** duplicate rooms with 74, 75, 79 and 80 character names three times each. Expect unique names within the limit.

### PSE-C2. Stop with an approval card open (P1, workflow)

- **Reproduce:** ask an agent for an edit, wait for the card, then press Stop. The result depends on how the agent ends its turn.

| Agent's reply to Stop | Task | Card |
|---|---|---|
| Reports "cancelled", as the protocol asks | Stopped | Still pending. Approve and Deny both fail with "A task can't go from Stopped to Running." It was still pending 3 seconds after its expiry time |
| Ends the turn normally | **Failed**, with "A task can't go from Waiting for approval to Done." in the room | Expired |

- **Expected:** the task is Stopped and the card is gone. The comment above `stop` says pending approvals expire, and the user guide says so for a stopped session.
- **Impact:** the dead card counts in the inbox, sidebar and "waiting for you" status until the app is relaunched. The other outcome shows a false failure. No file was written in either case.
- **Root cause:** `stop` hands a nil answer to the waiting request but never expires the stored card. The request's own expiry timer is cancelled at the same moment. The normal finish path then assumes the task is already back in Running and ignores that the user asked to stop. `budgetExceeded` does expire the cards, so the two paths have drifted.
- **Smallest fix:** in `stop`, expire the task's cards in the store before resuming the waiter. When a turn finishes for a task in `stopRequested`, record Stopped whatever reason the agent gave.
- **Regression test:** both agent behaviours above. Expect Stopped, no pending cards and no error message. An existing test stops a task with an open card but checks nothing afterwards (`ActivityAndMemoryTests.swift:23`).

### PSE-C3. Retry confuses approval with completion (P1, incorrect result)

- **Reproduce:** approve an edit, have the agent die before it writes the file, then press Retry.
- **Expected:** a new card, or the edit applied.
- **Actual:** no card appears. The edit is denied automatically and the file is still missing. The task ends as Done. Activity says "Skipped duplicate action already completed before interruption".
- **Impact:** the user's approved change is lost and the record says it happened. By the same code, a command that was approved in a failed attempt, such as running the tests, can't be approved again on Retry.
- **Root cause:** the check compares the new request with every *approved* request of earlier attempts. It does not check that the action completed. The recovery note tells the agent the same thing.
- **Refutation attempted:** the block is intended for actions that did complete, and a test covers that case. Nothing covers approved but unfinished work.
- **Smallest fix:** skip automatically only when completion is proven, which for an edit means the file already contains the approved text. Otherwise show the card with a note that an earlier attempt was approved. Change the recovery note to match.
- **Regression test:** agent dies after approval and before writing. Retry must show a card, and approving it must write the file. Keep the existing completed-duplicate test.

### PSE-C4. Time limit does not release an uncooperative agent (P2, reliability)

- **Reproduce:** give a task a 2-second limit and an agent that ignores cancel. Send the same agent another message.
- **Actual:** the first task failed at 2 seconds. The next message was still queued 25 seconds later, and pressing Stop on the failed task did not help. When the user pressed Stop on a running task instead, the next message succeeded.
- **Root cause:** `stop` schedules `abandon` after 10 seconds. `budgetExceeded` does not. The turn and token limits also only ask the agent to cancel (`Coordinator.swift:1437` and `1453`).
- **Impact:** that agent's queue is blocked and its process keeps running until relaunch.
- **Smallest fix:** schedule the same 10-second `abandon` fallback from all three limits.
- **Regression test:** the reproduction above, expecting the second message to finish.

### PSE-C5. Regenerate is treated as an interrupted retry (P2, incorrect result)

- **Reproduce:** approve an edit, remove the file, then regenerate the reply.
- **Actual:** no card. The agent is told the request was denied, and Activity claims the action was completed "before interruption". Nothing was interrupted.
- **Root cause:** `regenerate` sets `dependencies: [old.id]`, which marks the new task as a retry.
- **Smallest fix:** do not record the old reply as a dependency. The `revisionOf` field already links them. PSE-C3's fix alone reduces the harm but leaves the misleading prompt.
- **Regression test:** regenerate a reply with an approved edit and expect a normal card.

### PSE-C6. False edit conflicts for sequential work (P2, workflow)

- **Reproduce:** Ada changes a line from version 1 to 2, which is approved and applied. Bob then proposes version 2 to 3.
- **Expected:** an ordinary card. Bob has built on Ada's work.
- **Actual:** a conflict is reported while Bob's edit is pending, and again after it is approved. The base shown is the outdated version 1.
- **Impact:** false warnings in the product's main multi-agent feature. People learn to ignore them.
- **Root cause:** the detector compares each agent's latest proposal without checking whether the later one started from the earlier one's result.
- **Smallest fix:** skip a pair when the earlier edit is approved and the later edit's original text equals the earlier edit's new text.
- **Regression test:** sequential edits give no conflict. Two edits from the same original still do.

### PSE-C7. "Remember" fails on older messages (P3)

- **Reproduce:** in a room with more than 500 later messages, remember the first one. The transcript showed all 512 messages, including that one. The action answered "That message is gone."
- **Root cause:** `remember` searches a default page of 500 messages.
- **Smallest fix:** load the message by ID and check its room. **Test:** the reproduction above.

### PSE-C8. Grok Bot messages are silently shortened (P3)

- **Trace:** a message may have 32,000 characters (`PathGuard.swift:80`). The request body sends only the first 20,000. Nothing tells the user or the agent.
- **Smallest fix:** refuse a longer message with a clear explanation, or send it all if the service allows it. **Test:** a 25,000-character message must be complete or refused.

## 6. Concerns needing verification

- `serverRequest/resolved` in the app-server session does not withdraw its card, although a comment says it does. I did not reproduce a visible effect.
- `deleteModel` has no check that the model is in use.

## 7. Preferences and P4 enhancements

- `OpenInterpreterTests.swift:257` fails when the temporary folder path is longer than 300 characters. Apply the same limit in the expected text.
- `removeWorkspace` (`Coordinator.swift:237`) has no caller. If it is kept, `Store.deleteWorkspace` should also remove conflict-resolution records.
- The version "3.0.1" is written by hand in the agent handshake. Read it from the bundle.
- `searchMessages` ignores case only for basic Latin letters, unlike search elsewhere.
- `Coordinator.swift` holds several jobs. Splitting it for size alone has no proven benefit. Giving Stop, the limits and shutdown **one** shared "end this turn" routine does, because C2 and C4 both come from those paths drifting apart.

## 8. Required tests

1. The regression tests listed for PSE-C1 to C8.
2. A table test that ends a task by Stop, time limit, turn limit, token limit and quit, each with and without an open card, against cooperative and uncooperative agents. It should check the task state, the cards, the queue and the process.
3. A full suite with no failures.

## 9. Unverified areas

- I did not read SQLite.swift, NanobotGate, GuardedFileReplace, WebFetcher, RuntimeInstall, ModelDownloader or most views.
- I took no memory or CPU measurements.
- Out of scope: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review by a person, and first-time human users.

## 10. Initial release recommendation

**Reject this baseline.** Correct PSE-C1 to C6, add the tests and get a clean full suite. The fixes are contained, and I expect a much higher score once they are proven.

## Round 2 (final)

Version reviewed: `9ab34eae`. Criteria and weights are those locked in Round 1. There was no scored round for this product between Round 1 and this one.

**Score: 94 / 100. Approve.** All 17 assigned corrections are verified. No P0, P1 or P2 is open in my area. One P3 is new. Running CI on this version needs a push, which is the owner's decision; settled, the score would be 95.

### Score

| Criterion | Weight | Round 1 | Final | Change |
|---|---:|---:|---:|---|
| Correctness of the core logic | 30 | 18 | 29 | PSE-C1, C3, C5, C6 and C7 are gone |
| Concurrency and lifecycle | 20 | 15 | 19 | One way to end a turn, and one gate for every answer |
| Error handling and honest reporting | 15 | 11 | 14 | Unknown results are called unknown, except in the case below |
| Type, memory and compiler safety | 10 | 9 | 9 | Still 12 `@unchecked Sendable`. No forced casts, no build warnings in my build |
| Structure, readability, dead code | 10 | 8 | 9 | The unused function is now used. The ways to end a task share one routine |
| Regression protection for risky paths | 15 | 11 | 14 | Every Round 1 reproduction in my assigned list has a test that checks the outcome |
| **Total** | **100** | **72** | **94** | |

### Remaining deductions

| Points | Reason | What would restore them |
|---:|---|---|
| 1 | Correctness: Retry refuses an edit without a card although the file no longer holds it (PSE-R2-1) | Correct PSE-R2-1 |
| 1 | Honest reporting: in the same case the agent is told the change is "already in place" | The same correction |
| 1 | Concurrency: the library lock was shown with other processes and a simulated refusal, not with two real copies of the app or a real network drive | One run of each |
| 1 | Type safety: 12 `@unchecked Sendable` rest on reasoning, not on the compiler | Replace those that a `Mutex` can carry |
| 1 | Structure: `Coordinator.swift` grew from 2,282 to 2,806 lines. The version "3.0.1" is still written by hand in two agent handshakes and as a default in the bridge client | Read the version from the bundle. Move approvals out when they next change |
| 1 | Regression protection: CI has not run on this version. **Owner's decision** | A green run after the push |

### Results

| ID | Result | Evidence |
|---|---|---|
| SC-001 | VERIFIED | Suite passed. My own sweep of names of 1 to 80 characters, 12 copies each, with plain, accented and wide characters: no repeat, no name over the limit |
| SC-002 | VERIFIED | Ending suite passed. My own program: Stop with an open card and an agent that ignores it gives Stopped, no open card and no file |
| SC-003 | VERIFIED | Recovery suite passed: an edit that was approved but not written is asked again, and so is every command. The neighbouring case is PSE-R2-1 |
| SC-004 | VERIFIED | Interface state suite passed: changed, removed, departed and renamed recipients |
| SC-013 | VERIFIED | My own program: time, turn and token limits against an agent that ignores cancel. The next message succeeded each time |
| SC-015 | VERIFIED | Suite passed. An ordinary card, no recovery note |
| SC-016 | VERIFIED | Suite passed, with three agents in turn and with real conflicts still found |
| SC-047 | VERIFIED | Suite passed. Only a stated normal end makes a task Done |
| SC-055 | VERIFIED | Suite passed. An unreadable file is "couldn't be checked", and is looked at again at the next launch |
| SC-070 | VERIFIED | Consent suite passed, including a question withdrawn before its card opens |
| SC-077 | VERIFIED | Room suite passed, including the blank-room test. All three scroll anchors are set |
| SC-079 | VERIFIED | Gate and ending suites passed. I read every session's `answer`: each hands an approval over inside the gate. The two that answer over another connection check the gate again |
| SC-080 | VERIFIED | Changed-file suite passed. By reading: the comparison and the note after it have no gap between them, and a warning covers only the exact state it described |
| SC-082 | VERIFIED | Suite passed. My own program: the released library was refused through a link, its target on another drive, a volume-and-inode path, other letter case and a decomposed name, and before it exists |
| SC-092 | VERIFIED | Suite passed: a killed holder, a child program that outlives the app, a drive that can't lock. My own program: a library opened through a link is refused |
| SC-094 | VERIFIED | Small and safe. Same keys, same defaults, same store in the app. Making a model writes nothing |
| SC-097 | VERIFIED | Suite passed. `try!`, `try?` and a line break before `.standard()` are found. The exceptions name tests that use made-up identifiers and temporary folders, or put the value back |

The coordinator's two late changes for SC-097 do what they say.

**SC-077 severity:** I propose P3. It came now and then, hid text without losing it, and scrolling brought it back.

### New defect

**PSE-R2-1 (P3). Retry says a change is in place after the person has put the file back.** `Coordinator.swift`, `retryRecoveryContext` and `answerOnCard`.

- **Reproduce (executed):** a file holds "old". Approve an edit to "new", let the agent write it, then let the turn fail. Put "old" back. Press Retry.
- **Result:** no card. The edit is denied and the file still holds "old". The task is Done. The agent's note says "These changes are already in place. Don't repeat them". Nothing in the room says that the edit was skipped; only Activity does.
- **Why it is not a reopened SC-003:** leaving a finished edit alone after the person changed the file was decided in cross-examination, and a test requires it. That protects the person's file. The false statement and the silence are not part of that decision. The behaviour is older than this review's corrections.
- **Smallest correction:** when the record says "done" but the file no longer matches, tell the agent that the change was made and the person has changed the file since, and put one notice in the room.

### Smaller points, no deduction (P4)

- The guard for SC-097 does not see a folder chosen in a condition, the installed app's settings opened by name, or its library written as a plain path. No present test does any of these.
- `shutdown` gives up the library lock without waiting for cancelled runs. I found this by reading. In 150 quits in the middle of a reply, no message or task changed afterwards.

### Runs

- My runs: 92 engine tests; 58 app and isolation tests; 50 tests for changed files, the gate, hand-offs and recovery. All passed.
- The complete check of this version, by the coordinator: 619 engine and 212 app tests passed, 214 passed in the control style customers get, and the packaged test app passed its start and room checks. I read those results and did not repeat them.

### Not checked

- Two real copies of the app, a real network drive, a real Mac sleep, real agent accounts.
- The older Swift compiler on the GitHub runner.
- SC-080 with real agents. SC-094 with real saved settings, which I read only.
- Most views, the model downloader and the Rust code.

### Recommendation

**Approve for release once CI is green on this version.** PSE-R2-1 can follow later.

## After Round 2

Version `cc9f4693`. Four corrections checked independently, with my own tests.

| ID | Result |
| --- | --- |
| SC-022, SC-100 | VERIFIED. None of 107,986 own spellings led outside in a model of the agents' rewrites; the gate before the change let 9,026 cases out. |
| SC-101 (my PSE-R2-1) | VERIFIED. |
| SC-104 | VERIFIED as reported. |
| SC-108 | VERIFIED as reported; two narrow gaps remain. |

New findings:

- **PSE-R3-1, P2, regression from SC-100.** Files inside the project whose names contain an unusual space are treated as outside. macOS uses one in screenshot names, and French text uses them too. OpenClaw can't read such a file by its own name, no agent's change to one can be approved, and the card wrongly says it is outside the project. Correction: count the space as one more reading that must stay inside, instead of refusing it. Tried for the Swift rule in a copy: still no escapes.
- **PSE-R3-2, P3.** If saving a withdrawal fails and the library recovers within milliseconds, a click on Approve is recorded as approved although the agent was told no.
- **PSE-R3-3, P3.** For up to 5 seconds after the library recovers, a new request can be refused without the person seeing it.
- **PSE-R3-4, P3, older.** Remember fails when a message's first line contains a tab, or when it uses Windows line endings.

| Criterion | Max | Round 1 | Round 2 | Now | Remaining deduction |
| --- | ---: | ---: | ---: | ---: | --- |
| Correctness of core logic | 30 | 18 | 29 | 29 | 1: PSE-R3-1 and PSE-R3-4. SC-101 returned the earlier point. |
| Concurrency and lifecycle | 20 | 15 | 19 | 18 | 1: PSE-R3-2 and PSE-R3-3. 1: the library lock is not shown with two real copies of the app or on a network drive. |
| Error handling and honest reporting | 15 | 11 | 14 | 14 | 1: the untrue "outside the project" text of PSE-R3-1. SC-101 returned the earlier point. |
| Type, memory and compiler safety | 10 | 9 | 9 | 9 | 1: 12 `@unchecked Sendable` types. |
| Structure and readability | 10 | 8 | 9 | 9 | 1: `Coordinator.swift` is still far too large, and a version number is written by hand in several places. |
| Regression protection | 15 | 11 | 14 | 14 | 1: the online checks have not run on this version. |
| **Total** | **100** | **72** | **94** | **93** | |

Correcting PSE-R3-1 to PSE-R3-4 would give 96.

**Owner's decision:** the online checks need a push. That holds back 1 point and nothing else here.

**Recommendation:** correct PSE-R3-1 before release. The three P3 findings don't block it.

**Out of scope:** real agents and accounts, a second Mac, older Macs, power loss, first-time users.

### Corrections of PSE-R3-1 to PSE-R3-4

Version `467218aa`. Checked with my own reproductions; no product code changed.

| ID | Result | Evidence |
| --- | --- | --- |
| PSE-R3-1 | VERIFIED | Screenshot, French and Japanese names are accepted by the Swift rule and by Pi's real gate. So is the full path of `Project (1)`. All 107,986 of my spellings again: none led outside in my model of how Pi and OpenClaw open a path. An edit to such a name from an ACP agent can be approved. From OpenClaw it is deny-only, for write, edit and patch, and the card gives the true reason. I read Pi's matching code; the project's test covers it and passed. |
| PSE-R3-2 | VERIFIED | My reproduction (240 rounds) had 237 wrong records before and none now. A harder one, with up to three presses at once: 1,500 rounds, and record, person and agent agreed every time (815 allowed, 685 refused). |
| PSE-R3-3 | VERIFIED | The new card is there 0.3 seconds after recovery and stays open. With two failed endings in a row, the third request also got its card and could be approved. |
| PSE-R3-4 | VERIFIED | 3,000 random messages with tabs, Windows line endings and invisible characters: only messages with no text were refused, as intended. |

No regression found. Finish, stop and failure during an unsaved ending, and Approve pressed at the same moment as Stop or a withdrawal, all end correctly. Retry after an undone change still works. Project tests for these areas: 250 passed, plus a second group of 7.

The two versions of the path rule differ only where a combining mark touches a separator or a similar character. Pi's gate accepts those and Swift refuses them, which is harmless.

No new defects. One detail without points (P4): a deny-only card's reason is also the first line of its details, so it can appear twice.

| Criterion | Max | Before | Now | Remaining deduction | Removable in code |
| --- | ---: | ---: | ---: | --- | --- |
| Correctness of core logic | 30 | 29 | 30 | None | |
| Concurrency and lifecycle | 20 | 18 | 19 | 1: the library lock is not shown with two real copies of the app or on a network drive | No, it needs that test |
| Error handling and honest reporting | 15 | 14 | 15 | None | |
| Type, memory and compiler safety | 10 | 9 | 9 | 1: 12 `@unchecked Sendable` types | Yes |
| Structure and readability | 10 | 9 | 9 | 1: `Coordinator.swift` is far too large, and a version number is written by hand in several places | Yes, but not worth the risk just before release |
| Regression protection | 15 | 14 | 14 | 1: the online checks have not run on this version | No, the owner must allow a push |
| **Total** | **100** | **93** | **96** | | |

**Recommendation:** approve for release once the online checks pass on this version.

## Final checks, ef06da3b to dcbed274

Added from the reviewer's own record on 23 December 2026. The last score below, 96, replaces the ones above.

Reviewed `ef06da3b` on 23 December 2026, against `467218aa`. I read the whole diff of `macos` and ran my own probes in a separate copy with one job slot. No product file was changed.

**Score: 95/100 (96 at `467218aa`).** The corrections under review are right. The point lost is for an older fault I found while probing them. No P0 or P1. I don't recommend rejection.

### New finding

**PSE-R4-1, P2, older. A card for a move doesn't say that it would replace an existing file.**

I put "precious" in `b.txt` and had each agent ask to move `a.txt` onto it.

| Agent | What the card showed | Can be approved |
| --- | --- | --- |
| Open Interpreter (`move_path`) | "Edit a.txt", "Moves it to b.txt", and only the change to `a.txt` | Yes. I approved it and saw no warning |
| OpenClaw patch (`*** Move to:`) | "Moves a.txt to b.txt." and only the change to `a.txt` | Yes, "Approve" is offered |
| ACP agent, move sent with a diff | "Also names … b.txt." and only the change to `a.txt` | Not tried |
| ACP agent, move without a diff | Both files, with the old text of `b.txt` | Correct |
| Control: OpenClaw adds a file over `b.txt` | The old text "precious" | Correct |

- **Why it matters:** `00c68ba3` makes a card say when an added or written file replaces another. These moves miss that rule, so a user could approve losing a file without being told.
- **Cause:** `withExisting` receives only the diffs, and the target of a move isn't one of them. See `AppServerSession.swift` 311 and 326-328, `OpenClawToolPreview.swift` 36-46, and `alsoNames` in `ACPSession.swift`.
- **Not known:** whether each real agent overwrites the target or refuses. That is outside this review. The missing statement on the card is confirmed.
- **Smallest correction (code and a test):** when the target of a move exists, show its old text, or say "Replaces the existing b.txt". If it can't be read, say why, as for a replaced file. Test all three agents.

### Open Interpreter's two refusals: correct

I ran these through the real `AppServerSession` and `Coordinator`, against the scripted stand-in server.

| Request | Result |
| --- | --- |
| Change never announced, missing item ID, empty list, or a second file without a path | No card. The agent gets `decline`. One room notice and a failed entry in Activity. Nothing written, and the turn finishes |
| Write access to a whole folder, also with a line break in the name | The same, with the reason "because it also asked for write access to a whole folder". A known secret in the text is hidden |
| Both refusals, then a good request in the same turn | Two declined. The third gets its card and is accepted |
| Blank folder name | A normal card, as designed |

P4, no points:
- With both refusals in one turn, the room notice gives only the first reason. Activity lists both.
- If the folder is sent as a list instead of text, the card doesn't mention it. The protocol doesn't allow that form.

### Other changes

| Part | Result | How checked |
| --- | --- | --- |
| Projects by link | Correct. A link, other capitals, `..` and both Unicode forms give one project. 60 adds at once gave one project. A link that later points elsewhere gives the other project | Run |
| Trying an approved change again | Correct. The second request needed no new card | Run |
| Path and approval rules (`2bbd977f`, `00c68ba3`) | No fault except PSE-R4-1 | Read. I didn't repeat my generated path test on this version |
| `NoLocalModelPage`, plain-text notices, contrast, deletion texts | No fault found | Read only |

My four probe tests ran without failures. The complete check of `ef06da3b` (`final2-code`) also passed every step, with 676, 244 and 246 tests. I read that result and didn't repeat it.

### Score

| Criterion | Weight | Last | Now | Deduction | Needs |
| --- | ---: | ---: | ---: | --- | --- |
| Correctness | 30 | 30 | 30 | | |
| Concurrency | 20 | 19 | 19 | 1: the library lock isn't shown with two real copies of the app or on a network drive | Test |
| Honest reporting | 15 | 15 | 14 | 1: PSE-R4-1 | Code and a test |
| Type safety | 10 | 9 | 9 | 1: 12 uses of `@unchecked Sendable` | Code |
| Structure | 10 | 9 | 9 | 1: `Coordinator.swift` has 2,925 lines, and "3.0.1" is written by hand in four source files | Code |
| Regression protection | 15 | 14 | 14 | 1: the GitHub checks haven't run on this version | Owner |
| **Total** | **100** | **96** | **95** | | |

If PSE-R4-1 is corrected, tested and verified, I would return its point, for 96.

**Owner's decision:** whether to allow a push, so the GitHub checks can run.

**Independence:** after my probes, and before I set the score, I opened QA's report for this round (`05-QA-REVIEW.md`) by mistake. A search also showed me a few lines from the CTO and CISO reviews. The findings here come from my own runs, and my notes of them predate that. The coordinator should weigh this.

**Out of scope, no weight:** real agents, paid services, a second or older Mac, power loss, spoken VoiceOver and first-time users.


### Last round: PSE-R4-1 at `fbc0b89f`

I built my own copy at low priority and ran my probes, plus the project's suites for cards, patches, paths, Open Interpreter and OpenClaw. Those suites passed. I changed nothing in the product.

**Verdict: PSE-R4-1 is only partly corrected. It holds for Open Interpreter and OpenClaw, but an ACP agent can still get past it. This commit also brings one regression. Score: 94/100.**

### PSE-R4-1

| Agent | Move of `a.txt` onto `b.txt` | Result |
| --- | --- | --- |
| Open Interpreter, through the `Coordinator` | The card says "There is already something at …/b.txt. This move may replace it." | Corrected |
| OpenClaw patch | The same | Corrected |
| ACP, with a diff | The same | Corrected |
| ACP, with a diff, and `b.txt` also in `locations` | **Only "Also names …/b.txt."** The card can be approved | **Still open, P2** |
| ACP, with its diff on `b.txt` and the old text of `a.txt` | **`b.txt` is shown as "one" becoming "two". "precious" is never mentioned** | **Still open, P2** |

- **It holds for:** `./b.txt`, `sub/../b.txt`, `B.TXT`, both Unicode forms, a link, a folder, an empty file and an absolute path. A new name, the file itself and a change of capitals give no false warning. Outside the project it can only be denied.
- **Cause 1:** `ChangePreview.complete` passes `sources` to `replaced(byMovingTo:from:)`, and `sources` includes `locations`. The target is then compared with itself and taken for a rename. ACP uses `locations` for the files a call affects, so an agent may well list the target there.
- **Cause 2:** a target that has its own diff counts as seen, so it isn't checked.
- **Smallest correction:** leave `locations`, and any name that is the target itself, out of `from`. Check every named target, also when it has a diff. Add both cases to `aMoveSaysThatItMayReplaceWhatIsThere`.
- **Not known:** whether an agent in use sends these forms. I used the scripted agent.

### New: PSE-R4-2, P2, regression from this commit

**A card for "replace all" can show fewer changes than were requested.** `RawInputPreview.diffs` now uses Swift's `components(separatedBy:)`. That compares whole characters, and CR LF or a joined emoji is one character. The earlier `replacingOccurrences` was right in all four cases.

| File | Replace all | The card shows now | Should be |
| --- | --- | --- | --- |
| `a\r\nfoo\r\nb\nfoo\n` | `\nfoo` by `\nbar` | Only the second is changed, without a note | Both changed |
| `a\r\n\nb\n\nc\n` | `\n\n` by `\n` | Only the second is changed, without a note | Both changed |
| "👩 👩‍💻" | 👩 by X | Only the first is changed, without a note | Both changed |
| `a\r\nfoo\r\n` | `\nfoo` by `\nbar` | "wasn't found exactly as written" | One change |

- **Who is affected:** Grok Build, and ACP agents whose tool names aren't known, when a file has mixed line ends or such emoji. Ordinary text is right.
- **Smallest correction:** replace the exact bytes (split the UTF-8 text on the UTF-8 of `old`), with these four cases as a test. `(text as NSString).components(separatedBy:)` also gives the right result for the four, and was never wrong in 40,000 random texts of line ends. With random emoji it was still wrong in 3,709 of 40,000, and the present call in 8,101. Don't go back to `replacingOccurrences`: it crashed inside Apple's code on one of my random texts with odd characters. The new code doesn't use it.

### The 8 MB limit (`CardFiles`)

No fault found. A file of exactly 2 MB is read and one byte more isn't. After 8 MB the card says "the request names too many large files", and missing files and folders are still named correctly. Nine deletes of 1 MB each: OpenClaw's card says that the last can't be shown, and the ACP request is declined without a card.

### Smaller, for file 19 (no points)

- **P3:** two moves to the same new name, or an added file and then a move onto it, give no warning, because nothing is there yet when the card is made.
- **P3:** an ACP move that names its target only in `locations` gives "Also names". ShadowCode can't know which file is the target.
- **P4:** a move onto a link that points nowhere gives no warning.

### Final score

| Criterion | Weight | `ef06da3b` | `fbc0b89f` | Deduction | Needs |
| --- | ---: | ---: | ---: | --- | --- |
| Correctness | 30 | 30 | 29 | 1: PSE-R4-2 | Code and a test |
| Concurrency | 20 | 19 | 19 | 1: library lock not shown with two real copies or on a network drive | Test |
| Honest reporting | 15 | 14 | 14 | 1: the rest of PSE-R4-1 | Code and a test |
| Type safety | 10 | 9 | 9 | 1: 12 uses of `@unchecked Sendable` | Code |
| Structure | 10 | 9 | 9 | 1: size of `Coordinator.swift`, "3.0.1" in four source files | Code |
| Regression protection | 15 | 14 | 14 | 1: GitHub checks not run on this version | Owner |
| **Total** | **100** | **95** | **94** | | |

With both P2 findings corrected and verified, the score would be 96. No P0 or P1, and I don't recommend rejection. I didn't use the complete check of `fbc0b89f`, which was still running.


### Closing check at `94074667`

This covers `2690ef3f` (PSE-R4-1 and PSE-R4-2), `95a7fdc8` (long paths, cut notes) and `94074667` (the folder of a command). I built each in my own copy at low priority. The project's suites for this code passed each time, and I changed no product file.

**Verdict: PSE-R4-1 and PSE-R4-2 are verified. No P0, P1 or P2 is open. Two small regressions remain, both P3 or lower. Final score: 96/100.**

### PSE-R4-1: verified

- I sent 124 ACP requests through the real `ACPSession`, once with the project opened directly and once through a link. They cover 12 kinds of target, with and without `locations`, and the diff on the source, the target or both.
- **Both gaps are closed.** Every form that failed at `fbc0b89f` now gives the warning.
- 12 of the 124 were not as I expected, the same 12 both times. Nine are regression 2 below, two are regression 1, and one is the P4 item about capitals.
- Open Interpreter and OpenClaw still warn for all seven names in use that I tried.

**Regression 1, P3 (from `2690ef3f`).** An ACP request of kind `edit` with a diff for `a.txt` and only `move_path: b.txt` in its input shows "Also names …/b.txt" without the warning. By reading, `fbc0b89f` did warn. The check for edits looks only at the names in the input, which are empty here, and not at the diffs. I rate it P3 because it needs an edit that names a target but not its source. I know of no agent that does this.

**Regression 2, P4 (from `2690ef3f`).** A move of `a.txt` to `a.txt` now says that it may replace what is there. This happens for all three agents. It is a needless warning, and nothing is hidden.

**Correction for both, if you make it:** in the check for edits, use the diffs' names when the input names no source. Give no warning when the only source named in the input is the target itself.

### PSE-R4-2: verified

| Check | Result |
| --- | --- |
| `replacingAll` against a plain byte replacement, 200,000 random texts with line ends, accents, emoji and NUL | No difference. The limit was exact each time |
| The same through the card | 976 cards changed text, and 62 differed. The three I looked at all begin with a byte order mark, which ShadowCode leaves out when it reads a file. That is older. P4 |
| Speed, 2 MB file, search text of 1,000 characters that nearly matches everywhere | 0.04 s. The call it replaces took 29 s |

A search text of 1 MB that nearly matches everywhere took 105 s of processor time. That needs a request of 1 MB made for the purpose, and the old call was slower at 1,000 characters, so it isn't a regression. P4.

### `95a7fdc8`: no fault found

- **Long paths:** 17,424 cards for Open Interpreter, OpenClaw and Pi, with lengths around the limit, in plain, accented, Japanese and emoji folders. 12,376 could be approved, and every one named the right file.
- **Cut notes:** at 20,000 characters a card can be approved, and at 20,001 it can't. Only the agent's own reason is cut.

### `94074667`: works, no P0 to P2

I sent 24 commands. The card gave the folder, or said that the agent didn't say. A folder outside the project, also through a link or `..`, is marked. The commit changes only what the card says, and which commands can only be denied.

For file 19 (no points):
- **P3:** for `cwd: "~"` the card says "In PROJECT/~". An agent that expands "~" would run the command in the home folder. Whether one does isn't known. Showing "~" as given, marked as outside, would be safer.
- **P4:** the same folder written as `/p` and `/p/` counts as two folders, so the command can only be denied.
- **P4:** if a command also has a `query`, the folder comes before the command.
- **P4:** an ACP move that also lists its target in `paths` with other capitals gives no warning.

### Final score

| Criterion | Weight | `fbc0b89f` | `94074667` | Deduction | Needs |
| --- | ---: | ---: | ---: | --- | --- |
| Correctness | 30 | 29 | 30 | | |
| Concurrency | 20 | 19 | 19 | 1: library lock not shown with two real copies or on a network drive | Test |
| Honest reporting | 15 | 14 | 15 | | |
| Type safety | 10 | 9 | 9 | 1: 12 uses of `@unchecked Sendable` | Code |
| Structure | 10 | 9 | 9 | 1: size of `Coordinator.swift`, "3.0.1" in four source files | Code |
| Regression protection | 15 | 14 | 14 | 1: GitHub checks not run on this version | Owner |
| **Total** | **100** | **94** | **96** | | |

The score assumes that the complete check passes on the final commit. I haven't seen a result for `94074667`.

### The two regressions at `8a129e64`

**Verdict: both are corrected and verified. I found no new fault. The score stays 96/100.**

I read the whole change since `94074667` and ran it in my own copy at low priority. The four project suites I ran for this code passed.

| Check | Result |
| --- | --- |
| Regression 1: an ACP edit that names only the target (`move_path: b.txt`) | The card warns, with and without `a.txt` in `locations` |
| Regression 2: a move of `a.txt` to itself, for all three agents | No warning any more |
| The same 124 ACP requests, with the project opened directly and through a link | 123 as expected, both times. The other is the known P4: the target also listed in `paths` with other capitals |
| Open Interpreter and OpenClaw, 11 targets each | 22 of 22 as expected |
| Folder of a command: `~`, `~/x`, `host:/x` | Shown as the agent wrote it, and marked as outside the project |
| Folder of a command: `sub`, `.`, `../out`, `a:b` | Right. Only `../out` is marked as outside |

My P3 note about `cwd: "~"` is closed too. The deductions are those in the table above. The complete check of `8a129e64` was still running when I finished, and the score assumes that it passes.

### The shared folder rule at `dcbed274`

**Verdict: no regression found. The score stays 96/100.**

I read the whole product change since `8a129e64` and ran 18 folder values through Open Interpreter's and ACP's cards, and three requests through Pi's. I used my own copy without the app part, at low priority. The related suites passed.

| Agent | Result |
| --- | --- |
| Open Interpreter, folder missing | The card now says that the agent didn't say. Before, it said nothing |
| Open Interpreter, folder empty, `.` or `sub` | Shown with the project's folder in front, not marked as outside |
| Open Interpreter, `~`, `~/x`, `host:/x` | Shown as written, marked as outside |
| Open Interpreter, `../out`, a link that leads out, another folder | Marked as outside |
| ACP, the same 18 values | The same lines as Open Interpreter, apart from the agent's own reason |
| Pi | The card says that the agent didn't say. A request without a command can still only be denied |

- **ACP cards:** the rule moved without a change, except that a folder that isn't text now has its own reason. It can still only be denied.
- **P4, file 19, no points, by reading:** that reason doesn't reach Open Interpreter. `serverRequest` passes `params["cwd"].string`, so a folder that isn't text counts as missing. The card says "The agent didn't say", and the command can be approved. The earlier code did the same without the line, so it isn't a regression. Passing the raw value to `CommandFolder.read` would close it.

The deductions are unchanged. The complete check of this commit (final8) was still running, and the score assumes that it passes.

Note from the records officer: the complete check of `dcbed274`, `final8`, passed every step after this was written.

### SC-117, the crash on macOS 15, at `dada19b4`

*Shortened by the records officer from the reviewer's own record of 23 December 2026. The branch was at `c27ac60d`. The reviewer changed nothing in the product or on GitHub.*

**Verdict: the correction removes the cause, and the pictures look the same. Don't call macOS 15 verified until both app-test jobs pass there.** They were running at 13:13 UTC, with no log available.

**Cause.** Both crash reports, from macOS 15.8.3, show SwiftUI's `_viewListCount` going back and forth between `AgentAvatar` and `DirectoryLogo` until the stack was full. Now `AgentAvatar` contains `DirectoryTile`, `DirectoryLogo` contains `AgentAvatar` or `DirectoryTile`, and the tile contains neither. "Assemble and start" passed at `dada19b4` and `c27ac60d`, including the artwork tool that had crashed before.

| Check | Result |
| --- | --- |
| Appearance and size, old and new side by side on macOS 27 | 715 checks: 5 sizes, light and dark, normal and increased contrast. All sizes matched and no image was blank. In each of three runs one 14-point badge differed, each time in another setting. Its code did not change, and I read it as drawing noise |
| VoiceOver | By reading, the wording is unchanged. My probe returned no child elements, so this is **not measured** |
| The new test | Its type check would fail on the old code on any macOS. It also states what the views should contain, so it can't pass on empty names. On macOS 15 a regression in its drawing part would crash the run, not fail one test |
| Other loops | None found in all 137 view types in `macos/Sources`. The same search finds this loop in v3.0.1. It was a text search, not the compiler's own type graph |
| Other dependencies on a newer macOS, `92eb5ffc` to `c27ac60d` | None found. The app and tests compiled with Xcode 16.4, warnings as errors. 684 of 684 engine tests passed on macOS 15.8.3 at `c27ac60d` |
| CI split | Leaves out no test |

**Limits**

- The test guards only these three views by name. It would not catch a loop through another view, such as `OfficialAvatar`.
- Some app tests check layout or accessibility elements and were written on macOS 27. They could fail on macOS 15 without a product fault.
- **P4:** the plain app-tests job doesn't check that any test ran, so a filter that matches nothing might pass. The shipped-style script does check.

**The released versions 3.0.0 and 3.0.1: P1**

- Both contain the loop. Their minimum system is 15.0, and the README says "macOS 15 or later".
- The test that crashed, `aHeldKeyAnswersOneRequest`, draws the real main window with rooms that have agents. The sidebar row in it is the same code in v3.0.1.
- A single picture did not crash. `OfficialAgentArtTests` passed on macOS 15 with the loop present, which is why main looked healthy.
- The macOS 15 job of v3.0.1 itself failed to compile, so the released code was never tested there.
- **Inference, not shown:** an empty library probably starts. A crash is very likely in onboarding or once a room has an agent, and then probably at every launch. I saw nothing that suggests data loss. If someone reproduces the crash at launch with the released app, treat it as P0.
- Few people are affected so far: GitHub shows 3 downloads of the 3.0.1 zip and 1 of the 3.0.0 zip. I recommend a corrected release, and until then a note that 3.0.x is not usable on macOS 15.

**What I could not check:** the app-test results on macOS 15, the released app on macOS 15, which view started the crash (the reports stop at 511 frames), VoiceOver output at runtime, and pixels on macOS 15.

The record gives no new score.

Note from the records officer: both app-test jobs have since passed on macOS 15.8.3, first at `d940f244` and again at `1690a8c8`. The P4 about the plain app-test job is corrected in `a8df5cf1`: the job now fails if no test ran.

### After SC-117: `1690a8c8` to `7ad464d2`

*Where this comes from: the coordinator reported these results. There is no separate record from the reviewer, so his method and his table of points are not known here.*

| Version | Score |
| --- | --- |
| `1690a8c8` | 92 |
| `5deeb98b` | 95, provisional |
| `3c30d5f8` | 95, and 96 if GitHub passes. GitHub did not pass |
| `e180b3fe` | 96 if all ten jobs pass, 90 if a room test fails. Both app-test jobs failed |
| `7ad464d2` | **95.** Nothing at P3 or above in the correction |

What he found on the way:

- **The page was taken from someone who scrolls up slowly.** The follower added for macOS 15 did this, on macOS 27 too. Corrected in `6f60f247`. Never released.
- **SC-121, P2: a scroll during a layout could make SwiftUI lay out a page forever.** He reproduced it on a small page on macOS 27. It was never seen in the real room. It came with `1e65397a` on this branch and was never released. Corrected in `5deeb98b`, and he verified the correction.
- **SC-127, P3: the arrows for another version of a conversation moved the page.** Corrected in `3c30d5f8`.
- **SC-132, P2: a second way to the endless layout.** He found it, on macOS 27 only. He could not make the corrected code hang again.
- **SC-134, P3:** his P3-1 and P3-2, small steps down taken back and a page that moved by 27 points while a reply grew. He verified the correction.
- He also verified the corrections of SC-131, in his own program, and SC-135.
- **SC-137:** he rates it P3. New and P4: the test that runs five times may measure before the third try to reach the end.
