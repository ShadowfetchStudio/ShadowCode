# ShadowCode · Review Board dashboard

| | |
|---|---|
| Phase | GitHub found a crash on macOS 15, SC-117. It is corrected in the code. The app tests have not yet passed on macOS 15: their simulated clicks did not work there. That is corrected in the tests and awaits a new run |
| Baseline | 92eb5ffc |
| Version under review | `dada19b4`. After it only the CI jobs (`c27ac60d`), the release notes (`6f918b0b`) and the records changed |
| **Verdict** | **CONDITIONALLY APPROVED** for `dada19b4`, for the owner's own use on the owner's own Mac with macOS 27 only. Not approved for macOS 15, for release or for anyone else. See `20-FINAL-RELEASE-DECISION.md` |
| Weighted score | 96.675 for `52cb8547`. Not yet scored for `dada19b4`. Round 1 was 74.95 and Round 2 was 93.275 |
| Weighted score reaches 97 | **No.** It was 0.325 points short for `52cb8547` |
| Chief's score | 95.5 (96.0 for `52cb8547`). It does not reach 97 |
| Every weighted reviewer at 95 or more | Yes, for `52cb8547`. The lowest are CTO, Performance and Product, at 95. Most must score again |
| Open P0 / P1 / P2 | 0 / **1** / 0. SC-117 is corrected in the code but not yet confirmed on macOS 15 |
| Open P3 / P4 | 2 (SC-099, which waits for the owner, and SRE-C10) / 10 with a number. Others without a number are in file 19, ten of them P3. The Chief lets all twelve P3s stay |
| Findings | 164 (141 verified, 9 by trace, 13 open, 1 withdrawn) |
| Complete check of `dada19b4` | Every step passed on this Mac, with macOS 27.3: 1,176 tests listed (684 engine, 245 app, 247 app in the shipped control style), 1,140 ran and passed, 36 were skipped, none failed. File 16 names the skipped kinds |
| Earlier versions | `52cb8547` and `46a5b9c9` have SC-117 and must not be used on macOS 15. `dcbed274` also has SEC-C24 and should not be used at all. Their approvals no longer apply |
| GitHub | Pull request 2 tested the reviewed version for the first time and found SC-117, a crash on macOS 15.8.3. At `c27ac60d` the engine tests passed and the assembled app started there with an empty library. ui and flatpak passed too. Both app-test jobs gave no result, because of a fault in the tests' simulated clicks. File 16 has the details |
| Released versions | 3.0.0 and 3.0.1 contain SC-117, and their pages say "macOS 15 or later". Whether to warn people there is the owner's decision |

## Scores

| | CTO | Principal | CISO | QA | UX | Performance | Reliability | Accessibility | Product | Support | Chief (separate) |
|---|---|---|---|---|---|---|---|---|---|---|---|
|Round 1|77|72|76|77|74|81|80|66|66|68|71|
|Round 2|95|94|89|96.5|98|87|94|93|92|94|none given|
|At `52cb8547`|95|96|96.5|98|99|95|95.5|99|95|99|96.0|
|At `dada19b4`|not yet|not yet|not yet|not yet|not yet|not yet|not yet|not yet|not yet|not yet|95.5|

## The gate, as the Chief decided it

| Condition | State | Result |
|---|---|---|
| Every reviewer at least 95 | The lowest are 95, for `52cb8547` | Met for `52cb8547`. Not yet scored for `dada19b4` |
| Weighted score at least 97 | 96.675 for `52cb8547`; not yet scored for `dada19b4` | **Not met** |
| Chief at least 97 | 95.5 | **Not met** |
| No open P0, P1 or confirmed P2 | SC-117, a P1, is open | **Not met** |
| All builds and tests pass | Every step of the local check passed. On GitHub the engine tests and assemble-and-start passed; app tests, ui and flatpak unfinished | Met on this Mac. GitHub: **not complete** |
| Corrections verified by someone else | With the limit stated in file 13. Some late corrections were checked by reading only. SC-117 is not yet confirmed on macOS 15 | Met with a gap |
| Remaining P3s documented and justified | Twelve, all ruled on | Met |

## The last round

It was meant to be the last, and it found five P2s on approval cards. Four were in the product before this review. The fifth was a regression from our own correction `fbc0b89f`, which brought two smaller regressions too. The reviewers caught them, and all five P2s are corrected and verified.

A sixth came to light after the Chief had decided on `dcbed274`: SEC-C24. For some requests an approval card showed only a title, and goose could have sent data that the person didn't see. It is older than this review. `52cb8547` corrects it, and the CISO verified that. The Chief closed it.

Then GitHub's first run of the reviewed version found **SC-117, a P1**. An agent's picture and a directory logo contained each other, and macOS 15.8.3 followed that loop until the program crashed. It is older than this review, and every round missed it. `dada19b4` corrects it. The Principal Engineer verified the correction on macOS 27.

## Conditions for the owner's own use

File 20 has the exact words. In short:

1. Keep a copy of the installed app, its library and its settings before replacing it.
2. Use it on projects that have a backup or version control.
3. Deny any card that does not make clear what would change, run or be sent, or that says ShadowCode can't read or show something.
4. Get one reply each from goose and Open Interpreter before relying on them.
5. Don't run the two tests of SC-099 with a real key set.
6. If a card ever shows something other than what happened, stop using the app and report it. The approval is then suspended.
7. Use it only on macOS 27.
8. This approval is suspended if GitHub's app tests find a product fault that also affects macOS 27.
9. It replaces the approvals of `52cb8547` and `46a5b9c9`, which must not be used on macOS 15.

## What would lift the limit

For APPROVED FOR RELEASE the Chief requires, in addition:

1. SC-117 is closed. Both app-test jobs must pass on macOS 15 with the product code of `dada19b4`, and their logs must show that `avatarsAndLogosDoNotContainEachOther` ran and passed there. The jobs for the Mac app must also pass on the exact commit that is released.
2. The weighted score reaches 97, after new scores. File 17 lists who must score again.
3. The Chief's score reaches 97. If both app-test jobs pass and SC-117 closes, she says it becomes exactly 97.0, with no margin.
4. The real goose and Open Interpreter have each given one reply with the new web settings, and README's table of live runs is renewed or says that it describes 3.0.1.
5. The two P3s that she marked first and second in file 20 are corrected, or listed as known issues in the guide.
6. The final package has the real signature and Apple's approval, and its first start is checked.
7. The records carry her rulings.
8. She confirms the verdict again.

If the product code changes, the full local check must also pass again. Publishing, merging and installing each need the owner's own go-ahead.

Details: `13-DEFECT-REGISTER.md`, `16-REGRESSION-REPORT.md`, `17-BEFORE-AFTER-SCORES.md` and `19-REMAINING-IMPROVEMENTS.md`. Nothing here is a result until it cites evidence.
