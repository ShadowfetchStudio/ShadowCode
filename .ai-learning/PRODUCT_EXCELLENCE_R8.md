# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Baseline `8682430` to 3.0.1 build 895. [Measurements and limitations](CRUCIBLE_2026-12-17_R8.md).

## Five workflows

Use the same starting state and success condition across revisions. Record completion, actions, context switches, elapsed time, mistakes and recovery in each cell or linked run log.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | Pass: 20 ms (`CrucibleR6AppTests`, 1 action, 0 mistakes) | 23.9 ms median | Pass: 5.2 ms relaunch hydration (0 actions, room + tasks restored immediately) | Relaunch 4.8 ms |
| Connect a permitted test agent | Pass: 756 ms (2 synthetic agents checked & added to room, 0 mistakes) | 770.6 ms median | Pass: 2 agents restored from SQLite on relaunch (0 actions) | Both agent records persisted |
| Give two agents distinct tasks | Pass: 93 ms (both tasks succeeded independently in shared room) | 95.0 ms median | Pass: prior completed tasks & transcripts intact on relaunch | Both prior jobs still successful |
| Review and resolve competing edits | Pass: 135 ms (overlapping lines detected, both authors attributed, resolved + surgical undo preserved unrelated edit) | 178.2 ms median | Pass: conflict history & resolved file preserved on disk | Undo result persisted with no open approvals |
| Interrupt one task and resume without losing the other result | Pass: 315 ms (Alpha crashed mid-response, Beta succeeded; offline restart + idempotent retry blocked duplicate tool action) | 328.3 ms median | Pass: both completed and interrupted tasks restored offline, 1-click Retry offered once | Two retries coalesced in 396.2 ms through the second failure |

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 17 | Round 6 | 17 | Five app-model jobs repeated 25 times. Returning checks verify restoration and retry, without a full timed replay of every job. |
| Usability | 20 | 14 | Round 6 | 14 | No new independent user trial. Recovery messages and retry are covered in code. |
| Reliability | 15 | 13 | Round 6 baseline | 14 | Conflict resolution and Undo now refuse unreadable or conflicting changes and preserve the Undo record on failure. Retrying an older job finds its existing successful retry even after hundreds of later jobs. |
| Performance | 15 | 11 | Round 6 | 11 | Full-suite gateway p95 exceeded 600 ms in both waves. See separate runs and limitations. |
| Visual craftsmanship | 10 | 6 | Round 6 | 6 | Light and dark conflict sheets rendered offscreen. Compact manual inspection remains pending. |
| Distinctive value | 10 | pending | | pending | Comparative trial against credible single-agent/multi-agent alternatives not yet run |
| Accessibility | 5 | 3 | Round 6 | 3 | Author summaries tested. Spoken completion and keyboard navigation remain pending. |

## Review record

- Engineering evidence comes from [round 8](CRUCIBLE_2026-12-17_R8.md). The 30-minute endurance result covers the baseline only.
- The design review covered offscreen conflict sheets. It did not measure humans choosing between edits.
- Each run used a fresh synthetic profile, two local agents and a returning session. The timing includes simulated work. Human actions and context switches remain pending.
- Security and distribution checks include file preservation regressions, secret scanning and isolated test builds. A race with an external writer remains possible.
- The next experiment should interrupt a file replacement and check both disk state and pending decisions after relaunch.
