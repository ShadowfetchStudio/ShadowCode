# ShadowCode · Review Board dashboard

| | |
|---|---|
| Phase | The last complete check, then the Chief's final verdict |
| Baseline | 92eb5ffc |
| Version under review | ef06da3b |
| **Verdict** | **VERIFICATION INCOMPLETE** (provisional). See `20-FINAL-RELEASE-DECISION.md` |
| Weighted score | Round 1 74.95 · Round 2 93.275 · now **96.725** |
| Weighted score reaches 97 | **No**, 0.275 points short |
| Chief's score reaches 97 | **No**, 94.5 |
| Every weighted reviewer at 95 or more | Yes. The lowest are CTO, Performance and Product, at 95 |
| Open P0 / P1 / P2 | **0 / 0 / 0** |
| Open P3 / P4 | 1 (SC-099, waits for the owner) / 7 with a number, and small ones without |
| Findings | 140: 129 verified, 2 verified by trace, 8 open, 1 withdrawn |
| Complete check of dd54dc81 | Every step passed: 673 engine, 244 app and 246 app tests in the shipped control style |
| Complete check of ef06da3b | **Pending** |
| GitHub | dd54dc81 is on `review/board-1`. The jobs do not run for that branch |

## Scores

| | CTO | Principal | CISO | QA | UX | Performance | Reliability | Accessibility | Product | Support | Chief (separate) |
|---|---|---|---|---|---|---|---|---|---|---|---|
|Round 1|77|72|76|77|74|81|80|66|66|68|71|
|Round 2|95|94|89|96.5|98|87|94|93|92|94|none given|
|Now|95|96|96.5|98|99|95|96|99|95|99|94.5|

## What still stands between this version and a release

The Chief's conditions are in file 20. In short: the last complete check, both GitHub jobs, new scores after that run, a picture of the new notice, and a new score from her. The weighted score and her own must both reach 97. Publishing needs the owner's own go-ahead.

Details: `13-DEFECT-REGISTER.md`, `16-REGRESSION-REPORT.md`, `17-BEFORE-AFTER-SCORES.md` and `19-REMAINING-IMPROVEMENTS.md`. Nothing here is a result until it cites evidence.
