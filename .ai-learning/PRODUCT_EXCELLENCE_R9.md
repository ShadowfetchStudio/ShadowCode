# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `917a928` to 3.0.1 build 896. [Measurements and limitations](CRUCIBLE_2026-12-17_R9.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | 23.9 ms median | 23.8 ms median | Relaunch 4.8 ms | Relaunch 2.6 ms |
| Connect a permitted test agent | 770.6 ms median | 730.2 ms median | Both agent records persisted | Both agent records persisted |
| Give two agents distinct tasks | 95.0 ms median | 71.1 ms median | Both prior jobs still successful | Both prior jobs still successful |
| Review and resolve competing edits | 178.2 ms median | 144.0 ms median | Undo result persisted with no open approvals | Undo result persisted with no open approvals |
| Interrupt one task and resume without losing the other result | 328.3 ms median | 324.6 ms median | Two retries coalesced in 396.2 ms through the second failure | Two retries coalesced in 372.0 ms through the second failure |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 17 | Round 8 | 17 | Five app-model jobs repeated 25 times. Returning checks verify restoration and retry, without a full timed replay of every job. |
| Usability | 20 | 14 | Round 8 | 14 | No new independent user trial. Recovery messages and retry are covered in code. |
| Reliability | 15 | 14 | Round 8 baseline | 15 | ShadowCode checks that a conflict still exists before writing. A stale review left open across Undo can no longer replay a closed pair of pending edits. |
| Performance | 15 | 11 | Round 8 | 11 | Full-suite gateway p95 measured 57.6 and 3.9 ms. Small waves still limit conclusions. |
| Visual craftsmanship | 10 | 6 | Round 8 | 6 | Light and dark conflict sheets rendered offscreen. Compact manual inspection remains pending. |
| Distinctive value | 10 | pending | | pending | Comparative trial against credible single-agent/multi-agent alternatives not yet run |
| Accessibility | 5 | 3 | Round 8 | 3 | Author summaries tested. Spoken completion and keyboard navigation remain pending. |

## Review record

- Engineering evidence comes from [round 9](CRUCIBLE_2026-12-17_R9.md). Concurrent external file writes after the final comparison, reviews of two previously approved edits, recovery after a disk write before persistence and spoken conflict navigation still need coverage.
- The design review covered offscreen conflict sheets. It did not measure humans choosing between edits.
- Each run used a fresh synthetic profile, two local agents and a returning session. The timing includes simulated work. Human actions and context switches remain pending.
- Security and distribution checks include file preservation regressions, secret scanning and isolated test builds. A race with an external writer remains possible.
- The next experiment should interrupt a file replacement and check both disk state and pending decisions after relaunch.
