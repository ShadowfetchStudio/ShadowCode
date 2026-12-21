# ShadowCode R27 endurance · 21 December 2026

Source 856bf93c. The original room and gateway runs stopped during a session interruption. Their partial counts are excluded. Fresh isolated runs completed in full. Both room logs passed the duration and cycle reconciliation checks in [session_timing.py](../macos/scripts/session_timing.py). The tests used scripted agents, synthetic drafts and local helpers. Timing includes setup through cleanup and excludes the idle interval. Other workloads ran concurrently.

| Mode | Seconds | Rooms | Turns | Undos | Peak sampled MiB | Peak descriptors | Median ms | p95 ms | Max ms | Over 1 s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Debug | 21601.364 | 11304 | 33912 | 2826 | 12.798 | 17 | 67.969 | 90.503 | 2465.357 | 4 |
| Release | 28800.459 | 15105 | 45315 | 3777 | 12.829 | 17 | 66.766 | 89.775 | 2438.744 | 2 |

The gateway passed 617 rounds over 14,402.6 seconds with 59,109 successful replies. No wrong replies or lingering connections were reported. File counts started and finished at 27. Footprint reached 21.2 MiB at the end with a post-warmup slope of −0.18 MiB/hour.

These checks exercise permission changes, task routing, draft recovery, export, deletion and undo. Occasional long cycles remain. The separate [packaged UI latency finding](CRUCIBLE_R27.md) remains open, as do live VoiceOver, sidebar contrast and real provider behavior. This follow-up preserves the prior score.

[Reproduction instructions](../macos/TESTING.md#long-sessions-and-distribution). Local evidence is under scratch/crucible-r27/endurance in debug2, release2 and gateway2.
