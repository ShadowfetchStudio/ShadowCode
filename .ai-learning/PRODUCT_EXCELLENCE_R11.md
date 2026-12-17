# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `a997a8f` to 3.0.1 build 898. [Measurements and limitations](CRUCIBLE_2026-12-17_R11.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | 20.8 ms, one run | 45.2 ms, one run | Relaunch 7.1 ms, one run | Relaunch 9.0 ms, one run |
| Connect a permitted test agent | 771.6 ms, one run | 948.5 ms, one run | Both agent records persisted | Both agent records persisted |
| Give two agents distinct tasks | 94.5 ms, one run | 87.9 ms, one run | Both prior jobs still successful | Both prior jobs still successful |
| Review and resolve competing edits | 239.9 ms, one run | 180.9 ms, one run | Undo result persisted, no open approvals and no stale Undo offered | Undo result persisted, no open approvals and no stale Undo offered |
| Interrupt one task and resume without losing the other result | 324.0 ms, one run | 332.1 ms, one run | Two retries coalesced in 402.4 ms through the second failure, one run | Retry after interruption 396.3 ms, one run |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 17 | Round 9 | 17 | One focused app-model run of the five jobs (a second, inside the full suite, measured 46.2, 904.1, 85.1, 173.9, 333.3 ms). The 25-run median was not repeated, so single timings are not compared. |
| Usability | 20 | 14 | Round 9 | 14 | No new independent user trial. A failed resolution now reports the error and leaves the file unchanged. |
| Reliability | 15 | 15 | Round 10 baseline | 15 | A resolved pair of already approved edits stays closed after relaunch. Undo makes that exact review available again. |
| Performance | 15 | 11 | Round 9 | 11 | Two post-load p95 samples measured 56.8 and 61.1 ms. |
| Visual craftsmanship | 10 | 6 | Round 9 | 6 | Light and dark conflict sheets rendered offscreen. Compact manual inspection remains pending. |
| Distinctive value | 10 | pending | | pending | Comparative trial against credible single-agent/multi-agent alternatives not yet run |
| Accessibility | 5 | 3 | Round 9 | 3 | No change. Spoken completion and keyboard navigation remain pending. |

## Review record

- Engineering evidence comes from [Round 11](CRUCIBLE_2026-12-17_R11.md). A separate process can still modify the file between the final check and write. Operator testing with spoken descriptions and larger room histories remains open.
- The design review made no interface change. The Undo banner now reloads saved history, without an app-level relaunch test.
- The run used a fresh synthetic profile, two local agents and a returning session. The timing includes simulated work and 20 ms polling. Human actions and context switches remain pending.
- Security and distribution checks include failure injection in SQLite, secret scanning and an isolated ad hoc signed test build. A race with an external writer remains possible.
- The next experiment should resolve two edits that were both already approved, then relaunch and check the review.
