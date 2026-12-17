# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `ec2e02c` to 3.0.1 build 892. [Measurements and limitations](CRUCIBLE_2026-12-16_R5.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | pending | pending | pending | pending |
| Connect a permitted test agent | pending | pending | pending | pending |
| Give two agents distinct tasks | pending | pending | pending | pending |
| Review and resolve competing edits | pending | pending | pending | pending |
| Interrupt one task and resume without losing the other result | pending | pending | pending | pending |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | pending | | pending | |
| Usability | 20 | pending | | pending | |
| Reliability | 15 | 8 | Staging rejection | 8 | Hour sample, recovery paths still incomplete |
| Performance | 15 | 4 | Prior launch samples | 4 | No matched improvement established |
| Visual craftsmanship | 10 | pending | | pending | |
| Distinctive value | 10 | pending | | pending | |
| Accessibility | 5 | 1 | Named controls | 1 | Repeated AX checks, full keyboard and speech pending |

## Review record

- Engineering evidence comes from [round 5](CRUCIBLE_2026-12-16_R5.md). A full agent restart, conflicting edits and offline transcript recovery remain open.
- Design sample covers one repeated interaction. Command-K reached the palette after skipping setup and Escape dismissed it.
- Clean-account and returning-user timing for all five jobs, appearance review and comparative evidence remain pending. The product score stays partial.
