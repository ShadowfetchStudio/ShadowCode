# ShadowCode · Review Board dashboard

| | |
|---|---|
| Phase | One more correction (CTO-C8), then the complete check of the final commit, then the Chief's final verdict |
| Baseline | 92eb5ffc |
| Version under review | 8a129e64. The final commit is not made yet |
| **Verdict** | **VERIFICATION INCOMPLETE** (provisional, given for ef06da3b). See `20-FINAL-RELEASE-DECISION.md` |
| Weighted score | Round 1 74.95 · Round 2 93.275 · now **96.625** |
| Weighted score reaches 97 | **No**, 0.375 points short |
| Chief's score reaches 97 | **No**, 94.5, given for ef06da3b |
| Every weighted reviewer at 95 or more | **No**. The CTO is at 94.5, for CTO-C8 |
| Open P0 / P1 / P2 | **0 / 0 / 0** |
| Open P3 / P4 | 3 (SC-099, SRE-C10, CTO-C8) / 10 with a number. Smaller ones without a number, a few of them P3, are in file 19 |
| Findings | 158: 139 verified, 5 verified by trace, 13 open, 1 withdrawn |
| Complete check of ef06da3b | Every step passed: 676 engine, 244 app and 246 app tests in the shipped control style |
| Complete check of the final commit | See the last row of "Complete runs" in `16-REGRESSION-REPORT.md` |
| GitHub | ef06da3b is on `review/board-1`. The jobs do not run for that branch |

## Scores

| | CTO | Principal | CISO | QA | UX | Performance | Reliability | Accessibility | Product | Support | Chief (separate) |
|---|---|---|---|---|---|---|---|---|---|---|---|
|Round 1|77|72|76|77|74|81|80|66|66|68|71|
|Round 2|95|94|89|96.5|98|87|94|93|92|94|none given|
|Now|94.5|96|96.5|98|99|95|95.5|99|95|99|94.5|

QA's 98 and the Principal Engineer's 96 depend on the complete check of the final commit.

## The last round

It was meant to be the last, and it found five P2s on approval cards. Four were in the product before this review. The fifth was a regression from our own correction `fbc0b89f`, which brought two smaller regressions too. The reviewers caught them, and all five P2s are corrected and verified.

## What still stands between this version and a release

The Chief's conditions are in file 20. In short: the correction of CTO-C8 and a check of it, the complete check of the final commit, both GitHub jobs, new scores after that run, a picture of the new notice, and a new score from her. The weighted score and her own must both reach 97. Publishing needs the owner's own go-ahead.

Details: `13-DEFECT-REGISTER.md`, `16-REGRESSION-REPORT.md`, `17-BEFORE-AFTER-SCORES.md` and `19-REMAINING-IMPROVEMENTS.md`. Nothing here is a result until it cites evidence.
