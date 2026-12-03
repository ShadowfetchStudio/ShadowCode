# Native qualification for the December 2 ShadowBot candidate

The baseline is the installed 2.8.0 PR candidate at `a58628b`. Tests used an Apple M6 Mac mini (12 CPU cores, 24 GB RAM) on macOS 27.2.1, Rust 1.95.0, Xcode 27.1 with its macOS 27 SDK, the locked offline Cargo dependency set and disposable project directories. Production packaging has a [separate record](current-release.md).

## Peer inbox latency

Every native bot turn prepares context that includes the latest four inbound messages. The previous query walked backward through the session event index. When 20,000 ordinary events separate consecutive messages, it must examine many unrelated rows. The new partial index contains just `bot.message` entries and keys them by recipient and increasing event ID. Opening an existing database creates it once. Schema version 28 and message payloads are preserved. The upgrade integration test reopens a pre-index profile and checks the format, original row count, recipient isolation and message order. [SQLite partial indexes](https://www.sqlite.org/partialindex.html) · [Upgrade tests](../../../native/core/tests/upgrade_fixtures.rs)

| `Store::bot_guidance` on 200,000 fixture events | p50 | p95 |
| --- | ---: | ---: |
| Baseline core, ordinary session event index | 29.593 ms | 61.811 ms |
| Candidate core, peer message index | 0.068 ms | 0.183 ms |
| Candidate against pre-index profile, same-binary comparison | 26.838 ms | 29.738 ms |
| Same candidate after reopening with its new index | 0.063 ms | 0.182 ms |

The benchmark uses the app’s bundled SQLite 3.54.1 and a debug core. Ten peer messages are distributed evenly among 200,000 events. Each run starts with six warm-up reads and then records 80 reads, with no inference, network or graphical rendering. Every read asserts that the four expected messages are present and the fifth is absent. SQLite named `events_session_id` before the change and `events_bot_inbox` afterward. The target for this fixture is a p95 below 5 ms. Run `cargo run -p shadowcode-core --locked --example qualification_bot_inbox` to repeat the same-binary measurement. [Benchmark](../../../native/core/examples/qualification_bot_inbox.rs)

## Integration and load

The initial native bot and upgrade suites passed seven bot cases and four upgrade cases. They exercise saved photos, routines, recorded handoffs, project separation, personalized knowledge and procedures, conflicting edits, every historical profile fixture, and refusal of a newer format. The expanded room and picker tests are recorded below.

The mixed-service fixture uses three bots and a disposable project. It activates conversations, writes and rereads one versioned file, rejects stale revisions, exchanges synthetic peer messages, writes 24 events per cycle, reads the event window, and checks persistence after reopening. The profile's SQLite integrity and the exact count of persisted events are checked separately. Each 60-second burst uses a target 250 ms interval. Both debug runs took place alongside builds, producing variable disk and scheduler contention. These measurements include real disk operations and exclude model execution and the desktop renderer.

| 60-second development workload | Baseline | Candidate |
| --- | ---: | ---: |
| Actual seconds | 60.071 | 60.540 |
| Cycles / service calls | 231 / 1,484 | 210 / 1,348 |
| Events verified / stale writes refused | 5,544 / 20 | 5,040 / 18 |
| Service reopens | 3 | 3 |
| Call p50 / p95 / p99, ms | 1.291 / 36.506 / 58.008 | 1.205 / 59.259 / 332.168 |
| Peak resident memory | 36.52 MiB | 33.30 MiB |
| CPU, percent of one core | 7.68 | 5.93 |
| Peak profile footprint | 5.09 MiB | 5.00 MiB |
| SQLite integrity check | ok | ok |

The candidate's burst tail was slower. Most of the additional latency appeared on versioned file writes and session activation. The dedicated inbox comparison isolates the optimization above. File and session operations continue to dominate the whole-service tail.

## Project room and API verification

The expanded bot suite passed nine cases, including room pagination, append idempotency, project selection, and backup. Both API-contract tests passed, and all four upgrade cases passed. The [concurrent room test](../../../native/core/tests/bot_room_load.rs) synchronized eight clients on four worker threads. Each client submitted the same 64 request IDs to a room with eight recipients. Following shutdown and reopen, another 64 retries returned their original post IDs. All 576 responses were checked. SQLite contained exactly 64 posts and 512 unique recipient receipts, no recipient had a model job, and `PRAGMA integrity_check` returned `ok`. The test body completed in 0.20 seconds in the first run. Run `cargo test -p shadowcode-core --locked --test bot_room_load --test bots --test api_contract --test upgrade_fixtures` to repeat these checks.

## Interruption and restart

A development workload stopped after 639.68 seconds when the final project-room code became available. Its 214 complete cycles left all 5,136 expected markers in SQLite and passed the integrity check. A separate, first final-core attempt lost its host execution connection after 312.279 seconds and 105 cycles. A read-only reopen found exactly the acknowledged 1,260 markers, 27 posts and 81 recipient receipts. SQLite returned `ok`. Neither interrupted duration is included in the subsequent full run.

The [final workload](../../../native/core/examples/qualification_bot_workspace.rs) uses three real native bot profiles under a temporary offline profile. It interleaves selection, versioned file edits, stale-write rejection, per-bot event windows, knowledge and procedure lookup, room posting and duplicate-request receipts. It validates the last room entry and every persisted count after its final reopen. Run `cargo run -p shadowcode-core --locked --example qualification_bot_workspace -- 3600` to repeat it. On this Mac the observed executable was linked against the debug `shadowcode-core` archive with SHA-256 `f9577e51cedf35fd616f267bbc13bf55c5a246ee05d940269ebd5af8593365d1`.

## One-hour offline endurance result

On December 2, from 17:54:39 to 18:54:39 Eastern, the mixed native service workload completed 3,600.119 seconds continuously. The wrapper measured 3,600.220 seconds and the process exited with status 0. The production bot and storage paths exercised here are unchanged in the final package. The project instructions change has separate integration coverage.

The fixture completed 1,201 cycles and 7,812 timed service requests. It persisted 14,412 event markers, 301 posts and 903 recipient receipts. Every duplicate submission returned the original receipt, all 101 stale writes were refused, and three scheduled service reopens plus a final independent reopen succeeded. No recipient had a running model job at completion. Fifty-five independent snapshots, taken about a minute apart from minute five onward, all passed SQLite integrity, receipt-count and orphan checks. The final reopened database also passed integrity and exact row-count checks.

Service request p50, p95 and p99 were 0.592, 43.690 and 93.702 ms. Initial room posts had p95 1.901 ms. The workload plus its lightweight monitor consumed 43.938 CPU seconds, or 1.22% of one core. The monitor verified the process path and collected 120 resource samples over 3,571 seconds, recording 44.50 MiB read, 556.36 MiB written and four threads at every post-startup sample. Full-process peak RSS was 43.86 MiB. The kernel’s physical-footprint and RSS readings are reported separately.

| Elapsed minutes | Cumulative cycles | Complete-cycle p95, ms | Sampled peak RSS, MiB | Peak physical footprint, MiB |
| ---: | ---: | ---: | ---: | ---: |
| 10 | 200 | 184.01 | 27.42 | 6.81 |
| 20 | 400 | 75.41 | 30.16 | 10.00 |
| 30 | 600 | 302.63 | 33.20 | 13.98 |
| 40 | 800 | 81.07 | 36.28 | 14.92 |
| 50 | 1,000 | 127.71 | 40.50 | 17.55 |
| 60 | 1,201 | 190.86 | 41.66 | 23.20 |

The per-window RSS grew as the fixture retained timing samples and the database accumulated history. The fixed-history follow-up below checks a constant database. This hour covers native offline storage and service operations. Desktop rendering, long-running inference and live providers require separate observation. The full cycle trace SHA-256 is `80f629dd062417d3b2a715d3ff2de0125417290162ae9aef1c7af0f0e4c6e7b5`. The independently sampled resource trace SHA-256 is `31534acf53bed163cd84a941513ef146b9e5fd299d7f0ab287460e8f65745b73`.

## Native suite result

The unchanged PR head ran 95 executables in 587.97 seconds, with 1,211 passed, 333 failed and 20 ignored. The initial integrated bot revision `dbb4a11` ran 96 executables in 261.17 seconds with 1,226 passed, 333 failed and 20 ignored. The final product revision `d4e36c1` added three tests for the per-project instructions file and ran all 96 in 405.18 seconds with **1,229 passed, 333 failed and 20 ignored**. Comparing the executable and full test name identified exactly the same failures in all three runs. The final full command returned 101. Different amounts of compilation were needed, so these times are run durations. [Per-executable coverage](current-native-suites.md)

The final product run started at native source-and-test fingerprint `e3b962bf6f09624eae19978d930a0740b207db9f7d43191fe51159e87f092962`. During its execution, qualification commit `12c7907` revised the custom endpoint fixture after its full-suite executable had already compiled. The ending fingerprint was `d0fef17967f59ade141abb47ce0b072e1bc1b5f9b076046105bcc998a9a1d7a2`. Core production source stayed at Git tree `8780e61620d65a2c0e47ea6fc30a70955e75809b`, and the desktop source was identical in both commits. At the qualification head, the rebuilt endpoint suite recorded two passes and the same failed loopback integration. Both hosted Linux architectures then passed the full real-loopback fixture, including its model-probe and task request counts. Each job stopped later at a separate remote-access fixture. [ARM64 run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46994107390/job/143868703768) · [x86-64 run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46994107390/job/143868704450) · [CI evidence](current-ci.md)

Independent probes confirmed that the managed runner refused a private loopback TCP bind and a Unix socket bind in a fresh test directory, both with `EPERM`. Of the 333 failure records, 207 name a listener, port or the mock listener fixture, 100 explicitly report another permission denial, and four name the nested sandbox. Of the remaining 22, four initially stopped before reaching the fixture because the default debug CLI was absent. Rerunning the entire data-care and real-engine recovery suites with `SHADOW_DESKTOP_BINARY` pointed at the packaged executable produced 16 passes and six failures in 25.70 seconds. All six reported `EPERM`, including the four previously stopped by the missing CLI. Eight HTTP/MCP cases timed out at the same readiness check. Their two suite logs contained exactly two and six Node listener `EPERM` errors. Isolated control-descriptor, OpenRouter, native macOS preview and updated endpoint tests each exposed a child or native socket `EPERM`. Two other preview cases reached the same empty-port parse after their Python server fixture exited with stderr suppressed. One worktree port case failed its check for port environment variables. Its allocator populates those variables only after binding a free loopback port. Three local model fixture cases ended with readiness, missing request or GPU-error assertions. The corresponding three cases passed on both hosted Linux architectures. Their local causes remain inconclusive. All 333 retain their local failed status.

All 26 native desktop cases passed, including default, explicit and XDG profile selection and fallback on older macOS. `d4e36c1` passed pinned `cargo fmt --all --check` in 1.74 seconds and `cargo clippy --workspace --all-targets --offline --locked -- -D warnings` in 127.87 seconds including build-lock wait. Both passed again on `12c7907` in 1.36 and 4.07 seconds respectively. The starting PR head failed formatting in two expressions in `remote/policy.rs`.

After updating the endpoint, remote-access, remote-security and engine-handoff fixtures, all 96 executables ran again in 232.88 seconds. The result was 1,229 passed, 333 failed and 20 ignored. Every failed executable and test name matched the baseline. The native source-and-test SHA-256 was `3be1ee00bb7e3f3979ade870b622a1d0630552af869fb5b6c57d46a2bbc62e1d` at both ends of the run. Pinned formatting and strict all-target Clippy passed in 1.93 and 5.36 seconds.

Of the 333 local failures, 265 exact test names passed on both hosted Linux architectures at `12c7907`. One remote-access expectation failed on both and was subsequently updated to reflect the host-only trust policy. The other 67 did not appear in those fail-fast or platform-specific logs. The detailed matrix above reports the managed Mac result. [Linux ARM64](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46994107390/job/143868703768) · [Linux x86-64](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46994107390/job/143868704450)

## Mixed-service repeat

After the two workspace test runs finished, the same 60-second fixture ran four times sequentially, baseline then candidate twice then baseline. Each run used a fresh project and the same workload, with a separate low-rate endurance fixture active throughout. All four preserved the expected markers, refused stale edits, reopened the service three times and passed SQLite integrity checks. The table pools timed requests within each pair of runs. Individual baseline p95 values were 43.258 and 24.522 ms, and candidate p95 values were 31.536 and 26.826 ms. The per-run variation shows why this result depends on the host workload.

| Two runs per build | Baseline | Final core |
| --- | ---: | ---: |
| Total observed seconds | 120.117 | 120.137 |
| Cycles / service calls | 477 / 3,062 | 478 / 3,068 |
| Persisted markers / stale writes refused | 11,448 / 40 | 11,472 / 40 |
| Call p50 / p95 / p99, ms | 0.622 / 36.274 / 67.814 | 0.407 / 28.858 / 53.898 |
| Peak resident memory | 37.02 MiB | 34.80 MiB |

A fixed-history follow-up used a consistent disposable SQLite backup taken during the run. Its 5,928 markers, 124 posts and 372 recipient receipts stayed constant. An independent debug process made 3,602 native reads in 1.382 seconds over 1,200 cycles, checked the expected event cursor, unchanged roster and latest four room notes every cycle, then shut down. Resident memory measured 23.55 MiB before the loop, 24.36 MiB at cycles 100 and 600, and 24.56 MiB at cycle 1,200. The final independent SQLite check returned `ok` and the counts were identical. This comparison held history size fixed while the separate hour-long process appended rows.

Both native observers exited successfully. After the final fixture run the private Rust target, dependency cache, disposable checkout, workload profiles and probe binaries were removed. The 20 entries occupied 14.16 GiB as reported by `du` before removal. Raw local logs, aggregate metrics, command sources and one verified 2.7 MiB synthetic snapshot remain available for audit. The volume uses shared APFS storage, so the summed entry sizes are distinct from the change in free space.
