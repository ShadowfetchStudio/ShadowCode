# Before and after the correction checks

Build 1299 retains the individual scores below. The weighted calculation is 72.95 and the separate chair assessment is 67. The “Current” column is the last independent assessment. Every post-correction score for 1300 is **pending**. The [new test evidence](16-REGRESSION-REPORT.md) measures outcomes separately. Improvements in individual fixtures confer no score increase until reviewed on the matching candidate.

---

# Enterprise v1 · 1299 initial scores

| Domain | Reviewer | Weight | Initial | Current | Recheck |
| --- | --- | ---: | ---: | ---: | --- |
| CTO | Victoria Sterling | 10% | 70 | 70 | Pending |
| Principal Engineer | Alexander Hayes | 15% | 79 | 79 | Pending |
| CISO | Evelyn Morgan | 15% | 75 | 75 | Pending |
| QA | Rebecca Lawson | 15% | 62 | 62 | Pending |
| UX/UI | Isabella Laurent | 10% | 77 | 77 | Pending |
| Performance | Marcus Chen | 10% | 76 | 76 | Pending |
| Reliability | Nathan Brooks | 10% | 77 | 77 | Pending |
| Accessibility | Amelia Foster | 5% | 71 | 71 | Pending |
| Product | Charlotte Bennett | 5% | 70 | 70 | Pending |
| Support | Sophia Mitchell | 5% | 70 | 70 | Pending |
| Chair | Catherine Blackwood | Separate | 67 | 67 | Pending |

Weighted initial and current **72.95/100**. The chair scored **67/100** separately. The ten products of weights and domain scores sum to 7,295 percentage points. No verified after-score is available. All eleven reviewers withheld acceptance. Coverage is in [the matrix](14-TEST-MATRIX.md). Earlier results below concern different builds. No change in product quality can be inferred solely by comparing the different reviews.

---

# ShadowCode · 25 December 2026 · independent judgments

| Domain | Reviewer | Weight | Initial | Recheck | Change |
|---|---|---:|---:|---:|---:|
| [CTO](02-CTO-REVIEW.md) | Victoria Sterling | 10% | 82 | 91 | +9 |
| [Engineering](03-PRINCIPAL-ENGINEER-REVIEW.md) | Alexander Hayes | 15% | 78 | 92 | +14 |
| [CISO](04-CISO-REVIEW.md) | Evelyn Morgan | 15% | 65 | 84 | +19 |
| [QA](05-QA-REVIEW.md) | Rebecca Lawson | 15% | 73 | 84 | +11 |
| [UX](06-UX-UI-REVIEW.md) | Isabella Laurent | 10% | 84 | 93 | +9 |
| [Performance](07-PERFORMANCE-REVIEW.md) | Marcus Chen | 10% | 68 | 79 | +11 |
| [Reliability](08-RELIABILITY-REVIEW.md) | Nathan Brooks | 10% | 60 | 91 | +31 |
| [Accessibility](09-ACCESSIBILITY-REVIEW.md) | Amelia Foster | 5% | 81 | 90 | +9 |
| [Product](10-PRODUCT-REVIEW.md) | Charlotte Bennett | 5% | 88 | 93 | +5 |
| [Support](11-CUSTOMER-SUPPORT-REVIEW.md) | Sophia Mitchell | 5% | 80 | 92 | +12 |
| [Chair](12-CHIEF-ADVERSARIAL-REVIEW.md) | Catherine Blackwood | Separate | 54 | 81 | +27 |
| **Weighted score** | Ten domains | 100% | **74.25** | **88.15** | **+13.90** |

All ten domain scores must reach 95, the weighted score and chair must each reach 97, and every mandatory safety and test gate must pass. The current domain minimum is 79. All ten scores are below 95. The weighted score misses by 8.85. The chair has independent veto power. No averaging or historical release can waive outstanding checks.

Each linked report explains the evidence, lost points and changes. No averaging with the chair, older rounds, [Product Excellence](../.ai-learning/BOARD_2026-12-25.md) or Crucible.

| Check | Baseline | Candidate |
|---|---|---|
| Source | `2b883589` | `88d1f88a` |
| Weighted | 74.25 | 88.15 |
| Chair | 54 | 81 |
| Primary Mac tests | 973 listed, 936 passed, 37 skipped, 0 failed | 985 listed, 948 passed, 37 skipped, 0 failed |
| Shipped control style | See prior hosted run | 275 listed, 269 passed, 6 skipped, 0 failed |

---

## Earlier board record

# Scores before and after · ShadowCode for Mac

Updated on 24 December 2026, for `7ad464d2`.

**The weighted total for `7ad464d2` is 96.525. It does not reach 97.** All ten reviewers have scored it and approve. The CTO and Reliability are below 95, with 94.5 each. It was 96.675 for `52cb8547`, before anyone knew of SC-117, and 95.025 for `1690a8c8`.

**The Chief's own score is 96.5, for `7ad464d2`. It does not reach 97 either.** It was 96.0 for `52cb8547` and 95.5 for `dada19b4`. Her verdict is **CONDITIONALLY APPROVED, for the owner's own use on the owner's own Mac with macOS 27 only.** The release gate was not met.

**The Chief gives the published 3.0.2 96.25, and does not approve it for release.** It was 96.0 at publication. The ten reviewers have not scored it. Their scores are for `7ad464d2`. The owner decided to publish it on 23 December with these scores known.

| The Chief's score | Points |
|---|---:|
| `52cb8547` | 96.0 |
| The Release app was assembled and started on GitHub's macOS 15 | +0.5 |
| Open P1 on a supported system, correction not yet shown there | -1.0 |
| **`dada19b4`** | **95.5** |
| SC-117 is closed | +1.0 |
| GitHub tested this version and it passed | +0.5 |
| The time to a usable window was measured, in the packaged test app | +0.5 |
| SC-130, and what is left of the macOS 15 scrolling faults | -0.5 |
| SC-138 | -0.5 |
| **`7ad464d2`** | **96.5** |
| The published app was never started before customers could download it. | -0.5 |
| **3.0.2, build 1214, as published** | **96.0** |
| The published app was started once, with an empty library | +0.25 |
| **The published 3.0.2, after the check of its first start** | **96.25** |

Her history rows for 3.0.2, as she gives them in file 20:

| Date | Commit | Score | Verdict |
|---|---|---:|---|
| 23 December 2026 | `fc80c2c8`, published as 3.0.2 (build 1214) | 96.0 | NOT APPROVED FOR RELEASE. Published by the owner's decision. The conditional approval for the owner's own use on macOS 27 continues |
| 23 December 2026, after the first start was checked | the published 3.0.2 (build 1214) | 96.25 | Unchanged: NOT APPROVED FOR RELEASE. The conditional approval for the owner's own use on macOS 27 now covers the published package. SC-140 is open |
| 24 December 2026, after the texts for SC-140 were corrected | the published 3.0.2 (build 1214) | 96.25 | Unchanged. SC-140, P3, is closed: `9e597594` is on `main`. SC-141, P3, is closed in the source. SC-142 and SC-143, both P4, are open |
| 24 December 2026, after the release page was changed | the published 3.0.2 (build 1214) | 96.25 | Unchanged. SC-143, P4, is closed in part: the page of 3.0.2 now warns about 3.0.1's button. The rest of SC-143, SC-142 and the new SC-144, all P4, are open |
| 24 December 2026, after the links and the order on the release page were corrected | the published 3.0.2 (build 1214) | 96.25 | Unchanged. SC-143 and SC-144, both P4, are closed. SC-142, P4, is open |
| 24 December 2026, after recovery testing | the published 3.0.2 (build 1214) | 96.25 | SC-142 closed by owner direction. Documentation and test evidence only. No rescore or change to the verdict. |

`9e597594` is on `main` since 24 December, so SC-140 is closed.

Support gave the customer texts 98.5 at `4e654060` and 99 at `9e597594`. That is for the texts only. Its 98.5 for `7ad464d2` stays in the table below, and the weighted score stays 96.525.

## Scores since GitHub's first run

| Reviewer | Weight | `52cb8547` | `1690a8c8` | `5deeb98b`, provisional | `3c30d5f8`, where GitHub failed | **`7ad464d2`** | Weighted points |
|---|---:|---:|---:|---:|---|---:|---:|
| CTO | 10 | 95 | 95 | 94 | 94 | **94.5** | 9.45 |
| Principal Engineer * | 15 | 96 | 92 | 95 | 95 | **95** | 14.25 |
| CISO | 15 | 96.5 | 96 | 96.5 | 96.5 | **97** | 14.55 |
| QA | 15 | 98 | 97.5 | 98.5 | 97.5 | **98** | 14.7 |
| UX | 10 | 99 | 95 | 99 | 95 | **99** | 9.9 |
| Performance ** | 10 | 95 | 92 | 93 | 94; 96 if the times are within the limits | **96** | 9.6 |
| Reliability | 10 | 95.5 | 95.5 | not asked | 93.5 | **94.5** | 9.45 |
| Accessibility *** | 5 | 99 | 99 | 99 | 99, with a condition | **99** | 4.95 |
| Product | 5 | 95 | 93.5 | 95 | 94 | **95** | 4.75 |
| Support | 5 | 99 | 96.5 | 98.5 | a new score was needed | **98.5** | 4.925 |
| **Weighted total** | **100** | **96.675** | **95.025** | none | none | **96.525** | **96.525** |

\* Reported by the coordinator since `52cb8547`. There is no separate record from the reviewer.
\** The score for `7ad464d2` is reported by the coordinator. The earlier ones are in the reviewer's record.
\*** Reported by the coordinator for `1690a8c8` and `5deeb98b`.

- **The scores for `7ad464d2` had two conditions, and both are met:** two real passes on macOS 15.8.3, and a complete `final29`.
- **What is missing at 94.5.** CTO: 0.5 for SC-138, 1 for the size of the Coordinator, 0.5 upgrade tests, 1 license texts, 0.5 macOS 26, 0.5 real scrolling, 1 upkeep of agent versions, 0.5 release tool. Reliability: 0.5 for SC-138, 0.5 SRE-C10, 0.5 two older failures on macOS 15 without a certain cause, 2 no checked copy between format changes, 2 owner.
- **Several reviewers approved `56372a6c`, and that was too early.** UX, QA, Product, Support and Reliability say so in their records. In run 51470115919 on `56372a6c` only the plain app-test job ran twice. The shipped-style result of the second attempt was carried over from the first. The same scrolling code failed at `cad1c172`.
- **The scores for `5deeb98b` had conditions that were not met for that version.** Its complete check, `final17`, was stopped, and it was never sent to GitHub. QA gave 98.5 only if both passed, and 98 with the complete check alone. UX, Product and Support named the complete check, and Product and Support also GitHub. The CISO gave 96.5, and 97 once GitHub has passed.
- **Why scores fell at `1690a8c8`:** UX for SC-118, SC-122 and SC-123. The CISO for SC-119, less the half point that a GitHub run returned. QA for SC-122 and SC-124. Performance for slow code blocks on macOS 15 and loose test limits. Product for SC-120 and SC-122. Support for SC-120, SC-123 and SC-128, and because the packaged app was started on macOS 15 only with an empty library. The reasons of the CTO and the Principal Engineer are not recorded here.
- **QA, Product and Support say that their earlier scores were too high or given without knowing of SC-117.**
- **Performance at `3c30d5f8`:** 1 point back for the launch. Missing at 94: 2 for macOS 15, which GitHub's times can return, and 1 each for SC-048, the rest of PERF-C6, SC-052, and PERF-C10 with PERF-C14.

## Who had to score again, by the Chief's ruling on `dada19b4`

They did so at `1690a8c8`, and all ten did at `7ad464d2`.

| Reviewer | Why |
|---|---|
| Principal Engineer, CTO, QA | The loop, the missing test and the GitHub result |
| CISO | Only the points he tied to a GitHub run |
| Product, Support | The macOS 15 claim, the release note and advice to people with 3.0.x |
| Accessibility | A confirmation only |
| UX, Performance, Reliability | Scores may stand, with one line that confirms them for `dada19b4`, unless a job fails |

## Totals up to `52cb8547`

| Reviewer | Weight | Round 1 | Round 2 | `52cb8547` | Weighted points, `52cb8547` |
|---|---:|---:|---:|---:|---:|
| CTO | 10 | 77 | 95 | **95** | 9.5 |
| Principal Engineer | 15 | 72 | 94 | **96** | 14.4 |
| CISO | 15 | 76 | 89 | **96.5** | 14.475 |
| QA | 15 | 77 | 96.5 | **98** | 14.7 |
| UX | 10 | 74 | 98 | **99** | 9.9 |
| Performance | 10 | 81 | 87 | **95** | 9.5 |
| Reliability | 10 | 80 | 94 | **95.5** | 9.55 |
| Accessibility | 5 | 66 | 93 | **99** | 4.95 |
| Product | 5 | 66 | 92 | **95** | 4.75 |
| Support | 5 | 68 | 94 | **99** | 4.95 |
| **Weighted total** | **100** | **74.95** | **93.275** | **96.675** | **96.675** |

The Chief scores separately and carries no weight. Her Round 1 score was 71. She gave none in Round 2, a provisional 94.5 for `ef06da3b`, 95.0 for `dcbed274`, 96.0 for `52cb8547`, 95.5 for `dada19b4`, 96.5 for `7ad464d2` 96.0 for 3.0.2 at publication and **96.25** for it after the check of its first start. Two half points came back at `52cb8547`: for cards that showed too little, and for the documents.

**If the owner's open decisions were settled, the reviewers' own figures for `52cb8547` would give 97.975.** That is a projection from before SC-117, not a score. It assumes, among other things, a notarized build, a green run on GitHub and a supervised sleep test. `19-REMAINING-IMPROVEMENTS.md` lists them. A passing GitHub run alone would bring 97.075, if the CTO, Principal Engineer, CISO and QA then return the points they named. They must decide that themselves.

**What would lift the limit.** For a release every reviewer must reach 95, and both the weighted score and the Chief's must reach 97. She has further conditions, in `20-FINAL-RELEASE-DECISION.md`, and must confirm the verdict again.

| What would return the Chief's points | Points |
|---|---:|
| SC-130 is corrected with a test, and the last line no longer stays short on macOS 15 | 0.5 |
| SC-138 is explained, and the cause is not in the app | 0.5 |
| Both real agents answer with the new web settings, and the "Change files" refusal has a test | 0.5 |
| The empty message is corrected, with a test | 0.5 |
| Upgrades from library formats 1 to 6 are tested | 0.5 |
| A notarized build is checked | 0.5 |
| SC-048 and the cost of long code blocks are settled | 0.5 |

Any one of these would have brought her 96.5 for `7ad464d2` to 97.0. For the published 3.0.2 there is one more: 0.25, when it has opened a library with a room that has an agent and been started a second time with it.

## What each score rests on, up to `52cb8547`

| Reviewer | Version last checked | Points left |
|---|---|---|
| CTO | `dcbed274`, by reading | 1 size of the Coordinator, 0.5 upgrade tests, 1 upkeep of agent versions, 2.5 owner |
| Principal Engineer | `dcbed274` | 1 lock not shown with two real app copies, 1 twelve unchecked types, 1 size of the Coordinator, 1 no GitHub run |
| CISO | `52cb8547` | 0.5 DNS rebinding, 3 owner |
| QA | `a0c2166a`; read up to `52cb8547` | 0.5 upgrade tests from older formats, 0.5 no GitHub run, 0.5 small test gaps, 0.5 other region formats |
| UX | `8a129e64`, by reading; pictures from `49554e3e` | 1 no live window seen |
| Performance | `dcbed274` | 1 start-up time not measured, 1 SC-048, 1 long code blocks, 1 SC-052, 1 PERF-C10 with PERF-C14 |
| Reliability | `fbc0b89f` | 0.5 SRE-C10, 2 no library copy between format changes, 2 owner |
| Accessibility | `dd54dc81` | 1 no recorded keyboard-only run |
| Product | Texts of `52cb8547`, by reading | 1 local model with Open Interpreter, 1 live install, 3 owner |
| Support | `fbc0b89f`, by reading | 0.5 nobody walked setup in the running app, 0.5 owner |

- **QA** gained 1.5 points when it closed QA-C8 and QA-C9 itself. Its condition was a complete check that passes on the final version. `final9` met it.
- **UX** returned the point for the captions. It then took and returned one for UX-C9.
- **The last round moved several scores.** The Principal Engineer went from 96 to 95 and 94, and back to 96, for two P2s. The CISO went from 96.5 to 94.5 and 95.5, and back to 96.5, for three. For SEC-C24 it went to 95.5 and back. Performance went from 95 to 94 and back. Support went from 99 to 98 and back.
- **Reliability** lost 0.5 for SRE-C10, which is older than this review's corrections. The **CTO** went from 95 to 94.5 for CTO-C8, also older, and back when it was corrected.
- **Product** read the texts for `52cb8547`, closed CPO-C12 to CPO-C14 and kept 95. CPO-C15, its last point, is corrected and cost nothing.
- **Accessibility** gained 0.5 when A11Y-R4-3 was verified. One earlier point, in text size, corrected its own scoring and was not an improvement in the product.
- Nobody gained points for new features.

## Measured improvements

Each line was measured or run by a reviewer, except where it says so. Timings were taken on a busy Mac, so compare them as ratios. Only the lines that name `3c30d5f8` were measured on it.

| What | Before | Now | Who |
|---|---|---|---|
| Rooms with long names, copied | Hung or got equal names | Unique names for 1 to 80 characters, 12 copies each | Principal Engineer |
| One word added to a 128 KB reply | 30.9 ms | 3.0 ms | Performance |
| One word added to a 32 KB code block | 112 to 131 ms of processor time | 23 to 27 ms | Performance |
| Approval lookups with 5,000 stored approvals | 39.9 ms | 0.07 ms | Performance |
| Quick Chat's read of a long room | 15.4 ms | 0.03 ms | Performance |
| Searching a Russian word in 10,000 messages | About 10 s. Our own SC-059 caused this | 0.26 to 0.49 s | Performance |
| Longest wait to save a draft during such a search | 119 to 294 ms | 1.4 ms | Performance |
| Memory used to check a 2,500 MB file | 2.4 GB | 4 MB | Performance |
| Highest memory in a run of large patches for one card | 1,731 MB | 225 MB | Performance |
| Highest memory for 100 changes to a 2 MB file in one small request | 1,037 MB | 69 MB | Reliability |
| Saving while one project's drive takes 3 s to answer | 2.8 s. Our own CPO-C9 correction caused this | Under 1 ms | Reliability |
| Odd file names that led an agent outside, in 100,000 names | 535 Pi reads at an earlier correction | None, for Pi and OpenClaw | CISO |
| Pi changes that differed from their card | 1,634 of 4,083 | 0 of 848 | CISO |
| Stop pressed with an approval on its way | The agent could still be told yes | No approval after Stop in five test runs | QA |
| Explanations in light mode | 3.3 to 3.8:1 | At least 4.5:1 on the screens measured | Accessibility |
| Badge "Not installed" on its card, light | 3.37:1 | 5.40:1 | Engineer's measurement |
| Real agent programs started by five Rust test files | 83 stand-in starts | 0 | Two independent checkers |
| From start to typing in the message field, `3c30d5f8`, ten starts with 1,000 messages | Not measured before | Median 460 ms, slowest 496 ms | Performance, on macOS 27.3 |
| One word added to a growing 32 KB code block, in the complete checks | 27 and 9 ms at `1690a8c8` | 13 and 4 ms at `3c30d5f8` | Test logs, on macOS 27.3 |

**The launch figures have limits.** They come from the packaged test app, copied and signed again so that a small measuring library could be loaded. Not measured: the pixels on the screen, a real keyboard, a start from the Finder and the first start after the Mac restarts. One earlier start, the first after signing, took 859 ms.

**On macOS 15** one more word in a growing 32 KB block took about 0.3 s at `1690a8c8`, on GitHub's virtual Mac. From `3c30d5f8` to `e8b44c0a` it took 6 to 11 ms there.

With 10,000 messages, `dcbed274` and `3c30d5f8` were measured by turns: 16 and 17 of 24 fills passed 50 ms, and the slowest took 69 and 67 ms. Performance found no regression.

SC-048 was measured and did not improve. The worst wait is 65 ms. With 1,000 earlier messages 5 of 18 fills passed 50 ms, and with 10,000, 9 of 18. Performance withdrew its earlier statement that 1,000 passes.

## Recommendations, not improvements

Nothing in `19-REMAINING-IMPROVEMENTS.md` has been done, and none of it is counted above. Some corrections were checked by reading only. `13-DEFECT-REGISTER.md` marks them.
