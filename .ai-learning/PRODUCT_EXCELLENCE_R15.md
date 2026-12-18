# ShadowCode · ShadowCode Product Excellence Score

**Hypothesis** — Can independent agents work together without manual coordination?

On December 18, 2026, we compared 3.0.1 build 910 (4857f2e) with the build 913 candidate. This Mac mini has an Apple M6, 24 GB of memory and macOS 27.2.1. Four fresh processes per revision ran the same five-job test with isolated stores, local scripted agents and in-memory secrets. Build 912 was an intermediate control.

### Comparison first

The documentation review gave [Conductor](https://www.conductor.build/docs/concepts/workflow) 9/10 for finding work, seeing progress, correcting mistakes, verifying results and returning to work. The respective marks were 2, 2, 1, 2 and 2. This assesses the documented workflow only. There was no hands-on comparison of speed or reliability.

## Five workflows

Median elapsed milliseconds in the app model. Each pass used one room and zero manual app switches. Counts below describe fixture actions. Human click counts and time spent reading the screen remain unknown. A time to failure is marked explicitly. Each successful cell represents four of four runs.

| Task | New before | New after | Returning before | Returning after |
| --- | --- | --- | --- | --- |
| Start an isolated workspace | 22.07 | 24.67 | 2.17 | 3.56 |
| Connect a permitted test agent | 147.16 | 141.39 | 118.71 | 123.44 |
| Give two agents distinct tasks | 90.43 | 65.52 | 5,893.75 failed 4/4 | 66.49 |
| Review and resolve competing edits | 135.93 | 127.71 | 59.60 | 56.93 |
| Interrupt one task and resume without losing the other result | 124.80 | 128.26 | 5,921.96 failed 4/4 | 126.10 |

The five jobs used one project open or relaunch, two connection checks, two distinct sends, a choice and undo across two conflicting edits, and a deliberate agent exit beside a successful task. Both concurrent retry requests referred to one retry and kept the independent result. The retry itself replays the deliberate exit. Its separate returning median moved from 174.15 to 173.39 ms.

The old returning path let text from an earlier failed task reach a new request as if it were current. Both assigned tasks and the independent task then failed. The old number measures the bounded wait for the expected state. No speedup ratio is meaningful. The new run preserved the undo result, both assignments and the independent work.

## Evidence and points

Feature count earns 0 points. Give each score a reason and a reproducible reference.

| Category | Cap | Before | Before evidence | After | After evidence |
| --- | ---: | ---: | --- | ---: | --- |
| Workflow efficiency | 25 | 15 | The returning fixture missed two goals on every run. | 21 | All ten states finished on four passes. The first agent action is one activation from the empty room. Independent timing remains open. |
| Usability | 20 | 14 | The empty room directed people to a symbol in the toolbar. A changed room could reject a second selection. | 17 | In-window actions address both kinds of empty room. The store applies an individual membership change without replacing other choices. |
| Reliability | 15 | 11 | The earlier prompt could break fresh work after a restart. | 14 | Replayed messages are separated from new work. Concurrent toggles, cancellation, quit, forced termination and restored approvals have regression tests. |
| Performance | 15 | 12 | Opening was fast but two returning jobs exhausted their expected-state waits. | 13 | New and returning runs finish without those waits. Initial open and relaunch medians increased slightly. See the separate queue and file-copy measurements. |
| Visual craftsmanship | 10 | 8 | Compact and wide captures kept approval controls in view. The empty screen relied on prose. | 8 | The actual test app shows a centered action in both empty states. Light and compact dark approval checks retain scroll position. |
| Distinctive value | 10 | 7 | Two independent agents shared one workspace and a reversible decision. | 8 | Independent work now survives a repeated session. Activity exposes the retained copies from competing editors. No general provider comparison was performed. |
| Accessibility | 5 | 3 | The unchanged toolbar through 912 announced the symbol name in the live accessibility tree. | 4 | The packaged test reports Participants, all three approval actions and zero unnamed app buttons in both tested layouts. A spoken walkthrough remains open. |

## Review record

- Engineering used [the five-job test](../macos/Tests/ShadowCodeAppTests/CrucibleR6AppTests.swift), [participant changes](../macos/Tests/ShadowCodeAppTests/ParticipantTests.swift), the room lifecycle suite and [the engineering log](R15_FOLLOWUP.md). Apply the same expanded fixture to the older revision to exercise the returning path.
- The design review used the shipping view code in the isolated test app. Two launch states, two window sizes and an approval at the end of the transcript were checked through the app’s own accessibility tree. The older toolbar was measured at 912 and is unchanged from 910.
- The clean-profile review used fresh stores and then reopened them. No external participants, real credentials or privileged inputs were involved. Approval cards were checked with synthetic files. Command-R opened the complete diff and Escape returned to the same pending request without a file write.
- The alternative review is above. Each perspective is a separate judgment on the same evidence.
- Certification, limitations of the timed recovery watch and untested live providers are tracked in the engineering log. These product scores provide no distribution clearance.
- Retaining a full stale room to apply a single toggle failed the two-click fixture. Keep revision checks for full edits. Measure participant setup with independent first-time users and continue through a spoken approval review.

## Build 914 follow-up

A repeat of the engineering review found that removing a participant, rejecting a database write and sending during a late autosave could change who responded or what the composer showed. These failures invalidate release clearance for 913. The [follow-up](R15_FOLLOWUP.md) records the failing tests, the transaction changes and repeat evidence. Keep the historical scores above until the packaged workflows are repeated.

## Build 915 follow-up

Five failures during a room change put the 914 archive on hold. A two-room fixture now covers both the main window and Quick Chat. The [follow-up report](R15_FOLLOWUP.md) includes the paired queue comparison, its memory cost and the untested workflows. Preserve the 910 and 913 observations above as historical evidence.

## Build 916 follow-up

Eight interleaved runs per revision used the same five jobs and synthetic agents. Values are medians in milliseconds, rounded to two decimals. The ten job paths all completed in every run. The measurements do not establish a general speedup.

| Job | New 915 | New 916 | Returning 915 | Returning 916 |
| --- | ---: | ---: | ---: | ---: |
| Isolated workspace | 20.74 | 21.76 | 2.49 | 2.71 |
| Connect a test agent | 149.55 | 155.84 | 123.07 | 131.79 |
| Distinct tasks | 85.35 | 85.41 | 84.23 | 87.95 |
| Resolve competing edits | 135.87 | 137.37 | 63.97 | 62.23 |
| Interrupt and continue | 128.79 | 132.01 | 135.52 | 128.89 |

The separate interrupted retry took 170.78 ms on 915 and 172.01 ms on 916. First-time runs each took slightly longer. Returning results were mixed. The added immediate-Quit journey caught a failure outside those five jobs. Recovery now requires no extra action on a normal exit. On failure, the user can retry with the original text intact. Spoken review and independent first use remain open. The original product scores are preserved above.

## Build 918 follow-up

Eight alternating pairs of offline workflow runs compared the builds. Values are median milliseconds from each task’s instrumentation. Every goal completed in every run.

| Job | New 917 | New 918 | Returning 917 | Returning 918 |
| --- | ---: | ---: | ---: | ---: |
| Start workspace | 22.23 | 22.64 | 2.45 | 2.47 |
| Connect a test agent | 153.82 | 154.18 | 129.67 | 129.58 |
| Assign two tasks | 84.71 | 88.33 | 85.33 | 85.89 |
| Resolve competing edits | 142.68 | 143.82 | 63.73 | 60.15 |
| Interrupt and continue | 130.12 | 131.34 | 128.54 | 131.90 |

The additional retry took 173.92 ms on 917 and 169.91 ms on 918. First-time tasks were slightly slower. Returning tasks were mixed. The new draft checks restore confidence after a failure in 917, with no additional points for feature count. Retain the 85-point product judgment pending independent first-use and spoken accessibility evidence.

## Build 919 follow-up

Eight alternating pairs used the same local tasks and a test agent. All completed. Median times are milliseconds.

| Task | New 918 | New 919 | Returning 918 | Returning 919 |
| --- | ---: | ---: | ---: | ---: |
| Start workspace | 22.49 | 20.65 | 3.37 | 3.52 |
| Connect a test agent | 133.57 | 134.44 | 112.73 | 113.66 |
| Assign two tasks | 63.40 | 63.89 | 63.69 | 64.32 |
| Resolve competing edits | 122.39 | 122.02 | 56.12 | 55.87 |
| Interrupt and continue | 127.80 | 126.65 | 174.68 | 171.79 |

An additional retry took 170.09 ms on 918 and 169.93 ms on 919. The changes are small and mixed. The engineering review found unsafe permission reuse in 918. A paused adapter now verifies that Stop and Quit prevent delivery during startup. The design review added permission timing and recovery copy. New users still need to understand per-agent overrides. The controlled fixture cannot stand in for an independent first run or a spoken review. Keep the original 70 → 85 product assessment separate from release certification.

## Build 920 follow-up

The same scripted local agent and disposable projects ran in eight alternating pairs, then another eight pairs during other test activity. All jobs reached their expected states. Medians are milliseconds. Each pair of values lists 919 first and 920 second.

| Task | New | Returning | Repeat new | Repeat returning |
| --- | ---: | ---: | ---: | ---: |
| Start workspace | 24.07 / 22.35 | 3.50 / 3.18 | 24.81 / 24.68 | 5.07 / 4.50 |
| Connect | 145.05 / 148.68 | 118.34 / 129.16 | 234.07 / 256.79 | 195.60 / 220.26 |
| Assign two tasks | 69.54 / 78.66 | 67.89 / 81.18 | 128.69 / 127.90 | 116.89 / 117.62 |
| Resolve competing edits | 138.26 / 144.15 | 61.06 / 67.18 | 203.67 / 209.87 | 77.56 / 80.24 |
| Interrupt and continue | 126.82 / 121.46 | 168.05 / 155.71 | 134.22 / 129.81 | 130.14 / 123.54 |

Retry took 174.26 / 175.00 ms and 212.85 / 210.64 ms. The fixture exercises two connections and excludes time spent choosing a real provider. The engineering review found reduced memory retention but mixed latency. The design review found the project picker and both setup choices visible together at 820 × 560. The clean-profile review activated Choose Agents and Skip Setup in the test app. The three original setup actions returned. A separate fixture checked the difference between a missing local model and a disconnected account. Independent user and spoken walkthroughs remain pending. Retain the earlier 70 → 85 product review.

## Build 921 follow-up

The comparison used the same local adapters in eight alternating pairs per build. Both new and returning profiles reached all five intended states in every run. Medians in milliseconds show 920 followed by 921. Startup in this fixture means workspace initialization, not cold GUI launch.

| Job | New | Returning |
| --- | ---: | ---: |
| Start workspace | 22.10 / 23.22 | 2.67 / 2.95 |
| Connect | 138.33 / 136.59 | 112.98 / 113.00 |
| Assign two tasks | 65.06 / 65.34 | 66.27 / 64.87 |
| Resolve competing edits | 126.53 / 129.07 | 57.30 / 57.92 |
| Interrupt and continue | 116.08 / 129.28 | 172.15 / 175.62 |

The separate returning retry took 169.36 / 173.07 ms. The biggest everyday delay was 13.20 ms in a new profile. Timings varied with the other work on this Mac. Do not promise a gain across all jobs.

**Engineering review.** Delivery order and version isolation now have positive and negative controls. Test the next release with concurrent pause and retry operations as well as the six-hour fixture.

**Design review.** Open Version separates inspection from sending. The recovery button has one job. When some messages remain paused the app points to Activity. A user test is needed to establish whether people can tell that a single explicit Resume can send from a paused room.

**Clean-profile review.** The instrumented app started with fresh settings and a local agent, stopped with a pending edit request, then reopened. Pressing Resume Paused through accessibility dispatched only the waiting items. No provider credentials were involved.

**Additional judge, recovery.** The earlier restart checks passed even when the next action was wrong. Compare the ordered stream of deliveries with the work that should have been sent, including a withdrawn edit. The new tests pass locally. The last product judgment stays at 70 before and 85 after. Spoken output, real sign-in and independent discovery remain pending.

## Build 922 follow-up

Eight alternating pairs ran the same five local jobs twice, once with a new profile and once after reopening. All 160 intended outcomes succeeded. The medians below are in milliseconds for 921 / 922. One warm-up per build is excluded. Other synthetic workloads were active.

| Job | New | Returning |
| --- | ---: | ---: |
| Start workspace | 20.96 / 21.27 | 2.20 / 2.59 |
| Connect | 141.97 / 140.19 | 119.02 / 117.08 |
| Assign two tasks | 65.93 / 75.90 | 64.83 / 66.75 |
| Resolve competing edits | 124.38 / 130.12 | 56.58 / 55.63 |
| Interrupt and continue | 126.90 / 126.80 | 168.64 / 168.81 |

Returning retry took 167.01 / 170.01 ms. Starting two new tasks was 9.97 ms slower in this run. There is no general speedup claim.

**Engineering.** The previous version could send waiting messages in a different order from the user's selection. Verify both order and exact delivery count while holding agent startup. An indexed check protects dispatch without changing the stored schema version.

**Design.** The existing commands keep their meanings. Resume on one task takes one action. The group command preserves submission order. No additional confirmation or app switch is needed.

**First use.** Both profiles completed every scripted job with isolated accounts. An independent operator, spoken feedback and a real provider were not exercised.

**Additional judge, recovery.** A test that only inspects the final state gives the defective version full credit. Compare the order at the adapter and check that the old request cannot mark a newer one dispatched. No extra product points for test count. The prior 85/100 is provisional. Workflow 21, usability 17, reliability 14, performance 13, visual 8, distinctive value 8 and accessibility 4.

## Build 923 follow-up

Eight alternating pairs compared 922 / 923. Each pair used the same five scripted jobs on a fresh project and on return, after a warmup for each build. Times are medians in milliseconds. Jobs ran during other low-priority tests on the Mac.

| Job | New | Returning |
| --- | ---: | ---: |
| Start workspace | 22.32 / 22.19 | 2.93 / 3.06 |
| Connect | 161.54 / 168.68 | 134.82 / 137.14 |
| Assign two tasks | 82.35 / 94.62 | 90.38 / 96.46 |
| Resolve competing edits | 133.53 / 151.23 | 67.50 / 65.28 |
| Interrupt and continue | 132.03 / 121.99 | 121.39 / 133.97 |

The additional retry after interruption took 178.58 / 180.21 ms. No trial reached five seconds. These scripted jobs do not establish a real model speedup.

Two more sets of eight pairs checked the higher time to resolve competing edits. Reversing the start order gave 161.27 / 177.04 ms for this job in a new project. Both sets used a clean build of 922 and the working build of 923. A third set used matching clean builds. Its medians are below. System load varied during the runs. The original increase reversed in the matched builds. These jobs use adapter fixtures and do not exercise the changed event parser.

| Job with matching build paths | New | Returning |
| --- | ---: | ---: |
| Start workspace | 23.99 / 23.00 | 5.15 / 5.22 |
| Connect | 199.40 / 203.22 | 178.78 / 183.57 |
| Assign two tasks | 115.46 / 115.42 | 114.84 / 118.25 |
| Resolve competing edits | 182.15 / 164.15 | 75.32 / 73.75 |
| Interrupt and continue | 131.35 / 122.87 | 133.63 / 134.38 |

The separate retry measured 197.81 / 200.45 ms in this last run. All 24 measured pairs completed both profiles.

**Engineering.** One reply can complete even when the server keeps the connection open. The next request should then start immediately. A separate run compared 16 requests per case and build. With a delayed close, the next reply took 621.50 / 2.94 ms at the median.

**Design.** The normal path adds no new steps, switches or decisions. Recovery guidance asks people to check completed work before resending. Actual error presentation can vary by agent.

**First use.** Both profiles completed all jobs. An independent user and a live local model have yet to repeat the interruption.

**Additional judge, recovery.** Count complete events at the receiving client and compare them with the server's success count. A gateway can look idle after silently cutting off the last token. Require the incomplete case to surface an error and the next request to succeed.

Keep 85/100 before and after. Workflow 21, usability 17, reliability 14, performance 13, visual 8, distinctive value 8 and accessibility 4. The controlled delay supports the gateway change. There is no new spoken or external usability evidence.

## Build 924 follow-up

Eight alternating pairs used the same five scripted jobs in each profile after a separate warmup. Each entry is median milliseconds for 923 / 924. The requests use fixture agents. A separate retry took 172.36 / 167.64 ms.

| Job | New | Returning |
| --- | ---: | ---: |
| Start workspace | 25.65 / 23.82 | 2.27 / 2.58 |
| Connect | 146.16 / 139.83 | 112.20 / 112.58 |
| Assign two tasks | 67.22 / 67.25 | 65.83 / 68.70 |
| Resolve competing edits | 119.46 / 126.40 | 64.23 / 65.16 |
| Interrupt and continue | 122.35 / 126.16 | 174.75 / 173.12 |

**Engineering.** Both revisions completed all jobs. The gateway now keeps the final event when line endings change. A valid reply can arrive immediately after an oversized event is refused.

**Design.** No additional steps or switches. The user guide explains how to check the previous work before sending a request again.

**First use.** Both fresh and returning fixture projects passed. The scripted tests cannot establish how a new user interprets an agent-specific warning.

**Additional judge, recovery.** Inspect the final token and success count together. Either alone can hide a problem. The two originally failing sequences now pass as well as the two controls.

Keep 85/100 before and after. Workflow 21, usability 17, reliability 14, performance 13, visual 8, distinctive value 8 and accessibility 4. The paired medians are mixed. No general speedup or additional spoken review is claimed.
