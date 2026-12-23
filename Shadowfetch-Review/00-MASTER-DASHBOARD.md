# ShadowCode · Review Board dashboard

| | |
|---|---|
| Phase | Finished. The complete check passed and the Chief has decided. What is left needs the owner |
| Baseline | 92eb5ffc |
| Version under review | 52cb8547. After it only the release notes, the guide and the records changed, up to c7cdc2a2 |
| **Verdict** | **CONDITIONALLY APPROVED**, for the owner's own use on the owner's own Mac only. **Not approved for release or for anyone else.** See `20-FINAL-RELEASE-DECISION.md` |
| Weighted score | Round 1 74.95 · Round 2 93.275 · now **96.675** |
| Weighted score reaches 97 | **No**, 0.325 points short |
| Chief's score reaches 97 | **No**, 96.0, 1 point short |
| Every weighted reviewer at 95 or more | Yes. The lowest are CTO, Performance and Product, at 95 |
| Open P0 / P1 / P2 | **0 / 0 / 0** |
| Open P3 / P4 | 2 (SC-099, which waits for the owner, and SRE-C10) / 10 with a number. Others without a number are in file 19, ten of them P3. The Chief lets all twelve P3s stay |
| Findings | 163: 141 verified, 9 verified by trace, 12 open, 1 withdrawn |
| Complete check of 52cb8547 | Every step passed on this Mac: 1,174 tests listed (684 engine, 244 app, 246 app in the shipped control style), 1,138 ran and passed, 36 were skipped, none failed. File 16 names the skipped kinds |
| dcbed274 | An earlier version that still has SEC-C24. Its approval no longer applies, and it should not be used |
| GitHub | c7cdc2a2 is on `review/board-1`. The jobs do not run for that branch, so there is no result from GitHub |

## Scores

| | CTO | Principal | CISO | QA | UX | Performance | Reliability | Accessibility | Product | Support | Chief (separate) |
|---|---|---|---|---|---|---|---|---|---|---|---|
|Round 1|77|72|76|77|74|81|80|66|66|68|71|
|Round 2|95|94|89|96.5|98|87|94|93|92|94|none given|
|Now|95|96|96.5|98|99|95|95.5|99|95|99|96.0|

## The gate, as the Chief decided it

| Condition | State | Result |
|---|---|---|
| Every reviewer at least 95 | The lowest are 95 | Met |
| Weighted score at least 97 | 96.675 | **Not met** |
| Chief at least 97 | 96.0 | **Not met** |
| No open P0, P1 or confirmed P2 | None known | Met |
| All builds and tests pass | Every step of the local check passed. GitHub has not tested this version | Met on this Mac, **not run on GitHub** |
| Corrections verified by someone else | With the limit stated in file 13. Some late corrections were checked by reading only | Met with a gap |
| Remaining P3s documented and justified | Twelve, all ruled on | Met |

## The last round

It was meant to be the last, and it found five P2s on approval cards. Four were in the product before this review. The fifth was a regression from our own correction `fbc0b89f`, which brought two smaller regressions too. The reviewers caught them, and all five P2s are corrected and verified.

A sixth came to light after the Chief had decided on `dcbed274`: SEC-C24. For some requests an approval card showed only a title, and goose could have sent data that the person didn't see. It is older than this review. `52cb8547` corrects it, and the CISO verified that. The Chief closed it.

## Conditions for the owner's own use

File 20 has the exact words. In short:

1. Keep a copy of the installed app, its library and its settings before replacing it.
2. Use it on projects that have a backup or version control.
3. Deny any card that does not make clear what would change, run or be sent, or that says ShadowCode can't read or show something.
4. Get one reply each from goose and Open Interpreter before relying on them.
5. Don't run the two tests of SC-099 with a real key set.
6. If a card ever shows something other than what happened, stop using the app and report it. The approval is then suspended.

## What would lift the limit

For APPROVED FOR RELEASE the Chief requires, in addition:

1. Both GitHub jobs for the Mac app pass on the exact commit that is released. The owner must first allow a pull request or a push to main.
2. The weighted score reaches 97, after new scores from the CTO, Principal Engineer, CISO and QA.
3. The Chief's score reaches 97. The GitHub run returns 1 point, which gives exactly 97.0.
4. The real goose and Open Interpreter have each given one reply with the new web settings, and README's table of live runs is renewed or says that it describes 3.0.1.
5. The two P3s that she marked first and second in file 20 are corrected, or listed as known issues in the guide.
6. The final package has the real signature and Apple's approval, and its first start is checked.
7. The records carry her rulings.
8. She confirms the verdict again.

If the product code changes, the full local check must also pass again. Publishing, merging, opening a pull request and installing each need the owner's own go-ahead.

Details: `13-DEFECT-REGISTER.md`, `16-REGRESSION-REPORT.md`, `17-BEFORE-AFTER-SCORES.md` and `19-REMAINING-IMPROVEMENTS.md`. Nothing here is a result until it cites evidence.
