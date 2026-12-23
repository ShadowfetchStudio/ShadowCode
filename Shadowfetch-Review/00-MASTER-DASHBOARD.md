# ShadowCode · Review Board dashboard

| | |
|---|---|
| Phase | Final complete check, then the Chief's verdict |
| Baseline | 92eb5ffc |
| Version under review | dd54dc81 |
| Weighted score | Round 1 74.95 · Round 2 93.275 · now **96.4** (provisional) |
| Reaches 97 | **No**, 0.6 points short |
| Every reviewer at 95 or more | Yes. The lowest are CTO, Performance and Product, at 95 |
| Open P0 / P1 / P2 | **0 / 0 / 0** |
| Open P3 / P4 | 1 (SC-099, waits for the owner) / 7 with a number |
| Findings | 139: 128 verified, 2 verified by trace, 8 open, 1 withdrawn |
| Last complete check that passed | 49554e3e: 667 engine, 244 app and 246 app tests in the shipped control style |
| Complete check of dd54dc81 | Running when this was written |
| Verdict | **Pending** |

## Scores

| | CTO | Principal | CISO | QA | UX | Performance | Reliability | Accessibility | Product | Support | Chief (separate) |
|---|---|---|---|---|---|---|---|---|---|---|---|
|Round 1|77|72|76|77|74|81|80|66|66|68|71|
|Round 2|95|94|89|96.5|98|87|94|93|92|94|not recorded|
|Now|95|96|96.5|96.5|98|95|96|99|95|99|pending|

## What still stands between this version and a verdict

1. The final complete check of `dd54dc81`. Three changes came after the last one that passed: `2bbd977f`, `a6832dfc` and `dd54dc81`.
2. The weighted total is below 97. Most of what is missing needs the owner or a larger change.
3. The Chief's report, including her ruling on the severity of SC-077.

Details: `13-DEFECT-REGISTER.md`, `16-REGRESSION-REPORT.md`, `17-BEFORE-AFTER-SCORES.md` and `19-REMAINING-IMPROVEMENTS.md`. Nothing here is a result until it cites evidence.
