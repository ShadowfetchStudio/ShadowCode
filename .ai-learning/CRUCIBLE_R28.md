# ShadowCode · R28 · 21 December 2026

**Conditional local readiness. Hold public distribution.** Source c8e419ab, f3c69d37 and 2560a097 on crucible/r28, from 504bc1e9. This round fixed one high-severity defect, tested an untested rollback path and removed a repeated queue scan. Pauses when the window takes back control in long rooms are still open. No release, installation, signing or notarization was part of this round. Installed and downloadable builds predate these changes.

## Defects

| ID | Severity | Status | Finding |
|---|---|---|---|
| SC28-01 | High | Verified for the forced interleaving | A late tool result crossed into the next turn |
| SC28-02 | Performance | Partially verified | Each visible message scanned the whole task queue |
| SC28-03 | High | Fixed. Hosted build confirms after push | The SC28-01 fix did not compile with the hosted runner's older Swift compiler |
| Bridge rollback | Unverified concern from R27 | Verified, no defect found | Encoding and prune failures restore the earlier state |

**SC28-01.** Approve a fetch and hold it before network I/O. Cancel the turn, start another, then release the fetch. Expected: its result stays with the cancelled turn. Actual: the old tool ID appeared in the new turn. ActionSession looked up the current turn again after each suspension. It now captures the owning turn before the first suspension, checks it before showing the approval and before starting work, and sends late events only to the original stream. The regression failed on the old code (one issue in 13 checks). All 13 passed after the fix, followed by 10 of 10 replays. Cancelling does not undo work that has already started. The cancellations just before the approval card and just before dispatch were reviewed in code but not forced separately.

**SC28-02.** AppModel now groups original tasks by correlation when the room's task list changes. Tests cover order, retries, in-place updates and clearing the selection. Six alternating Release trials include building the index.

| Routing work, median | Before | After |
|---|---:|---:|
| 20 rows | 0.123 ms | 0.069 ms |
| 10,500 rows | 67.91 ms | 0.88 ms |

A lazy transcript shows few rows at once, so the second line is a worst case. It is not window latency.

**SC28-03.** Commit 3c8ced8f passed every local check but failed to build in [hosted Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/51034094115). Local testing used only a newer compiler. That run's older compiler rejected the shared mutable turn object as a possible data race. In 2560a097, waiting calls hold an immutable value and compare its ID, and cancellation stays inside the actor. Behavior is intended to be identical. The turn regression passed 10 of 10 replays, the full suite passed again with 538 passes and 34 skips, and 20 focused tests passed under each sanitizer with one benchmark skipped. The window comparison, gateway and endurance runs used the build before this change and were not repeated. The acceptance reviewer has not seen this follow-up.

**Bridge rollback.** One test writes a valid change and then a nonfinite date. Another makes pruning fail at the 2,000-event limit. Both keep the earlier data and accept the next write.

## Long-room window comparison

R27 and R28 ad hoc test bundles, 10,000 earlier messages, 500 sends for each normal and forced exit. Order was ABBA, then BAAB.

| | R27 | R28 |
|---|---:|---:|
| Sends | 4,000 | 4,000 |
| Over 50 ms | 15 | 9 |
| Slowest phase was the coordinator | 7 | 1 |
| Slowest phase was the return to the UI | 8 | 8 |
| Worst send | 208.10 ms | 82.50 ms |
| Median time to queue 500 sends | 567.5 ms | 360.5 ms |

**The return to the UI did not improve.** All of the drop came from the coordinator phase, which the routing change does not touch. Its cause is not established, and eight runs per version on a shared machine cannot rule out ordering or load. A separate fresh room had zero of 460 sends over 50 ms, worst 29.63 ms. Every reopen in both versions kept the exact paused count, one interruption, no pending approvals and no writes.

## Automated evidence

- Full suite: 538 passed, 34 skipped, none failed.
- Address and thread sanitizers: eight focused tests passed under each. One opt-in benchmark was skipped. Leak detection was disabled.
- Gateway: 621 rounds and 59,628 replies in 14,406.8 seconds. No wrong replies or connections left open. Open files ranged from 31 to 35 and ended at 33. Memory ended at 21.2 MiB with a post-warmup slope of +0.01 MiB/hour.
- Compact approval and dark agent discovery images were reviewed. Probed controls had no missing or unnamed labels.

## Endurance

Both runs passed the duration and cycle reconciliation in [session_timing.py](../macos/scripts/session_timing.py). They used scripted agents and synthetic drafts, and other work ran on the machine.

| Mode | Seconds | Rooms | Turns | Undos | Peak MiB | Peak descriptors | Median ms | p95 ms | Max ms | Over 1 s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Debug | 21602.032 | 11344 | 34032 | 2836 | 12.219 | 18 | 69.468 | 91.052 | 5065.285 | 4 |
| Release | 28801.120 | 15146 | 45438 | 3787 | 12.454 | 17 | 66.666 | 89.402 | 4916.384 | 3 |

All seven cycles over one second came in the first 30 seconds, mostly during setup. Both room runs and the Shadow Studio editor run had started together on an external drive that had reconnected two minutes earlier, and all three slowed in the same period. That suggests a shared machine stall, but the cause was not isolated. After the first hour, memory changed by less than 0.01 MiB/hour in both modes.

Three earlier pairs of runs stopped before finishing and are excluded: an interruption at 16:30, a termination at 17:56 as another app was force quit, and a crash at 21:24 when the external drive disconnected. None logged a test failure.

## Review

| Pass | Result |
|---|---|
| Destruction | Reproduced SC28-01 and forced both bridge failures |
| Reconstruction | Turn ownership fixed with a regression that failed first |
| Acceleration | Routing measured before and after. UI return still open |
| Refinement | Help and guide explain what stopping a turn can and cannot do |
| Certification | Conditional. Named gates below remain |

The seven rounds covered requirements and architecture, function, edge cases, recovery, performance, visual and accessibility, and acceptance. Five contributors combined the ten protocol roles: coordinator, Code engineer, Studio engineer, performance reviewer and a separate acceptance reviewer, who conditionally accepted these narrow fixes. This was not ten independent people. A later session, which wrote none of the code, recomputed the figures here from the raw logs and corrected the draft account of the window comparison.

## Certification judgment

Release quality **77/100**. Extreme **6,930/10,000**. Scores start at zero and cover this round only. R27 was 73/100 and 6,700/10,000 and is unchanged.

| Evidence and remaining deduction | Release | Extreme |
|---|---:|---:|
| Turn ownership, rollback, reopen and endurance. Two interleavings, real sleep and outages untested | 22/25 | 980/1200 |
| Routing and queueing measured. UI return stalls unchanged, no launch or energy study | 15/20 | 680/1000 |
| Approval and recovery completed by script. Human five-job evidence missing | 14/20 | 700/1000 |
| Fail-first test, full suite and focused sanitizers. No coverage or mutation figures, hosted checks follow the push | 13/15 | 970/1200 |
| Rollback and secret checks. Real provider credentials untested | 9/10 | — |
| Ad hoc signature only. Developer ID, notarization and clean install not performed | 1/5 | 100/500 |
| Keyboard and compact probes. VoiceOver and sidebar contrast pending | 3/5 | 450/800 visual, 400/700 accessibility |
| Scripted agent scope. Real integrations unverified | — | 1150/1500 |
| Two contained changes to existing types. Wider concurrency and dependency review pending | — | 670/1000 architecture, 520/700 maintainability |
| Test instructions updated. Clean setup unverified | — | 310/400 |

Product Excellence stays pending. First-time and returning human jobs were not tested.

## Remaining risks

- Check changes with the hosted compiler before they reach main. Local checks missed SC28-03.
- Profile the main thread during the return to the UI. This is the weakest measured area.
- Force cancellation just before the approval card and just before dispatch.
- Check VoiceOver, live sidebar contrast and real providers by hand.
- Any Mac release needs a fresh Developer ID build, notarization and clean installation.

[Test instructions](../macos/TESTING.md#r28-turn-isolation-routing-and-bridge-rollback) · [R27 endurance](R27_ENDURANCE.md)
