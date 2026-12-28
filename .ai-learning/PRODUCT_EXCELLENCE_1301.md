# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

Mac 3.0.2, interrupted patch on 92c39ab4 to candidate 1301. Apple silicon, macOS 27.3. See [test conditions and limits](../Shadowfetch-Review/22-EVOLUTION.md). These are provisional judgments. The five paired user journeys remain unscored.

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
| Usability | 20 | 8 | Plain edit queued work and cleared the draft in two paused composers. Restored named drafts already had a review step. | 11 | Both cases retained the message. Direct Edit Message resends remain a separate workflow. |
| Reliability | 15 | 5 | Seven issues across 250 restarts and a lost rollback copy. Ordinary 31-method ownership selection passed. | 9 | No issues in 500 restarts. Both rollback generations survived two failure cases. Long soak and power loss remain open. |
| Performance | 15 | 5 | 14.712 seconds for the restart batch. No controlled launch or energy comparison. | 5 | 13.718 and 13.948 seconds. No extra credit for an uncontrolled delta. Queue timing was measured only after correction. |
| Visual craftsmanship | 10 | pending | | pending | |
| Distinctive value | 10 | pending | | pending | |
| Accessibility | 5 | pending | | pending | |

## Review record

- Engineering covered the database handoff, queue, archive receipt and install failures. Certification pending.
- Product review confirmed the revised retry hint. VoiceOver and native keyboard routes remain pending.
- The clean-library test app launched and opened SQLite. Matched human workflow trials remain pending.
- Alternative, comparable task, source and date — pending
- Distribution remains blocked by incomplete independent verification.
- Recheck room audience after relaunch. Guarding late writes alone failed 16 times. Repeat on the oldest supported OS.
