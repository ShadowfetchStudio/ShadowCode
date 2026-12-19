# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

## Comparison before scoring

On December 19, 2026, the [Conductor workflow guide](https://www.conductor.build/docs/concepts/workflow) described separate workspaces, assigning parallel work, reviewing changes, following checks and reopening archived work with its chat. Retain the [previous](PRODUCT_EXCELLENCE_R15.md) **9/10 documentation judgment** for finding work (2), seeing progress (2), recovering from mistakes (1), verifying results (2) and returning (2). The guide demonstrates review and restoration. Recovery of a pending approval during forced termination remains unmeasured. No head-to-head timing or installed Conductor test.

The relevant ShadowCode job is returning to shared work without asking either participant to repeat it. In addition to the five normal tasks, check earlier messages, assignment order, approvals and explicit resume after interruption. Use [Crucible 20](CRUCIBLE_2026-12-19_R20.md) for release evidence. This product score is independent.

Build 930 (cf1abf8) and build 944 (a91ef5a9) ran on an Apple M6 Mac mini, 24 GiB, macOS 27.3. Both used the same external volume, isolated stores, two local fixtures and Release optimization. Five paired runs alternated which build ran first. All ten runs passed.

## Five workflows

The [workflow fixture](../macos/Tests/ShadowCodeAppTests/CrucibleR6AppTests.swift) opens one project, checks two agents, sends two distinct assignments, resolves and undoes competing edits while keeping an unrelated edit, then interrupts one job while the other succeeds. On relaunch, simultaneous retries of the failed job must resolve to one retry and the successful sibling must survive. A new task must work with the same agent. The fixture switches apps zero times. Independent human click counts, mistakes and recovery times are pending.

Count scripted requests separately from human actions. On both revisions, a new workspace took one Open Project call. Relaunch restored the selection in one startup. The new connection fixture made two checks, two connections and one participant update. Its returning equivalent rechecked two saved connections. The assignment job required two addressed sends. For each conflict the fixture supplied two pending edits, chose one, simulated an unrelated file change and invoked Undo. The interruption job sent two prompts. After reopening, two concurrent retry calls had to create one retry. That deliberate repeat failure is timed separately. No app switch or manual repair is part of the script.

The **directory** path is a separate window test. On 930, picking an agent from the directory required choosing it again in the gallery. The new path reaches the chosen connection step in one selection instead of two. Opening the generic Add Agent sheet still offers the full gallery. Locating a local executable and approving a real connection remain user choices.

Elapsed times are medians in milliseconds. Run `swift test -c release --filter fiveProductExcellenceWorkflowsNewAndReturningUser` in `macos` with isolated homes. The local logs are `jobs-base-final-1` through `-5` and `jobs-final-1` through `-5` in the Round 20 log directory.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | 25.18 | 23.04 | 2.74 | 2.92 |
| Connect a permitted test agent | 176.66 | 189.39 | 173.01 | 132.54 |
| Give two agents distinct tasks | 112.81 | 117.86 | 118.02 | 118.02 |
| Review and resolve competing edits | 203.18 | 216.43 | 68.68 | 62.55 |
| Interrupt one task and resume without losing the other result | 115.74 | 116.15 | 117.46 | 119.41 |

The last row measures interruption and survival of the sibling task in each session. Relaunch appears once in the first row. Post-relaunch retry and verification took 208.74 → 181.87 ms separately. Rechecking saved agents got faster in the sample. Fresh connections and conflict resolution took longer. These model calls omit time spent finding a control, so their timings cannot establish the benefit of removing a redundant choice.

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 21 | All five fixture jobs completed. The directory required the same choice twice. | 22 | One selection reaches the intended setup. Both profiles passed the five jobs and retained the sibling result. |
| Usability | 20 | 17 | The gallery dropped the selection and a manual path could still leave the next action unavailable. | 18 | The button fits the initial sheet. Check Again, Back, Escape and Cancel were exercised. The system file picker still needs a person. |
| Reliability | 15 | 14 | The Round 19 interrupted queues reopened intact. Review then expired as intended. | 14 | The upgrade recovered the draft and held queue. The fixture resumed 500 turns once in order. Real provider recovery remains open. |
| Performance | 15 | 13 | Tall histories delayed admission and refreshing the view competed with durable writes. | 13 | The 10,000-message queue improved in the paired sample. A fresh-room send still took 109 ms. See the [timing tables](CRUCIBLE_2026-12-19_R20.md). |
| Visual craftsmanship | 10 | 8 | Native light and dark layouts. Agent check instructions were faint and low in the sheet. | 8 | Text is legible in the 620 × 600 sheet. Offscreen sidebar drawing is unreliable and wider coverage is pending. |
| Distinctive value | 10 | 8 | Two agents share a room with independent jobs, retained decisions and selective recovery. | 8 | A combined interruption and retry still needs no manual copying. No independent comparison of time saved. |
| Accessibility | 5 | 4 | Round 19 checked keyboard review and approval visibility at two sizes. | 4 | The packaged tests add a keyboard connection check and labelled recovery controls. Spoken VoiceOver and complete keyboard-only use remain pending. |

## Review record

**85 → 87 out of 100.** The [Round 19 review](CRUCIBLE_2026-12-19_R19.md) supplies the starting scores. The two gains reflect fewer repeated choices and clearer recovery from a missing or late detection. These are engineering and design judgments.

- Engineering review found faster long-history admission and lower rapid-turnover memory. A fixed worst-case latency bound remains unproven.
- Product design review used the actual light and dark Discover sheet, a compact queue and the approval reviewer. The green icon now accompanies a high-contrast text label.
- Clean-user review used a new disposable installation, then a separate upgrade with saved work. New and returning fixture results appear above. An independent first-time user and a listener using VoiceOver remain pending.
- The comparison above uses Conductor's December 19 workflow documentation. It cannot establish real-world comparative performance.
- The synthetic interrupted edit stayed unapplied. The earlier approval expired. [Crucible 20](CRUCIBLE_2026-12-19_R20.md) records distribution checks separately.
- The unresolved friction is the pause a user can see while a busy conversation refreshes. Suppressing explicit scroll targets showed no consistent improvement. Measure display catch-up and each main-actor delay alongside database CPU and memory before accepting another optimization.
