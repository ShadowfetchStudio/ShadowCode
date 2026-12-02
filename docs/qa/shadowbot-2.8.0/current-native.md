# Native qualification for the December 2 ShadowBot candidate

The baseline is the installed 2.8.0 PR candidate at `a58628b`. Tests used Apple Silicon on macOS 27.2.1, Rust 1.95.0, Xcode 27.1 with its macOS 27 SDK, the locked offline Cargo dependency set and disposable project directories. Production packaging has a [separate record](current-release.md).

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

The initial native bot and upgrade suites passed seven bot cases and four upgrade cases. They exercise saved photos, routines, recorded handoffs, project separation, personalized knowledge and procedures, conflicting edits, every historical profile fixture, and refusal of a newer format. Additional picker and security changes require the final frozen run.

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

The candidate's burst tail was slower. Most of the additional latency appeared on versioned file writes and session activation. The dedicated inbox comparison isolates the optimization above. The broad burst does not establish an end-to-end speedup.

## Project room and API verification

The expanded bot suite passed nine cases, including room pagination, append idempotency, project selection, and backup. Both API-contract tests passed, and all four upgrade cases passed. The [concurrent room test](../../../native/core/tests/bot_room_load.rs) synchronized eight clients on four worker threads. Each client submitted the same 64 request IDs to a room with eight recipients. Following shutdown and reopen, another 64 retries returned their original post IDs. All 576 responses were checked. SQLite contained exactly 64 posts and 512 unique recipient receipts, no recipient had a model job, and `PRAGMA integrity_check` returned `ok`. The test body completed in 0.20 seconds in the first run. Run `cargo test -p shadowcode-core --locked --test bot_room_load --test bots --test api_contract --test upgrade_fixtures` to repeat these checks.
