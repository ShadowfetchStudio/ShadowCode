# Build 1299 · CTO · Initial independent review, 27 December 2026

Victoria Sterling gave **70/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/01/ with SHA-256 `e990a45fdf99f48d5de1f2550d4e7707e2cd1febd3ff43d91a7dca4bf08260ac`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode enterprise review · Chief Technology Officer

**Victoria Sterling · 01 · independent initial assessment · 27 December 2026 · private**

**70/100 · BLOCKED.** Keep production paused. The native app has a credible ownership model for ordinary sends and good evidence of orderly restart on one Mac. Two decisions put that model at risk. A failed Git inspection can be described as a clean build. A failed attempt to establish exclusive library ownership can allow recovery to proceed without a lock. Correct those paths before relying on the product in a managed fleet. The evidence does not show that either failure happened during this build.

## Candidate and method

I checked branch `review/board97-sc` at `6f5e79574318a3016e974d0062c5f4f386e1cabd` in `projects/shadowcode-board97`. The tracked tree was clean. The revision count and the archived plist both give build 1299, version 3.0.2. The test ZIP SHA-256 is `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`. The frozen rubric SHA-256 is `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`. I verified all six file references in the freeze, all ten lock and manifest hashes, and 34 selected source, test and documentation files against the candidate input inventory.

I independently read code, inspected ZIP members in memory and replayed saved records. I did not launch ShadowCode, run a build, invoke product scripts, use accounts or exercise a live provider. The saved Mac build used Swift 6.4 on arm64, macOS 27.3.1, Apple M6, 24 GiB. This is a room probe with a scripted agent and ad hoc signing. The portable 2.3.1 evidence comes from local Rust and web jobs at the same source revision. Neither a Windows nor a Linux deployment is demonstrated by the Mac ZIP.

Source paths below start in the product checkout. Evidence paths start under `projects/board97/evidence/sc`. The accompanying JSON binds the evidence and this report by hash. I used the initial rubric only. No corrections, earlier releases or peer judgments contribute to the score.

## Five judgments

| Check | Raw mark | Basis and deductions |
|---|---:|---|
| Module ownership | 20/25 | The package enforces a one-way UI dependency. The adapter interface and transaction boundary are clear. Deduct 3 for concentrating independent change paths in Coordinator and Store, 2 for weak enforcement of service boundaries and incomplete maintenance guidance. |
| Migration and scale | 14/20 | Version checks, backup validation, transactional writes, restore failure cases and ordered export earn credit. Deduct 3 for uncertain exclusivity during recovery, 2 for best-effort backup and incomplete multi-step rollback evidence, 1 for unbounded export memory by payload. |
| Platform compatibility and dependencies | 14/20 | Architecture, target, dependency pins and the local backport are inspectable. Deduct 4 for unverified target environments and 2 for the unqualified maintenance burden of separate native runtimes and external adapters. |
| Build integrity | 14/20 | File and program digests, staged replacement and test-specific identity reconcile. Deduct 3 for treating failed source inspection as clean, 1 for separate app and receipt publication, 2 for missing hosted and distributable provenance. |
| Operational evidence | 8/15 | Repeated synthetic window, restart and short stress evidence is useful. Deduct 2 for unexplained first-send delays, 3 for absent full-duration and full-suite proof, 2 for missing real service and fleet recovery exercises. |

### 1. Who owns a change

`macos/Package.swift:4–43` sets strict Swift 6 compilation and separates the app, Kit and watchdog. I found no direct SwiftUI, AppKit or ShadowCodeApp import in Kit. `macos/Sources/ShadowCodeKit/Adapters/AgentAdapter.swift:350–426` separates session lifetime and permission replies from detection and connection. `Adapters/OtherAdapters.swift:133–149` centralizes construction.

Following one submission from `macos/Sources/ShadowCodeApp/Model/AppModel.swift:1204–1238` through `ShadowCodeKit/Coordinator/Coordinator.swift:1141–1159` to `ShadowCodeKit/Persistence/Store.swift:1456–1498` shows synchronous registration, room verification and a single transaction for participants, message, draft clear and task creation. For brevity, Swift source paths beginning with `ShadowCode`, `ShadowCodeApp` or `ShadowCodeKit` below are relative to `macos/Sources`. Bare Swift file names refer to these same modules.

The risk is how much must be understood to change one rule. Coordinator spans 3,275 lines including shutdown, approvals and inference settings (242–285, 2319 onward, 3174 onward). Store spans 2,353 lines covering format upgrades, caching, admission and restart. Both reside in one Kit target. The gateway is publicly reachable and the settings view reads it directly (`Coordinator.swift:34–74`, `ShadowCodeApp/Views/SettingsView.swift:486–489`). The view reads an address only. I found no unauthorized write there. The architecture guide at `macos/ARCHITECTURE.md:25` omits the bounded paused-queue exception in `Store.swift:1080–1112,1344–1367`. Engineers investigating a 514-row return could instrument the wrong connection.

The portable Service routes requests and its runtime selects Vendor or Local (`native/core/src/service.rs:333–371`, `runtime.rs:33–65`, `engine.rs:800`). I would assign owners to admission, recovery and adapter compatibility across both products. Keep a single writer and move read policy behind narrow interfaces. File length alone is not a defect. My preference for explicit responsibility boundaries is a maintainability judgment.

### 2. Upgrade, rollback and capacity

Mac schema 8 uses forward steps with a transaction per step and rejects a higher version (`Store.swift:196–255,401–413`). `ShadowCodeKit/Persistence/LibraryBackup.swift:60–113,254–266,316–350` checks ownership, validates copies and tries an upgrade before restoring an older copy. Portable schema 28 takes a backup of an existing older database and commits the steps together (`native/core/src/store.rs:97–99,306–369`). These are distinct recovery contracts. `README.md:116–123,276–277` explains the older Mac versions' downgrade limit and leaves 2.x history separate. Budget for two restore procedures and user support when a replacement app shows an empty history.

`runs/scq07-named/stdout.log:24–29,62–63` records protection of unowned files, partial rollback reporting, failed format change and older-copy fallback. The failed migration fixture starts at version 7 and fails the next step (`macos/Tests/ShadowCodeKitTests/LibraryStorageTests.swift:476–489`). It cannot show what remains after an earlier step has already committed. Portable migration and downgrade checks appear at `runs/sc_6f5e7957_f433_001-legacy/stdout.log:537,1174,1860,1875`.

The Release export passed for 100,001 short, equal-timestamp rows, with every body checked in order (`runs/opt-scq07-sc-export/stdout.log:5–6`, `macos/Tests/ShadowCodeKitTests/RoomLifecycleTests.swift:303–327`). The separate reader ends its transaction before encoding, but materializes the projected records and then returns the encoded data (`Store.swift:976–996`, `Coordinator.swift:633–639`). Measure peak memory by bytes before promising capacity for years of long replies.

### 3. Operating the two platforms

I matched all 121 files under `vendor/glib-0.18.5` to its local provenance inventory. The only difference from original hashes was `src/variant_iter.rs`, which matched the recorded patch. No extra files or symlinks appeared. This is a local integrity check. `Cargo.toml:7–17` and `vendor/glib-0.18.5.README.md:9–20` identify a patch that needs its own regression and retirement owner. The Mac Metal helper (`macos/scripts/build-llama.sh:17–48`) and portable Vulkan/CPU pin (`tools/llama.cpp.pin:1–4`) use different commits. A runtime upgrade needs separate validation, notice inventories and rollback plans.

I summed 95 successful Rust suite summaries to 1,522 passed, zero failed and 20 ignored. The ignored-list job only lists. Separate completed runs cover three of those identities, built-project cleanup, a saved results page and a silent loopback download (legacy log lines 176, 2066 and 681, plus the builtui, savedpage and loopback logs). I did not infer the other 17. The desktop debug build completed locally. The UI log records 870 tests at line 203. The web bundle check excludes test transport and reports a chunk-size warning. Neither a test DOM nor a build exercises the target window manager or installer. Check supported macOS 15 hardware, current macOS, Linux package variants and Windows installation, updates and recovery. Intel Mac is outside the declared support range (`README.md:77–79`).

### 4. What the artifact proves

I verified all seven digests in `bundle/scq07-zip/result.json`. The original and extracted maps agree. Reading the ZIP directly, all 38 application files matched in digest, size and permission bits. The remaining 45 non-directory entries were Apple metadata. There were no case-folded path collisions. All three signed program hashes match the build receipt at `room/scq07-b/ShadowCode Test-build-receipt.txt:10–12`. The Mach inventory reports arm64, minimum 15.0 and system dependencies for each. All 22 directly compared source resources matched, including the fake agent. The 17 listed third-party license texts and the product license were nonempty. This does not resolve the attribution questions in `macos/THIRD_PARTY_NOTICES.md:27–31` and `docs/RELEASING.md:21–22`.

`macos/scripts/build-app.sh:29–48,74–109` restricts the probe to the test identity and signs inside out. `macos/scripts/promote.swift:36–43` swaps the app, then the shell moves the receipt separately. The swap fixture records 1,000 exchanges. No evidence establishes pairwise atomicity. `.github/workflows/ci.yml:9–131` defines split Mac jobs. `docs/RELEASING.md:5–22` requires a manual release process. A program stamp, a local fixture and a test ZIP cannot establish hosted results, distribution signing, notarization or Gatekeeper behavior.

### 5. What operations can count on

The four discovery inventories agree on 1,165 Swift identities, 320 App and 845 Kit. The stamped log confirms 318 executions and two skips (`runs/opt-scq07-sc-shots/stdout.log:55–56,826,863,1016`). Both skipped methods ran separately in optimized tests (`runs/opt-scq07-sc-bench/stdout.log:73,101`). The 38 focused executions reconcile to 34 distinct identities. Their union with the stamped executions covers 338 distinct identities in these two groups. The 139 and 20 PNG counts match the configured output folders. I did not treat screenshots as live acceptance. The debug Kit job had no completed result at my evidence cutoff of 16:25 UTC. I excluded its progress log.

I checked the recorded source and program digest in 22 room subtrials, their result and log digests and 176 supporting file hashes. For each of 80 fills I matched the original 230 durations to its cycle, recomputed p99, checked order and observer markers, and read the restart result. Each reopen reported 230 paused, one interrupted, no pending approvals and no probe write. Those markers cover the fixture's named file and states (`ShadowCode/RoomProbe.swift:80–95`). I did not reread the underlying databases.

| Saved run | Fills | Sends | Above 50 ms | Maximum ms |
|---|---:|---:|---:|---:|
| Qualification, 10,000 prior rows | 30 | 6,900 | 0 | 43.013834 |
| Diagnostic matrix | 32 | 7,360 | 2 | 426.372042 |
| Diagnostic history series | 18 | 4,140 | 1 | 81.151417 |

See `room/scq07-q/result.json:237–239`, `scq07-m/result.json:1130–1132` and `scq07-r/result.json:235–237` under the same room directory. The 500-item Kit benchmark also records a 98.202292 ms send at 273 (`runs/opt-scq07-sc-queue/stdout.log:7`). These workloads differ. The qualifying result stands on its own.

The log `runs/opt-scq07-sc-stress/stdout.log` at lines 6–11 and 77–85 records 272 gateway requests over three rounds, 565 rooms with 1,695 turns in a separate session exercise and 150 good mixed requests. The gateway and session tests lasted 66.765 and 62.166 seconds respectively. `macos/TESTING.md:247–251` calls for hours of work. The board also requires at least 28,800 active seconds (`tools/gate.py:75–79`). Short runs cannot qualify long-lived resource behavior.

## Confirmed findings and adverse cases

### VS-01 · P2 medium · build provenance

**Executed independent logic replay only.** I isolated the status predicates from `macos/scripts/build-llama.sh:35–41` and `macos/scripts/build-app.sh:96–109` in Bash with `set -euo pipefail`. Substitute a status producer that emits no stdout and returns 128 after revision lookup succeeds. Compare it with success and no output, a tracked modification, and the helper's permitted ignored build directory. The correct outcome on inspection failure is to stop before helper reuse or app promotion and issue no clean receipt.

| Status producer | Helper predicate | App receipt predicate |
|---|---|---|
| Success, empty | Proceed | uncommitted_changes=no |
| Success, tracked modification | Stop | uncommitted_changes=yes |
| Success, allowed ignored directory | Proceed | Outside this control |
| Failure 128, empty | Proceed | uncommitted_changes=no |

The helper's `|| true` swallows pipeline errors along with an empty filter result. The app tests stdout length and loses the status. This can falsely certify a clean input and impede incident reconstruction. The candidate's separate clean freeze and file checks are meaningful counterevidence. No faulty binary was demonstrated. Capture Git output and check status before filtering, record the revision before and after compilation, and reject unknown or changed input. Add fixture failures for an unreadable index, partial stdout and a revision change. Require nonzero exit and no new app or receipt. The successful build fixture covers dirty content and ignored UI files (`macos/scripts/test_build.sh:87–95`), a different condition.

### VS-02 · P2 medium · exclusive library ownership

**Confirmed by source inspection. No two-process fault was executed.** Start with the app's lock request (`ShadowCodeApp/ShadowCodeScene.swift:256–261`). Trace an unexpected directory-open error or inject an I/O error into the lock closure on an otherwise accessible local library. Expect startup to stop or retry before opening a writer. `ShadowCodeKit/Coordinator/LibraryLock.swift:22–38` returns nil for every open failure and all terminal lock errors except contention. `Coordinator.swift:148–162,186–197` accepts nil and proceeds to store initialization and, if opening succeeds, restart recovery. `Store.swift:1693–1736` can settle in-flight work and expire approvals. Quarantine and restore also accept optional locks (`Store.swift:420–425`, `LibraryBackup.swift:221–230`).

The documented unsupported-volume fallback (`README.md:299–302`) explains the choice for drives without locking. The implementation also treats an unexpected local error as lack of capability. A second writer could then mistake live work for interrupted work. I did not observe overlapping writers, altered user data or data loss. Separate unsupported capability from transient faults, propagate unexpected failures and require positive ownership for repair. Extend `macos/Tests/ShadowCodeKitTests/TwoCopiesTests.swift:10–37,99–114` with unexpected open and lock errors while the first process holds an active turn and approval. Verify unchanged tasks, approvals, markers and file identities, then verify a clean retry.

### VS-03 · P3 low · upgrade instructions

**Confirmed by comparing documentation and source. No disk-pressure run.** Read `README.md:289–292` as an operator planning rollback, then follow a version 7 open with 1,000 bytes of reported free space and adequate actual space for the schema change. The instructions should state whether a copy is guaranteed. The paragraph says a copy is made, while `LibraryBackup.swift:93–96` can refuse it and `Store.swift:223–239` logs that failure and continues. The fixture explicitly expects version 8 with no copy (`macos/Tests/ShadowCodeKitTests/LibraryStorageTests.swift:333–338,408–414`). I verified its inventory identity, without granting execution credit. The earlier warning at README lines 116–123 correctly says “normally” and recommends an independent backup. Align both passages, surface skipped copies to operators and verify the warning with and without space. Otherwise staff could count on a recovery point that was never made.

## Separate concerns and follow-up

**First-send challenge, executed on saved evidence.** I separated the first sample from every subsequent send, then paired the warm 10,000-row, non-streaming trials with tracing on and off. All three diagnostic misses were first sends in the second, kill-labelled fill of a pair. None of the 11,450 later diagnostic sends exceeded 50 ms. See `room/scq07-m-lwiu/run.log:33–42`, `room/scq07-m-lwit/run.log:35–44` and `room/scq07-r-1000/run.log:115–124`. Termination happens after measurement (`ShadowCode/RoomProbe.swift:189–200,226–233`). The runner orders Quit before Kill (`macos/scripts/room-quit.py:343–351`). Mode and order are confounded.

In the traced warm pair, send 1 took 208.027042 ms between commit markers on the slow path versus 0.294042 ms on its paired control. The slow interval consumed 1.293834 ms on the same thread's CPU clock. It reported 14 WAL pages, below the 8,000-page hard checkpoint threshold. See the two `scq07-m-lwit` trace files, send 1, events `commit.begin`, `wal.pages`, `commit.end`, and `ShadowCodeKit/Persistence/SQLite.swift:95–99,357–396` plus `ShadowCodeKit/Support/RoomTrace.swift:93–104`. This localizes one delay. It does not identify a disk, scheduler or checkpoint cause for all three. Reverse the order, preserve the first send in every trial and repeat with controlled storage load and the same durability settings.

**Interrupted upgrade, proposed only.** Migrate a seeded version 6 library through a successful step 7, force step 8 to fail after the backup was skipped, then reopen with space restored. Check both version markers, records, restart behavior and the documented rollback route. Repeat against a full disk and a read-only backup destination. Existing single-step failure evidence cannot settle this case.

**Interrupted distribution preparation, proposed only.** Stop after app exchange and before receipt replacement (`macos/scripts/build-app.sh:108–109`). Verify that a stale receipt cannot authorize the new app. Publish an immutable versioned directory containing both and select it through one atomic operation, or require a digest check on every consumer.

## Initial recommendation

Hold enterprise acceptance until VS-01 and VS-02 are corrected and independently retested. Correct the backup instructions. Complete the native suites, full-duration endurance, sanitizers, real platform upgrades and restoration, authorized provider and bridge checks, approval and privacy exercises, accessibility, hosted checks and independent distribution validation. Preserve the remaining board requirements including SC-048 and SC-138. No release approval follows from this review.

For the next five years, the recurring expense is maintaining two migration procedures, two runtime builds and a growing adapter compatibility matrix. Keep the products separate where their operating systems require it. Share test vectors for admission, cancellation, rollback and provider changes. Assign an accountable maintainer to each contract and track upgrade effort, recovery time and peak memory at each supported scale. There is no defensible staffing or dollar estimate in these records.

---

# ShadowCode · 25 December 2026 · CTO · Victoria Sterling

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

# Victoria Sterling • CTO • second review • ShadowCode

**SC-CTO-01 independently verified.** In the board worktree, `macos/scripts/build-app.sh:13–16` now rejects invalid options before choosing an identity. In a fresh scratch Git fixture I reran the original typo and trailing argument plus duplicate, empty, case and whitespace variants. All six exited 2 before identity selection or Swift. Both valid forms reached the Swift stub with their intended IDs (`scratch/board25/second/cto-probes.log`). The added regressions at `macos/scripts/test_build.sh:10–17` cover the original two cases. Logs `sc-script1` and `sc-package` exited 0 including replacement tests, bundle checks and launch with a new library. I read the packaged plist and independently matched all three program SHA-256 values to the receipt for test build 1249. It reports uncommitted changes.

**Challenge to Hayes.** Seven repeated pages establish failure to advance, not an observed infinite wait. The original loop had no independent bound. The actual bridge tests now cover repeated, alternating and 200 distinct empty pages, pre-cancellation, two valid pages and archived records. The JSON and SSE fixtures verify rejected IDs and subsequent session preservation (`macos/Tests/ShadowCodeKitTests/BridgeTests.swift:233–304`, `sc-core1:289–301`). Accept both narrow corrections. Page limits do not settle disconnect while refreshing. `ShadowBridge.swift:450–464` holds a connection across awaits. Keep a delayed disconnect or scope-change test pending, separate from the reproduced defects.

**Revised 91/100, up from 82.** Module ownership 22/25 and dependencies 19/20 unchanged. Migration and scale 18/20 (+1 from 28 recovery tests in `sc-sre-final`), build integrity 19/20 (+5 for identity and receipt verification), operational evidence 13/15 (+3 for actual bundle launch and replacement tests). **VERIFICATION INCOMPLETE.** Current full suites, interrupted receipt promotion, oldest-OS behavior, hosted checks and a clean signed distribution archive were not all verified in this pass.

## Independent intake

# Victoria Sterling • CTO • ShadowCode • initial review

1. **Summary.** Continue investing in the native Mac architecture. Its test and production builds need an unambiguous identity contract.
2. **Initial score 82/100.** Module ownership 22/25 for the one-way UI dependency and separate watchdog, with substantial routing concentrated in one actor. Migration and scale 17/20 for transactional steps and separate read paths, pending concurrent recovery. Platform and dependencies 19/20 for Swift 6, arm64 and pinned model source. Build integrity 14/20 for signature checks and receipts with the argument failure below. Operational evidence 10/15 for distinct CI jobs without observed results for this revision. Same five criteria apply on retest.
3. **Inspected.** Clean main `2b883589`, Mac 3.x package, persistence, coordinator, model helper, build, install and CI.
4. **Evidence.** `macos/Package.swift:4-43` sets Swift strictness, macOS 15 and target direction. Under `macos/Sources/ShadowCodeKit`, `Coordinator/Coordinator.swift:27-59` separates display, search and draft reads. `Persistence/Store.swift:198-217,346-357` attempts a backup, rejects newer schemas and commits each upgrade step. `macos/scripts/build-llama.sh:17-41` pins Metal inputs. `.github/workflows/ci.yml:68-123` separates app, shipped-style and assembled-app tests.
5. **Confirmed SC-CTO-01 · P2 · build isolation.** In a disposable Git repo, copy `macos/scripts/build-app.sh`, put a Swift stub exiting 39 first on PATH, and trace with bash -x. Both `--tset` and `--test unexpected` reached the stub. The typo selected `com.shadowfetch.shadowcode`. Lines 16-20 inspect only argument one and line 29 discards the rest. Lines 73-87 would apply the selected identifier and signing path. A tester could produce a real-identity app by mistake. Neither signing nor launch occurred. Expected an immediate usage failure.
6. **Concerns to verify.** Promotion and the separate receipt move at `macos/scripts/build-app.sh:92-104` leave an interruption window. Verify how consumers detect a stale receipt. No mismatch reproduced.
7. **Correction.** Accept zero arguments or exactly one literal `--test`. Reject every other combination before Git, compilation or signing. Keep both valid defaults.
8. **Required tests.** Extend `macos/scripts/test_build.sh` with misspelled, empty, duplicate and trailing arguments. Require exit 2 and zero subprocess builds. Both valid invocation forms reached the stub with their intended IDs. Repeat Swift, shipped-style, isolated test bundle and rollback tests. Exercise older and newer schemas with synthetic libraries.
9. **Coverage.** Source review and four isolated argument probes only. No production launch, current hosted results, oldest-OS run, signed archive, legacy 2.x validation or five-year scale claim.
10. **Initial recommendation.** VERIFICATION INCOMPLETE. Hold release while the P2 and required deployment checks remain open.

---

## Earlier board record

# Reviewer 01 · Chief Technology Officer · ShadowCode for Mac

Reviewer: Victoria Sterling. Round 1, independent, read-only. Baseline 92eb5ffc.

## 1. Executive summary

The application architecture is sound. It has one coordinator, one database writer, additive migrations and a UI layer kept apart from the core. I would fund that base for five years. Agent and model downloads are pinned by checksum.

The path from source to shipped app is weaker:

- The app is built with the macOS 27 SDK but stamped as built with 15.0. macOS therefore gives it older appearance rules, by accident.
- The documented source build depends on a folder that exists only on the owner's drive.
- A cached model-server binary is packaged without proof of how it was built.
- Two required license texts are missing from the bundle.

**Would I stake my reputation on this architecture? On the application design, yes. On the current build and release process, not yet.**

**Score: 77/100. Recommendation: reject until the P2 items are closed.**

## 2. Scoring criteria (locked) and initial score

| # | Criterion | Weight | Score | Reason |
|---|---|---:|---:|---|
| 1 | Architecture, boundaries and technical decisions | 20 | 18 | Clean layering and a single writer. Coordinator and Store are very large |
| 2 | Data formats and migration readiness | 15 | 14 | Eight additive, atomic migrations. Newer schemas are refused. No copy is made before a migration |
| 3 | Dependencies, pins and license obligations | 15 | 11 | Strong pins. Two missing license texts and an unverified helper |
| 4 | Build and release reproducibility | 15 | 10 | Clean-tree checks and receipts exist. The build is tied to one drive, and receipts omit the toolchain |
| 5 | Platform and toolchain compatibility | 15 | 10 | Deployment targets are right and strict Swift 6 is used. The linked SDK is accidental and unchecked |
| 6 | Maintainability and five-year sustainability | 10 | 8 | About 16,500 lines of tests, warnings as errors. Pinned agents need steady upkeep |
| 7 | Engineering and release documentation | 10 | 6 | Excellent architecture page. The release page describes 2.3.1 |
| | **Total** | **100** | **77** | |

The owner removed checks that need older Macs or a second Mac. Criteria 4 and 5 now cover only what can be built, inspected or traced here. Their weights did not change.

## 3. Areas inspected

Package manifest, layering, SQLite wrapper, Store schema and migrations, coordinator structure, agent pins, packaging scripts, Info.plist, entitlements, CI, README, and the contributor, architecture and release documents. I also read the separate local release tool and its receipts.

## 4. Evidence collected

- Inspected the app that the shared baseline packaged from 92eb5ffc, and notarized build 985 extracted to scratch. I launched neither.
- Built a one-file Swift package with both SwiftPM build systems.
- Ran one AppKit measuring program stamped with SDK 27.0 and then 15.0.
- Ran the real `build-llama.sh` against a disposable clone at the pinned commit, with a substitute binary.
- Ran that script with a volume name that does not exist.
- Compared the shipped `llama-server` in build 985 with the cached binary.
- Read the shared baseline test log. 483 core tests ran with one failure, and 89 app tests passed. The migration and newer-schema tests passed.
- Traced that one failure. The test expects a full folder path in a log line, and the app shortens the path to 300 characters. The review's scratch path makes it about 342. I read this as a test-environment effect and do not count it as a product defect.
- Ran 41 focused Store and startup tests myself. All passed.

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Defect |
|---|---|---|---|---|
| CTO-C1 | P2 | Platform | `macos/scripts/build-app.sh:32-35` | App is stamped with SDK 15.0, which selects compatibility appearance on newer macOS |
| CTO-C2 | P2 | Build | `macos/scripts/build-app.sh:11`, `build-llama.sh:8`, `install.sh:13`, `README.md:286-300` | Documented build needs a folder on the owner's drive |
| CTO-C3 | P2 | Licensing | `macos/scripts/build-app.sh:61-65`, `macos/THIRD_PARTY_NOTICES.md` | License texts for two compiled-in libraries are missing |
| CTO-C4 | P2 | Supply chain | `macos/scripts/build-llama.sh:16` | Any existing executable is accepted as the pinned model server |
| CTO-C5 | P3 | CI | `.github/workflows/ci.yml:36` | No job compiles Release or assembles the app |
| CTO-C6 | P3 | Documentation | `docs/RELEASING.md:1-3`, `CONTRIBUTING.md` (last line) | Release page names 2.3.1 as current and omits the Mac process |

### CTO-C1 · Accidental linked SDK

- **Evidence.** The app and watchdog report `minos 15.0, sdk 15.0` in both bundles. `llama-server`, built by CMake, reports `sdk 27.2`. A one-file package gives 15.0 with SwiftPM's default build system and 27.0 with `--build-system native`.
- **Reproduce.** Run `vtool -show-build` on the app's executable.
- **Expected.** The stamp is the SDK used to compile, or a recorded choice.
- **Actual.** It equals the deployment target. Nothing in the repository mentions or checks it.
- **Impact.** macOS uses this value to choose appearance rules. The same probe measured a title bar and toolbar of 66 points with 27.0 and 52 with 15.0. A button was 24 and 20 points high, and a switch 54 and 38 points wide. A toolchain change could alter the whole interface with no source change.
- **Root cause.** The default build system in Swift 6.4 stamps the deployment target. I did not trace it further.
- **Smallest complete correction.** Set the linker's platform version explicitly and fail the build when the result differs. `-platform_version macos 15.0 27.0`, passed through `-Xlinker`, produced 27.0 in my test package. If the older appearance is wanted, record and assert 15.0 instead. Moving to 27 needs a fresh visual pass.
- **Regression test.** Assert `minos` and `sdk` on the app and both helpers after assembly.

### CTO-C2 · Build tied to one drive

- **Evidence.** The scripts default to an absolute path on the owner's external volume. README tells the public to run `scripts/build-app.sh` without saying that `SHADOWCODE_BUILD_ROOT` must be set. Only a script comment and TESTING.md mention it.
- **Reproduce.** Leave the variable unset where that volume is absent. I simulated this with an unmounted volume name. The llama.cpp step stopped with `could not create leading directories ... Permission denied`, exit 128. SwiftPM refused such a path for a small package too. I did not run the whole app build this way.
- **Expected and actual.** README commands should produce an app. They stop with a permission error.
- **Impact.** Contributors cannot build an open-source product as documented.
- **Root cause.** A personal default was committed as the general one.
- **Correction.** Default to a per-user cache folder. The owner can keep the current location through the variable.
- **Regression test.** Search the scripts for `/Volumes/`, and run the build with the variable unset.

### CTO-C3 · Missing license texts

- **Evidence.** The packaged `llama-server` contains 259 symbols from nlohmann/json and 2,872 from cpp-httplib. Both are MIT, which requires the notice to travel with copies. No file in the bundle's Licenses folder mentions either. The 2.x script `scripts/build-llama.cpp.sh:170-172` copies both, so the requirement was once met.
- **Reproduce.** Search the helper's symbols and the Licenses folder for both names.
- **Expected and actual.** Every compiled-in component should have its text. Two do not.
- **Impact.** Distribution does not meet the license terms.
- **Root cause.** The Mac packaging script copies only the top-level llama.cpp license.
- **Correction.** Copy both texts from the pinned checkout, extend the notices table and check the other vendored code.
- **Regression test.** Fail assembly when an expected license file is missing or empty.

### CTO-C4 · Unverified model-server binary

- **Evidence.** The script checks the checkout's commit, then skips the build if `llama-server` is already executable. I put a program there that only returns 42. The script exited 0 and printed its path. The release tool points at a shared checkout in the workspace's throwaway folder. The code in build 985 is identical to the binary cached there.
- **Reproduce.** Place any arm64 executable that links only system libraries at `build-rel/bin/llama-server`.
- **Expected.** The helper is built from the pinned source with the current flags.
- **Actual.** An earlier or altered binary would be signed and notarized. Changed flags have no effect until the cache is deleted.
- **Impact.** The pin promises more than it proves. I found no sign that the current binary is wrong.
- **Root cause.** The cache check tests existence only.
- **Correction.** Build into a clean folder for releases. For development, key the cache by commit, flags and compiler, and reject a modified checkout. Record the helper digest and toolchain in the release receipt.
- **Regression test.** Repeat the substitute case and require a rebuild or failure.

### CTO-C5 · Release build not covered by CI (documented)

- **Evidence.** The Mac job runs debug `swift test` only. README says packaging is separate.
- **Expected and actual.** Optimized compilation, assembly and signing should run per change. They first run by hand.
- **Impact.** CTO-C1 to CTO-C4 all sit in this gap.
- **Root cause.** Packaging was left as a manual step.
- **Correction and test.** Add a job that runs `build-app.sh --test` with ad hoc signing and verifies the bundle.

### CTO-C6 · Outdated release documentation

- **Evidence.** `docs/RELEASING.md` says the current release is 2.3.1. README says 3.0.1. CONTRIBUTING sends everyone to the older page. No product document I searched describes Mac signing and notarization. The release tool's repository has no Git remote.
- **Expected and actual.** The page should describe the current process. It describes the previous generation's.
- **Impact.** Losing one disk would lose the Mac release process.
- **Root cause.** The page was not updated when the Mac app became the current product.
- **Correction.** Label the page as 2.x, add a short Mac page and back up the release tool remotely.
- **Regression test.** Check that the documented Mac version matches Info.plist.

## 6. Concerns needing verification

- **Upgrades from every older schema.** Tests cover a new library, refusal of a newer one and one older message index. I found no populated library upgraded from each earlier version. The steps look right on reading.
- **Unreadable stored values.** Some JSON columns fall back to defaults when they cannot be decoded. I did not establish whether a user would notice.
- **Agent pins age.** Agent versions are fixed in source and the app has no update check. An agent security fix needs a new ShadowCode release that users must find.
- **2.x release workflow.** `release.yml` starts on any `v*` tag, including Mac tags. I did not check whether it is disabled on GitHub.

## 7. Preferences and P4 enhancements

- Split `Coordinator.swift` (2,282 lines) along its existing sections when those areas next change. A rewrite for its own sake is not justified.
- Give each distributed build its own marketing version. Many notarized candidates share 3.0.1.
- Move the 2.x trees to their own branch or repository.
- Copy the library before the first migration of an upgrade.
- Make the Open Interpreter log test independent of path length.

## 8. Required tests

1. Linked SDK assertion on the finished bundle.
2. Build with no environment variables set.
3. License inventory check.
4. Substitute helper rejection.
5. Release bundle job in CI.
6. Upgrade of a populated library from every earlier schema version.

## 9. Unverified areas

Live window appearance under each SDK stamp, hosted CI state, notarization of the current commit and a full license audit.

**Out of scope by the owner's decision:** real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, drive removal, power loss, spoken VoiceOver review and first-time users.

## 10. Initial release recommendation

**Reject at 77.** The minimum is 95. Four P2 items are open. All are in build scripts, packaging or documents, and none needs an application redesign.

## Round 2 (final)

Version checked: 9ab34eae. The previous review state was 111b4ca0. Criteria and weights are those locked in Round 1.

**Score: 95/100. With the owner's open decisions settled: 96.5. Recommendation: approve the source. Do not publish until the Checks workflow has passed on GitHub and the owner has decided the licensing question.**

### Scores

| # | Criterion | Weight | Round 1 | Round 2 |
|---|---|---:|---:|---:|
| 1 | Architecture, boundaries and technical decisions | 20 | 18 | 19 |
| 2 | Data formats and migration readiness | 15 | 14 | 14.5 |
| 3 | Dependencies, pins and license obligations | 15 | 11 | 14 |
| 4 | Build and release reproducibility | 15 | 10 | 14 |
| 5 | Platform and toolchain compatibility | 15 | 10 | 15 |
| 6 | Maintainability and five-year sustainability | 10 | 8 | 9 |
| 7 | Engineering and release documentation | 10 | 6 | 9.5 |
| | **Total** | **100** | **77** | **95** |

### Remaining deductions

| Points | Criterion | Reason | What restores them |
|---:|---:|---|---|
| 1 | 1 | `Coordinator.swift` grew from 2,282 to 2,806 lines. Sixteen registered defects belong to that group, so the size has a real cost | Move one closed area, such as local models, into its own type when it next changes |
| 0.5 | 2 | The project tests the upgrade from version 7 only. Versions 1 to 6 passed in my own check, but nothing in the project protects them | One test that upgrades a filled library from every version |
| 1 | 3 | The license texts for the YaRN and ggllm.cpp code are missing. The notices say so. **Owner's decision** | Obtain the texts, or decide in writing how to handle them |
| 1 | 4 | Neither Mac CI job has run on GitHub for this version | One passing run of Checks |
| 1 | 6 | Agent versions are fixed in the source, and the app does not say when one is out of date. A security fix for an agent needs a new ShadowCode release that people must find | A stated upkeep routine, or a notice in the app |
| 0.5 | 7 | The separate release tool had no remote copy in Round 1. I did not look again. **Owner's decision** | Back it up remotely |

### Results

| ID | Result | Evidence |
|---|---|---|
| SC-042 | VERIFIED | The build script test passed in the complete run. It builds the model server with no build folder set and requires the per-user cache. The other two scripts use the same default, by reading. I did not run a whole app build with the variable unset |
| SC-043 | VERIFIED | The assembled test app passed the bundle check, with 17 third-party texts. I compared the program's symbols and the pinned source with the notices and found no other unlisted component. The two missing texts are counted above |
| SC-044 | VERIFIED | The script test replaces the program, changes the flags and alters the checkout. Each case is rebuilt or refused. Release builds start clean, and the receipt records commit, compiler, SDK and digests |
| SC-045 | VERIFIED | `shots.sh` drew 84 pictures in a runner stamped 15.0. The snapshot test refuses any other stamp |
| SC-046 | VERIFIED | The assembled test app passed the check that requires 15.0. The script test refuses a program stamped 26.0 |
| SC-057 | VERIFIED | `aModelInUseIsNotDeleted` passed. The refusal comes before the stop and the deletion. A request that arrives during the stop can still fail; that is a small, stated limit |
| SC-060 | VERIFIED | The test passed for a short and a long folder |
| SC-061 | VERIFIED | The pictures now show a long conversation, a waiting edit, conflicts, failures and setup. I looked at two |
| SC-062 | VERIFIED BY TRACE | The job builds, checks and starts the Release test app. The same three commands passed here on this version. The job has never run on GitHub |
| SC-063 | VERIFIED | The release page starts with the Mac process. The version test passed |
| SC-081 | VERIFIED | The app tests now also run in the shipped control style: 214 passed. CI has a step for it. With a stand-in runner, the project's script ended with an error for a failed test, a crash, no tests, an early end and a wrong stamp, so CI would fail |
| SC-086 | VERIFIED | With a stand-in for the Keychain program, a test build made no call and got an ad hoc signature. A normal build still looks for an identity. A mistyped option is refused |
| SC-088 | VERIFIED | With stand-in apps, the old script started a probe build. The new one refuses it before starting it, and still starts a plain test build |
| SC-095 | VERIFIED BY TRACE | I read the change and the run logs and did not run cargo, as instructed. All five test files switch agents off and assert it. The logs show 10, 14, 9, 32 and 17 passed. The two failures in a later log come from a placeholder key and are SC-099 |

I also ran 99 focused tests on this version. All passed, and the check of the owner's folders was clean. My migration check took the project's own steps, filled a library at each of versions 1 to 7 and upgraded it to 8. No row changed, and each result matched a new library's structure. It used SQLite directly, not the app.

### New defects

None. I looked for regressions in the new start rules, the library lock, the restore path and the build scripts.

### Not checked

- Any run on GitHub, or on macOS 15 with an older Xcode. The stamped runner is therefore unproven there.
- A release build, notarization, and a complete app build with no variables set.
- Clippy and the complete Rust crate.
- The probe steps at the end of the complete run, which had not finished when I wrote this.
- Whether a person would notice stored values that cannot be decoded and fall back to defaults.

## After Round 2

Version checked: c1f279d4, compared with 9ab34eae. Criteria and weights are unchanged. I read the corrections to the core, adapters, app models and scripts, and the other reviewers' checks. I ran 381 tests on this version and all passed.

**Score: 94.5/100 (Round 2: 95). With the owner's decisions settled: 97.**

### Architecture

**No structural damage.** There is still one coordinator and one database writer. The library format did not change, and no dependency, license notice or packaging script did either.

- **Search** moved from the writer to the existing read-only connection, so typing in Search no longer delays a save. Reads of approvals and long rooms can now wait for a search. The Performance reviewer rated that P4, and I agree.
- **Requests that end while the library can't save** are now tracked in memory and retried. I traced finish, stop, a newer request and quitting. I found no path that leaves a request answerable after the agent was told no.
- **The path rule** is much larger and exists twice, in Swift and in Pi's gate. One test table runs on both and must stay. The rule copies how Pi 1.10.0 and OpenClaw 2026.12.8 read a path, so a new version of either needs it checked again. Nothing says so. I count this in the agent upkeep point below. If you write that routine, include this step.

### New defect

**CTO-C7 · P3 · One unreachable project folder can hold up saving.** `Persistence/Store.swift:444`, `Domain/Models.swift:182-186`, `AppModel.swift:1199`. It came with the correction for CPO-C9 (75626722).

- **Evidence.** By code trace. Adding a project now asks the system about the folder of every known project, inside the single database writer. Before, it compared text only. I did not reproduce it, because that needs a network drive that has stopped answering.
- **Reproduce.** Keep a project on a network drive, make the drive stop answering without unmounting it, then open a different new folder.
- **Expected.** Only the project on that drive is affected.
- **Actual.** Opening any folder first waits for that drive, even for a project whose path matches exactly. That wait is off the main thread. If the folder has no active room, the same question is then asked inside the writer, and every save waits too.
- **Impact.** Messages and approvals can't be saved until the drive answers or times out. No data is lost. Folders on this Mac are not affected.
- **Smallest correction.** Look for an exact path match first. Otherwise ask about the folders before entering the writer, with a time limit, and give the writer the matches. The writer then only checks for projects added since and inserts, which keeps two opens at once safe.
- **Regression test.** Replace the folder question with one that waits. Require a save, and the opening of an exactly matching project, to finish meanwhile.

### Scores

| # | Criterion | Weight | Round 1 | Round 2 | Now |
|---|---|---:|---:|---:|---:|
| 1 | Architecture, boundaries and technical decisions | 20 | 18 | 19 | 18.5 |
| 2 | Data formats and migration readiness | 15 | 14 | 14.5 | 14.5 |
| 3 | Dependencies, pins and license obligations | 15 | 11 | 14 | 14 |
| 4 | Build and release reproducibility | 15 | 10 | 14 | 14 |
| 5 | Platform and toolchain compatibility | 15 | 10 | 15 | 15 |
| 6 | Maintainability and five-year sustainability | 10 | 8 | 9 | 9 |
| 7 | Engineering and release documentation | 10 | 6 | 9.5 | 9.5 |
| | **Total** | **100** | **77** | **95** | **94.5** |

### Remaining deductions

**Can be corrected in the project: 3 points**

| Points | Criterion | Reason |
|---:|---:|---|
| 0.5 | 1 | CTO-C7 |
| 1 | 1 | `Coordinator.swift` is still growing: 2,895 lines, 89 more than in Round 2 |
| 0.5 | 2 | The project's tests cover the upgrade from version 7 only, not versions 1 to 6 |
| 1 | 6 | Agent versions are fixed in the source, with no stated upkeep routine and no notice when one is out of date |

**Owner's decision: 2.5 points**

| Points | Criterion | Reason |
|---:|---:|---|
| 1 | 3 | The license texts for the YaRN and ggllm.cpp code are missing |
| 1 | 4 | The Mac jobs have not passed on GitHub for this version. That needs a push. Round 2 did not count this point as the owner's |
| 0.5 | 7 | The separate release tool has no remote copy. I looked again |

### Not checked

- The last path correction on its own branch. The Security reviewer checks it. What remains of SC-022, and SEC-C18, are open P2 defects in this version. I took no points for them here, because they belong to the security score.
- A release build, a run on GitHub, real agents, and the packaging and start checks for this version.
- Most view changes. I left them to the interface and accessibility reviewers.

### Recommendation

**Approve the architecture. Do not release this version yet.** First merge the path correction after Security has verified it, then repeat the complete run on the merged result. Correcting CTO-C7 returns the score to 95. It should be done before release if it stays this small.

## Final check

Added from the reviewer's own record on 23 December 2026. This score replaces the ones above.

Read at 49554e3e, plus 2bbd977f on review/sc-path. By reading only: I built nothing, ran no test and changed nothing in the product. Criteria and weights are those of Round 1.

**Score: 95/100. With the owner's decisions settled: 97.5.** It is the same with or without 2bbd977f.

### CTO-C7: CLOSED (10449dff)

- `Store.workspace(at:...)` no longer asks the disk about any folder. The comparison runs outside the Coordinator and the database writer, so saves don't wait.
- An exact path match is found from the text alone, so a known project opens without waiting for another drive.
- Two opens at once still share one project. The writer refuses to add when a project it wasn't told about has appeared, and the Coordinator compares again.
- The test holds one folder's answer for two seconds, saves meanwhile and opens the known path. The Reliability reviewer measured under 1 ms for a save, against 2.8 s before.
- **Left over, P4, no points:** I also asked for a time limit, and there is none. Opening a folder that isn't known by its exact path still waits for a drive that doesn't answer. Only that opening waits.

### Merged since c1f279d4

No architectural regression. The library format, dependencies, CI and packaging scripts did not change. Older approval titles are redacted in the one place where rows are read. "New file" is now one property, used by every view.

### SEC-C20 design (2bbd977f): sound, merge after Security's check

- **Right rule.** Each agent has an allowed set of names. Other names that may hold a change, and values of the wrong type, refuse the request instead of guessing.
- **Right place.** One value describes an agent and one function reads it. The adapters pass it in, and Pi and OpenClaw share it. The old lists of alternative names are gone.
- **Unknown agents** get exactly one complete set or a refusal. That is stricter than before.
- **Cost.** The sets belong to pinned versions. If an agent renames a field, its edits are declined until the table is updated. That is the safe way to fail, but it adds to the upkeep point below. Grok Build's set rests on one live observation.
- **P4, no points:** the type and its reader sit in `OpenClawToolPreview.swift` although five agents use them. Give them a file of their own when that code next changes.
- It merges with 49554e3e without conflicts, by a trial merge that touched no branch.

### New findings

No P0 to P3 defects. The two P4 notes above cost no points.

### Scores

| # | Criterion | Weight | Round 1 | Round 2 | c1f279d4 | Final |
|---|---|---:|---:|---:|---:|---:|
| 1 | Architecture, boundaries and technical decisions | 20 | 18 | 19 | 18.5 | 19 |
| 2 | Data formats and migration readiness | 15 | 14 | 14.5 | 14.5 | 14.5 |
| 3 | Dependencies, pins and license obligations | 15 | 11 | 14 | 14 | 14 |
| 4 | Build and release reproducibility | 15 | 10 | 14 | 14 | 14 |
| 5 | Platform and toolchain compatibility | 15 | 10 | 15 | 15 | 15 |
| 6 | Maintainability and five-year sustainability | 10 | 8 | 9 | 9 | 9 |
| 7 | Engineering and release documentation | 10 | 6 | 9.5 | 9.5 | 9.5 |
| | **Total** | **100** | **77** | **95** | **94.5** | **95** |

### Deductions

| Points | Criterion | Reason | Who |
|---:|---:|---|---|
| 1 | 1 | `Coordinator.swift` keeps growing: 2,907 lines, against 2,282 in Round 1 | Code |
| 0.5 | 2 | Upgrade tests start from version 7 only, not 1 to 6 | Code |
| 1 | 6 | No stated upkeep routine for fixed agent versions, and no notice when one is out of date. The routine must recheck the path rule and the field names | Code |
| 1 | 3 | License texts for the YaRN and ggllm.cpp code are missing | Owner |
| 1 | 4 | The Mac jobs have not passed on GitHub for this version, which needs a push | Owner |
| 0.5 | 7 | The separate release tool has no remote copy | Owner |

### Not checked

- The result of the full check on 49554e3e. It was still running.
- Any test of 2bbd977f. The engineer reports 669 core tests passed. I did not run them or see the log.
- The agents' own code. I rely on the engineer and Security for the field names.
- Packaging, a release build, GitHub, real agents, and the view changes beyond a skim.

## Final word at 8a129e64

Added from the reviewer's own record on 23 December 2026. The update after it gives the final score, 95.

By reading only: `git diff ef06da3b..8a129e64` for the sources, docs and changelog, plus the four reviewers' records. I built nothing, ran no test and changed nothing in the product. Criteria and weights are those of Round 1.

**Score: 94.5/100 (95 at 49554e3e). With the owner's decisions settled: 97.** The half point is for one older P3 that I had missed, not for damage by these corrections. No P0 to P2 and no regression found. **Nothing here needs correcting now.**

### Architecture and maintainability

**The corrections are sound, and most of the logic is in the right place.**

- **`CardFiles`** is made once for each card and passed in, so one total covers the files whose current text is loaded. It holds no global state. The file an edit is based on is read outside that total, but has its own 2 MB limit.
- **Move warning.** One shared function decides, and OpenClaw, Open Interpreter and the ACP agents all call it. The rule for ACP requests in `ChangePreview.complete` is dense, because those requests name files in many ways. Its tests must stay.
- **Notes that can't be cut** are handled in `PermissionAsk.card`, which every card goes through. That is the right place. A new adapter must still pass its notes as `notes`, or `mustShow`, to get the protection.
- **Path length** is checked in `ChangePreview.inside`, the one check that all adapters use.
- **"Replace all"** compares bytes, as agents do, and stops at a limit.
- **The folder of a command** is the exception. See CTO-C8.

### New finding

**CTO-C8 · P3 · Older, not a regression. Two agents' command cards can leave out the folder without saying so.**

- **Evidence.** By reading. `PiRPCSession.swift`, `ask`, case `bash`: the card holds only the command. `AppServerSession.swift`, `commandAsk`: when Open Interpreter sends no folder, the card says nothing about it. The new rule is a private function in `ACPSession`, so only ACP agents get it.
- **Expected.** The user guide says that a command card shows the folder, or tells you that the agent didn't say.
- **Impact.** The person isn't told which folder a Pi command starts in. ShadowCode starts Pi in the project folder, so the likely harm is small. Commands are off by default.
- **Smallest correction, later.** Move the folder line to one shared function that all command cards use. For Pi, name the project folder only if its tool is known to start there. Otherwise use the existing sentence.
- **Regression test.** Every adapter that can ask to run a command shows a folder or that sentence.

### P4, no points

- The shared card code depends on `OpenClawToolPreview` for reading files and building paths, and that file also holds `ChangeNames` and `RawInputPreview`. Move the shared parts to a neutral file when they next change.
- SRE-C10 (many waiting cards, P3) belongs to the Reliability score. I agree it isn't a reason to wait.

### Score

| # | Criterion | Weight | Round 1 | Round 2 | 49554e3e | Final |
|---|---|---:|---:|---:|---:|---:|
| 1 | Architecture, boundaries and technical decisions | 20 | 18 | 19 | 19 | 18.5 |
| 2 | Data formats and migration readiness | 15 | 14 | 14.5 | 14.5 | 14.5 |
| 3 | Dependencies, pins and license obligations | 15 | 11 | 14 | 14 | 14 |
| 4 | Build and release reproducibility | 15 | 10 | 14 | 14 | 14 |
| 5 | Platform and toolchain compatibility | 15 | 10 | 15 | 15 | 15 |
| 6 | Maintainability and five-year sustainability | 10 | 8 | 9 | 9 | 9 |
| 7 | Engineering and release documentation | 10 | 6 | 9.5 | 9.5 | 9.5 |
| | **Total** | **100** | **77** | **95** | **95** | **94.5** |

| Points | Criterion | Reason | Who |
|---:|---:|---|---|
| 1 | 1 | `Coordinator.swift` keeps growing: 2,926 lines, against 2,282 in Round 1 | Code |
| 0.5 | 1 | CTO-C8 | Code |
| 0.5 | 2 | Upgrade tests start from version 7 only, not 1 to 6 | Code |
| 1 | 6 | No stated upkeep routine for fixed agent versions. It must recheck the path rule and the field names, including the names for a command's folder | Code |
| 1 | 3 | License texts for the YaRN and ggllm.cpp code are missing | Owner |
| 1 | 4 | The Mac jobs have not passed on GitHub for this version, which needs a push | Owner |
| 0.5 | 7 | The separate release tool has no remote copy. I looked again | Owner |

### Verdict

**Approve, if the complete check of 8a129e64 passes.** 95 is the board's minimum. This score reaches it with any one of the four code points or any owner's decision. I would not reopen the code for it now.

### Not checked

- The complete check, which was still running, and any test of my own.
- What Pi's command tool does with its folder, and the agents' own code.
- The changes between 49554e3e and ef06da3b, beyond the list of commits and files.
- Packaging, real agents and the app's windows.

## Update: dcbed274 (CTO-C8)

Added from the reviewer's own record on 23 December 2026. The score, 95, replaces the ones above. The complete check passed afterwards. See `16-REGRESSION-REPORT.md`.

By reading only. I ran no test and changed nothing in the product.

**CTO-C8: VERIFIED BY TRACE, closed. Score: 95/100, the same as at 49554e3e. With the owner's decisions settled: 97.5.** I found no regression.

### Does every command card name the folder, or say that it is unknown?

**Yes for every card built from a recognised command,** which covers the cases I reported.

| Card | Result |
| --- | --- |
| ACP agents | The rule moved without a change, except for a clearer reason when the folder isn't text |
| Pi | Says that the agent didn't say. A request without a command can still only be denied |
| Open Interpreter | Names the folder or says that it wasn't given. `~` is now shown as written and marked outside, where the earlier rule made no special case of it |

The tests cover all three routes, and the guide now names Pi. The shared function sits beside the other card rules, which is the right place.

### Two gaps left, P4, no points

1. **Open Interpreter with a folder that isn't text.** The coordinator's note says that such a card can only be denied. That holds for ACP agents only. `AppServerSession.swift:273` passes `params["cwd"].string`, so a number becomes "no folder". The card then says "The agent didn't say which folder this runs in" and can be approved. `commandAsk` also doesn't use the reason that `CommandFolder.read` returns. I know of no agent that sends this. Correction: pass the value itself and hand the reason to the card.
2. **An ACP request marked as a command, without a command ShadowCode recognises.** If the agent sends only its own text, the card shows that text and can be approved, but says nothing about the folder (`ACPSession.swift:260` asks for `command != nil`). Older than this change. I know of no agent in use that does this. Correction: add the folder line for every card of that kind.

### Score

Only criterion 1 changes: 18.5 to 19. The other rows are as in the table above.

| Points | Criterion | Still missing | Who |
|---:|---:|---|---|
| 1 | 1 | `Coordinator.swift` has 2,926 lines and keeps growing | Code |
| 0.5 | 2 | Upgrade tests from versions 1 to 6 | Code |
| 1 | 6 | An upkeep routine for fixed agent versions, covering the path rule, field names and folder names | Code |
| 1 | 3 | License texts for the YaRN and ggllm.cpp code | Owner |
| 1 | 4 | A passing run of the Mac jobs on GitHub | Owner |
| 0.5 | 7 | A remote copy of the release tool | Owner |

**Verdict: approve, if the complete check of dcbed274 passes.** Neither P4 needs a correction now.

**Not checked:** the result of the complete check, which was still running; the coordinator's test runs, which I didn't repeat; and real agents.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. The first part covers `3c30d5f8`. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met.

### Update: ShadowCode 3c30d5f8

By reading only: the whole diff from 5deeb98b, the final18 summary and test lines. I ran nothing. This follows my reports on 1690a8c8 (95) and 5deeb98b (94, or 95 after a GitHub run), which I sent to the coordinator and did not write here.

1. **Anything wrong in the diff?** No P0 to P3. Drawing an arriving block in pieces, plain long blocks before macOS 27 and jumps without animation are sound, and they make the code simpler. One P4, no points: "sent just now" means within 10 seconds by the Mac's clock, so a clock change at that moment could keep a person's own message out of view while they read further up.
2. **Earlier items.**
   - Closed: the wrong note for an answered request.
   - Closed when GitHub passes: README's sentence that the current source passes its tests on macOS 15.8.3.
   - Open, P4: on macOS 15 and 26, following can stop after a jump to something already in view at the end while a reply grows. The person scrolls to the end to resume.
   - Open, P4: the follower listens to every scroll view.
   - Not repeated in this round: speed limits stay closed. final18 measured 7 and 16 ms for a long reply (limit 20), and 4 and 13 ms for growing code (limit 60). 16 of 20 leaves little room on a busy Mac.
3. **Score: 95 if all ten GitHub jobs pass, 94 if not.** The one point is criterion 4. Everything else is unchanged:

| Points | Criterion | Still missing | Who |
|---:|---:|---|---|
| 1 | 1 | `Coordinator.swift` has 2,926 lines | Code |
| 0.5 | 2 | Upgrade tests from versions 1 to 6 | Code |
| 1 | 3 | License texts for the YaRN and ggllm.cpp code | Owner |
| 0.5 | 5 | macOS 26 is supported but was not tried | Evidence |
| 0.5 | 5 | The scrolling fallback was tried only with simulated scrolling | Evidence |
| 1 | 6 | A written routine for fixed agent versions | Code |
| 0.5 | 7 | A remote copy of the release tool | Owner |

4. **Approve, if all ten jobs pass.** If an app-test job fails on macOS 15, I object until the cause is known, because that is where this code failed before.

**Seen:** final18, every step 0, 684 engine tests, 259 and 261 app tests, owner check clean. **Not seen:** any GitHub log for this commit. The two log files in the folder hold only "BlobNotFound".


### Update: ShadowCode 56372a6c

By reading only: the diff from 3c30d5f8, the final26 summary, the job list and both macOS 15 app-test logs of run 51470115919, and the logs of the failed runs before it. I ran nothing.

1. **Does it change my area? Yes.** Before macOS 27 the app imitates the system's scrolling. That part of `RoomView.swift` (`PagePlace` and `GrowthFollower`) is now about 190 lines and depends on many time and distance limits, some fitted to what macOS 15.8 was seen to do. The structure improved: scrolls now go through `onChange`, away from the layout, which is the right answer to the freeze. The repeats are limited to three.
2. **Approve, if the second macOS 15 run passes.** No P0 to P2 found. One finding, **P3, upkeep, not a fault a person sees now:** this fallback is fragile. Six of the seven earlier versions whose logs I read failed on macOS 15, and one request opened 311 points from the top without an explanation. Any later change here needs several macOS 15 runs, not one.
3. **Score: 94.5 if the second run passes, 93.5 if it fails.**
   - Criterion 4 gets its point back: all ten jobs passed on this commit. A failure in the second run takes it away again, because the pass would then depend on timing.
   - Criterion 6 loses 0.5 (9 to 8.5) for the fragile fallback. This is new since 3c30d5f8. The 0.5 in criterion 5 is for something else: no real trackpad has been tried.
   - The other deductions are unchanged.
   - What returns the 0.5: move the fallback to its own file, with one short table of its limits, the reason for each and when it can be removed. No change of behaviour is needed, so it can wait for the next version.
   - If the second run fails, I object until the cause is known.
4. **SC-117: I support closing it** as corrected in the source. The loop is gone from the view types, and its test passed in both macOS 15 jobs. 3.0.0 and 3.0.1 still contain it, so the warning must stay until a corrected version is out.

**Still open, P4:** following can stop after a jump to something already in view at the end while a reply grows (macOS 15 and 26), and the follower listens to every scroll view.

**Not seen:** the second run, any log for 80f1a50a, and macOS 26.

Correction to the section above: I read logs for six earlier versions, and all six had a failing macOS 15 job (not "six of the seven").


### Update: ShadowCode cad1c172

**Approve, if the GitHub run passes. 95 if it does, 94 if it fails.** By reading only.

- **Nothing else changed.** 193 lines left `RoomView.swift`, none were added there, and all of them are in `PagePlace.swift` in the same order. New: two imports, the header, and one more exact CHANGELOG sentence.
- **Criterion 6 is back at 9.** The header gives the limits, their reasons, which were fitted to macOS 15.8, what can go when macOS 27 is the oldest supported version, and the advice to run macOS 15 more than once. The list of what can go is right.
- **Four small gaps in the comments, P4, no points, for the next change of this file:**
  1. Line 123 says that AppKit tells of a person's scroll before the page has moved. The header and line 89 say the opposite for macOS 15. It should name the version.
  2. "1 s" has a second use: following does not resume in the first second after a jump (line 102). That is also the cause of my open P4.
  3. Two tolerances are missing: 0.5 point past the end for a bounce (line 94), and 0.1 point for "the page did not move" (line 122).
  4. `isCurrentSystem` also controls the 50 ms wait before a jump in `RoomView.swift` and the plain long code blocks in `MarkdownView.swift`. Both can be reviewed at the same time.
- If a macOS 15 job fails, I object until the cause is known.

**Not seen:** final27 and the new GitHub run.


### Update: ShadowCode 7ad464d2

By reading only.

**The cause of the macOS 15 failure is known, so I withdraw that objection.** Both failed logs of cad1c172 show it: the page went up by one point (1170 to 1169, and 1470 to 1469) while a line was pending, and the next entry says that the person was reading back. The half point that the app itself adds can cause that step. The correction fits: a move of 1.5 points or less no longer counts, unless a scroll or a scroll key was just reported. All four comment corrections are right.

**Score: 94.5 when the two conditions below are met, 93.5 until then.**

1. **Two real passes of both macOS 15 jobs.** I have no log for this commit. For 56372a6c, the "second" shipped-style log is the first one again: same start and end time, same test times. Only the plain job ran twice there. Check the start times for attempt 2 of run 51479829152.
2. **A complete final29.**

**New finding, P3: the app tests sometimes end early with exit 0 and the cause is unknown** (final24 and final28). It takes 0.5 from criterion 4. The point comes back when the cause is found and is not in the app. It does not block: the scripts now fail such a run.

**SC-117 can close** as corrected in the source. The warning for 3.0.0 and 3.0.1 stays.
