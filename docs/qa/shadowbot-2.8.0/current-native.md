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

## Native suite result

The unchanged PR head ran 95 executables in 587.97 seconds, with 1,211 passed, 333 failed and 20 ignored. The native source and manifests match commit [`dbb4a11`](https://github.com/ShadowfetchStudio/ShadowCode/commit/dbb4a116321ba795a5e344008555ac89708de50c). The final candidate ran 96 executables in 261.17 seconds, with 1,226 passed, 333 failed and 20 ignored. Comparing the executable and full test name identified exactly the same failures in both runs. The final command returned exit code 101. The runtime source, test source, examples and Rust manifests produced the same SHA-256 at the beginning and end of this run (`d97e3a34765f28770688b9f501dfa6435dffafc51004967c156959236419de42`). The run times include different compilation work and should be used only as run durations. [Per-executable coverage](current-native-suites.md)

Independent probes confirmed that the managed runner refused a private loopback TCP bind and a Unix socket bind in a fresh test directory, both with `EPERM`. Of the 333 failure records, 207 name a listener, port or the mock listener fixture, 100 explicitly report another permission denial, and four name the nested sandbox. The remaining 22 records include assertions, timeouts and agent lifecycle exits without a decisive environment diagnostic. They need execution where those facilities are available. These checks retain failed status.

After the last WebKit profile changes, all 26 native desktop cases passed, including default, explicit and XDG profile selection and fallback on older macOS. Pinned `cargo fmt --all --check` returned 0 in 1.57 seconds, and `cargo clippy --workspace --all-targets --offline --locked -- -D warnings` returned 0 in 3.50 seconds with a warm cache. The starting PR head failed formatting in two expressions in `remote/policy.rs`.

## Mixed-service repeat

After the two workspace test runs finished, the same 60-second fixture ran four times sequentially, baseline then candidate twice then baseline. Each run used a fresh project and the same workload, with a separate low-rate endurance fixture active throughout. All four preserved the expected markers, refused stale edits, reopened the service three times and passed SQLite integrity checks. The table pools timed requests within each pair of runs. Individual baseline p95 values were 43.258 and 24.522 ms, and candidate p95 values were 31.536 and 26.826 ms. The per-run variation shows why this result depends on the host workload.

| Two runs per build | Baseline | Final core |
| --- | ---: | ---: |
| Total observed seconds | 120.117 | 120.137 |
| Cycles / service calls | 477 / 3,062 | 478 / 3,068 |
| Persisted markers / stale writes refused | 11,448 / 40 | 11,472 / 40 |
| Call p50 / p95 / p99, ms | 0.622 / 36.274 / 67.814 | 0.407 / 28.858 / 53.898 |
| Peak resident memory | 37.02 MiB | 34.80 MiB |
