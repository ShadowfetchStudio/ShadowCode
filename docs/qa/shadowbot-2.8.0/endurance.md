# Mac endurance and load tests

The service ran for 3,600.10 seconds on the Apple M6 Mac mini using isolated project and profile directories. Each cycle used the native service dispatcher, exercised project and bot state, and inserted and retrieved SQLite events. Underlying model generation and graphical interaction were tested separately in the installed Mac application.

| Measurement | One-hour run |
| --- | ---: |
| Cycles | 1,201 |
| Service calls | 7,692 |
| Persisted marker events verified | 28,824 |
| Response time, median / p95 / p99 | 0.66 / 63.25 / 76.81 ms |
| Maximum single call | 851.87 ms |
| Peak resident memory | 59.84 MiB |
| Peak profile size | 9.01 MiB |
| Stale writes refused | 101 |
| Service opens after startup | 3 |

The final reopen found every expected event and SQLite reported `ok`. The longest interval between workload samples was 3.33 seconds. Resident memory rose 28.20 MiB from the five-minute reading to the final reading. A separate fixture monitor recorded 35 successful runs across eight groups. Its interruptions left intervals without auxiliary fixture measurements. The main workload ran continuously.

The one-hour workload used the earlier debug feature core, revision `a9de625`. A separate five-minute run on the optimized 2.8.0 core exercised 7,628 service calls across 1,191 cycles, verified 28,584 persisted events, and reopened the service three times. The p95 was 24.33 ms, and SQLite passed its integrity check.

With 100,000 background events, an exchange-history fixture checked 80 pages in both directions. Every expected message was in order, third-party conversations stayed excluded, and page p95 was 6.01 ms. A separate packaging fixture verified 40 consistent snapshots while a writer continued committing to the same database. [Mac qualification](release-checkpoint.md)

## Linux native-window qualification

The hosted test samples each process’s named thread pools during warm-up, then runs 100 approved tasks against the same window. On ARM64, commit `26322fb` stopped during warm-up when a pool idled and returned to its earlier size. At `1f627f5`, a sequence such as 2, 1, 1, 2 qualifies as stable. A new high such as 1, 1, 1, 2 still fails that window. Replaying both saved architecture traces reached a stable baseline at task 25. The hosted job supplies the result of the subsequent 100 tasks. [Original ARM64 failure](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46905835778/job/143547629858) · [Native run for the fix](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/46923700424)
