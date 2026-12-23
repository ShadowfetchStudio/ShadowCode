# Scores before and after · ShadowCode for Mac

Updated on 23 December 2026, for `dada19b4`.

**The weighted total for `52cb8547` was 96.675. It does not reach 97.** `dada19b4` has no weighted total yet, and 96.675 must not be shown as its score. It is 0.325 points short. Every weighted reviewer is at 95 or more, which was the other requirement for them. The lowest are the CTO, Performance and Product, at 95.

The total stands on scores for different versions, as the table below shows. The CISO checked `52cb8547` by running cards, QA read its code and tests, and Product read its texts. The others last looked at earlier versions. **QA's 98 holds:** its condition was that `final9`, the complete check of `52cb8547`, passes, and every step did.

**The Chief's own score is 95.5, for `dada19b4`. It does not reach 97 either.** It was 96.0 for `52cb8547`. Her verdict is **CONDITIONALLY APPROVED, for the owner's own use on the owner's own Mac with macOS 27 only.** The release gate is not met, also because SC-117, a P1, is open.

| The Chief's score | Points |
|---|---:|
| `52cb8547` | 96.0 |
| The Release app was assembled and started on GitHub's macOS 15 | +0.5 |
| Open P1 on a supported system, correction not yet shown there | -1.0 |
| **`dada19b4`** | **95.5** |

## Who must score again

After both app-test jobs finish, by the Chief's ruling:

| Reviewer | Why |
|---|---|
| Principal Engineer, CTO, QA | The loop, the missing test and the GitHub result |
| CISO | Only the points he tied to a GitHub run |
| Product, Support | The macOS 15 claim, the release note and advice to people with 3.0.x |
| Accessibility | A confirmation only |
| UX, Performance, Reliability | Scores may stand, with one line that confirms them for `dada19b4`, unless a job fails |

## Totals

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

The Chief scores separately and carries no weight. Her Round 1 score was 71. She gave none in Round 2, a provisional 94.5 for `ef06da3b`, 95.0 for `dcbed274` 96.0 for `52cb8547` and **95.5** for `dada19b4`. Two half points came back at `52cb8547`: for cards that showed too little, and for the documents.

**If the owner's open decisions were settled, the reviewers' own figures for `52cb8547` would give 97.975.** That is a projection from before SC-117, not a score. It assumes, among other things, a notarized build, a green run on GitHub and a supervised sleep test. `19-REMAINING-IMPROVEMENTS.md` lists them. A passing GitHub run alone would bring 97.075, if the CTO, Principal Engineer, CISO and QA then return the points they named. They must decide that themselves.

**What would lift the limit.** For a release both scores must reach 97. That needs both app-test jobs to pass on macOS 15, SC-117 to be closed, and new scores. The Chief says that her own score would then be exactly 97.0. She has further conditions, in `20-FINAL-RELEASE-DECISION.md`, and must confirm the verdict again.

| What would return the Chief's points | Points |
|---|---:|
| Both app-test jobs pass on macOS 15 and SC-117 closes | 1.5 |
| Both real agents answer with the new web settings, and the "Change files" refusal has a test | 0.5 |
| The empty message is corrected, with a test | 0.5 |
| Upgrades from library formats 1 to 6 are tested | 0.5 |
| The time to a usable window is measured in a release build | 0.5 |
| A notarized build is checked | 0.5 |

The last half point is for SC-048 and long code blocks.

## What each score rests on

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

Each line was measured or run by a reviewer, except where it says so. Timings were taken on a busy Mac, so compare them as ratios. None was repeated for `dada19b4`.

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

SC-048 was measured and did not improve. The worst wait is 65 ms. With 1,000 earlier messages 5 of 18 fills passed 50 ms, and with 10,000, 9 of 18. Performance withdrew its earlier statement that 1,000 passes.

## Recommendations, not improvements

Nothing in `19-REMAINING-IMPROVEMENTS.md` has been done, and none of it is counted above. Some corrections were checked by reading only. `13-DEFECT-REGISTER.md` marks them.
