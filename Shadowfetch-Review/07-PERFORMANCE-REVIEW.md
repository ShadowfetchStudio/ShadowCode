# Correction evidence · Runtime storage · 27 December 2026

An engineering comparison for SC26-122 used the exact build 1299 Kit test executable 3fd10aeeea5519a345b2c48b95898ab816252d60001f8e59c4106f47ec911212 and seed 271079. Both runs were serial, five methods from the same inventory, with identical limits. Logs and linked result digests live under board97/evidence/sc/k13/k13-life-1299-c. Only the test temporary directory placement varied by design. Fresh private homes, workload on the machine, cache warmth and run order can still affect results. The order was external SSD first, Scratch image second.

| Measurement | Workspace SSD | Scratch |
| --- | ---: | ---: |
| All five methods, Swift summary | 5.232 s | 138.687 s |
| Lifetime, three arguments combined | 1.351 s | 116.093 s |
| Queued agents and simulated model | 1.438 s | 5.624 s |
| Silent handshake, two arguments combined | 2.293 s | 8.027 s |
| Supervised elapsed | 19.866574 s | 145.266351 s |
| Passed / skipped / failed | 5 / 0 / 0 | 5 / 0 / 0 |

Per-argument deadlines differ from the totals. No store remained open in any of the six lifetime observations. Each began and ended at ten file descriptors. The slower placement passed this narrower selection too. Avoid attributing all three original failures solely to the drive, reporting product speedup or upgrading the performance score. Test the whole Core run with the new setting.

---

# Build 1299 · Performance · Initial independent review, 27 December 2026

Marcus Chen gave **76/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/06/ with SHA-256 `a9ed9d1c3c3fb9b99b7116b56a05ecf1c321b3796c9e6e85498dfc772ffbd7d3`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode 3.0.2 build 1299 · Initial performance review

**Marcus Chen · 06 Performance Lead · 27 December 2026 · 76/100 · BLOCKED**

## Executive decision

The original immediate-send timing requirement passed on this Mac. All 6,900 measured sends stayed under 50 ms, and all 30 recovery checks succeeded. A broader claim of consistently fast interaction would be premature. The first send after a two-second wait took up to **426.372042 ms**. One traced example spent almost all its elapsed time inside COMMIT. Two separate streaming traces also reveal a defect in the measurement of main-actor gaps. I would preserve the original timing result, correct the probe, investigate the tails and withhold qualification. Production stays paused.

## Scope and evidence boundary

I reviewed source, product documentation, archived test outputs and saved traces independently. I did no implementation, application launches, tests, builds, benchmarks, installs or external checks. No credit for a future fix, a prior build or an unfinished run. The hardware figures below describe saved runs. Paths starting with `macos/`, `native/` or `ui/` refer to the frozen product checkout. Receipt names resolve under `evidence/sc/` in the board checkout. The companion JSON binds evidence by SHA-256.

- Clean `review/board97-sc` at `6f5e79574318a3016e974d0062c5f4f386e1cabd`.
- Test ZIP `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`.
- Rubric `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`.
- Main executable `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484`. Matched the release-compiled ad hoc test app, build receipt, ZIP member and trial metadata. The app was instrumented for synthetic ACP traffic. The Swift suites have their own binaries.
- Apple M6, 12 CPUs, 24 GiB, arm64, macOS 27.3.1, Swift 6.4. One host. The README at lines 75–85 describes support from macOS 15 and estimates a separate 2.5 GB model download and about 8 GB for its 64K context. Those estimates and the unload behavior described in `docs/USER_GUIDE.md` lines 81–85 are outside measured capacity.

## Five judgments in frozen order

| Check | Raw | Reason for credit and deduction |
| --- | ---: | --- |
| Interactive responsiveness | 19/25 | The original deadline and ordered room return are demonstrated. Deduct 3 for warm first-send stalls, 2 for missing launch-to-input and presented-frame timing, 1 for portable interaction coverage. |
| Repeated workload | 15/20 | Repeated fills, restarts, concurrency and room churn are substantive. Deduct 3 for missing continuous eight-hour mixed operation and 2 for unresolved lifecycle and larger-queue tails. |
| Resource limits and cleanup | 14/20 | Measured RSS, drains, descriptors and portable cleanup support credit. Deduct 3 for absent real-model compute, pressure and energy measurements, 2 for storage growth and exhaustion recovery, 1 for external network variation. |
| Distribution size | 13/15 | Exact archive and component sizes are independently reproducible. Deduct 1 for production install, temporary and update footprints and 1 for portable native package sizes. |
| Reproducible validation | 15/20 | Good provenance, per-send data and identity reconciliation. Deduct 2 for invalid gap samples, 2 for missing complete regression streak and skip closure, 1 for absence of comparable second-host results. |

The marks are judgments. I weight latency clusters, recovery and outliers because a person can encounter them even when a median is excellent. The additional windows below are diagnostic choices. Only the original workload carries the specified 50 ms gate. Missing evidence earns no corresponding credit.

## Timing and recovery replay

I verified the six file references in `evidence/endurance/scq07-freeze/freeze.json`, the rubric digest, the archive receipt and the build log and receipt hashes. For Q, R and M I compared all 22 named subtrial plans, starts, executable and harness identities, result and log digests, and 176 listed artifacts. I read the original per-process duration vectors, checked them against the cycle records, verified the coordinator and COMMIT spans for all 3,680 traced sends from raw event pairs, and recalculated nearest-rank percentiles by sorting integer nanoseconds and selecting one-based rank ceil(N × p / 100). I checked the ordered observation, zero observer drops, recovery marker and distinct profile per fill. This verifies the saved observations. I did not access any profiles.

**Q** denotes `room/scq07-q-1` through `-3`. Each trial used five quit/kill pairs, a fresh profile per fill, 10,000 short earlier messages, an outstanding approval and 230 sequential sends per fill. No warm wait, trace or second stream. `briefs/MASTER.md` lines 68–72 define the original condition.

| Trial | Sends | p50 ms | p95 ms | p99 ms | Max ms | >50 ms | Start → end 1-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Q1 | 2,300 | 0.070208 | 0.157375 | 10.612375 | 42.399500 | 0 | 2.31 → 2.70 |
| Q2 | 2,300 | 0.070541 | 0.161375 | 19.213875 | 43.013834 | 0 | 2.57 → 1.95 |
| Q3 | 2,300 | 0.069875 | 0.164125 | 10.331417 | 42.128833 | 0 | 1.95 → 2.96 |

The clock runs from immediately before the coordinator call through resumption on the main actor. The writer commits before event fan-out. Passive model settle follows the send loop. See `macos/Sources/ShadowCode/RoomProbe.swift` lines 9–23 and 163–228, `ShadowCodeKit/Coordinator/Coordinator.swift` lines 1149–1171 and `ShadowCodeKit/Persistence/Store.swift` lines 1456–1498 under the same Sources directory. Model order, unique IDs and linked prompts are checked in `RoomProbeTiming.swift` lines 78–106. The harness checks stored ordering and ownership in `macos/scripts/room-quit.py` lines 72–104 and invokes verification at 343–368. Every Q reopen reported 230 paused, one interrupted, zero pending approvals and zero fixture writes. Resuming and retrying to completion remain separate obligations.

Across Q, the fill through passive readiness took 68–167 ms, including 31–60 ms of settle. The internal bootstrap marker ranged from 385 to 1,413 ms on initial starts and 751 to 3,923 ms on verification. Reopen p50 was 1,274 ms after quit and 2,318 ms after kill. Exit order was fixed. The marker starts in model creation and precedes history seeding (`RoomProbe.swift` lines 32–43, 66–70 and 147–155). It excludes pre-main work and does not establish time to first usable frame.

**R** denotes `room/scq07-r-{0,1000,10000}`. Each history size supplied 1,380 sends in six fills. Maxima were 24.933708, 81.151417 and 47.129916 ms respectively. The only miss was the first send in the final 1,000-row fill, with 81.137417 ms in the coordinator (run.log lines 105–117). This series cannot support a monotonic history-size claim.

**M** denotes `room/scq07-m-*`. Sixteen diagnostic combinations covered zero or 10,000 rows, immediate or two-second waits, idle or active streams, tracing off or on. The 32 fills supplied 7,360 sends. All 16 active fills observed 4–20 chunks and cancellation. One observed zero UI events during the send loop (M-swat line 34). Catch-up is checked separately in `RoomProbeTiming.swift` lines 44–74. The span summaries for 3,680 traced sends report median 36.958625 ms and maximum 266.210958 ms to a conversation-body observation containing the prompt or a successor. Neither an event nor a SwiftUI body evaluation proves a presented frame.

### Fresh adverse checks performed on saved evidence

1. **Cluster fast-looking sends.** I slid a three-send window across each Q vector without crossing process boundaries. Seven fills had a window over 90 ms. In Q1 fill 1, positions 40–42 totaled 100.065833 ms (42.399500 + 24.125875 + 33.540458, run.log line 8). This is summed send time, with no implication of a continuous UI freeze.
2. **Try to falsify the gap metric.** I checked every one of the 80 fills for a reported gap at least 1 ms above the integer window length. Two failed. I then checked their raw monotonic markers independently. See MC06-01.
3. **Isolate warm send 1.** I compared both 10,000-row warm idle pairs, retaining trace state and fill order. The first fills peaked at 3.681959 ms untraced and 4.348583 ms traced. The second fills had the only two M misses, both on send 1. The later kill happens after timing. Ordering, profile and machine state remain confounded.

## Confirmed defect

### MC06-01 · P2 medium · Performance instrumentation and validation

**Reproduction from artifacts.** Read the second cycle of `scq07-m-lwat/run.log` lines 33–38 and first cycle of `scq07-m-swat/run.log` lines 9–17. Both runs have a warm wait, an active stream and tracing. Compare the recorded tick gap with the total start-to-ready duration. In each named JSON trace subtract the first `main.begin` timestamp from `model.settled` and divide by 1,000,000.

| Raw trace | Recorded window ms | Trace span ms | Reported longest gap ms |
| --- | ---: | ---: | ---: |
| lwat, room-6akopvf2-trace.json | 103 | 103.507333 | 215.151209 |
| swat, room-epgbvy8v-trace.json | 93 | 93.082083 | 197.791583 |

**Expected and actual.** A gap wholly between start and readiness must be strictly below the truncated window plus 1 ms. Both values exceed even twice the window and survived validation. This materially distorts worst-case scheduling evidence. I exclude those gap claims from responsiveness credit. The independent send arrays and Q timing verdict remain usable. I found no evidence that either value represents a customer-visible freeze.

**Cause and correction.** In `macos/Sources/ShadowCode/RoomProbe.swift` lines 178–188 the main-actor pulse checks cancellation before sleeping, then updates shared timing state after waking. Lines 218–228 cancel the pulse but read the mutable result after trace writing and an asynchronous stream stop. A completed sleep whose continuation runs late can still update the maximum. The exact interleaving was not recorded. The missing validator bound is certain at `macos/scripts/room-quit.py` lines 124–130 and 209–212. Take an immutable final gap at readiness, check cancellation again after sleep, and reject impossible windows in the parser. Do not clamp or silently repair old results.

**Verification required.** Exercise a delayed wake after readiness and a delayed stream teardown. Replay both impossible records as negative parser cases and accept a legitimate fractional final millisecond. Repeat all traced/untraced warm streaming pairs and the three original trials on a freshly bound build. Require every gap to fit its window, identical timer boundaries, and intact ordering and recovery.

## Measured risks with unresolved cause

- **Warm first-send latency.** M-lwiu lines 28–35 show 426.372042 ms total, 426.336583 ms in the coordinator. M-lwit lines 29–37 show 208.731542 ms total, 208.678375 ms in the coordinator. In `room-bxzi_09h-trace.json`, send 1 on thread 4867, COMMIT consumed 208.027042 ms elapsed and 1.293834 ms thread CPU. Writer entry took 0.005709 ms and fan-out 0.105042 ms. The WAL marker recorded 14 pages. The observed idle checkpoint ended at 1,927.996458 ms, before this send began at 2,069.406500 ms on the trace clock. See `macos/Sources/ShadowCodeKit/Persistence/SQLite.swift` lines 357–403 and `Support/RoomTrace.swift` lines 93–103. Blocking or scheduling could explain the difference. Neither a specific disk fault nor the cause of the untraced case is established. Repeat with randomized order and controlled idle intervals, recording WAL state, storage wait and scheduler activity. Retain commit-before-acknowledgment.
- **Lifecycle tails.** In `runs/opt-scq07-sc-stress/stdout.log` lines 18–77 a single coordinator handled 565 rooms, 1,695 turns and 142 undos in 61.15 s. The 59 reporting windows had p50s of 65.48–84.38 ms. Eight windows had maxima above one second, reaching 8,247.85 ms in the window ending at room 40 (line 23). Each window resets. The measurement includes room creation, policy changes, draft, export and cleanup (`macos/Tests/ShadowCodeKitTests/SessionPermissionTests.swift` lines 379–458). Use the existing phase logging in a separate diagnostic repeat before attributing any pause to a particular operation.
- **Queue scale.** Debug coordinator-only `opt-scq07-sc-queue` lines 6–7 report a 0.403 ms maximum at 230 and 98.202292 ms at send 273 of 500 despite p99 of 0.231917 ms. One round with a coalescing reader. The test asserts order and visibility (`QueueFillBenchmark.swift` lines 5–10 and 45–76). Repeat at 500 in the app across both reader states. These diagnostics do not change the scope of the immediate-send gate.

## Other measured evidence and limitations

**Rendering and application work.** The stamped suite logged 318 executed and two skips out of 320. The two identities ran in the separate release benchmark. I checked the event identities and 139 + 20 PNG counts at the planned locations. Static snapshots have no frame-time weight. In shots stdout lines 55–56 the paused-room switch back to 514 messages took 55.088833 ms. Lines 682–684 report 13.264625 ms median and 32.795584 ms worst main-thread CPU per appended word, 198.227667 ms for the initial 128 KiB reply and 1.005292 ms idle median. See `macos/Tests/ShadowCodeAppTests/AppTests.swift` lines 427–464, `InterfaceRoomTests.swift` lines 895–924 and `InterfaceHarness.swift` lines 115–127. The release comparator at 10,500 rows measured 0.352959–1.654916 ms indexed versus 49.142875–54.190958 ms unindexed (bench lines 89–100). This is a same-run comparison.

**Resources and cleanup.** The 30 Q fill processes used 170.5–190.6 MiB peak RSS and 0.999–1.309 CPU seconds per process. Verification used 154.1–185.3 MiB and 0.381–0.444 CPU seconds (`room-quit.py` lines 242–256, wait4). These are whole-process measurements. The shots runner reached a sampled 555,632 KiB RSS at elapsed 378.692 s. Process snapshots often lie about 15 s apart (`tools/run.py` lines 95–102), so brief peaks can escape detection. The five opt-in terminal records showed no remaining process groups. LIFE footprints spanned 18.079–47.923 MiB with 22–25 descriptors. No sustained-pressure, model-residency, GPU, energy, thermal or long-term leak conclusion follows.

**Networking and compute.** Release stress lines 6–14 and 82 show three rounds serving 272 with 25 files and zero open connections at each sample, then a separate 150 successes, 39 cancellations and zero active, waiting or open at completion. The one-minute setting yields only two post-warmup samples for the reported slope (`EnduranceTests.swift` lines 18–69). Do not extrapolate it. The fake upstream and next-agent timer are explicit in `ProcessAndGatewayTests.swift` lines 158–174 and 497–531. Next replies took 10.007–11.867 ms after the marker. A 64 MiB local transfer took 96.354208 ms with 230 sends completing earlier and a 0.226875 ms maximum (bench lines 40–52, `RuntimeInstallTests.swift` lines 508–562). Gateway defaults of 12 waiting, 3 per agent, 64 connections and a 30 s read deadline, plus refusal of new loads under pressure, are source evidence (`macos/Sources/ShadowCodeKit/Inference/Gateway.swift` lines 69–83 and 433–441). No live model or external provider was exercised here.

**Storage and portable 2.x.** The interleaved guarded-save sweep reports 173,294.1 µs for the current 16 MiB median of medians versus 344,908.3 µs for its legacy comparator. At 4 KiB the pair is 188.4 and 182.3 µs (bench lines 25–30, `GuardedSaveBenchmark.swift` lines 6–60). The debug 100,001-message test took 2.005 s including seed, JSON decode and order checks (`RoomLifecycleTests.swift` lines 302–329). No isolated export peak is available. The live run prefix is `sc_6f5e7957_f433_001-`. The builtui fixture removed the lane and quarantine for 15,435 entries and 190,068,557 logical bytes. Preparation took 5.911171125 s and disposal 9.266641584 s (stdout lines 137–142, `native/core/src/worktrees/cleanup.rs` lines 1751–1817). This covers UI scope only. The portable memory planner reduces context before CPU fallback (`native/core/src/local_engine.rs` lines 1034–1072, legacy stdout lines 282–286). The silent-body loopback case passed using a virtual clock after a real prefix (`native/core/src/code_intel/embeddings.rs` lines 857–935). Native Linux and Windows performance remains unknown.

**Distribution.** I read every regular app payload directly from `bundle/scq07-zip/test-only.zip` in memory. All 38 sizes and hashes match both inventories. The archive is 14,328,535 bytes, with 45,793,974 logical app bytes. The arm64 server accounts for 23,244,912 bytes, the main app 20,640,688 and the watchdog 62,624. The server is intentional (`macos/scripts/build-app.sh` lines 38–66). The portable web build reports a 616.72 kB entry chunk, 200.00 kB gzip, and a size warning (webbuild lines 44–53). Measure startup parse cost and packaged size before changing chunk boundaries.

## Follow-up and unverified gates

A further adverse test is **proposed only**. In a paused room above 512 tasks, cross 1,024/1,025 rows and 1,048,576/1,048,577 stored bytes while another connection replaces a same-count row. Record writer hold time, correct visible content, next send and recovery. The snapshot predicate and bounded transaction are at `macos/Sources/ShadowCodeKit/Persistence/Store.swift` lines 1095–1112 and 1347–1367.

At 16:26 UTC I counted 25 complete live stage receipts through discovery. Core lacked a terminal result at the review cutoff and received no credit. The focused receipts cover 38 executions across 34 distinct identities. Neither those nor discovery of 1,165 identities demonstrates a complete regression. Require the three consecutive clean passes, skip reconciliation, matching hosted evidence and continuous eight-hour workload described by the board. Include minute telemetry, independent heartbeat, cancellation, backup and restore, disk high-water marks and per-phase tails. Measure launch-to-input, frames, power and real local inference on lower-memory supported hardware under controlled conditions. Preserve failures and rebind changed binaries. This initial review grants no certification or release authority.

---

# ShadowCode · 25 December 2026 · Performance · Marcus Chen

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

## Marcus Chen · Performance verification · ShadowCode

**79/100, up from 68.** Interactive responsiveness 15/25 unchanged (no packaged room timings), repeated workload 17/20 (+1 for verified queue and export correctness with mixed timings), resource limits and cleanup 18/20 (+6 for bounded project retrieval), distribution size 14/15 unchanged, reproducible validation 15/20 (+4 for paired runs and targeted fixtures). **VERIFICATION INCOMPLETE.**

- **SC25-03 verified for the reported loop.** In macos/Sources/ShadowCodeKit/Bridge/ShadowBridge.swift:367–386 cancellation checks, a seen-cursor set and a 200-request ceiling close the empty-page loop. Board logs/sc-bridge:81–93 show repeat, cycle, 200 distinct cursors, preserved state, valid pagination and archived filtering passing. The independent counting stub in hayes/second/pages.log stopped at two calls.
- **Challenge to Hayes.** His termination result stands. The separate 1,000-project cutoff still returns success with a cursor outstanding. Tests/ShadowCodeKitTests/BridgeTests.swift:271–303 exercises stalled empty pages and pre-cancellation. Those results leave completeness beyond the cutoff, in-flight cancellation and the elapsed time of 200 slow replies open. Live T3 was skipped at sc-bridge:132–133.
- **Paired timings.** Board logs/sc-basebench and sc-afterbench:6–9, debug coordinator, 10,000 prior messages, two rounds each. Zero of 1,460 sends per build exceeded 50 ms. At 230 sends the totals went from 40.5/39.4 to 80.6/37.5 ms. At 500 they went from 91.4/85.5 to 95.5/110.8 ms and p99 from 0.435/0.418 to 2.082/2.378 ms. The latter slowdown merits repetition. Studio's probe began at 19:26:21, overlapping the candidate run. Two sequential rounds cannot establish causation. sc-export1:6 records 0.863 s for the entire 100,001-row test including setup and order validation. No matched export baseline.
- **Hold.** Repeat in alternating order on an idle machine, including the eight packaged test-room fills and UI tick, RSS, CPU and startup measures. Coordinator timing excludes the UI return path. Energy, older hardware and sustained use remain open.

### SC-048 addendum · 88d1f88a · open

Packaged test evidence now available. Two 230-send fills per history, short synthetic text. At 1,000 prior messages no send exceeded 50 ms (sc-room1000:8,26). At 10,000, sends 47 and 41 took 56.83 and 54.22 ms. The return to the main actor accounted for 56.59 and 53.92 ms respectively, with under 0.3 ms apiece in the coordinator (sc-room10000:8–9,27–28). All four reopen checks preserved the queue. Score unchanged.

RoomProbe.swift:142–173 starts timing after the coordinator reports a pending approval, without waiting for the first transcript layout. Compare this opening burst with a separately timed settled-window control. Correlate main-thread samples with AppModel.swift:609–625,725–764 snapshot publication and RoomView.swift:272–313,704–723 transcript anchoring and task-strip resizing. No view is implicated conclusively. Preserve the original gate, complete history and prompt approval updates. Defer implementation changes until a repeated trace identifies the work.

### Independent ABBA follow-up · SC-048 remains open

Both source trees point to 88d1f88a. The only macOS difference in settled-src is a two-second diagnostic sleep in RoomProbe.swift:149–150 before timing starts. Command timestamps confirm A1, B1, B2, A2 in logs/sc-instrumented-{1,2} (A) and sc-settled-build-{1,2} (B). Each condition covered four 230-send fills with 10,000 prior messages. All eight recovery checks passed.

Per-fill p99 ranged from 2.20 to 29.06 ms immediately and 0.18 to 0.37 ms after waiting. One of 920 immediate sends exceeded 50 ms (51.53 ms returning to the main actor), versus zero of 920 delayed sends. The delayed probe still recorded a 65.30 ms UI tick gap during the send-and-settle window. Prioritize tracing work overlapping room opening. Four fills per condition cannot identify a responsible view or establish that stalls are eliminated. Keep the original timing gate and score. The diagnostic delay moved work outside measurement and should stay out of production.

**One-second diagnostic sample.** sc-trace-room:11–15 records three 67–83 ms main-actor returns and one 61.94 ms coordinator interval. In child-room.sample:9352–9376, 46 of 47 samples under that worker’s Coordinator.send stack entered the 8,000-page SQLite checkpoint path (SQLite.swift:92–93,330–345), 45 in sync calls. Separate fixture seeding also checkpointed. Aggregated stacks cannot assign samples to send 281 or identify a specific view behind the UI stalls. The 105.96 ms send during a local download in sc-mixed-final did not recur across sc-download-basebench-{1,2,3} or sc-download-verify-{1,2,3} (0/1,380 over 50 ms). Time each checkpoint with page counts and send IDs alongside UI publication and layout. Retain the WAL safety bound and original probe pending correlation.

## Independent intake

# 06 · Marcus Chen · ShadowCode performance · main 2b883589

1. **Executive summary.** The app limits large diff work and gateway responses. A project refresh can still make unlimited requests. Packaged UI latency remains an open measurement.
2. **Initial score 68/100.** Fixed rubric for both rounds, with partial credit for implemented controls and historical measurements. Interactive responsiveness 15/25 (instrumented, past stalls), repeated workload 16/20 (diff bounds and prior throughput), resource limits and cleanup 12/20 (gateway protected, projects unbounded), distribution size 14/15 (compact, identifiable payload), reproducible validation 11/20 (useful probes, missing current packaged and endurance results). Domain judgment separate from test coverage.
3. **Areas inspected.** Mac app, room send and refresh, SQLite queue history, diff previews, gateway, bridge, packaged files. Paths below start at macos/ unless stated.
4. **Evidence.** Measured scratch/board25/assets/sc/ShadowCode-3.0.2-1249.zip at 13,930,509 bytes and unpacked app at 44,536,398 logical bytes across 38 regular files excluding symlinks, including llama-server at 23,263,456. Artifact identity comes from Info.plist, source equivalence unverified. Board logs/sc-baseline:885–892 record passing oversized upstream and repeated tool cursor tests. Sources/ShadowCodeKit/Inference/Gateway.swift:709–730 limits the response. Sources/ShadowCodeApp/Model/ReviewLines.swift:55–102 limits complex comparisons and preview rows. Historical only, repository .ai-learning/KNOWN_ISSUES.md:3 reports 9/4,000 packaged sends over 50 ms. .ai-learning/SESSION_HANDOFF.md:3 reports zero over 50 ms for R31's coordinator benchmark. Tests/ShadowCodeKitTests/QueueFillBenchmark.swift:43–76 times coordinator calls, while Sources/ShadowCode/RoomProbe.swift:153–201 includes UI resumption. The latter remains necessary.
5. **Confirmed deficiency · P2 · project pagination.** Sources/ShadowCodeKit/Bridge/ShadowBridge.swift:342–345,365–375,439–442. Static trace, no runtime reproduction claimed. Have a local fake return an empty projects array and nextCursor 1 repeatedly. Each successful reply leaves count zero and cursor nonnil. The connection check or refresh continues making requests until interrupted instead of terminating with a useful error. MCPClient.swift:243–261 guards tool discovery only.
6. **Potential concerns.** Large room rerendering and actor scheduling may contribute to slow sends. No current trace isolates the cause.
7. **Recommended corrections.** Reject repeated project cursors and bound page count even on unique empty pages. Return an explicit error before replacing cached state with a partial result. Profile UI delays before changing scheduling.
8. **Required tests.** Bound fake requests and exercise repeated, cyclic, unique empty, valid multipage, cancelled and archived results, including cache preservation. Repeat eight 500-send packaged test-room fills on the same idle Mac with fixed seeded history before and after. Require correct order and visibility, record bootstrap, p99, maximum, count over 50 ms, UI tick gaps and process memory. Investigate every threshold miss. Run the release coordinator benchmark separately.
9. **Unverified areas.** No app launched in this pass. Fresh launch, animation, battery, CPU, memory, network throughput, extended sessions, older supported hardware, other platforms and before/after effects remain pending.
10. **Initial recommendation · VERIFICATION INCOMPLETE.** Hold release for pagination correction, independent tests and packaged latency evidence.

---

## Earlier board record

# Performance review · ShadowCode for Mac

Reviewer 06, Marcus Chen, Performance Engineering Lead. Round 1, 22 December 2026, commit 92eb5ffc.

## 1. Executive summary

**Score: 81/100.** ShadowCode starts quickly, does not poll when idle and stays under 190 MiB with a 10,000-message room. I found no P0, P1 or P2 in my area. There are five P3 defects.

The known "10,000-message stall" is mislabelled. In 18 fills of the real test app, one-off stalls over 50 ms appeared at every history size. The worst was 95 ms at 1,000 messages and 75 ms at 10,000. The database took under 0.5 ms in every measured slow send. The time went to the main thread before the send could resume. Shortening history alone will not fix it.

Is the hardware used as efficiently as reasonably possible? At rest, yes. In long rooms, no: Find, streaming replies and room refreshes all redo work already done.

## 2. Criteria and initial score

These criteria are locked for later rounds.

| Criterion | Weight | Score | Why |
|---|---:|---:|---|
| Launch and idle cost | 15 | 14 | App start-up step took 263 to 627 ms on a busy Mac. No app-wide polling found |
| Main-thread responsiveness | 25 | 18 | PERF-C1, C2 and C3 |
| Large rooms and database | 20 | 15 | PERF-C4 and C5. Message queries are indexed |
| Memory | 10 | 9 | 149 to 161 MiB peak for an empty room, 178 to 188 MiB with 10,000 short messages |
| Background and network work | 10 | 9 | Database work is off the main thread and the resource timer stops when hidden |
| Installed size | 10 | 8 | 44 MB test bundle. Symbols make up 9.5 MB |
| Repeatable performance evidence | 10 | 8 | Good real-window probe, but its fixture messages are about 10 characters long |

Scope note: no criterion depended on a check the owner removed, so no weight was moved.

## 3. Areas inspected

Launch, room loading and refresh, conversation view, Find, Markdown, streaming, the store and its indexes, approvals, timers, Quick Chat, session context and the packaged bundle.

## 4. Evidence collected

All runs were on one Apple silicon Mac mini with 24 GB, macOS 27.3. Other reviewers were using it, with load averages of 4 to 9. Small differences are therefore noise.

**Real test app, 230 sends into a room** (`room-quit.py --count 230 --measure`, sizes interleaved, six fills each):

| Earlier messages | Fills with a send over 50 ms | Worst send | Median time to settle | Peak memory |
|---:|---:|---:|---:|---:|
| 0 | 1 of 6 | 52 ms | 44 ms | 149–161 MiB |
| 1,000 | 5 of 6 | 95 ms | 38 ms | 151–159 MiB |
| 10,000 | 4 of 6 | 75 ms | 87 ms (48–123) | 178–188 MiB |

**Other checks**

- Profile of one 10,000-message run: the main thread was mostly waiting. The rest was largely layout and drawing. No app function stood out.
- Find scan, 10,000 messages, seven samples: 15 ms at 400 characters each and 45 ms at 1,500, with no match.
- Streaming, the product's Markdown view, one added token, two runs: 14 ms at 32 KB, 20 to 24 ms at 64 KB, 42 to 47 ms at 128 KB.
- Approvals, product table definition with 40 KB diffs, 15 samples: see PERF-C4.
- Synthetic 10,000-row list: 20 ms per whole-list update, against 2 ms at 1,000.
- Start-up integrity check, synthetic database: 5 ms at 13 MB, 27 ms at 68 MB, 108 ms at 274 MB.
- Coordinator's baseline: 89 app tests passed. The 483 kit tests had one failure, in the Open Interpreter activity test, which is outside my area.

**Disclosure.** While setting up a time-ordered profile, Apple's tracing tool started the installed ShadowCode instead of the test bundle. That broke the review's rules. The app ran for about 20 seconds with an isolated home and data folder. That folder's database had no rooms, messages or agents. A second, suspended copy was confirmed as mine and stopped. I did not check the real profile or Keychain. That trace is not used as evidence, and I did not repeat the method.

## 5. Confirmed deficiencies

| ID | Severity | Defect |
|---|---|---|
| PERF-C1 | P3 | One main-thread stall of 50 to 95 ms when a room starts filling, at any history size |
| PERF-C2 | P3 | Find rescans the whole conversation about four times per keystroke on the main thread |
| PERF-C3 | P3 | Each streaming update redraws the entire reply |
| PERF-C4 | P3 | Approval lookups read the whole table, including stored diffs |
| PERF-C5 | P3 | Any change reloads the entire conversation |

### PERF-C1 · Stall as a room starts filling

- **Category and place:** Main-thread responsiveness. `macos/Sources/ShadowCodeApp/Model/AppModel.swift:512-530` publishes the room and `Views/RoomView.swift:200-268` draws it.
- **Reproduce:** Run the probe above with `--history 1000`.
- **Expected:** No send waits more than 50 ms, the limit the project's own probe uses.
- **Actual:** 10 of 18 fills went over it, usually once or twice.
- **Impact:** A brief hitch when a busy room opens. Nothing is lost.
- **Root cause:** Partly known. The delay is always in returning to the main thread, never in the database. It comes in the first sends at 0 and 1,000 messages, and mostly around sends 40 to 50 at 10,000, when loading takes longer. This fits the first full layout of the room, but I have not proved which view is responsible.
- **Smallest correction:** Add timing marks around the first publish and first layout, then fix the view they identify. Do not shorten history on this evidence.
- **Regression test:** Six probe fills each at 0, 1,000 and 10,000 messages, with no send over 50 ms on a quiet Mac.

### PERF-C2 · Find repeats its scan

- **Category and place:** Main-thread responsiveness. `Views/RoomView.swift:121-125`, used at lines 136 to 142 and 151.
- **Reproduce:** Search a long room for text that is not there.
- **Expected:** One scan per change of query.
- **Actual:** `matches` is a computed property. With no match, the label, both buttons and the change handler each scan again.
- **Impact:** Four scans come to about 60 ms per keystroke at 400 characters per message and 180 ms at 1,500. These totals are calculated from the measured single scan. At 1,000 messages the cost is about a tenth of that.
- **Root cause:** Results are not stored.
- **Smallest correction:** Compute matching IDs once when the query or messages change, keep them in state, and wait briefly between keystrokes.
- **Regression test:** Count scans per query change and require one.

### PERF-C3 · Streaming redraws the whole reply

- **Category and place:** Main-thread responsiveness. `Views/MarkdownView.swift:13`. `ShadowCodeKit/Coordinator/Coordinator.swift:1405-1420` sends the full text up to every 33 ms.
- **Reproduce:** Stream a reply longer than 64 KB.
- **Expected:** Finished paragraphs are not laid out again.
- **Actual:** At 128 KB one update costs 42 to 47 ms, longer than the 33 ms between updates. Parsing is at most 1.6 ms of that. Layout is the rest.
- **Impact:** Typing and scrolling get slower during very long replies. Replies under 8 KB cost about 4 ms and are fine.
- **Root cause:** Every block is rebuilt from the full text and identified only by position.
- **Smallest correction:** Make each block an equatable view so unchanged blocks are skipped. Slow the updates for very long replies if that is not enough.
- **Regression test:** One token added to a 128 KB reply takes under 16 ms at the median.

### PERF-C4 · Approval lookups have no index

- **Category and place:** Database. `ShadowCodeKit/Persistence/Store.swift:46` (table), 1341 and 1353 (queries).
- **Reproduce:** Ask SQLite for the query plan. It reports a scan of `approvals`.
- **Expected:** A lookup by task or pending state does not grow with history.
- **Actual:** Rows are kept until their room is deleted. The pending-list query took 12 ms with 1,000 approvals (39 MB) and 51 ms with 5,000 (195 MB). With two indexes it took 1.6 to 1.9 ms.
- **Impact:** A slowly growing cost, off the main thread.
- **Root cause:** Only the ID is indexed, and large diffs sit in the scanned rows.
- **Smallest correction:** Add indexes on `task_id` and on `(state, created_at)` in a migration.
- **Regression test:** Require both query plans to use an index.

### PERF-C5 · Every change reloads the whole conversation

- **Category and place:** Large rooms. `Model/AppModel.swift:512-530`, called by the refresh loop at 620-643. Quick Chat at line 785 also reads a full transcript to keep six messages.
- **Reproduce:** Compare settle times at 0 and 10,000 messages in section 4.
- **Expected:** Adding one message costs about the same in any room.
- **Actual:** Messages, tasks, tools, conflicts and memories are all read again. Settle time doubled and peak memory rose by about 27 MiB, with messages of only about 10 characters.
- **Impact:** Extra work in long rooms. The refresh loop pauses between loads, which keeps it modest.
- **Root cause:** The refresh has no "changed since" read.
- **Smallest correction:** Load only the changed rows, or limit Quick Chat's query first as the low-risk step.
- **Regression test:** One new message in a 10,000-message room reads a bounded number of rows.

## 6. Concerns needing verification

- **Realistic long rooms.** The probe's messages are about 10 characters. Real replies are far longer, so 10,000-message figures here are best cases. This is my top concern.
- A new agent session loads every earlier message to build at most 12,000 characters of context (`Coordinator.swift:1296`). I did not time it.

## 7. Preferences and P4 enhancements

- Strip local symbols from the release app and keep a separate symbol file for crash reports. On the test build this cut the program from 17.6 to 8.1 MB, or about 1.3 MB compressed.
- Considered and rejected: changing the start-up integrity check. It protects data and costs about 27 ms at 68 MB.

## 8. Required tests

1. The PERF-C1 probe matrix with 1,000-character messages added.
2. The regression tests for PERF-C2 to C5.

## 9. Unverified areas

- Energy use over a full day and memory over a multi-hour session.
- The exact view behind PERF-C1.
- The local model helper's speed and memory.
- Start-up in a normal release build. My figures come from the instrumented test bundle.

Out of scope: microphones and cameras, live broadcasts, paid providers and accounts, a clean second Mac, older Macs, drive removal, power loss, spoken VoiceOver review and first-time users.

## 10. Initial release recommendation

**Not yet at the 95 minimum.** Nothing in my area is severe enough to block release on its own. Fix PERF-C2 and C4 first because they are small and certain. Then find the view behind PERF-C1.

## Round 2 (final)

22 December 2026, commit 9ab34eae. Same criteria and weights.

**Score: 87/100** (Round 1: 81). No P0, P1 or P2 in my area. Two P3 corrections are still open by plan, and I found three more P3 defects. Two of those three came from corrections in this review.

| Criterion | Weight | Round 1 | Round 2 | Why |
|---|---:|---:|---:|---|
| Launch and idle cost | 15 | 14 | 14 | The app's start step took 230 to 260 ms for a new library. The new lock and start check add almost nothing |
| Main-thread responsiveness | 25 | 18 | 21 | Find and long prose replies are fixed. SC-048 is open, and long code blocks got slower |
| Large rooms and database | 20 | 15 | 16 | Approval lookups are fixed. SC-052 is open, and some searches now hold up the library |
| Memory | 10 | 9 | 8 | Checking a 2.5 GB file takes 2.4 GB of memory |
| Background and network work | 10 | 9 | 10 | No new polling. The session read I was unsure about takes about 13 ms in a 10,000-message room |
| Installed size | 10 | 8 | 10 | 42 MB. The only deduction was for symbols, which I had listed as a P4 idea, and those cost nothing |
| Repeatable performance evidence | 10 | 8 | 8 | See the deductions |

### Remaining deductions

| Points | Reason | What would restore them |
|---:|---|---|
| 1 | Time to a usable window in an ordinary release build is unmeasured | That measurement on a quiet Mac |
| 2 | SC-048: the cause of the stall is unproven, and this version was not measured with earlier messages in the room | Six fills each at 1,000 and 10,000 messages with none over 50 ms, or the cause found and fixed |
| 2 | PERF-C6: a long code block is redrawn whole | Correct it |
| 2 | SC-052: the room reads every message on any change | Read only the changed rows |
| 2 | PERF-C7: searches with accents or other alphabets are slow and block the library | Correct it |
| 2 | PERF-C8: file checks keep the whole file in memory | Correct it |
| 2 | The room probe still uses messages of about 10 characters, and its final run had no earlier messages | Add 1,000-character messages and the two history sizes |

No points are held for owner decisions or because GitHub has not run this version.

### Results for my assigned corrections

The 75 tests I selected passed. My timings come from optimized builds of the old and new code, run in turn at a load of 5 to 7.

| ID | Result | Evidence |
|---|---|---|
| SC-009 | VERIFIED | All four tests passed. At 8 GB there is no recommendation and no Download button. 16, 18, 24 and 32 GB keep the model |
| SC-048 | NOT DONE | No fix was made. In the coordinator's final probe, 6 of 6 fills stayed under 50 ms (worst 34 ms), but only in an empty room. Round 1 saw most stalls at 1,000 and 10,000 messages |
| SC-049 | VERIFIED | One scan per change. The main thread was never away for more than 2.1 ms during a 39 ms scan of 10,000 messages |
| SC-050 | VERIFIED | One word added to a 128 KB prose reply: 30.9 ms before, 3.0 ms now. The nearby case it misses is PERF-C6 |
| SC-051 | VERIFIED | With 5,000 stored approvals (195 MB): 39.9 ms before, 0.07 ms now. The first start after the update took about 50 ms longer, once |
| SC-052 | NOT DONE | The first step works: Quick Chat's read went from 15.4 ms to 0.03 ms. The room still reads all messages, 13 ms for 10,000, off the main thread |
| SC-080, cost | VERIFIED | Each check took 0.2 ms for one 20 KB file, 6 ms for 50 such files and 25 ms for one 64 MB file. Twenty 64 MB files took 0.55 s. It runs off the main thread and off the coordinator |
| SC-083, cost | VERIFIED | 0.01 ms for the released app and 1 ms for a test copy with its own library |
| SC-092, cost | VERIFIED | 0.03 ms to take the lock and 0.02 ms to be refused. It does not wait or poll |

### New defects

**PERF-C6 · P3 · A long code block is redrawn whole on every update, and more slowly than before**

- **Place:** `Views/MarkdownView.swift`, `CodeBlockView` and `SyntaxHighlighter`.
- **What happens:** SC-050 skips finished blocks, but a code block is one block. Each update colours and lays out all of it.
- **Evidence:** One word added to a 32 KB block (about 480 lines) took 42 ms before and 52 to 58 ms now. At 16 KB it went from about 22 to 27 ms. Updates can arrive every 33 ms. Putting the system colours back was faster in all seven paired runs at 32 KB, usually by about 20%, so the SC-035 colours cause the added time.
- **Smallest correction:** Send updates less often while a long block grows, or colour it only when it is finished.
- **Regression test:** The existing long-reply test, with one 32 KB code block.

**PERF-C7 · P3 · Search Everything is about 130 times slower for words with accents or other alphabets**

- **Place:** `Persistence/SQLite.swift`, `contains_text`, used by `Store.searchMessages`. Caused by the SC-059 correction.
- **What happens:** The search runs on the store that also saves, so every save waits for it. Each pause in typing can start another search.
- **Evidence:** 10,000 messages of 1,000 characters. An English word took 6 to 9 ms, "naïve" 0.8 s and Russian or Japanese words 1.2 s. The old code took 6 ms but missed some matches. A draft save started during the search waited 0.8 to 1.2 s.
- **Smallest correction:** Compare through `NSString`, which took 3.5 instead of 73 microseconds per message with the same option. Better still, also use the display reader's connection.
- **Regression test:** Search a 10,000-message library for a non-English word and save a draft at the same time, with a limit on both.

**PERF-C8 · P3, older fault · Checking a file's checksum keeps the whole file in memory**

- **Place:** `Coordinator/AppPaths.swift`, `FileHash.sha256`.
- **What happens:** The file is read in 8 MB pieces, but the pieces are not released until the end. This happens after each model download, on Macs that may have only 16 GB. SC-080 now uses the same code.
- **Evidence:** A 2.5 GB file raised memory from 2 to 2,393 MiB. With each piece in an `autoreleasepool`, the peak was 11 MiB and the time and checksum did not get worse. The SC-080 check of twenty 64 MB files added about 1 GB.
- **Smallest correction:** That `autoreleasepool`.
- **Regression test:** Check a large sparse file and limit the memory added.

### Not checked

- The room probe with 1,000 or 10,000 earlier messages, and with realistic message lengths, on this version.
- Time to a usable window in an ordinary release build.
- Energy over a day, memory over several hours, and the local model helper's speed.
- The lock and file checks on network drives.

### Recommendation

**Conditional.** Nothing in my area blocks release. Correct PERF-C7 and PERF-C8 first, because both are small and the first came from this review. Then PERF-C6. The score stays below the 95 minimum until SC-048 and SC-052 are closed too.

## After Round 2

23 December 2026, commit b2a26cc3. Same criteria and weights.

**Score: 95/100** (Round 1: 81, Round 2: 87). The three corrections work as speed and memory corrections. SC-105 also makes the search miss whole words in Burmese and a few other languages, so **it needs one more change before release**.

### Results

Optimized builds of the old and new code, run in turn, load 6 to 9.

| ID | Result | Evidence |
|---|---|---|
| SC-105, speed (PERF-C7) | VERIFIED | Typing a Russian word in a library of 10,000 messages: the last result came about 10 s after the last key before, 0.26 to 0.49 s now. A draft save waited 119 to 294 ms before, at most 1.4 ms now |
| SC-105, results | REOPENED | PERF-C9. Accents, capitals, combining forms, whole emoji and the other large alphabets give the same results as before |
| SC-105, fresh data | VERIFIED | 500 messages were found straight after they were saved, 200 of them while another task kept writing |
| SC-106 (PERF-C8) | VERIFIED | A 2,500 MB file took 2.4 GB of memory before, 4 MB now. The checksums are right |
| SC-107 (PERF-C6) | VERIFIED | One more word in a 32 KB code block: 112 to 131 ms of processor time before, 23 to 27 ms now. Stopped, failed and finished replies end up coloured |
| Room probe | VERIFIED | It can now fill a room with 1,000 or 10,000 earlier messages of real length |
| SC-048 | NOT FIXED, now P4 | With 1,000 earlier messages, 1 of 6 fills passed 50 ms (51 ms). With 10,000, 2 of 6 did (worst 56 ms) |
| SC-052 | NOT DONE, now P4 | A full read of 10,000 messages of 1,000 characters takes 13 ms, off the main thread |

**Would a customer notice SC-048 or SC-052?** No. I sent messages one at a time, as a person does. In a room of 10,000 messages the longest wait after each was 32 to 40 ms at the median and 58 ms at worst. With 1,000 messages it was at most 27 ms. Neither should hold a release.

### New defects

**PERF-C9 · P3 · Search Everything misses whole words in Burmese, Kannada and Sinhala**

- **Place:** `Persistence/SQLite.swift`, `contains_text`. Caused by SC-105.
- **Reproduce:** Save "ရန်ကုန်မြို့" (Yangon city) and search for "ရန်ကုန်" (Yangon). The version before found it. This one says nothing matches.
- **Cause:** `NSString` refuses a match that ends inside a joined letter group.
- **Smallest correction:** When nothing is found, search again with `.literal` added. In a small program this found all the Burmese cases again and stayed about four times faster than the old search.
- **Regression test:** That pair of words.
- **Points:** None here, because it is about right results and not speed.

**PERF-C10 · P4 · Approval cards and long rooms now wait for a running search.** Reading the approval list took 221 to 439 ms during such a search, against under 1 ms before. Caused by SC-105.

**PERF-C11 · P4 · An unfinished code block can lose its colour once.** This can happen when someone leaves a room and returns while the block is still arriving. Otherwise colour never came and went, with replies sent one letter at a time.

### Score by criterion

| Criterion | Weight | Round 1 | Round 2 | Now | Why it changed |
|---|---:|---:|---:|---:|---|
| Launch and idle cost | 15 | 14 | 14 | 14 | Not measured again |
| Main-thread responsiveness | 25 | 18 | 21 | 23 | Code blocks cost about a fifth. SC-048 was measured with real rooms and is small |
| Large rooms and database | 20 | 15 | 16 | 18 | The slow search no longer holds up saving. SC-052 is small at real message lengths |
| Memory | 10 | 9 | 8 | 10 | PERF-C8 fixed |
| Background and network work | 10 | 9 | 10 | 10 | Not measured again |
| Installed size | 10 | 8 | 10 | 10 | Not measured again |
| Repeatable performance evidence | 10 | 8 | 8 | 10 | The probe now covers both room sizes and real message lengths |
| **Total** | **100** | **81** | **87** | **95** | |

### Remaining deductions

| Points | Reason | Can work in this code remove it? |
|---:|---|---|
| 1 | Time to a usable window in an ordinary release build is unmeasured | It needs a measurement on a quiet Mac. A start mark in the code would make it repeatable |
| 1 | SC-048: some fills still pass 50 ms | Yes, but the gain is uncertain. Make the message row lighter, starting with its menu. Then six fills at each size with none over 50 ms |
| 1 | PERF-C6, the rest: a 64 KB block still takes 48 ms for each word, and 183 to 198 ms once when it ends | Yes. Update long blocks less often, or lay them out in parts |
| 1 | SC-052: every message is still read on any change | Yes, but not with a small change. Read only the changed rows |
| 1 | PERF-C10 | Yes. Give the search its own reader, or drop a search that a newer letter has replaced |

Two of the points returned are judgements: one each for SC-048 and SC-052. Nothing in that code changed. In Round 2 their effect with messages of real length was unknown, and now it is measured.

### Not checked

A real model download, a day of use, and the installed app. The Mac was not quiet: the load was mostly between 6 and 9.

Out of scope, by the owner's decision: paid accounts, other Macs, power loss, and tests with people.

### Recommendation

**Conditional.** Correct PERF-C9, then approve. The other open items can wait.

### PERF-C9 checked again

Commit e1c34487, in the merged version c1f279d4. **VERIFIED.** This replaces "REOPENED" and the recommendation above.

- The search finds the Burmese, Tamil and Khmer cases again, and the Kannada and Sinhala words as they are normally typed. The project's 21 storage and search tests passed, with a new one for this.
- I repeated the comparison of every alphabet. Only historic letters, musical signs and a few Hindi pieces that begin inside a word still differ from the old search.
- A search that finds nothing costs 1.5 to 1.8 times as much as with one comparison. It is still four to five times faster than before SC-105.
- **PERF-C12 · P4 · new:** a few Kannada and Sinhala words are missed when the message and the search use different forms of the same letter, one composed and one decomposed. Bringing both to the composed form should correct it. I did not try that.
- PERF-C10 and PERF-C11 stay open as P4. The wait in PERF-C10 gets longer by about the same factor.

**Score: 95/100, unchanged.** PERF-C9 had cost no points. The five deductions above remain.

**Recommendation: approve.** Nothing open in this area is above P4.

## Final review, ef06da3b to 95a7fdc8

Added from the reviewer's own record on 23 December 2026. The last score below, 95, replaces the ones above.

**Score: 94/100 (95 at c1f279d4). Approve on performance.** Nothing open in this area is above P3. The point lost is for PERF-C13, a new finding.

I compared ef06da3b with c1f279d4 by reading every change in the sources and running both versions of the engine in optimized builds. My own times are processor time, measured one after the other at a load of 5 to 7. The room probe measures waiting time. I ran it at a load of 5.5 to 6.0.

### PERF-C9 and the search

**Still VERIFIED.** The search comparison has not changed since c1f279d4. Its tests pass in the coordinator's runs. A search that finds nothing takes about a quarter of the time of the old comparison there.

### New findings

**PERF-C13, P3: a small request from an agent can make a card of hundreds of megabytes.**

- **Reproduce:** put a 2 MB text file in a project. Ask OpenClaw's preview for an `apply_patch` that says "Add File: big.txt" 400 times. The patch is 10 KB.
- **Result:** the card holds 752 MB of text, because the file's current text is read and kept again for each entry. The card can be approved. Before, "Add File" kept 0 MB.
- **Saving it:** a card with 100 entries (188 MB) took 0.36 s to save. Memory was 675 MB higher than before the card was made, and the library's log grew to 208 MB. After that, each reading of the approval list took 0.5 s.
- **Impact:** the text is read before a person sees the card. A patch can have 20,000 lines, so by calculation one request could use all memory. That needs a faulty or misled agent. Ordinary changes are not affected.
- **Not only new:** "Delete File" repeated in the same way did this at c1f279d4 too, 752 MB for 400 entries. I missed it in earlier rounds. SEC-C18's correction (`withExisting`) adds the same fault for "Add File".
- **Place:** `OpenClawToolPreview.patch` and `ChangePreview.withExisting`. The other agents' previews call `withExisting` too; I only ran OpenClaw's.
- **Smallest correction:** refuse a change that adds or deletes the same file twice. Set a limit on all the text of one card, and allow only Deny above it.
- **Regression test:** the 400-entry patch gives a refusal and adds under 20 MB.

**PERF-C14, P4: reading the approval list is 5 to 8 times slower.** Titles are now redacted each time they are read.

| Stored approvals | c1f279d4 | ef06da3b |
| ---: | ---: | ---: |
| 100 | 0.3 ms | 1.5 ms |
| 1,000 | 2.0 ms | 15.5 ms |
| 5,000 | 10.3 ms | 78.7 ms |

This is off the main thread. It happens when an approval changes, and approvals are kept as long as their room. Correction: redact the old titles once, when the library is updated.

### The other changes

- **Previews that read existing files:** a new file takes 0.15 ms (0.06 before) and a 2 MB file 0.25 ms (0.16). A patch that updates 200 files takes 17 ms (7), and 2,000 files 205 ms (71). Files over 2 MB are not read.
- **Checks of similar names:** an ordinary path takes 0.1 to 0.2 ms (0.04). The worst name I made took 84 ms (5) and was refused. This runs in the agent's session, not on the main thread. Each check looks at the disk more often, so a slow network drive will feel it more. I did not measure one.
- **Links resolved outside the store:** better. Saves no longer wait for a slow project drive. By reading; I did not repeat the test.
- **Notices:** one message in a turn at most, drawn as plain text. No cost worth measuring.

### Room probe, my own run

ShadowCode Test, copied from the coordinator's build of ef06da3b. 230 messages sent in a row, earlier messages of 1,000 characters.

| Earlier messages | Fills over 50 ms | Slowest send in each fill |
| ---: | ---: | --- |
| 1,000 | 0 of 6 | 39 to 45 ms |
| 10,000 | 4 of 6 | 29 to 53 ms |

SC-048 passes at 1,000 and still fails at 10,000. It stays P4: at most one of the 230 sends was slow, and people do not send that fast. The highest memory was 235 MB.

The coordinator's final runs had no earlier messages: worst 28 ms at dd54dc81 and 29 ms at ef06da3b. The queue benchmark with 10,000 messages had no send over 3 ms, and the long export passed. The complete check should also run the probe with `--history 10000 --length 1000`.

### Score

| Criterion | Weight | c1f279d4 | Now | Why |
| --- | ---: | ---: | ---: | --- |
| Launch and idle cost | 15 | 14 | 14 | Unchanged |
| Main-thread responsiveness | 25 | 23 | 23 | Unchanged |
| Large rooms and database | 20 | 18 | 18 | PERF-C14 shares PERF-C10's point |
| Memory | 10 | 10 | 9 | PERF-C13 |
| Background and network work | 10 | 10 | 10 | Unchanged |
| Installed size | 10 | 10 | 10 | 43 MB |
| Repeatable performance evidence | 10 | 10 | 10 | The probe covers both room sizes, and I ran it on this version |
| **Total** | **100** | **95** | **94** | |

| Points | Remaining deduction | What would remove it |
| ---: | --- | --- |
| 1 | Time to a usable window in an ordinary release build is unmeasured | A measurement on a quiet Mac |
| 1 | SC-048, P4 | A lighter message row, then six fills at each size with none over 50 ms |
| 1 | PERF-C6, the rest: a 64 KB code block took 48 ms for each word in the last round | Fewer updates for long blocks |
| 1 | SC-052, P4: every message is read on any change | Read only the changed rows |
| 1 | PERF-C10 and PERF-C14, P4: the approval list waits for a search and costs more to read | A separate reader for the search, and titles redacted once |
| 1 | PERF-C13, P3 | The limit described above |

Open without a deduction: PERF-C11 (an unfinished code block can lose its colour once) and PERF-C12 (a few Kannada and Sinhala words), both P4 and unchanged in the source.

### Not measured

- Launch of an ordinary release build, energy over a day, memory over several hours.
- PERF-C13 in the running app or with a real agent. I ran the preview and the library code.
- The path check inside Pi, which is written in JavaScript, and projects on a slow network drive.
- Code blocks, searches and file checksums, again by me. Their code did not change, and their tests pass in the coordinator's run of ef06da3b.

Out of scope, by the owner's decision: paid accounts, other Macs, power loss, and tests with people.

### Last check: PERF-C13 at fbc0b89f

**PERF-C13: VERIFIED. Score 94/100, unchanged.** PERF-C13's point returns, and a slowdown added by this commit (PERF-C15, P3) takes one. Approve on performance.

I built ef06da3b and fbc0b89f in optimized builds and ran the same program with both. Times are processor time. Text size and memory are the better evidence.

### The card's text

The file is just under 2 MB. The patches are 2.5 to 10 KB.

| Patch | ef06da3b | fbc0b89f |
| --- | ---: | ---: |
| Add the same file 100 times | 188 MB | 0, no diffs |
| Add the same file 400 times | 752 MB | 0, no diffs |
| Delete the same file 100 times | 188 MB | 0, no diffs |
| Delete the same file 400 times | 752 MB | 0, no diffs |
| Add it under 100 spellings with capitals | 188 MB | 0, no diffs |
| Add it through 400 links | 752 MB | 7.5 MB, 396 say why not shown |
| Add 400 different names of 2 MB | 752 MB | 7.5 MB, 396 say why not shown |
| Delete 400 different names of 2 MB | 752 MB | 7.5 MB |
| Highest memory of the whole run | 1,731 MB | 225 MB |

- Saving a card at the limit took 14 ms and added 24 MB of memory. The 100-entry card at ef06da3b took 545 ms and 583 MB in this run. Reading the approval list then takes 19 ms (463 ms).
- A patch without diffs is declined without a card. I read this in OpenClaw's adapter.
- `ExistingFileCardTests` passes: 7 tests, including `aShortRequestCannotLoadAnyAmountOfText`. That test also covers Open Interpreter, which I did not measure myself.

**A card past the total can still be approved: right on performance grounds.** The cost has a limit either way, and files past the total are not read. My proposal to allow only Deny is withdrawn. Whether a person should approve unseen text is a question for the safety reviewers.

### Ordinary cards

| Card | ef06da3b | fbc0b89f |
| --- | ---: | ---: |
| Write a new file | 0.13 ms | 0.13 ms |
| Write over a 2 MB file | 0.23 ms | 0.25 ms |
| Patch that updates 10 / 200 / 2,000 files | 0.8 / 16 / 172 ms | 0.8 / 16 / 172 ms |
| Patch that adds over 10 / 200 / 2,000 files | 1.2 / 24 / 260 ms | 1.3 / 26 / 290 ms |
| Patch that moves 200 files onto existing ones | 44 ms | 89 ms |
| Replace all in a 50 KB file | 0.4 ms | 1.3 ms |

Not slower in a way a person would notice.

### New findings, both from this commit

**PERF-C15, P3, regression: a request that names many destinations takes time that grows with the square of its size.**

- **Reproduce:** call `ChangePreview.complete` for an edit with one diff, a `dest` list of existing files, and the same number of other files in `locations`.

| Destinations and other files | ef06da3b | fbc0b89f |
| ---: | ---: | ---: |
| 10 and 10 | 3 ms | 22 ms |
| 50 and 50 | 16 ms | 259 ms |
| 100 and 100 | 33 ms | 980 ms |
| 200 and 200 | 73 ms | 3,826 ms |

- **Cause:** `replaced(byMovingTo:from:)` looks up every source on disk again for every destination.
- **Impact:** the agent's session is busy for that time, before a card appears. This is not the main thread. By calculation, 2,000 and 2,000 would take over 6 minutes. It needs a faulty or misled agent: an ordinary move names one or two files. I did not test whether Stop works meanwhile.
- **Who:** agents that use ACP, and Pi, call this code. OpenClaw's and Open Interpreter's moves check one source each and are not affected.
- **Smallest correction:** in `complete`, look up the sources once, keep their file numbers in a set, and check each destination against it.
- **Regression test:** 200 destinations and 200 other files look up each source once.

**PERF-C16, P4: "replace all" is slower.** The text is now split and joined to know its size first. One replacement in a 2 MB file takes 25 to 51 ms (4 to 9 before), and 101 replacements in one request 2.9 s (0.5). Counting the matches first, then replacing as before, should cost less. It can wait.

### Final score

| Criterion | Weight | ef06da3b | fbc0b89f | Why |
| --- | ---: | ---: | ---: | --- |
| Launch and idle cost | 15 | 14 | 14 | Unchanged |
| Main-thread responsiveness | 25 | 23 | 23 | Unchanged |
| Large rooms and database | 20 | 18 | 18 | Unchanged |
| Memory | 10 | 9 | 10 | PERF-C13 verified |
| Background and network work | 10 | 10 | 9 | PERF-C15 |
| Installed size | 10 | 10 | 10 | Not measured again |
| Repeatable performance evidence | 10 | 10 | 10 | The new test covers the limit |
| **Total** | **100** | **94** | **94** | |

PERF-C15 loses a point because PERF-C13 did: the same severity, and the same kind of request. PERF-C16 is open without a deduction, like PERF-C11 and PERF-C12. The other four deductions are unchanged.

Not measured: the running app, a real agent, and the room probe on this version. Only the approval previews and the messages about a missing program changed in the sources.

### PERF-C15 and PERF-C16 at 2690ef3f and 95a7fdc8

**Both VERIFIED. No performance regression found. Final score 95/100.** Approve on performance.

I built fbc0b89f and 2690ef3f in optimized builds and ran the same programs with both. Times are processor time. The ef06da3b column is from the check above. The branch moved to 95a7fdc8 while I measured, so I repeated both programs there. Its results are in the last section before the score.

### PERF-C15: many destinations

| Destinations and other files | ef06da3b | fbc0b89f | 2690ef3f |
| ---: | ---: | ---: | ---: |
| 50 and 50 | 16 ms | 277 ms | 24 ms |
| 100 and 100 | 33 ms | 941 ms | 48 ms |
| 200 and 200 | 73 ms | 3,499 ms | 98 ms |
| 400 and 400 | not measured | not measured | 165 ms |

The time now grows in step with the size of the request. It stays so when one name is given 400 times as the source (219 ms) or as the target (149 ms). The test `manyMovesInOneRequestAreCheckedQuickly` covers it. `ExistingFileCardTests` passes at 95a7fdc8: 11 tests.

### PERF-C16: replace all

| Request | ef06da3b | fbc0b89f | 2690ef3f |
| --- | ---: | ---: | ---: |
| 2 MB file, one letter | 9.3 ms | 36 ms | 1.6 ms |
| 2 MB file, text that isn't there | 5.2 ms | 26 ms | 3.9 ms |
| 2 MB file, a whole line | 4.0 ms | 49 ms | 0.9 ms |
| 2 MB file, 101 replacements | 502 ms | 2,404 ms | 99 ms |
| 2 MB of one letter | 79 ms | 116 ms | 17 ms |
| 50 KB file, one name | 0.4 ms | 1.1 ms | 0.2 ms |

It is faster than before this round. A result over 8 MB is refused after 0.7 ms.

A search text made to almost match everywhere is still slow: 40 ms for 1,000 letters, 353 ms for 10,000 and 1.7 s for 50,000. This is not a regression. The same three searches had not finished after 4 minutes with fbc0b89f, when I stopped them. The request must contain that long text itself, so I don't record a finding.

### Ordinary cards and the limit

- Ordinary cards take the same time as at fbc0b89f: a new file 0.14 ms, a patch that updates 200 files 16 ms, one that adds over 200 files 27 ms.
- The limit of PERF-C13 holds: 0 for repeated entries and 7.5 MB for 400 names. Saving that card takes 15 ms. The highest memory of the run was 142 MB (224).

### The new head, 95a7fdc8

- PERF-C15 and PERF-C16 hold: 200 and 200 take 100 to 111 ms, 400 and 400 take 165 ms, and the 101 replacements 96 ms.
- PERF-C13 holds: 0 and 7.5 MB, highest memory 141 MB.
- Ordinary cards take about a tenth longer in this one run: a new file 0.16 ms, a patch that updates 200 files 19 ms, one that adds over 200 files 30 ms. The notes and the length of names are now checked too. Too little to notice, so not a finding.
- A side effect of the new rule on notes: my patches that delete 400 files and move 200 files onto existing ones can now only be denied. That is the purpose of SEC-C22, not a performance matter.

### Final score

| Criterion | Weight | fbc0b89f | 95a7fdc8 | Why |
| --- | ---: | ---: | ---: | --- |
| Launch and idle cost | 15 | 14 | 14 | Unchanged |
| Main-thread responsiveness | 25 | 23 | 23 | Unchanged |
| Large rooms and database | 20 | 18 | 18 | Unchanged |
| Memory | 10 | 10 | 10 | PERF-C13 holds |
| Background and network work | 10 | 9 | 10 | PERF-C15 verified |
| Installed size | 10 | 10 | 10 | Not measured again |
| Repeatable performance evidence | 10 | 10 | 10 | New test for PERF-C15 |
| **Total** | **100** | **94** | **95** | |

The five remaining deductions, 1 point each: launch of a release build is unmeasured, SC-048, the rest of PERF-C6, SC-052, and PERF-C10 with PERF-C14. PERF-C11 and PERF-C12 stay open without a deduction.

Not measured: the running app, a real agent, and the room probe on this version. Only the approval cards changed in the sources since fbc0b89f.

## Final version, dcbed274: room probe with 10,000 messages

Added from the reviewer's own record on 23 December 2026. It corrects the statement above that SC-048 passes with 1,000 earlier messages.

**Score 95/100, confirmed. Approve on performance.** SC-048 stays open at P4.

I used the test build that the complete check final8 left, copied to my own folder, with a temporary home and library. Each fill sends 230 messages in a row. Earlier messages have 1,000 characters. The load was 5 to 7, about as in my run at ef06da3b.

| Earlier messages | Fills over 50 ms | Slowest send in each fill | Longest gap in the main thread | Highest memory |
| ---: | ---: | --- | ---: | ---: |
| 0 | 0 of 6 | 27 to 36 ms | 44 ms | 153 MB |
| 1,000 | 5 of 18 | 37 to 62 ms | 62 ms | 166 MB |
| 10,000 | 9 of 18 | 8 to 65 ms | 74 ms | 236 MB |

- In each fill over 50 ms, one send of the 230 was slow, never more. The time is spent after the message is saved, while the window updates.
- With 10,000 earlier messages, 99 of 100 sends took at most 31 ms in every fill.
- All 42 fills reopened with their 230 messages paused and nothing lost. Half of them were ended by force.

**Correction to my run at ef06da3b:** I wrote that SC-048 passes at 1,000 earlier messages (0 of 6, 39 to 45 ms). With 18 fills it does not: three sets gave 3, 2 and 0 of 6. The value lies close to the limit, and six fills were too few. I have no comparison at the same time with ef06da3b, so noise on this Mac is likely but not proven. No source of the window, the room or the library changed between the two, only approval cards and the text of one message about a program that can't start.

**Changes since 95a7fdc8:** I read them all. They show the folder a command runs in, and keep a move onto its own name from giving a warning. The new `CommandFolder.read` looks at each named place a fixed number of times, so its cost grows in step with the request. The names in a move are looked up once more, also in step. I did not measure these cards again.

The score has the same five deductions of 1 point as at 95a7fdc8. SC-048 was already one of them, for 10,000 messages, so the correction does not take another.

Not measured: launch of an ordinary release build, and a real agent.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. **For `7ad464d2` Performance gave 96,** by reading, with no new measurement. The coordinator reported it, and there is no record from the reviewer. `final29`'s room probe had no step over 50 ms.

### 3c30d5f8: launch, long code blocks and the long room

**Score 94/100, and 96 if GitHub's macOS 15 job is within the limits.** Before this it was 95 at dcbed274, 92 at 1690a8c8 and 93 at 5deeb98b. The points lost at 1690a8c8 were for slow code blocks on macOS 15 (2) and loose test limits (1, returned at 5deeb98b).

#### Launch: accepted, 1 point back

Final18's plain test build, 1,000 messages of 1,000 characters, a fresh copy of the library for each start, a temporary home. Milliseconds from just before the program is started.

| Ten starts | Fastest | Median | Slowest |
| --- | ---: | ---: | ---: |
| Window on screen, final18's build unchanged | 270 | 296 | 483 |
| Window on screen, my copy | 257 | 287 | 300 |
| Room laid out at its end, my copy | 412 | 456 | 493 |
| A typed letter is in the message field, my copy | 418 | 460 | 496 |

One start before these, the first after I signed the copy, took 859 ms. My limits were a median under 1 s and a worst under 2 s.

- **On screen** comes from the window server's list of windows.
- **Room and typing** come from a small library loaded into a copy of the app. The copy was signed again without the hardened runtime, because that refuses the library. The room counts as shown when its list has its full height and stands at its end in two looks in a row. A picture of the window's content, drawn by the app at that moment, showed the last messages. The typed letter was a key event given to the window, and it was still there 1.5 s later.
- **Not measured:** the pixels on the screen, a real keyboard, a start from the Finder, the first start after the Mac restarts, and a start with the window in front. The window was not the active one in any start.

#### Long code blocks

Growing blocks are drawn in pieces, and long finished blocks are plain before macOS 27. Final18 gave 4 and 13 ms for one more word at 32 KB (27 and 9 ms in final16), and 138 to 167 ms when a block ends or opens. The two macOS 15 points wait for GitHub's figures. By reading: a long block with no line breaks is still one piece, so it gains nothing while it grows. No deduction.

#### Room probe with 10,000 messages: no regression

A first run gave 15 of 18 fills over 50 ms, more than the 9 of 18 at dcbed274. I built dcbed274 again and ran both by turns:

| 24 fills each | dcbed274 | 3c30d5f8 |
| --- | ---: | ---: |
| Fills over 50 ms | 16 | 17 |
| Slowest send | 69 ms | 67 ms |
| Longest gap in the main thread | 84 ms | 83 ms |

They are the same. With 1,000 messages, 0 of 6 fills were over 50 ms (42 to 48 ms). SC-048 stays open at P4.

Remaining, 1 point each: SC-048, the rest of PERF-C6, SC-052, and PERF-C10 with PERF-C14.
