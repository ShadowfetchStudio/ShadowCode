# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `7ceeb7d` to 3.0.1 build 899. [Measurements and limitations](CRUCIBLE_2026-12-17_R12.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log. Before and after are medians of five interleaved runs of the same test binary, switching only the watchdog, on a busy machine.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | 20.7 ms | 22.2 ms | Relaunch 6.3 ms | Relaunch 7.2 ms |
| Connect a permitted test agent | 1211.8 ms | 337.8 ms | Both agent records persisted | Both agent records persisted |
| Give two agents distinct tasks | 190.1 ms, varied 107 to 387 ms | 138.2 ms, varied 88 to 323 ms; not compared | Both prior jobs still successful | Both prior jobs still successful |
| Review and resolve competing edits | 387.2 ms, varied 309 to 844 ms | 297.3 ms, varied 195 to 326 ms; not compared | Undo result persisted, no open approvals and no stale Undo offered | Same, and another editor's save during resolve or Undo survives |
| Interrupt one task and resume without losing the other result | 335.4 ms | 132.8 ms | Retry after interruption 440.0 ms | Retry after interruption 267.8 ms |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 17 | Round 11 | 17 | Waiting fell in three jobs, but no step, switch or repetition was removed and no person was timed. |
| Usability | 20 | 14 | Round 11 | 14 | No new independent user trial. A review interrupted by another editor stays open with the existing "file changed" message. |
| Reliability | 15 | 15 | Round 11 | 15 | Another editor's save during resolve or Undo survives, and history and Undo agree after relaunch. |
| Performance | 15 | 11 | Round 11 | 12 | Agent connection 1211.8 to 337.8 ms and session stop 305.3 to 11.5 ms, matched runs with a regression test. |
| Visual craftsmanship | 10 | 6 | Round 11 | 6 | No interface change. |
| Distinctive value | 10 | pending | | pending | Comparative trial against credible single-agent/multi-agent alternatives not yet run |
| Accessibility | 5 | 3 | Round 11 | 3 | No change. Spoken completion and keyboard navigation remain pending. |

## Review record

- Engineering evidence comes from [Round 12](CRUCIBLE_2026-12-17_R12.md). An editor that writes in place through a file handle opened before the exchange can still lose that write.
- The design review made no interface change.
- The run used fresh synthetic profiles, two local fixture agents and a returning session. The timing includes simulated work and 20 ms polling. Human actions and context switches remain pending.
- Security and data integrity: the conflict journal no longer keeps every decision's text, and deleting a room removes its decisions.
- The next experiment should time the five jobs on an idle machine and run the 4-hour soak with an external editor.
