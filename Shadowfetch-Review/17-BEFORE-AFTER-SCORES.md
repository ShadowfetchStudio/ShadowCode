# Scores before and after · ShadowCode for Mac

Updated on 23 December 2026, for `dd54dc81`.

**The weighted total is 96.4. It does not reach 97.** It is 0.6 points short. Every reviewer is at 95 or more, which was the other score requirement. The total is provisional until the final complete check of `dd54dc81` passes. The Chief's verdict is pending.

## Totals

| Reviewer | Weight | Round 1 | Round 2 | Now | Weighted points now |
|---|---:|---:|---:|---:|---:|
| CTO | 10 | 77 | 95 | **95** | 9.5 |
| Principal Engineer | 15 | 72 | 94 | **96** | 14.4 |
| CISO | 15 | 76 | 89 | **96.5** | 14.475 |
| QA | 15 | 77 | 96.5 | **96.5** | 14.475 |
| UX | 10 | 74 | 98 | **98** | 9.8 |
| Performance | 10 | 81 | 87 | **95** | 9.5 |
| Reliability | 10 | 80 | 94 | **96** | 9.6 |
| Accessibility | 5 | 66 | 93 | **99** | 4.95 |
| Product | 5 | 66 | 92 | **95** | 4.75 |
| Support | 5 | 68 | 94 | **99** | 4.95 |
| **Weighted total** | **100** | **74.95** | **93.275** | **96.4** | **96.4** |

The Chief scores separately and carries no weight. Her Round 1 score was 71. Her later score is pending.

**If the owner's open decisions were settled, the reviewers' own figures would give 97.7.** That is a projection, not a score. It assumes, among other things, a notarized build, a green run on GitHub and a supervised sleep test. `19-REMAINING-IMPROVEMENTS.md` lists them.

## What each score rests on

| Reviewer | Version last checked | Points left |
|---|---|---|
| CTO | Read at `49554e3e` and `2bbd977f` | 1 size of the Coordinator, 0.5 upgrade tests, 1 upkeep of agent versions, 2.5 owner |
| Principal Engineer | `467218aa` | 1 lock not shown with two real app copies, 1 twelve unchecked types, 1 size of the Coordinator, 1 no GitHub run |
| CISO | `2bbd977f` | 0.5 DNS rebinding, 3 owner |
| QA | Round 2, `9ab34eae` | See the note on QA |
| UX | Round 2, `9ab34eae` | 1 live window, 1 captions that were corrected later (UX-C8) |
| Performance | `c1f279d4` | 1 start-up time not measured, 1 SC-048, 1 long code blocks, 1 SC-052, 1 PERF-C10 |
| Reliability | `dc3909e3` | 2 no library copy between format changes, 2 owner |
| Accessibility | `dd54dc81` | 1 no recorded keyboard-only run |
| Product | `dc3909e3` | 1 local model with Open Interpreter, 1 live install, 3 owner |
| Support | `be3790e4` | 0.5 nobody walked setup in the running app, 0.5 owner |

- **QA** has not scored again since Round 2. Its 96.5 still leaves out 1 point for QA-C8 and 0.5 for QA-C9. Other reviewers have since verified both corrections (SC-103, SC-104). The other 2 points are upgrade tests from older formats, a run on GitHub, small test gaps and other region formats. QA's score also depends on the final complete check.
- **UX** has not scored again since Round 2 either. Accessibility has since verified the captions that cost it a point.
- **CTO and CISO:** their last scores come from separate check records. Reports 02 and 04 in this folder still end at 94.5 and 95.5.
- **Accessibility** gained 0.5 when A11Y-R4-3 was verified. One earlier point, in text size, corrected its own scoring and was not an improvement in the product.
- Nobody gained points for new features.

## Measured improvements

Each line was measured or run by a reviewer, except where it says so. Timings were taken on a busy Mac, so compare them as ratios.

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
| Saving while one project's drive takes 3 s to answer | 2.8 s. Our own CPO-C9 correction caused this | Under 1 ms | Reliability |
| Odd file names that led an agent outside, in 100,000 names | 535 Pi reads at an earlier correction | None, for Pi and OpenClaw | CISO |
| Pi changes that differed from their card | 1,634 of 4,083 | 0 of 848 | CISO |
| Stop pressed with an approval on its way | The agent could still be told yes | No approval after Stop in five test runs | QA |
| Explanations in light mode | 3.3 to 3.8:1 | At least 4.5:1 on the screens measured | Accessibility |
| Badge "Not installed" on its card, light | 3.37:1 | 5.40:1 | Engineer's measurement |
| Real agent programs started by five Rust test files | 83 stand-in starts | 0 | Two independent checkers |

SC-048 was measured and did not improve. The worst wait is 56 ms.

## Recommendations, not improvements

Nothing in `19-REMAINING-IMPROVEMENTS.md` has been done, and none of it is counted above. Some corrections were checked by reading only. `13-DEFECT-REGISTER.md` marks them.
