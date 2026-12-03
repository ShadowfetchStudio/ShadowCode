# Final Mac native test results

On December 2, 2026, the Apple M6 Mac mini ran all 95 Rust test executables for ShadowCode 2.8.0. The full debug run finished in 8 minutes 31 seconds with **1,210 passed, 332 failed and 20 ignored**. The original baseline failed the same 332 cases. No baseline test executable was removed, and no test that passed in the baseline became a reported failure.

| Local source revision | Passed | Failed | Ignored |
| --- | ---: | ---: | ---: |
| Earlier 2.7.1 baseline, `247cfd1` | 1,186 | 332 | 20 |
| Installed 2.7.1 feature build, `a9de625` | 1,205 | 332 | 20 |
| Final 2.8.0 feature source, `6d8b452` | 1,210 | 332 | 20 |

The final run used the pinned Rust 1.95.0 toolchain, macOS 27.2.1 and isolated application data directories. Dependency resolution used the lockfile and the local cache. Cargo returned exit code 101. The fingerprint of the Rust source files and manifests at both ends of the run was `16fea5d0947d8f4109bc138e2d262147cbc6bc44a9f946c6340f67dfe089cf88`. Documentation commits during the run did not change those inputs. The raw Cargo output has SHA-256 `454e68dd5d57f41b3f39713510df6037b577fd57afae3ae54e2a1b4e69603c2e` and is retained locally in `artifacts/qa-2.8.0/native-workspace.log` with its provenance header.

```sh
cargo test --workspace --offline --locked --tests --no-fail-fast -j 2 -- --test-threads=4
cargo fmt --all --check
cargo clippy --workspace --all-targets --offline --locked -j 2 -- -D warnings
```

Formatting and strict workspace Clippy passed. The final three bot integration cases passed independently, covering session and profile persistence, avatar handling, the per-turn local date, and same-project peer exchange history. Other passing tests verified immutable recipients across a rename while approval was pending, accurate approval descriptions, allowed app selection, stale controls, and rejection of unsafe or unrecognized fields. All 23 desktop-shell tests passed. [Bot integration tests](../../../native/core/tests/bots.rs) · [Approval and handoff checks](../../../native/core/tests/permission_modes.rs) · [Installed application checks](release-checkpoint.md)

## Interpreting the failures

Of the 332 failures, 191 messages report a listener or port that could not be opened. Another 118 report permission denial and four explicitly report failure to enter a nested sandbox. A separate minimal probe on the same Mac reproduced `EPERM` when binding an otherwise unused TCP loopback port and when binding a Unix socket under a fresh private temporary directory.

The remaining 19 failure messages omit an operating-system cause. They occur in local-engine fixtures (four), MCP transport or app fixtures (eight), preview tests (three), and one test each for control-socket cleanup, a custom provider endpoint, OpenRouter and worktree cleanup. Each of those names failed in the baseline. Their results remain unqualified on this local host. The 20 ignored tests retain their original status. Hosted Mac CI covers the core library and declared bot tests, and the independent installer jobs qualify each Mac disk image. [Mac CI](../../../.github/workflows/macos.yml) · [Mac packaging CI](../../../.github/workflows/release-macos.yml)

The one-hour workload and optimized burst used different builds and are documented with their scope and measurements. After their completion markers were verified, 19 local load-generator binaries and compiler objects were removed, releasing 190.54 MiB. Raw measurements, harness source, fixture evidence and the database used to verify final installer snapshots were retained. [Endurance results](endurance.md)

## Memory follow-up

During the one-hour write workload the profile grew, and resident memory rose from 31.64 MiB at five minutes to 59.84 MiB at shutdown. A bounded follow-up kept the history size fixed. A new optimized 2.8.0 native process read a disposable copy of the completed database through the real service dispatcher. It cycled through each bot's latest event window and roster 1,200 times, validated the last event ID every time, and issued 2,401 read requests in 0.36 seconds. The final SQLite check found all 28,824 original markers and returned `ok`.

Resident memory was 15.05 MiB before the loop, 15.64 MiB at cycle 100 and 15.80 MiB at cycle 1,200. Repeated reads with fixed history showed 0.16 MiB growth after the initial 100 cycles. The longer mixed run also changed files, appended events, exchanged messages and reopened the service. The fixed-data experiment leaves the individual contributions of those operations unresolved. The measured service workload excludes model inference and webview memory.

## Handoff regression on the pushed source

At `1f627f5`, all 76 tests in the bot, engine-task and permission-mode suites passed. The handoff regression covers an approved delivery, a prose-only response after an earlier successful send, denial, and the wrong recipient. Formatting and strict Clippy passed for the affected targets. The [real-model retest](release-checkpoint.md#december-2-handoff-retest) records what reached the recipient.
