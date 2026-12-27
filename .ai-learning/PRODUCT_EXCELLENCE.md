# ShadowCode · ShadowCode Product Excellence Score

## Build 1300 · 27 December 2026 · Evidence addendum

Keep the prior scorecards intact. A direct before and after score on this candidate remains pending. The enterprise board uses a separate scale. The five jobs below still need paired new-user and returning-user runs. These measures cannot supply the missing comparison.

| Category | Before · 1299 | After · 1300 work in progress |
| --- | --- | --- |
| Workflow efficiency /25 | No paired run for this change | Pending. Repeat all five jobs, including mistakes and retries |
| Usability /20 | Missing recipient and recovery context | Picked-agent confirmation, room retry and folder-choice fixtures passed. First-use study pending |
| Reliability /15 | Three red draft tests | All three repeated successfully. Nested writer and rollback tests passed after a correction |
| Performance /15 | Two overdue sends in matrix and one during registration | Pending fresh timings and soak. Do not score faster test workers as app performance |
| Visual craftsmanship /10 | Cropped setup evidence | Light and dark setup checks captured. Review in a live window pending |
| Distinctive value /10 | Reused agent sessions can miss context | Pending controlled comparison on the repeated multi-agent job |
| Accessibility /5 | No visible explanation on refused links | Standalone synthetic presses and feedback passed. Physical speech, keyboard focus and inline links pending |

Engineering, product design and first-use observations are in the [independent review](../Shadowfetch-Review/00-MASTER-DASHBOARD.md). Score no points for feature count. Crucible certification remains blocked.

**Hypothesis** — Can independent agents work together without manual coordination?

Reference revision `951e1d1` · [Test history](TEST_HISTORY.md) and [performance baseline](PERFORMANCE_BASELINE.md). Confirm the baseline at the start of each review.

Use two isolated test agents and a disposable workspace. Give them one overlapping edit and one independent task. Check that a reviewer can identify each contribution, cancel just one job and reconcile the result without retyping context. Count manual handoffs, conflicts and lost edits.

Baseline, candidate, hardware, OS, fixture and repetitions — pending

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
| Reliability | 15 | pending | | pending | |
| Performance | 15 | pending | | pending | |
| Visual craftsmanship | 10 | pending | | pending | |
| Distinctive value | 10 | pending | | pending | |
| Accessibility | 5 | pending | | pending | |

## Review record

- Engineering, failure tests and performance — pending
- Product design, native fit and accessibility — pending
- First use with clean settings and a returning user — pending
- Alternative, comparable task, source and date — pending
- Security or data-loss blockers and distribution checks — pending
- Biggest remaining friction, discarded approach and next experiment — pending

### 26 December · Library handoff

Before, a retained writer could replace data saved after reopen. After, a late write is rejected, retry preserves the committed text and declined recovery leaves the interrupted marker. The scripted interruption checks cover only part of job five. No new user timings, accessibility demonstration or comparable five-job sample. Before and after scores remain pending in every category. Prior judgments are unchanged.

### 26 December · Mac build 1284 · Queue and approval diagnostics

Before, adding a second waiting task invalidated controls whose enabled state did not change. After, those controls stay stable until the room changes activity. With a pending approval or an ongoing reply, two retries of a stopped turn produced one new task and one reply. These isolated scenarios cover part of interruption and recovery. The large-room timing target remains unmet. Five comparable jobs for both new and returning users, assistive use and a comparable alternative remain unmeasured. All before and after category scores are pending.

### 26 December 2026 · ShadowCode 3.0.2 build 1285

In a compact room a decision key previously could answer a covered request. A first press now reveals it. A held key does not consent. Escape restores the draft in the tested editor path. This adds one deliberate press only when the choice is hidden.

One scripted run per revision in the shipped control style, in milliseconds. The starting point is ccebf5fe. The two runs differ in suite size and machine load. Times measure an isolated model and scripted agents, including setup and asynchronous waits. They do not measure human completion time or establish an improvement.

| Job | New before | New after | Returning before | Returning after |
| --- | ---: | ---: | ---: | ---: |
| Open a workspace or relaunch | 22.97 | 26.66 | 2.16 | 112.91 |
| Connect or confirm agents | 2672.42 | 139.70 | 96.36 | 101.29 |
| Give two agents different tasks | 173.12 | 71.56 | 66.30 | 69.01 |
| Resolve overlapping edits and undo | 926.47 | 86.16 | 495.05 | 87.93 |
| Interrupt and retry while another task finishes | 114.25 | 175.17 | 128.42 | 162.68 |

Relaunch and first-use interruption took longer in this sample. An ordinary-style comparison then ran the same single test eight times in A B B A B A A B order with separate profiles on Scratch. Four returning launches per revision gave a median of 4.33 ms before and 279.14 ms after. The ranges did not overlap. First-use interruption medians were 125.60 and 120.80 ms. These short comparisons show a repeatable relaunch cost within the fixture. Isolate database open, restart recovery and initial state publication before attributing the difference. Human steps, switches, first-use discoverability, operating-system contrast and assistive settings, alternative comparison and sustained performance remain unverified. The seven before and after category scores remain pending. No points awarded from test counts.

### 26 December 2026 · ShadowCode 3.0.2 build 1286

Resolving an edit still takes one deliberate choice on the sheet. The banner identifies the retained change without opening the inspector. Undo remains available in the inspector after closing the banner. The pointer test now checks the stored text for both proposals, their combined result and the two choices from distinct agents sharing a name.

Single scripted readings in the shipped control style, in milliseconds. Build 1285 is the previous measurement. The workers started with different system load and selected methods. They include scripted agent startup and asynchronous waits. A human performing the job can take a different route.

| Job | New before | New after | Returning before | Returning after |
| --- | ---: | ---: | ---: | ---: |
| Open a workspace or relaunch | 26.66 | 20.69 | 112.91 | 115.38 |
| Connect or confirm agents | 139.70 | 163.00 | 101.29 | 116.68 |
| Give two agents different tasks | 71.56 | 71.05 | 69.01 | 76.09 |
| Resolve overlapping edits and undo | 86.16 | 68.02 | 87.93 | 57.62 |
| Interrupt and retry while another task finishes | 175.17 | 147.59 | 162.68 | 190.65 |

Relaunch still needs a controlled diagnosis. The variation in individual times cannot establish an improvement. The seven category scores before and after remain pending. Missing evidence includes observed first-use routes, effort and switches, comparable alternatives, physical assistive use and sustained performance.

### 26 December 2026 · ShadowCode 3.0.2 build 1287

With both tasks in view, the recovered plan now matches the last dispatch without reopening a room or manually discarding a stale plan. The contributor names on the result have a measured light standard contrast ratio of 5.94 to 1 in the ordinary style, compared with 3.41 before. The corresponding measurement in the shipped style is 5.03 to 1. The number of steps for resolving and undoing a conflict is unchanged.

The table compares the last development measurement in build 1286 with this one, in milliseconds. Each is one scripted traversal in the shipped control style, with synthetic agents and asynchronous waits. The workers selected different tests and system load varied. No speed change is established.

| Job | New before | New after | Returning before | Returning after |
| --- | ---: | ---: | ---: | ---: |
| Open a workspace or relaunch | 20.69 | 22.97 | 115.38 | 604.75 |
| Connect or confirm agents | 163.00 | 782.96 | 116.68 | 104.56 |
| Give two agents different tasks | 71.05 | 64.25 | 76.09 | 64.55 |
| Resolve overlapping edits and undo | 68.02 | 174.37 | 57.62 | 56.39 |
| Interrupt and retry while another task finishes | 147.59 | 110.44 | 190.65 | 183.31 |

All seven scores before and after remain pending. Independent user sessions, step and switch counts, accessibility hardware, comparison workflows and sustained performance still need evidence.

### 26 December 2026 · ShadowCode 3.0.2 build 1288

For a previously hidden room, opening the room once now restores the latest dispatched plan or the corresponding clear. Reopening again and reconstructing a task sequence by hand are unnecessary in the tested cases. Four section titles measured 5.94 to 1 in ordinary standard light and 5.03 to 1 on the shipped control style. No command, view transition or keyboard shortcut was added.

Times in milliseconds from the scripted jobs, before in build 1287 and after in this development pass. These are individual traversals under different load, with synthetic agents. They include waiting for the agents and the file system. They do not establish a speed improvement.

| Job | New before | New after | Returning before | Returning after |
| --- | ---: | ---: | ---: | ---: |
| Open a workspace or relaunch | 22.97 | 21.60 | 604.75 | 391.24 |
| Connect or confirm agents | 782.96 | 635.97 | 104.56 | 98.68 |
| Give two agents different tasks | 64.25 | 62.99 | 64.55 | 64.10 |
| Resolve overlapping edits and undo | 174.37 | 116.57 | 56.39 | 58.04 |
| Interrupt and retry while another task finishes | 110.44 | 118.91 | 183.31 | 183.96 |

All seven before and after scores remain pending. Missing evidence includes comparable performance under load, human effort, alternative workflows and physical assistive use.

### 26 December 2026 · ShadowCode 3.0.2 build 1289

Opening a room with the inspector closed now skips unrequested work. The measured sequence of actions is unchanged. Both an initially closed and an initially open panel exposed current work after a room change, hid in presentation mode and restored the previous choice. The compact workflow retains the same controls. Accessibility labels were inspected programmatically.

Elapsed milliseconds on five scripted jobs in the shipped control style, from the build 1288 and 1289 changes. Each cell is one pass, including the synthetic agents and storage. Different system load and individual samples limit comparisons.

| Job | New before | New after | Returning before | Returning after |
| --- | ---: | ---: | ---: | ---: |
| Open a workspace or relaunch | 21.60 | 20.83 | 391.24 | 431.19 |
| Connect or confirm agents | 635.97 | 621.11 | 98.68 | 105.86 |
| Give two agents different tasks | 62.99 | 62.76 | 64.10 | 63.05 |
| Resolve overlapping edits and undo | 116.57 | 62.87 | 58.04 | 55.91 |
| Interrupt and retry while another task finishes | 118.91 | 175.40 | 183.96 | 181.67 |

Both scores in all seven categories remain pending. Human task time, keyboard and assistive use on each supported OS, competing workflows and comparable performance under load still need evidence. A visual check of the wide light and compact dark captures showed the resolved edit, Undo action and task list. The compact panel overlaid the conversation as designed. The dark capture after closing it showed all three approval controls.

### 26 December 2026 · ShadowCode 3.0.2 build 1290

This change concerns measurement in a private test process. It adds no application steps or controls. The previous five workflow samples still describe the inspector changes. No new human or comparative study was conducted. All seven before and after scores remain pending.

### 26 December 2026 · ShadowCode 3.0.2 build 1291

The task strip still uses one Stop action per open item. The test clicks the second of two matching rows by position after a fourth item arrives. It checks all four saved task IDs, including absence of dispatch. Smaller and scrolling queues also show current Resume, Stop and Open Version controls as agent names, versions and task states change. The same running task exposes waiting, holder rename, loading, serving and absence of a model queue independently.

The table records individual scripted jobs in milliseconds with shipped-style controls. The previous interface pass was build 1289. Build 1290 changed only the test probe. The new measurements include acting and waiting in an isolated environment, with no paid services. Changes in system load preclude a speed claim.

| Job | New before | New after | Returning before | Returning after |
| --- | ---: | ---: | ---: | ---: |
| Open a workspace or relaunch | 20.83 | 20.57 | 431.19 | 172.99 |
| Connect or confirm agents | 621.11 | 1304.04 | 105.86 | 98.95 |
| Give two agents different tasks | 62.76 | 65.19 | 63.05 | 64.10 |
| Resolve overlapping edits and undo | 62.87 | 157.72 | 55.91 | 104.13 |
| Interrupt and retry while another task finishes | 175.40 | 127.40 | 181.67 | 136.69 |

All seven scores before and after remain pending. Name collisions between identical prompts, actual assistive technology use, human recovery effort, performance on supported hardware and comparisons with alternative workflows warrant further study.

### 26 December 2026 · ShadowCode 3.0.2 build 1292

This slice changes private diagnostic isolation and the separate desktop tests. It adds no Mac user actions. The prior five scripted journeys remain the latest measurements. Product scores before and after remain pending in all categories.

### 27 December 2026 · ShadowCode 3.0.2 build 1293

[Bookmark](BOOKMARK.md) preserves the two earlier ten-action observations and the four temporary worktree probes. Setup and edit recovery need matched follow-up. The separate build 1292 recovery group took 2,477.14 s on the Scratch image and 59.75 s on the external SSD using the same executable. Storage and launch conditions changed. This is a test-environment comparison only.

Workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility all remain pending before and after this slice. Verify the five new and returning jobs, direct interaction with repeated prompts, recovery after interruption and physical assistive use. Crucible scoring and release readiness remain blocked.

### 27 December 2026 · ShadowCode 3.0.2 build 1294

The old 1293 full suite missed the selected task after a 514 + 1 paused burst and exceeded the 20 ms word limit. In the last 1294 working checks both lists appeared within the original deadline. Four word medians were 18.206, 16.423, 17.237, 17.258 ms. These are main-thread measurements with different surrounding tests. They do not establish a general speed improvement. Ordered accessibility text survived the 65-section update, shortening and regrowth.

Before and after scores for workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility all remain pending. Measure all five jobs with new and returning users, including retries and recovery. Crucible remains blocked on recovery safety, complete regression, distribution evidence and independent review. [Bookmark](BOOKMARK.md) retains attempts and prevention rules.

### 27 December 2026 · ShadowCode 3.0.2 build 1295

On 1294 the 515-task switch and the long-reply limit passed together in the full app run. The word median was 17.288 ms and the worst sample was 27.006 ms. These are historical product measurements. On the 1295 working sources a stalled-listener quit test completed in 0.948 s. The test includes fixture work and does not measure general quit latency.

Before and after scores for workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility remain pending. Capture the five workflows for new and returning users and require independent reviews. Crucible remains blocked. See [Bookmark](BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1296

Before this change, medians were 17.753, 17.920 and 17.375 ms in three focused orders. On the working revision the same orders measured 13.721, 12.279 and 14.731 ms. The final text of 313 paragraphs was available to accessibility after 30 word updates.

Scores before and after remain pending for workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility. The five workflows for both new and returning users, physical assistive use and independent review remain unscored. Crucible is blocked. See [Bookmark](BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1297

The affected loopback test failed in six isolated runs before the change. Twelve consecutive isolated runs passed after the change. Both incorrect timeout controls failed at their expected assertions. This measures test reliability only. No product speed improvement is claimed.

Before and after scores remain pending for workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility. Full workflows for new and returning users, independent review and Crucible remain open. See [Bookmark](BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1298

With a delayed local server the initial queued cancellation check failed. The revised test passed directly and within both six-test suites. This verifies the test setup and the specific cancellation paths. The product behavior and timing limits have not changed.

Before and after scores remain pending for workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility. Five-workflow comparisons, independent reviews and Crucible remain incomplete. See [Bookmark](BOOKMARK.md).

### 27 December 2026 · ShadowCode 3.0.2 build 1299

The earlier stamped app run left the first room empty at the switch-back deadline. On the final focused patch, all 514 messages and tasks returned in order without a manual reload. The first successful observations were at 57.819 ms in the plain run and 60.078 ms in the customer-style run. Polling limits the timing precision. The earlier intermittent failure and different workloads preclude a speedup claim.

Before and after scores for workflow efficiency, usability, reliability, performance, visual craftsmanship, distinctive value and accessibility remain pending. Five-workflow comparisons, clean-user acceptance, independent reviews and Crucible are incomplete. See [Bookmark](BOOKMARK.md).
