# ShadowCode · R27 · 20 December 2026

[21 December 2026 · Endurance follow-up](R27_ENDURANCE.md) · Both room sessions and the four-hour gateway passed. The original review below records the earlier evidence.

**Conditional local readiness. Hold public distribution.** The requested shared R27 handoff was absent. Local snapshot 5bd376fd preserves unfinished R26 changes on 11f3ed09. Fix d8af2746 is on crucible/r27. Four reviewers combined the ten protocol roles across engineering, QA, performance, UX, accessibility and independent acceptance. The fix preserves the existing architecture.

## SC27-1 · Medium · false completion

With matching result.json and whitespace-only result.md, collection accepted an empty reply before report.txt arrived. The acceptance check preceded whitespace trimming. The regression failed in review-before. Trim before checking for usable output and keep polling when the marker is rejected. The same fixture then accepts the later file and includes the filename. All 13 focused checks passed in review-after. Independent review accepted the fix.

## Evidence

Raw logs in scratch/crucible-r27/shadowcode/logs. Isolated swift test -j 4 --no-parallel baseline had 533 passes and 33 skips. Post-fix run at -j 3 had 534 passes and 33 skips across 567 tests. Seven R25–27 tests passed under each sanitizer. ASan leak detection disabled. Secret scan found no matches across 1,646 tracked files. All 21 Python script checks and the promotion self-test including 1,000 swaps passed.

The arm64 ad hoc test bundle with SHADOWCODE_ROOM_PROBE=1 passed strict signature verification. Scripted room-quit.py runs used synthetic agents, normal and forced exits and fresh process verification. Each reopen retained the exact paused count, one interruption, zero pending approvals and zero writes. Command-R and Escape returned to the pending approval. Inspected dark agent discovery. Live sidebar contrast remains open.

| Window run | Sends | Above 50 ms | Worst ms |
|---|---:|---:|---:|
| Fresh during other work | 460 | 4 | 66.75 |
| 10,000 earlier messages during other work | 1,000 | 5 | 171.45 |
| Fresh after compilation | 460 | 0 | 42.11 |
| 10,000 earlier messages after compilation | 1,000 | 3 | 109.64 |

All three slow sends on repeat spent their longest phase returning to the UI. Profile main-thread refresh before changing the coordinator. Load changed between runs, so these data do not establish a speedup. The review also flagged unverified action ownership across turn replacement and rollback after bridge encoding failure. Neither was reproduced.

## Certification judgment

Release quality **73/100**. Extreme **6,700/10,000**. Scores start at zero and cover this run only. Prior R25 judgment was 88/100. No comparable R26 certification found.

| Evidence and remaining deduction | Release | Extreme |
|---|---:|---:|
| Queue recovery passed. Cross-turn actions and soak pending | 20/25 | 900/1200 |
| Measured latency. Long-room stalls and long-term memory open | 14/20 | 650/1000 |
| Approval and recovery completed. Human five-job evidence missing | 14/20 | 700/1000 |
| Fail-first, full rerun and focused sanitizers. Hosted checks pending | 13/15 | 950/1200 |
| File and credential checks. Bridge rollback pending | 8/10 | — |
| Local test signature only. Developer ID, notarization and clean install pending | 1/5 | 100/500 |
| Keyboard and compact probes. VoiceOver and contrast pending | 3/5 | 450/800 visual, 400/700 accessibility |
| Scripted agent scope. Real integrations unverified | — | 1100/1500 |
| Local change reviewed. Broader concurrency and dependency review pending | — | 650/1000 architecture, 500/700 maintainability |
| Test instructions exercised. Clean setup unverified | — | 300/400 |

Product Excellence remains pending before and after. No full first-time and returning human workflow study. No push, release or installation.
