# ShadowCode · Review Board dashboard

| | |
|---|---|
| Phase | The complete check of 52cb8547 is running. Then the Chief decides again |
| Baseline | 92eb5ffc |
| Version under review | 52cb8547 |
| **Verdict** | **None yet for 52cb8547.** For dcbed274 the Chief decided **CONDITIONALLY APPROVED**, for the owner's own use only, before SEC-C24 was known as a P2. See `20-FINAL-RELEASE-DECISION.md` |
| Weighted score | Round 1 74.95 · Round 2 93.275 · now **96.675** |
| Weighted score reaches 97 | **No**, 0.325 points short |
| Chief's score reaches 97 | **No**, 95.0, given for dcbed274 |
| Every weighted reviewer at 95 or more | Yes. The lowest are CTO, Performance and Product, at 95 |
| Open P0 / P1 / P2 | **0 / 0 / 0** |
| Open P3 / P4 | 2 (SC-099, which waits for the owner, and SRE-C10) / 12 with a number. Others without a number are in file 19, ten of them P3 |
| Findings | 162: 141 verified, 6 verified by trace, 14 open, 1 withdrawn |
| Complete check of 52cb8547 | See the last row of "Complete runs" in `16-REGRESSION-REPORT.md` |
| Complete check of dcbed274 | Every step passed: 683 engine, 244 app and 246 app tests in the shipped control style. File 16 has the skipped tests. It does not cover 52cb8547 |
| GitHub | dcbed274 is on `review/board-1` and **still has SEC-C24**. The jobs do not run for that branch, so there is no result from GitHub |

## Scores

| | CTO | Principal | CISO | QA | UX | Performance | Reliability | Accessibility | Product | Support | Chief (separate) |
|---|---|---|---|---|---|---|---|---|---|---|---|
|Round 1|77|72|76|77|74|81|80|66|66|68|71|
|Round 2|95|94|89|96.5|98|87|94|93|92|94|none given|
|Now|95|96|96.5|98|99|95|95.5|99|95|99|95.0 for dcbed274|

**Two rows of the gate fail:** the weighted score and the Chief's own score. Both must reach 97. The row on builds and tests is pending, and QA's 98 depends on it.

## The last round

It was meant to be the last, and it found five P2s on approval cards. Four were in the product before this review. The fifth was a regression from our own correction `fbc0b89f`, which brought two smaller regressions too. The reviewers caught them, and all five P2s are corrected and verified.

A sixth came to light after the Chief had decided on `dcbed274`: SEC-C24. For some requests an approval card showed only a title, and goose could have sent data that the person didn't see. It is older than this review. `52cb8547` corrects it, and the CISO verified that.

## What still stands between this version and a release

The Chief's conditions are in file 20. In short: the complete check of this version, both GitHub jobs, new scores after that run, a signed and notarized package whose first start is checked, and a new decision from her. The weighted score and her own must both reach 97. Publishing needs the owner's own go-ahead.

Details: `13-DEFECT-REGISTER.md`, `16-REGRESSION-REPORT.md`, `17-BEFORE-AFTER-SCORES.md` and `19-REMAINING-IMPROVEMENTS.md`. Nothing here is a result until it cites evidence.
