# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `04f57a4` to 3.0.1 build 897. [Measurements and limitations](CRUCIBLE_2026-12-17_R10.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | 23.8 ms median | 20.8 ms, one run | Relaunch 2.6 ms | Relaunch 7.1 ms, one run |
| Connect a permitted test agent | 730.2 ms median | 771.6 ms, one run | Both agent records persisted | Both agent records persisted |
| Give two agents distinct tasks | 71.1 ms median | 94.5 ms, one run | Both prior jobs still successful | Both prior jobs still successful |
| Review and resolve competing edits | 144.0 ms median | 239.9 ms, one run | Undo result persisted with no open approvals | Undo result persisted, no open approvals and no stale Undo offered |
| Interrupt one task and resume without losing the other result | 324.6 ms median | 324.0 ms, one run | Two retries coalesced in 372.0 ms through the second failure | Two retries coalesced in 402.4 ms through the second failure, one run |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 17 | Round 9 | 17 | One focused app-model run of the five jobs (a second, inside the full suite, measured 46.2, 904.1, 85.1, 173.9, 333.3 ms). The 25-run median was not repeated, so single timings are not compared. |
| Usability | 20 | 14 | Round 9 | 14 | No new independent user trial. A failed resolution now reports the error and leaves the file unchanged. |
| Reliability | 15 | 15 | Round 9 | 15 | Undo survives a relaunch, and an unrecorded resolution restores the original file. Already at the cap. |
| Performance | 15 | 11 | Round 9 | 11 | Resolve and Undo medians stayed within the noise of three matched 200-cycle runs. |
| Visual craftsmanship | 10 | 6 | Round 9 | 6 | Light and dark conflict sheets rendered offscreen. Compact manual inspection remains pending. |
| Distinctive value | 10 | pending | | pending | Comparative trial against credible single-agent/multi-agent alternatives not yet run |
| Accessibility | 5 | 3 | Round 9 | 3 | No change. Spoken completion and keyboard navigation remain pending. |

## Review record

- Engineering evidence comes from [round 10](CRUCIBLE_2026-12-17_R10.md). Concurrent external file writes after the final comparison, reviews of two previously approved edits and spoken conflict navigation still need coverage.
- The design review made no interface change. The Undo banner now reloads saved history, without an app-level relaunch test.
- The run used a fresh synthetic profile, two local agents and a returning session. The timing includes simulated work and 20 ms polling. Human actions and context switches remain pending.
- Security and distribution checks include failure injection in SQLite, secret scanning and an isolated ad hoc signed test build. A race with an external writer remains possible.
- The next experiment should resolve two edits that were both already approved, then relaunch and check the review.
