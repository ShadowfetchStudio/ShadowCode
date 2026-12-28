# Build 1299 · Reliability · Initial independent review, 27 December 2026

Nathan Brooks gave **77/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/07/ with SHA-256 `b90562f08152862dc905238fe47fcec34d3f0a2e45dff22d7e11d8d32d212555`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode reliability review

Nathan Brooks · Role 07 · Initial private round · 2026-12-27T16:24:58+00:00

**BLOCKED · 77/100**

## Executive summary

Replayed 22 room trials, 80 exits and reopens and 18,400 sends from saved measurements. All 40 graceful and 40 forced exits reported 230 paused, one interrupted, zero pending approvals and zero fixture writes on reopen. Three diagnostic first sends exceeded 50 ms. The qualification set had none. Stamped tests recorded 318 passes and two skips with separate release benchmark passes. Rust host logs recorded 1,522 passed and 20 ignored across 95 suites plus a separate loopback pass. No new test process or application was launched.

The pre-migration copy is best effort even though the README describes it unconditionally. The recovery dialog also attributes an unmarked file to ShadowCode on its name alone. These are verified discrepancies, with no observed loss of accepted messages. The probes killed a process after settlement, leaving physical media failure and interruption during publication unproved.

The immediate decision is to keep production paused. Resolve the migration warning before relying on rollback. Preserve compatibility with older backups while making the source of each choice clear. I found no verified loss of user work in this sample.

## Candidate and scope

Private read-only review of review/board97-sc, 3.0.2 build 1299. Saved test-only Mac room runs report macOS 27.3.1, arm64, 24 GiB. Portable host tests are separate. Evidence cutoff 2026-12-27T16:24:58+00:00.

- Source commit `6f5e79574318a3016e974d0062c5f4f386e1cabd`
- Archive SHA-256 `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`
- Rubric SHA-256 `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`
- Archived Mac executable SHA-256 `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484`

The archive contains the test app. Saved room probes used the matching executable and isolated fixture agents. The Swift control-style runner and portable tests have their own execution contexts. I used only the completed records available for this build. No user profile, credentials, network service, installation or production operation was involved in this review.

## Initial marks

### Durability and ownership · 26/30

All 80 room cycles matched on order and quantity, including 40 SIGKILL restarts. Store.swift 1458–1514 commits the turn before extending its snapshot. Lines 1702–1738 settle approvals, replies and task state atomically. The 514-row switch passed in the stamped app tests. The three new cross-reader and limit cases had discovery evidence only at cutoff. No hard power-loss result was available.

Deduction of 4 points for unexecuted or unconfirmed cross-reader cases, power interruption and persistence beyond the controlled queue.

### Migration and restoration · 18/25

LibraryBackup.swift 190–267 stages and validates an upgrade before publication, checks the damaged library again and retains the originals. Named tests cover sibling preservation, incomplete rollback and a failing migration. Two gaps affect the choice of recovery source and the availability of an old-format copy. Physical exhaustion during migration and a full restoration on each supported OS remain unverified.

Deduction of 7 points for the documented backup guarantee, ambiguous recovery origin and incomplete physical rollback evidence.

### Bounded work and cancellation · 15/20

The local gateway overflow test released the queue, mixed traffic ended with zero active and waiting requests, and each of 16 streaming cycles recorded one cancellation. Bridge page and cursor limits are explicit. The bridge reply and event paths lack demonstrated bounds under a slow consumer. Repeated outages, delayed shutdown and real-provider cancellation remain open.

Deduction of 5 points for unproven bridge buffer bounds, network failure recovery and cancellation latency during a stall.

### Lifecycle and diagnostics · 13/15

The saved app tests show draft conflicts and failed writes preventing quit, with retry available. Coordinator.swift 242–317 drains startup, edits and sessions and retires the writer before releasing its lock. The 565-room run completed. No terminal evidence covers sustained fault logging or all shutdown waits under simultaneous device and network failures.

Deduction of 2 points for outstanding shutdown contention and long-duration diagnostic evidence.

### Operational verification · 5/10

The test archive, 22 trial identities, raw room logs, focused checks and portable host suites are independently traceable. A completed full core receipt, the mandatory eight-hour soak and cross-platform customer runs were unavailable in the assigned evidence at cutoff.

Deduction of 5 points for incomplete full-suite, sustained and real-platform verification.

## Evidence and independent checks

All evidence paths below are relative to `projects/board97`. Product source references are relative to `projects/shadowcode-board97`. Swift file names are under `macos/Sources/ShadowCodeKit` unless otherwise qualified.

### Interruption, restart and persistence

I rehashed the six references in `evidence/endurance/scq07-freeze/freeze.json`, checked the ZIP executable against each trial and matched the recorded harness digest to `macos/scripts/room-quit.py`. Each of the 22 start records had the frozen commit, clean state and correct harness and tool digests. The receipt field for uncommitted changes is the literal string “no”. An initial Boolean comparison failed, so I checked the producer at `room-tool.py` lines 151–152 and 338 and verified the actual value in every record.

I checked all 176 per-trial artifact hashes plus the 22 raw run logs. For each profile I compared its raw nanosecond values with the recorded cycle and fill, verified the exit status and independently matched the reopened state. Each quit log included Cancel followed by Quit. Each forced exit recorded signal 9. Every verification exited successfully. The observer reported zero drops throughout.

| Room family under evidence/sc/room | Trials | Quit / kill | Sends | Sends over 50 ms | Longest send |
| --- | ---: | ---: | ---: | ---: | ---: |
| scq07-q, qualification at 10,000 prior messages | 3 | 15 / 15 | 6,900 | 0 | 43.013834 ms |
| scq07-m, diagnostic matrix | 16 | 16 / 16 | 7,360 | 2 | 426.372042 ms |
| scq07-r, histories of 0, 1,000 and 10,000 | 3 | 9 / 9 | 4,140 | 1 | 81.151417 ms |

The three diagnostic delays are visible at `scq07-m-lwiu/run.log:34`, `scq07-m-lwit/run.log:36` and `scq07-r-1000/run.log:116`. They were measured before the subsequent kill. No cause is inferred from their association with the kill group. The separate `runs/opt-scq07-sc-queue/stdout.log:6–8` recorded a 98.202292 ms send at position 273 of a 500-item fill. These observations are retained even where the test exited successfully.

The harness at `macos/scripts/room-quit.py:68–110,276–283,351–368` checks persisted task ownership, transcript, dispatch order, marker and approval state. I reviewed that logic and replayed the saved output. I did not independently reopen the databases. The app probe at `macos/Sources/ShadowCode/RoomProbe.swift:80–126,206–247` kills only after settlement and stream cancellation. The verify branch reports the recovered counts. The distinct Resume Paused flow requires its own evidence. Zero writes here means the fixture's proposed note was absent.

### Paused queue and ownership

`Coordinator/Coordinator.swift:1002–1005` delegates to the writer for a short read and otherwise uses the display connection. `Persistence/Store.swift:1041–1129,1344–1390` checks the writer's data version and transaction state, rejects pending task additions or mixed states for the large paused cache, and reads fresh bounded rows under a single read transaction. The special path above 512 messages checks a maximum of 1,024 rows and 1 MiB across three payload columns. I do not assume a global memory cap. The fallback, task mutation hook in `Persistence/SQLite.swift:164–171`, and commit-before-cache order reduce stale-read risk.

`evidence/sc/runs/opt-scq07-sc-shots/stdout.log:55–57` shows selection and load after returning in 0.055088833 seconds, with 514 messages, 514 tasks in the room and 514 global matches. The test also checks body order and task IDs in `macos/Tests/ShadowCodeAppTests/AppTests.swift:451–466`. The pinned reader, other-writer edits and size boundaries in `macos/Tests/ShadowCodeKitTests/DisplaySnapshotTests.swift:348–466` appear at inventory lines 1090–1091 and 1097. The live `sc_6f5e7957_f433_001-core` lacked a terminal result at cutoff. Discovery alone earns no execution credit.

### Restoration, lifecycle and failure handling

- `Persistence/LibraryRepair.swift:21–65,82–135` checks file identity, link count, fingerprints and the pending repair record. `Persistence/LibraryBackup.swift:128–179,221–267,316–378` inspects a private image, retains uncertain WAL input, verifies schema and stages the replacement. `Persistence/RecoveryCopy.swift:33–78` commits a saved-edit event and link together and revalidates identity on reveal.
- `evidence/sc/runs/scq07-named/stdout.log:24–29,62–63` records sibling preservation, a simulated incomplete rollback, migration failure and fallback from an unreadable selection. The rollback test calls the publication helper directly. It cannot establish successful recovery from a physical volume failure.
- `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift:28–62` checks submissions, in-progress work and drafts before quit. `Model/AppModel.swift:1188–1202` waits for deliveries and unsaved text. `Coordinator/Coordinator.swift:242–325,1341–1367` coalesces shutdown and retries and offers another save before discarding live reply bodies. `Persistence/Store.swift:349–368,1415–1429` disables late writes and checks retry lineage. The stamped log at lines 25, 244, 340, 771 and 962–970 covers late setup checks, draft conflicts, write retry and startup recovery. The exit backtrace after line 1003 comes from the test runner's explicit exit probe in `AppTests.swift:11–27`. It is not evidence of a customer crash.
- `Bridge/ShadowBridge.swift:190–193,470–536,702–739,776–824` limits page attempts, retires stale sessions and records events with their cursors. Named tests at lines 5–13 exercise rejected replies and stuck cursors. `Bridge/MCPClient.swift:106–125,183–207,303–349` configures timeouts, obtains the entire ordinary response before parsing and supplies events via an asynchronous stream. See the unverified load concern below.
- `evidence/sc/runs/opt-scq07-sc-stress/stdout.log:6–15,76–85` records 272 requests over three short rounds, gateway overflow recovery, 565 rooms, 1,695 turns, 142 undo operations, and a separate mixed run with 150 successes, 39 cancellations and zero active, waiting or open at its end. The export log at lines 5–8 confirms the ordered export test above 100,000 messages. Stamped skips at lines 826 and 863 have separate benchmark passes at `opt-scq07-sc-bench/stdout.log:73,101`.
- Portable `native/core/src/data.rs:584–630,743–770,1277–1455` flushes backup directories, preserves an incomplete rollback marker and checks staged files. I summed the 95 terminal Rust summaries in `sc_6f5e7957_f433_001-legacy/stdout.log`. Lines 212–218, 232, 408–410, 536–540 and 1007–1028 cover backup ownership, failed sync and rollback, retry timing and restoration. The silent-download case passed separately in `sc_6f5e7957_f433_001-loopback/stdout.log:5–7`. Host results do not establish Windows or Linux filesystem behavior.

## Confirmed defects

### R07-01 · P2 medium · Migration and rollback assurance

**Evidence.** `README.md:285–294` says ShadowCode copies the library before an update changes its format. `Persistence/LibraryBackup.swift:93–96` rejects insufficient space. `Persistence/Store.swift:223–239,401–411` logs the backup error and proceeds with independently committed migrations. The exact source fixture in `macos/Tests/ShadowCodeKitTests/LibraryStorageTests.swift:333–338,408–414` explicitly expects version 8 and no copy. This is a confirmed source and documentation discrepancy. I did not execute the fixture or fill a disk.

**Steps and expectation.** Use a disposable version 7 library with a room. Report only 1,000 bytes through the backup space probe while retaining capacity for the schema change. Open it, inspect its schema and list copies. The documented behavior implies an old-format recovery copy before conversion, or an explicit warning if one could not be made.

**Actual and impact.** The caught error goes to the log. Conversion can still succeed without an old-format copy. A person relying on the promise could have no fallback after a later problem. The fixture retains the room. There is no evidence of deleted messages. The manual downgrade guidance in `docs/USER_GUIDE.md:107` mitigates the risk for readers who made an independent copy.

**Correction and verification.** Explain the space condition in the README, persist a visible warning and offer a retry or a deliberate decision to continue when protection fails. Check backup denial, actual volume exhaustion, a failed later migration step, recovery on a subsequent launch and a successful retry with no rotation of unrelated copies. Verify old-version readability of the retained copy and compare room data.

### R07-02 · P3 low · Recovery source identification

**Evidence.** `Persistence/LibraryBackup.swift:25–35,60–78` lists by canonical name and file metadata, while ownership checks apply to rotation. `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift:94–101,140–143` and `Views/RootView.swift:94–106` attribute the offered file to ShadowCode. `macos/Tests/ShadowCodeAppTests/SnapshotTests.swift:150–159` creates a zero-byte, unmarked matching file. The stamped log at lines 934–936 records this rendering. I viewed the saved `recovery-compact-light.png` and confirmed the attribution. Its observed digest was `8add3b9203efe848591ecfcdb17341d6336a627f7b0c884f0f10bf5cb5b7f03c`. The saved plan points to that shot directory. I found no individual freeze hash for this PNG, so the image only corroborates the code.

**Steps and expectation.** Use the snapshot fixture with an unreadable primary and only an empty, date-named sibling. Inspect the recovery prompt. Expect a candidate copy with unverified origin and a clear explanation of when validation occurs.

**Actual and impact.** The screen calls it “a copy that ShadowCode made” before reading it. A person choosing recovery can mistake a filename for proof of origin. Validation still rejects an invalid database. The stamped tests at lines 968–970 show restoration with originals retained and fallback after a changed selection. No destructive restore was observed.

**Correction and verification.** Label unmarked copies as unverified and distinguish source from format validity. Preserve legacy recovery and offer selection among valid copies. Repeat with a marked backup, an empty file, a valid unmarked legacy copy and a differently sourced valid library with a later filename. Verify rejection, explanation, fallback and preservation.

## Fresh adverse cases

- Executed independent replay. For every send above 50 ms, locate its cycle in raw logs and check the actual subsequent signal, reopen status and recovery markers. All three room outliers were first sends in diagnostic kill cycles and recovered.
- Executed independent replay. Cross the 16 concurrent stream cases with graceful and forced exit separately. Each half had eight cycles with one recorded cancellation, zero observer drops and 230 paused jobs on reopening.
- Designed only. Start a schema 6 upgrade with too little reported backup space but room for step 7. Inject failure in step 8 and reopen twice. Compare the original, intermediate schema, older retained copies, eligibility for rollback and any visible warning.
- Designed only. Place an unmarked later-dated valid library from a second disposable project beside an older managed copy, then damage the primary. Inspect source descriptions, choice of copy, confirmation and preserved files without publishing anything.
- Designed only. Keep an event stream active while another ordinary request delivers data slowly and the store is busy. Quit while reconnecting. Bound memory, shutdown time and cursor continuity and verify one application per event after relaunch.

## Remaining uncertainty and recommendation

The ordinary bridge call reads a whole response. The event producer can continue yielding while the receiver waits on a thread lookup or a store commit. I saw no candidate evidence of a memory ceiling for that combination. I did not observe exhaustion or a hang. Measure outstanding events, buffered bytes and cancellation time under controlled slow replies and blocked writes. Verify recovery from the last committed cursor if a bound is reached.

A process kill after queue settlement does not exercise device power loss, a physical full disk, removal during a repair rename, or interruption between migration steps. Run controlled volume and reader-contention tests with independent byte comparisons and reopen checks. Include the 512/513 and 1,024/1,025 transitions, a concurrent pin and plan edit, mixed completed and paused work, and retry after repeated shutdown.

- R07-01 remains open at P2. Make the migration backup policy truthful and verify the low-space path.
- Verify R07-02 recovery provenance and address the misleading confirmation.
- Require complete exact-candidate core, app, shipped-style, package and workflow records with skip reconciliation, including new paused-reader tests.
- Require a terminal eight-hour active endurance trace with external process checks, recovery and operational fault exercises.
- Retain required provider, supported-platform, accessibility, hosted, distribution and remaining frozen release gates pending independent proof.

The score reflects my reliability judgment. I place particular value on knowing whether a rollback copy exists and which library a user is about to restore. No visual preference affected scoring. No fixes, future tests or previous builds received credit. The independent gate remains separate from this review.

---

# ShadowCode · 25 December 2026 · Reliability · Nathan Brooks

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

## Nathan Brooks · Independent reliability verification · 25 December

**91/100, up from 60. Verification incomplete.** The original rubric gives durability and ownership 28/30 (+18, guarded cleanup), migration and restoration 23/25 (+10, retention and rollback reproduced), bounded work and cancellation 17/20 (+1, project request ceiling), lifecycle and diagnostics 14/15 (unchanged, recovery advice improved but combined faults remain), operational verification 9/10 (+2, real SQLite and startup tests). Scope is the local working diff on 2b883589. Paths start at macos/.

- **SC25-01 verified.** Sources/ShadowCodeKit/Persistence/LibraryBackup.swift:24–81 and SQLite.swift:425–454 require a regular, marked UUID staging file for sweeping, use exclusive creation, and avoid recursive removal. In scratch/board25/logs/sc-sre-final:111–114 the marked abandoned copy was removed and unowned files and directories survived. Unmarked legacy partials remain by design.
- **SC25-02 verified.** Store.swift:199–211 defers pruning until migration succeeds. Tests/ShadowCodeKitTests/LibraryStorageTests.swift:475–489 seeds three backups, forces four failed migrations and verifies all three and schema 7 remain. The test passed at sc-sre-final:117–118 alongside successful restore and fourth-copy rotation.
- **SC25-04 verified for the reported fault.** LibraryBackup.swift:123–139 reports the retained filename when rollback fails. ShadowCodeScene.swift:140–148 restricts unchanged wording to rejected copies. The earlier sc-recovery:160 failed the damaged-copy wording assertion. The corrected runner passed that assertion at sc-sre-final:16 and the injected publication plus WAL failure at lines 115–116. A second check of backup readability is still a proxy for failure stage. Simultaneous loss of access to the backup during rollback needs a separate drill.
- **Performance challenge.** SC25-03 is substantiated. Bridge/ShadowBridge.swift:367–386 limits cursor cycles and requests. Logs/sc-bridge:86–92,138,154 record three stalled cases, archived filtering and 32 kit plus 5 app passes. A page count does not bound single-response memory or total elapsed time. MCPClient.swift:184–199 still buffers responses. At 1,000 projects a nonterminal page returns a partial result. Test that boundary and cache behavior separately before claiming complete refresh. Coordinator timings do not establish UI resumption.

**Independent runs.** The shared SwiftPM lock blocked sc-sre-second. I stopped only that redundant waiter and used the rebuilt Swift testing bundles directly. Two sandboxed attempts failed scratch checksum file creation at LibraryStorageTests.swift:295. The identical full filter outside the sandbox passed 13 startup and 28 storage/recovery tests, exit 0, sc-sre-final:31–32,99–120. Checksum growth was 8 MB for 512 MB. These are targeted results. Abrupt process death mid-restore, rollback to an older signed app, live network pressure and the complete shipped suite remain outside this pass.

## Independent intake

# Nathan Brooks · Site Reliability Engineering · ShadowCode 2b883589

## Executive summary
Migration writes are transactional, but the backup lifecycle can remove unrelated files and old recovery points. One restore failure path also hides partial rollback. Paths below start in macos/.

## Initial score and acceptance criteria
**60/100.** Durability and ownership 10/30 (transactional writes, unsafe cleanup). Migration and restoration 13/25 (checked copy, premature pruning and incomplete rollback). Bounded work and cancellation 16/20 (gateway cap, MCP pages bounded, response buffering open). Lifecycle and diagnostics 14/15 (startup guidance, misleading failure path). Operational verification 7/10 (disposable failure probes, no full restart drill). Full credit requires preserving unrelated data and all prior recovery points through failure, bounded operations, accurate diagnostics and successful fault drills. Keep these weights across rounds.

## Areas inspected and evidence
Store migrations and WAL control, preflight, retention, startup repair, recovery copies, inference and bridge limits. Sources/ShadowCodeKit/Persistence/Store.swift:346–357 and SQLite.swift:318–328 show per-step transactions. LibraryBackup.swift:42–52,79–90 checks space, integrity and locks. RecoveryCopy.swift:53–58 pairs metadata with activity. Sources/ShadowCodeKit/Inference/Gateway.swift:706–740 cancels and caps non-streaming replies. Bridge/MCPClient.swift:243–261 bounds pagination.

## Confirmed deficiencies and recommended corrections
1. **P0 · Unrelated directory removed.** During an upgrade, LibraryBackup.swift:38–39 recursively removes all names beginning with the database name plus `.partial-` before checking space. A disposable sibling `library.db.partial-notes/keep.txt` vanished. Generated partials use eight hex characters at line 46. Limit cleanup to known regular staging files, never arbitrary directories or nonmatching names. Apply type checks to rotation at lines 24–32,53 too. Impact requires a naming collision inside the library folder. No real customer data was touched.
2. **P1 · Lost recovery point on migration failure.** Seed three backups, then fail a schema upgrade before its first commit. LibraryBackup.swift:53 evicts the oldest on creation. Store.swift:206–209 then removes the new copy. Three become two despite unchanged schema. Delay rotation until successful migration. Preserve the pre-upgrade copy on partial progress. Tests/ShadowCodeKitTests/LibraryStorageTests.swift:432–440 seeds only one copy.
3. **P2 · Incomplete rollback can be reported as unchanged.** LibraryBackup.swift:90–98 ignores failures moving damaged sidecars and database back after publication fails. Sources/ShadowCodeApp/ShadowCodeScene.swift:140–146 claims unchanged if the main path exists even if WAL restoration failed. Track failed moves and report the quarantine filename with recovery instructions, as Store.swift:391–398 does for quarantine. Avoid declaring an unchanged library on uncertain rollback. Source-confirmed path, double failure not injected.

## Potential concerns requiring verification
MCPClient.swift:184–198 collects a complete response before Support/JSONValue.swift:63 applies its limit. Measure long-lived and oversized JSON and SSE replies with a local fixture before deciding the appropriate streaming cap.

## Required tests, verification coverage and unverified areas
The isolated Swift probe in workspace scratch/board25/sre07/check-retention.py extracted the real backup and migration control flow with a stub database, stub integrity verification and injected migration failure. Real scratch filesystem result was three backups before, two after, oldest and unrelated marker both absent. No app launched. Repeat with SQLite, three distinct generations, a forced v7 conflict, a successful fourth backup, unrelated files, symlinks and directories. Inject publication plus individual WAL/SHM rollback failures and inspect alerts. Run library tests, interrupted restart, full-disk and older build rollback drills. End-to-end recovery, shipped interface and remote services remain unverified here.

## Initial release recommendation
**Reject. Verification incomplete.** Preservation and recovery tests are mandatory before reconsideration.

---

## Earlier board record

# ShadowCode: Reliability Review

Reviewer 07, Nathan Brooks, Site Reliability Engineering Director. Round 1. Scope: the Mac app in `macos/`.

## 1. Executive summary

ShadowCode protects user files and its library unusually well. File replacement is a guarded swap that keeps a rescue copy, library changes are transactional, a newer library is refused instead of altered, and interrupted tasks are settled at the next launch.

The weak points come after something fails. If the library refuses every write during a turn, the task stays "running" with no error, and Stop cannot clear it until the app is reopened. The Mac app keeps no backup of its library, although its damage screen tells people to restore one. Sleep also counts against a task's time limit, and nothing keeps the Mac awake while agents work.

Score: **80 / 100**. No P0 or P1 found. Three P2 and three P3 defects confirmed.

## 2. Scoring criteria (locked) and initial score

| Criterion | Weight | Score | Reason |
| --- | ---: | ---: | --- |
| Data integrity and atomic writes | 25 | 24 | Transactions, guarded swaps, rescue copies, staged installs. Loses a point for C4's false record. |
| Failure surfacing and resource exhaustion | 20 | 15 | Clear "full" and "damaged" messages at open and send. A refused write during a turn is swallowed (C1). |
| Crash and interrupted-work recovery | 20 | 17 | Relaunch settles tasks correctly. C1 needs a relaunch; C6 leaves folders behind. |
| Lifecycle: quit, sleep, wake | 10 | 6 | Quit is careful. Sleep is not handled (C2). |
| Backup, migration and rollback | 15 | 10 | Newer schemas are refused and migrations are transactional. No library backup and no copy before migration (C3). |
| Network, timeouts and retry | 5 | 4 | Bounded timeouts and restarts. An interrupted model download starts again from zero. |
| Diagnostics and recovery documentation | 5 | 4 | The README covers full, newer and damaged libraries, but not how to back up. |
| **Total** | **100** | **80** | |

Out-of-scope checks carry no weight, so nothing needed redistribution.

## 3. Areas inspected

SQLite wrapper, store and migrations; most of the coordinator; guarded replace, retired files and recovery copies; helper-process handling and the watchdog; model downloads; runtime installs; startup, export and quit paths; deadlines; recovery documentation. The local model provider and gateway were checked by search for timeouts and restarts, not read in full.

## 4. Evidence collected

- **Executed, library refuses all writes.** A small program linked to the built app library used a disposable library and a fake agent. SQLite's `query_only` made every write fail mid-turn, then writes were allowed again. Result: 8 s after the failure, `running` with no reason; 2 s after recovery, `running`; 13 s after Stop, `running`; after relaunch, `failed`.
- **Executed, library at its size limit.** The same program capped the page count instead. The task correctly became `failed` with "The ShadowCode library or its disk is full." The reply kept only 8 characters and stayed marked incomplete.
- **Not executed:** a truly full volume. The automated permission check blocked a run that would have filled a 16 MB disposable disk image. It was not attempted another way.
- **Coordinator's baseline:** the kit suite ran 483 tests with one failure, `activityShowsSandboxedCommandsAndBlanketAccessDeclines` (OpenInterpreterTests.swift:257). The app suite ran 89 tests and passed. The room probe reported 230 paused, 1 interrupted, and no writes.
- **Reviewer's test batch:** reliability-related suites. The kit part ran 133 tests with one failure, the same test as in the baseline. The app part ran 4 tests and passed. The coordinator attributes that failure to the temporary folder path used by the board: the test compares exact paths. It is not counted as a product defect here.
- No screens were viewed. Statements about the interface come from source.

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Defect |
| --- | --- | --- | --- | --- |
| SRE-C1 | P2 | Failure handling | Coordinator.swift:1498-1518, 1072-1073 | A task sticks at "running" when its failure cannot be saved, and Stop does nothing |
| SRE-C2 | P2 | Lifecycle | Coordinator.swift:1378-1382; DeadlineScheduler.swift | Sleep uses up a task's time limit, and nothing prevents idle sleep during work |
| SRE-C3 | P2 | Backup and recovery | ShadowCodeScene.swift:83; Store.swift:249-260 | Damage advice says to restore a copy the Mac app never makes or explains |
| SRE-C4 | P3 | Recovery accuracy | Coordinator.swift:1967-1975 | An unreadable file is recorded as successfully written |
| SRE-C5 | P3 | Storage | Coordinator.swift:2177-2178 | A failed model deletion is hidden and its file is forgotten |
| SRE-C6 | P3 | Interrupted install | RuntimeInstall.swift:151, 236, 276-296 | A force quit can leave partial folders, or remove the working runtime |

### SRE-C1
- **Evidence:** executed, see section 4.
- **Reproduction:** start a turn, make all library writes fail, let the agent send text, restore writes, then choose Stop.
- **Expected:** the task ends with a visible reason once writes work, or Stop ends it.
- **Actual:** it stays "running" until relaunch.
- **Impact:** a false status and a dead Stop button. Room actions that require idle agents stay blocked. A new message in the same room did succeed.
- **Limits:** proven when every write is refused. At SQLite's own size limit the failure was recorded properly. Which of the two a full disk produces is unverified.
- **Root cause:** every write in the error handler uses `try?`. The run is then removed, so `abandon` returns early because no run exists.
- **Smallest complete correction:** keep the unsaved outcome in memory, show an error, and retry the save. Make Stop settle a running task that has no live run.
- **Regression test:** the executed sequence above, asserting a terminal state without a relaunch.

### SRE-C2
- **Evidence:** complete code trace. The deadline uses `ContinuousClock`, which advances during sleep. A search of the Mac sources found no sleep assertion and no sleep or wake observer.
- **Reproduction (traced):** with the default 15-minute limit, start a task, let the Mac sleep for 20 minutes, then wake it.
- **Expected:** the limit measures working time, and idle sleep does not interrupt active work.
- **Actual:** on wake the task fails with "Stopped at the time limit of 15 minutes."
- **Impact:** unattended work, a core use, stops and gives a misleading reason. Raising the limit in settings helps only partly.
- **Root cause:** one wall-clock deadline covers both agent work and suspended time.
- **Smallest complete correction:** hold an idle-sleep activity while a task runs, use a suspending clock for the work limit, and keep the continuous clock for approval expiry.
- **Regression test:** inject a clock and advance suspended time; the task must keep its remaining budget. Assert the activity begins and ends with running work.

### SRE-C3
- **Evidence:** the startup text at line 83 says "Restore a known good copy." The Mac sources contain no library backup or restore. The backup guide covers the 2.x app. Migrations run without first copying the library.
- **Reproduction (traced):** open a library that fails its integrity check.
- **Expected:** a recent copy to restore, or instructions for making one.
- **Actual:** unless the person has an outside backup, the only offer is to move the library aside and start empty.
- **Impact:** all rooms, messages and memory are lost to the app. Likelihood is low; the consequence is large.
- **Root cause:** recovery was designed around preserving the damaged file, not around having a good one.
- **Smallest complete correction:** use SQLite's backup function to keep a small rotation of verified copies, always make one before migration, and offer restore on the damage screen.
- **Regression test:** damage a library, restore the latest copy, and compare rooms and messages.

### SRE-C4
- **Evidence:** a failed read gives no data, which does not equal the original text, so the code takes the "was written" branch.
- **Reproduction (traced):** stop during a conflict resolution, then reopen with the project folder unavailable.
- **Expected / actual:** "could not be checked" / "was written before ShadowCode stopped. Undo is available."
- **Impact:** a false recovery record in a rare case.
- **Correction:** treat a read failure as unknown and leave the record pending.
- **Regression test:** reconcile with a missing file; the record must stay pending.

### SRE-C5
- **Evidence:** the file removal uses `try?`, then the database record is deleted regardless.
- **Reproduction (traced):** delete a model whose file cannot be removed.
- **Expected / actual:** an error with the model still listed / the model disappears and its multi-gigabyte file remains.
- **Correction:** stop on any removal error except "file not found."
- **Regression test:** delete from a read-only models folder and assert an error and a kept record.

### SRE-C6
- **Evidence:** staging folders are removed only by the same run's error handler. A search found no cleanup at launch or at the next install. Replacement uses two moves, so stopping between them leaves only the `.old-` folder.
- **Reproduction (traced):** force quit during installation, or between the two moves.
- **Expected / actual:** leftovers removed and the old runtime restored / leftovers stay, or the agent appears uninstalled.
- **Impact:** wasted space, or a reinstall.
- **Correction:** at the next install, restore an `.old-` folder when the destination is missing and remove stale partial folders.
- **Regression test:** seed both leftover states and run the reconciliation.

## 6. Concerns needing verification

- A truly full volume during a turn may behave like either case in section 4.
- When a turn fails because the library is full, unsaved reply text is lost. The amount depends on the save interval.
- If expiring an approval fails in the database, the waiting agent is not answered until the task deadline (Coordinator.swift:1667-1668).
- Two copies of the app opening one library may mark each other's tasks as interrupted. No single-instance check was found.
- In the damage test's output, one of five libraries with overwritten pages opened without an error. Whether its content had changed was not checked.

## 7. Preferences and P4 enhancements

- Resume interrupted model downloads.
- State in the README that time waiting for approval counts toward the task limit.

## 8. Required tests

1. SRE-C1 sequence with all writes refused, and with the size limit.
2. Suspended-time test for deadlines, and the idle-sleep activity.
3. Backup, damage and restore round trip, including a copy before migration.
4. Conflict reconciliation with an unreadable file.
5. Failed model deletion.
6. Leftover runtime folders after an interrupted install.

## 9. Unverified areas

- In scope but not fully covered: bridge reconnection, agent-session timeouts, Keychain failures, document creation and diagnostics export.
- Out of scope: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review, first-time users.

## 10. Initial release recommendation

**Reject for now (80, below 95).** No data-loss blocker was found. Correct C1, C2 and C3 and add their tests before the next round.

## Round 2 (final)

Version reviewed: `9ab34eae`. Same criteria and weights as Round 1. No separate Round 2 section was written for the earlier merge, so Round 1 is the comparison.

Score: **94 / 100** (Round 1: 80). No P0, P1 or P2 is open in this area. One P3 defect was confirmed. No decision that belongs to the owner costs points here, and none are held because GitHub has not run this version.

### Score

| Criterion | Weight | Round 1 | Final | Reason |
| --- | ---: | ---: | ---: | --- |
| Data integrity and atomic writes | 25 | 24 | 25 | An unreadable file is no longer recorded as written. Two copies can no longer change one library. |
| Failure surfacing and resource exhaustion | 20 | 15 | 18 | An unsaved ending is kept, reported and saved later. SRE-C7 and the full-disk gap remain. |
| Crash and interrupted-work recovery | 20 | 17 | 20 | Start after a kill, Retry and interrupted installs all recover correctly. |
| Lifecycle: quit, sleep, wake | 10 | 6 | 9 | The limit counts working time and idle sleep is held off. No real sleep was tried. |
| Backup, migration and rollback | 15 | 10 | 13 | Checked copies before a format change, and a restore that asks first. No copy exists between format changes. |
| Network, timeouts and retry | 5 | 4 | 5 | The one point was for resuming model downloads, which section 7 lists as an enhancement. Such ideas cost nothing in this round. |
| Diagnostics and recovery documentation | 5 | 4 | 4 | The README advises keeping backups but does not say how. |
| **Total** | **100** | **80** | **94** | |

### Remaining deductions

| Points | Reason | What would restore them |
| ---: | --- | --- |
| 1 | SRE-C7: a request whose expiry can't be saved is never answered | Answer the agent even when saving fails, and test it |
| 1 | A truly full disk during a turn has not been run. Only refused writes and the library's size limit were. | One run on a small disposable volume |
| 1 | No real sleep and wake was run | One supervised sleep longer than a task's limit |
| 2 | Copies are made only when the format changes. A person whose library already has the current format has none, so the damage screen has nothing to restore. | Also make a checked copy now and then, for example weekly at launch |
| 1 | The README says "keep your own backups" but not how | Two sentences: quit ShadowCode, then copy the whole data folder |

### Results

Tests: 136 selected tests passed in both test folders. The first run ended with status 1 because another build had locked the build database; the second ended with 0. The coordinator's complete check also passed: 619 engine tests, 212 app tests, 214 app tests in the shipped control style, the start check, and the room probe.

"Own program" below is a small program linked to the built engine. It used a temporary folder, keys in memory and scripted agents.

| ID | Result | Evidence |
| --- | --- | --- |
| SC-001 | VERIFIED | Names of the failing lengths, with multi-part characters, gave unique copies within 80 characters. The number is never cut. |
| SC-003 | VERIFIED | Own program: an edit was approved, then the process was killed before writing. Retry showed the card again, and approving it wrote the file. |
| SC-011 | VERIFIED | Every known ending has a test. An unknown one becomes Failed. |
| SC-012 | VERIFIED | A long message is shortened and the older ones that fit are kept. The room says so. |
| SC-014 | VERIFIED | The Round 1 sequence was repeated. The task ended after writes returned. Quitting during the fault did not hang, and the next start marked the task as failed. |
| SC-017 | VERIFIED | Tested with a controlled clock and with the system's own list of sleep holds. A real sleep was not run. |
| SC-018 | VERIFIED | Copy, damage and restore tests passed. The screen no longer promises a copy that does not exist. |
| SC-056 | VERIFIED | A model whose file can't be removed stays listed. A missing file still clears the record. |
| SC-058 | VERIFIED | Both leftover states were tested, for launch and for the next install. A running install is protected. |
| SC-083 | VERIFIED | The released identifier is refused with a private library, a private home or an empty home value. The real released app was not started. |
| SC-089 | VERIFIED | A start that may not use them takes no shortcut and adds no menu bar item. The scripts set the variable. |
| SC-092 | VERIFIED | Own program, two processes: the second was refused; after a kill the library opened at once and recovered; it opened again after a normal quit. |

### New defect

**SRE-C7 (P3): a request that can't be recorded as expired leaves its agent waiting.** `Coordinator.swift`, `expire`. This was a concern in section 6. It is now confirmed, and it was there before these corrections.

- **Reproduction (executed):** open a card with a 1-second expiry, refuse all library writes for 2 seconds, then allow them again.
- **Expected:** the agent is told no and the card closes.
- **Actual:** 20 seconds later the task still waited and the card was still open. Deny was refused with "This request expired." The agent had heard nothing. Stop did end it.
- **Why:** `try?` drops the failed save and returns before the agent is answered. Nothing tries again.
- **Impact:** a card that can't be answered, until Stop or the task's time limit. It needs a failed write at the moment of expiry, so it is unlikely. Nothing is approved and no data is lost.
- **Smallest correction:** deliver the refusal even when saving fails. `requestApproval` already tries the save again afterwards.

### Not checked

- A real sleep and wake, a truly full disk, network drives, and power loss.
- Two packaged app copies side by side. The lock was tested with two processes that use the real engine.
- The exit status of the real released app when it refuses to start.
- Real agents, the bridge against a live service, and Keychain failures.

### Recommendation

**Conditionally ready from a reliability point of view; one point below 95.** Nothing found here blocks a release. Correcting SRE-C7 with a test, or adding the backup instructions, would bring the score to 95.

## After Round 2

Versions reviewed: `c1f279d4`, compared with `9ab34eae`, then `dc3909e3` for SRE-C8 and the backup text. Same criteria and weights. Score at `dc3909e3`: **96 / 100** (Round 2: 94; `c1f279d4`: 94.5). No defect is open in this area. SRE-C7 and SRE-C8 are corrected.

### Score

| Criterion | Weight | Round 2 | Now | Reason |
| --- | ---: | ---: | ---: | --- |
| Data integrity and atomic writes | 25 | 25 | 25 | No fault found. |
| Failure surfacing and resource exhaustion | 20 | 18 | 19 | SRE-C7 is corrected. SRE-C8, found at `c1f279d4`, is corrected too. |
| Crash and interrupted-work recovery | 20 | 20 | 20 | Kills around an approval, an unsaved ending and adding a project all recovered. |
| Lifecycle: quit, sleep, wake | 10 | 9 | 9 | No real sleep was run. |
| Backup, migration and rollback | 15 | 13 | 13 | Unchanged: no copy is made between format changes. |
| Network, timeouts and retry | 5 | 5 | 5 | Not tested again. |
| Diagnostics and recovery documentation | 5 | 4 | 5 | The README now says how to back up and go back, and the steps work. |
| **Total** | **100** | **94** | **96** | |

### Results at `c1f279d4`

Project tests: 115 passed in two groups, covering approvals, recovery, endings, storage, search, room lifecycle and start failures. The 14 room-quit script tests passed. "Own program" is a small program linked to the built engine, with temporary folders, keys in memory and scripted agents. It ran three times with the same results.

| Item | Result | Evidence |
| --- | --- | --- |
| SC-108, SRE-C7 (`cc9f4693`) | VERIFIED | My Round 2 sequence again: with saving refused, the agent was told no at the 1-second expiry. A withdrawn card took about 0.02 s. The card could not be approved, and it was recorded as expired once saving worked. Stop and Quit during the fault ended cleanly. |
| SC-108 (`5330c0f1`) | VERIFIED | The project's 40-round race test passed. In 24 kills around Approve, no file was written without a recorded approval, and no card was open at the next start. One kill left an approval recorded and no file written. Retry covers that case. |
| SC-108 (`c75d5707`) | VERIFIED | The project's test passed. In my run, three questions during one fault gave no permission and left no card behind. |
| Killed with an unsaved ending | VERIFIED | The agent heard no, then the process was killed. The next start recorded the card as expired. |
| SC-105 (`8b0178d3`, `e1c34487`) | VERIFIED | 40 of 40 new messages were found as soon as they were saved. The slowest save beside constant searches of 4,000 long messages took 8 ms in the first run. Search still worked while saving failed, and it did not find a deleted room's message. The Burmese, Kannada and Sinhala cases rest on the project's tests. |
| SC-106 (`c58303ab`) | VERIFIED | A 400 MB sparse file added 8 MB of memory in the first run, and its checksum matched the system tool's. A cancelled check stopped. |
| CPO-C9 (`75626722`) | VERIFIED, with a new fault (SRE-C8) | 60 opens at once in six spellings gave one project, and another folder got its own. With saving refused, nothing was added. After 8 kills while adding, there was one project. |
| Room-quit script and probe (`5d88d77b`) | VERIFIED | I packaged this version as the test probe. Quit, kill and resume passed with 100 queued turns behind 1,000 earlier messages of 1,000 characters. The run with 230 turns under load and all seven slow-save cases also passed. |

In two of my cases the agent also replied while saving was refused. Those tasks ended as Failed with the database error, and the reply was kept in the room. My program expected Succeeded. I do not count this as a defect, because the message is true.

### Defect found at `c1f279d4`, now corrected

**SRE-C8 (P3, corrected in `10449dff`): opening any folder makes every save wait for the slowest project drive.** `Store.swift`, `workspace(for:name:)`, and `Workspace.isAt` in `Models.swift`. New in `75626722`.

- **Reproduction (executed, simulated drive):** in my own program, a check of one project's folder was made to take 3 seconds, as a slow network drive might. I then opened an unrelated folder and saved a message 0.2 seconds later.
- **Expected:** the message is saved at once.
- **Actual:** the save took 2.8 seconds.
- **Why:** the store now asks the disk about every project's folder, and nothing else can be saved meanwhile. The same commit moves this check off the main thread in `AppModel.openProject`, for the same reason, but the store does it again.
- **Impact:** with a project on a slow or unreachable network drive, opening a folder holds up messages, approvals and task endings until the drive answers. Nothing is lost.
- **Smallest correction:** compare the folders before entering the store. Then, in the one step that adds the project, look again only for the paths already found and for projects added since.

### Corrections checked at `dc3909e3`

Project tests: 58 passed in two groups (storage, handoff, recovery, projects and start failures), among them the three written for these changes. An earlier run of mine with a wider choice of tests was stopped partway, because I had deleted its build folder while it was still running. It is not counted. My own program ran its project and backup cases three times with the same results, and its earlier full run once more.

| Item | Result | Evidence |
| --- | --- | --- |
| SRE-C8, CTO-C7: slow drive | VERIFIED | The same case again, with one project's folder taking 3 seconds to answer. A message was saved in under 1 ms (2.8 s before), and a whole agent turn took 0.02 s meanwhile. Only the opening itself waited, for 3 s. |
| Exact path | VERIFIED | Opening both known folders again asked the slow drive nothing and took under 1 ms. |
| Simultaneous adds | VERIFIED | 200 opens at once of 40 folders, each in five spellings, while another project was removed: one project for each folder, in 0.15 s. 60 opens of one folder in six spellings also gave one project, as did 8 kills while adding. |
| Endless loop | None found | The look-up repeats only when a project was added since the last look, so each repeat needs another real addition. It can't repeat by itself. |
| Removed while comparing | VERIFIED | When the matching project was removed in between, one new project was added, and the next opening found it. |
| README backup steps | VERIFIED | Files only, with a temporary data folder: closed the library, copied the whole folder, removed a project with its room, closed, and put the copy back. Messages, memories, projects and agents were the same as before, and the integrity check passed. |

The first two approval cases still print a failure in my program, for the reason given above. That is my program's expectation, not a defect.

Two notes, with no points taken:

- Appearance, notification and shortcut choices are in the preferences file, not in the backed-up folder. The uninstall text says where that file is. The backup text could say that these choices aren't included.
- From reading only: `Coordinator.addWorkspace` still checks that the chosen folder exists on the coordinator itself. If that same folder's drive stops answering at that moment, other work would wait. This is older than these corrections, and I didn't run it.

### Remaining deductions

| Points | Kind | Reason |
| ---: | --- | --- |
| 2 | Code | No checked copy is made between format changes, so the damage screen may have nothing to restore |
| 1 | Owner | A truly full disk during a turn has not been run. The rules forbid it, so the owner would have to allow a small disposable volume. |
| 1 | Owner | No real sleep and wake was run. It needs one supervised sleep longer than a task's limit. |

### Not checked

- The backup steps with the app itself, or a copy made by the Finder to another disk. I copied the folder with the system's file copy on one disk.
- A real network drive, a full disk, a real sleep, power loss, real agents and Keychain failures. My runs with the library at its own size limit still managed to save the card's ending, so they did not test a refusal. The refused writes did.
- The rest of the changes in this range (path rules, setup, text and accessibility) belong to other reviewers. I read parts of them only.

### Recommendation

**Ready from a reliability point of view, at 96.** No defect is open in this area. Of the 4 points left, 2 need code (a checked copy between format changes) and 2 need the owner (a full disk and a real sleep).

## Final review, ef06da3b and fbc0b89f

Added from the reviewer's own record on 23 December 2026. The score, 95.5, replaces the one above.

Reviewed at `ef06da3b`, 23 December 2026, compared with `dc3909e3`. I built and ran my own copy.

**Score: 95.5 / 100 (96 at `dc3909e3`). Recommendation: ready from a reliability point of view.** No P0, P1 or P2 was found. There is one new P3, SRE-C9, and it doesn't block a release.

### Results

Project tests, run on my copy of `ef06da3b`: 109 passed (96 in nine suites, 13 in one), including `DeclinedChangeTests`, `ExistingFileCardTests`, `ChangeNamesTests`, storage, handoff and recovery. The owner check was clean.

"Own program" links the built engine and uses temporary folders, keys in memory and scripted agents. It ran three times. The final run passed every check. Earlier failures came from two wrong expectations in my program, which I corrected.

#### Refusal notices (`Coordinator.tellDeclined`)

| Case | Result | Evidence |
| --- | --- | --- |
| Order | Pass | In two turns: question, the agent's whole reply, then the notice. The notice stays below the reply even when the agent goes on writing after the refusal. Other notices do the same |
| Restart | Pass | Same order after quitting and opening again. A new agent session isn't given the notice as conversation |
| Library refuses every write at that moment | Pass | The turn ended as Failed after 0.8 s, and the database error was in the room |
| Only the notice can't be saved | Pass, see note 1 | The turn went on, and Activity listed both refusals |
| Stop, at 30 moments around refusals | Pass | Every turn ended and stayed ended, with at most one notice and no open reply. Half of the agents ignored Stop |
| Agent that never stops asking | Pass | Stopped at the limit of 12 turns in under 0.1 s, with one notice |
| 24 kills around a refusal | Pass | The library was sound, nothing was left running, there was at most one notice, and Retry worked |
| Room deleted afterwards | Pass | Nothing was written to it |

#### Previews that read existing files

| Case | Result | Evidence |
| --- | --- | --- |
| Pipe under the name | Pass | It wasn't opened. The card says that it replaces something that isn't a regular file |
| Link to itself, name below a plain file, new name | Pass | A card appeared at once |
| File that takes 3 s for each look-up (simulated) | Pass, see note 2 | An unrelated save took under 1 ms. Stop ended the turn, and no card was left open |
| One existing 2 MB file | Pass | Card in 0.2 s. The slowest other save took 4 ms |
| Many large files in one request | **SRE-C9** | See below |
| Retry | Pass, by reading | Retry compares paths and new text, so the added old text doesn't stop it recognising an earlier change |

### New defect

**SRE-C9 (P3): a small request can make ShadowCode load any amount of file text.** `ChangePreview.withExisting`, new in this range.

- **Reproduction (executed):** through the real ACP session, one request listed 100 changes to an existing 2 MB file, without old text. The request was 13 KB.
- **Expected:** a limit on the text read for one card.
- **Actual:** peak memory rose from 15 MB to 1,037 MB. The slowest unrelated save took 0.5 to 0.7 s. With 25 changes it was 281 MB and 0.12 s.
- **Why:** each file is limited to 2 MB, but the number of files isn't, and a file listed twice is read twice. The text is then also written to the library in one step, while other saves wait.
- **Impact:** memory grows with the number of files. An agent's message may be up to 8 MB, so a faulty or hostile agent could name enough files to use up the Mac's memory. I didn't test beyond 100. Ordinary requests with a few source files aren't affected. No data was lost, and Stop still worked.
- **Before:** at `dc3909e3` a card for this kind of request (ACP, no old text) didn't read the files. Two other formats, OpenClaw patches that delete files and Open Interpreter changes, already read each file without a total limit (by reading).
- **Smallest correction:** one total for the whole card, for example 8 MB. Past it, use the sentence that already exists: "Replaces an existing file. Its current content isn't shown, because…". Read a file that is listed twice only once.

### Notes, no points taken (P4)

1. If saving the notice fails, later refusals in the same turn don't try again, because the turn counts as told. Activity still lists them. Setting `saidDeclined` only after a successful save would correct it.
2. While a session looks up a file on a slow drive, its Stop waits. In my simulation that took 16.5 s, because each request makes several look-ups. Most of that is older: one request made 96 look-ups before this change, and this adds 13. Other saves weren't held up.
3. Pi has one refusal that still says nothing in the room: a question about a tool call that ShadowCode never saw start (`PiRPCSession.handleDialog`). By reading only.

My two earlier notes: the README now says that preferences aren't in a backup. The folder check in `Coordinator.addWorkspace` is unchanged, by reading.

### Score

| Criterion | Weight | `dc3909e3` | Now | Missing |
| --- | ---: | ---: | ---: | --- |
| Data integrity and atomic writes | 25 | 25 | 25 | |
| Failure surfacing and resource exhaustion | 20 | 19 | 18.5 | 0.5 SRE-C9 (code). 1 a truly full disk was never run (owner) |
| Crash and interrupted-work recovery | 20 | 20 | 20 | |
| Lifecycle: quit, sleep, wake | 10 | 9 | 9 | 1 no real sleep and wake (owner) |
| Backup, migration and rollback | 15 | 13 | 13 | 2 no checked copy is made between format changes (code) |
| Network, timeouts and retry | 5 | 5 | 5 | |
| Diagnostics and recovery documentation | 5 | 5 | 5 | |
| **Total** | **100** | **96** | **95.5** | 2.5 code, 2 owner |

### Not checked

- **The complete check of this version.** The evidence in `final-code` is for `dd54dc81`. Every step passed there, but the refusal notices came after it. My recommendation assumes that the running check of `ef06da3b` passes too.
- The app's own windows, a real agent, a real network drive, a full disk, power loss, sleep, and Keychain failures.
- Memory use beyond 100 files, and memory at `dc3909e3`, which I know only from the code.
- Which names an agent's tools really use (`ChangeNames`), and the wording and look of the cards. These belong to other reviewers.

### Addendum: SRE-C9 at `fbc0b89f`

**Verdict: VERIFIED for one card. Score: 95.5 / 100, unchanged.** SRE-C9 is closed (+0.5). One way round the limit remains, SRE-C10 (P3, -0.5). It isn't a regression from this commit. I found no P0 to P2 and no serious regression. **Recommendation: ready from a reliability point of view.**

I built my own copy at low priority. 117 project tests passed in 13 suites, among them `aShortRequestCannotLoadAnyAmountOfText`. The owner check was clean. My fault program from above passed every check again, in two runs.

#### The correction

| Case | Before (`ef06da3b`) | Now | Result |
| --- | --- | --- | --- |
| 100 changes to a 2 MB file in one 13 KB request, peak memory | 1,037 MB | 69 MB | VERIFIED |
| The same, slowest other save | 0.5 to 0.7 s | 0.03 s, at low priority | VERIFIED |
| 2,000 changes to a 2 MB file | Not run | 8 MB of text, memory up by 6 MB, 0.6 s | VERIFIED |
| 1,000 changes to a 2 MB file that isn't text | Not run | No text kept, memory up by 4 MB, 0.5 s | VERIFIED |
| "Replace all" that grows 2 MB to 10 MB | Not run | Declined | VERIFIED |
| "Replace all" that stays at 6 MB | Not run | Shown. Memory up by 78 MB on the first of these runs | VERIFIED |

No card called an existing file new. Files past the limit gave the new reason.

#### Way round the limit

**SRE-C10 (P3): the limit is for one card, but any number of cards can wait.**

- **Reproduction (executed, real ACP session):** an agent asked many times at once without waiting for answers. Each request named four existing 2 MB files and was well under 1 KB.
- **Result:** peak memory was 101 MB with 5 requests, 264 MB with 25 and 549 MB with 60. That is about 8 MB for each waiting request. I didn't test beyond 60.
- **Why:** the session prepares every card as the request arrives. The coordinator shows one at a time, and the others wait in memory with their text.
- **Impact:** a faulty or hostile agent can still use up memory with small requests. Agents that wait for each answer aren't affected. Saves took under 10 ms, and Stop ended the turn in under 0.2 s.
- **Not from this commit:** by reading, `ef06da3b` and `dc3909e3` also prepared each card on arrival.
- **Smallest correction:** limit how many requests may wait in one turn, and decline the rest; or read the files only when the card opens.

#### Notes, no points taken (P4)

1. An ACP request to delete more than 8 MB of text files at once is now declined. Five files of 1.9 MB were enough. The refusal is safe, and the room says so, but with "couldn't show exactly what would change", not that the files are too large. A patch shows the same request with a reason for each file.
2. The new "replace all" takes about 2.8 times as long as the old way when a 2 MB file has two million matches (0.66 s against 0.24 s, at low priority). A request with 40 such replacements took 41 s. That session, and Stop for it, would wait meanwhile. It needs an extreme file and an agent whose tool names aren't known.
3. "Replace all" treats the two ways to write "é" as the same text, but a byte-for-byte replacement changes only one. The card can then show more changes than the agent makes. The previous code did the same.

#### Score at `fbc0b89f`

| Points | Kind | Reason |
| ---: | --- | --- |
| 0.5 | Code | SRE-C10 |
| 2 | Code | No checked copy is made between format changes |
| 1 | Owner | A truly full disk was never run |
| 1 | Owner | No real sleep and wake was run |

#### Not checked

- The complete check of `fbc0b89f`, and the app's own windows.
- A file that grows between the size check and the read. The size is checked first, so a hostile program could still swap it (by reading).
- The new sentences for moves, except that their tests passed.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met. The two gaps it names: the first is closed in `bb0e7d7a`; there all 10 jobs passed (run 51489256435). The second is open.

#### Confirmation at `1690a8c8` and `3c30d5f8`

By reading only, 23 December 2026: code, logs and GitHub's run status. I built and ran nothing.

**`1690a8c8`: 95.5.** SC-117 is corrected at its cause. Its test passed on macOS 15.8.3 in both control styles, and I support closing it. I missed SC-121, the possible endless layout in `GrowthFollower`, in that version. The Principal Engineer found it.

**`3c30d5f8`:**

1. **Anything wrong in my field:** no new defect. The follower no longer scrolls inside a layout: `catchUp` runs afterwards in its own task, a newer change cancels it, and it scrolls only while the person is still at the end. So SC-121 is closed by reading. A room is read again once for something that isn't there, and the request is then dropped, so that can't repeat. I found no change to the coordinator, storage or process code since `1690a8c8`.
2. **Earlier items:** the texts in files 13, 16 and 19 are corrected (not committed). SRE-C10 (P3) stays open. My two P4s also stay: the start check opens an empty library, and a job that reaches its time limit probably shows no crash report.
3. **Score:** 95.5 if all ten GitHub jobs pass. Until then, or if an app-test job fails without an explanation, 93.5: 2 points less under crash recovery, because the new follower is used only before macOS 27 and would be unproven on macOS 15. A crash or a hang there would block the release, whatever the number.
4. **Decision:** approve, on condition that all ten jobs pass.

Deductions at 95.5: 0.5 SRE-C10, 2 no checked copy between format changes, 1 full disk (owner), 1 sleep and wake (owner).

When I looked at 16:10 EST, seven jobs had passed. Both app-test jobs and flatpak were still running. The complete local check of `3c30d5f8` passed every step, and its owner check was clean. Not tried: macOS 26, and a real Mac with macOS 15.

#### Confirmation at `56372a6c`

By reading only, 23 December 2026, 19:30 EST: the diff, the logs and GitHub's run status. I built and ran nothing. `3c30d5f8` failed both macOS 15 app-test jobs, so my condition for it was not met.

1. **My area:** yes. The freeze (P2) was a hang, and I missed it at `3c30d5f8`: I called the scroll in its own task safe. It is corrected by reading. Tasks now only ask for a scroll, every scroll starts from a change handler, and a catch-up tries at most three times for each change of the page. The test for it passed on macOS 15.8.3 in both control styles. No coordinator, storage or process code changed.
2. **Decision:** approve, on condition that both macOS 15 app-test jobs pass a second time on this commit. No new P0 to P3 found. The known P4s are accepted.
3. **Score:** 95.0 if both pass again, 93.5 if one fails without an explanation outside the product. A freeze or a crash blocks release, whatever the number.
4. **SC-117:** I support closing it. Its test passed again in both jobs of run 51470115919.

**Is one green run and a second one enough?** Enough to approve, not proof that no rare timing fault is left. `80f1a50a` was green too, and the next two commits failed. Four clean job runs still allow a fault that shows in up to about half of all job runs (95% confidence). I accept that because the failures GitHub showed were wrong page positions, with no loss of data. I recommend repeating the room tests about 20 times on macOS 15 after this; that is not a condition.

**The second run covers one job so far.** In attempt 2 of run 51470115919 only "app tests" has a new start time (00:27:37 UTC). "App tests, shipped control style" shows the times of attempt 1, so its result is carried over. It has to be run again too.

Deductions at 95.0: 0.5 SRE-C10; 0.5 the follower on macOS 15 (one failure unexplained, on `e8b44c0a`, and one cause unproven, on `e180b3fe`); 2 no checked copy between format changes; 1 full disk (owner); 1 sleep and wake (owner).

Not tried: macOS 26, and a real Mac with macOS 15.

#### Reconfirmation at `7ad464d2`

By reading only, 23 December 2026, about 20:55 EST. I built and ran nothing. The complete local check final29 was still running.

**Score: 94.5. Approve**, on condition that final29 finishes with a passing summary from all three suites. If a suite ends early again, its trace must be read before release.

**The correction.** I found no fault in it. A move up of 1.5 points or less no longer counts as the person leaving, unless a scroll was just reported. My two-run condition at `56372a6c` would have let this fault through: `cad1c172`, with the same scrolling code, then failed both macOS 15 jobs. On `7ad464d2` I read the logs of all four app-test jobs (run 51479829152, attempts 1 and 2, both really run): 266 tests passed in each, and the repeated test passed 5 times in each, 20 in all. Twenty passes make a fault that shows in more than about 14% of tries unlikely (95% confidence). The other room tests ran once per job, so four times.

**The early end: P3, open, cause unknown.**

- In both cases the exit began on the program's main thread. A normal end of the test runner calls `exit` from a worker thread (trace `one-trace-a.log`). So something on the main thread ended the program, not the test runner finishing its work.
- ShadowCode's Mac source has no direct call of `exit`. It calls `NSApp.terminate` in two places, both for Quit. I found no test that calls them. A quit request through AppKit is possible, but not shown.
- For the app: not seen, not excluded. An AppKit quit in the app asks the app delegate first, which checks for running work and saves drafts. A direct `exit` would skip that. It would then be like a kill, which the storage tests cover, but a draft not yet saved could be lost. Seen in the app, this would be P2 or worse.
- Three older incomplete logs (final12, final14, final17) are no evidence of it: those whole checks stopped, with no result line for the suite.

**The guards.** Enough for the app tests, locally and on GitHub: a run without a passing summary fails. Two gaps, P4:

1. On GitHub, the engine tests, the queue benchmark and the long export check only the exit status (`ci.yml` lines 42, 50 and 55). So "GitHub's jobs fail when a run has no summary" is true for the app-test jobs only. Both engine jobs of this run did show 684 passed. Locally, the queue benchmark and the long export have no summary check either.
2. The exit hook is set for the shipped-style suite only. The early end in final24 was in the plain suite.

**SC-117:** can close. Its test passed in all four jobs on macOS 15.8.3.

Deductions: 0.5 SRE-C10; 0.5 the follower on macOS 15 (two older failures not explained for certain); 0.5 the early end (new); 2 no checked copy between format changes; 1 full disk (owner); 1 sleep and wake (owner).

Not tried: macOS 26, and a real Mac with macOS 15.
