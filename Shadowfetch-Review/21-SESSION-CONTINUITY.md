# Session continuity · ShadowCode

- Branch `review/board-1`, from 92eb5ffc. It is a git worktree on the internal disk. If that folder is gone, the branch still holds every commit: `git worktree prune`, then `git worktree add <path> review/board-1`.
- The owner authorized review, corrections, tests and documentation. Not authorized: publishing, deployment, Apple submission or installation.
- Tests need an isolated HOME and data folders. Studio also needs `STUDIO_PYTHON` set to a Python environment that has the engine requirements. One build or test at a time, because media tests are timing-sensitive.
- The workspace drive is nearly full. Put build products on the internal disk.
- Eleven reviewers work independently and do not edit the product. Findings are merged into `13-DEFECT-REGISTER.md`, and no one verifies their own correction.

## Status on 23 December 2026

- Phase 2 started on 22 December 2026. Round 1, the corrections, Round 2 and the later checks are done. The version under review is `dada19b4`. After it only the CI jobs (`c27ac60d`), the release notes (`6f918b0b`) and the records changed.
- **SC-117, a P1, is open.** ShadowCode crashed on macOS 15.8.3 on GitHub's runner. `dada19b4` corrects it. 3.0.0 and 3.0.1 have it too. File 20 says when it may be closed.
- `final10`, the complete local check of `dada19b4`, passed every step on macOS 27.3: 1,176 tests listed, 36 skipped, none failed.
- Pull request 2 on GitHub runs the checks. At `c27ac60d` everything passed except the two app-test jobs, which gave no result: simulated clicks did not work on macOS 15, one test never ended, and the run was cancelled. The click is corrected in the tests. File 16 has every run and the evidence.
- `dcbed274` has SEC-C24 and should not be used. `52cb8547` and `46a5b9c9` must not be used on macOS 15.
- The checks `final3` to `final7` were stopped because the code changed. They are not results. Product has closed CPO-C12 to CPO-C14, and CPO-C15 is corrected.
- **The Chief's verdict on `dada19b4`: CONDITIONALLY APPROVED, for the owner's own use on the owner's own Mac with macOS 27 only.** The release gate is not met. SC-117 is open. Her score is 95.5. The weighted total of 96.675 is for `52cb8547` only. Both must reach 97. No P0 or P2 is open.
- Her rulings and conditions are in `20-FINAL-RELEASE-DECISION.md`, and `00-MASTER-DASHBOARD.md` has them in short. If the product code changes, the complete check starts again.
- **Next steps, in this order.**
  1. Wait for the jobs on `a8df5cf1` or later. Read the "Test run with" lines of both app-test jobs: the Principal Engineer expects about 245 and 247 tests. Check that `avatarsAndLogosDoNotContainEachOther` ran and passed.
  2. Record the real result in files 00, 13, 14, 16 and 20 and bring it to the Chief. Only she closes SC-117. If a job fails because of the product, she rules again.
  3. The release note in `6f918b0b` says that ShadowCode no longer crashes on macOS 15. The Chief allows that only once both jobs pass.
  4. The Principal Engineer, CTO, QA, CISO, Product and Support score again, and the others confirm. File 17 has the list.
  5. The owner decides about a warning on the pages of 3.0.0 and 3.0.1 and in the README.
- **Before a release, also:** goose and Open Interpreter each give one reply. README's table of live runs is renewed or says that it describes 3.0.1. The two P3s marked in file 19 are corrected or listed in the guide. The signed package is checked. The Chief decides again.
- Whenever an agent's fixed version changes, someone must check again whether it can use one of the six P3s from the CISO's check of SEC-C24.
- App tests must also run in the control style customers get: `macos/scripts/shipped-style-tests.sh`. The ordinary runner hides contrast and VoiceOver faults.
- Do not run the Rust tests in `data_care.rs` with `OPENAI_API_KEY` set. They would print it (SC-099).
- Owner's decisions are listed in `19-REMAINING-IMPROVEMENTS.md`. The owner allowed changes in five Rust test files (SC-095), and nothing else in the 2.x code.

**Owner's scope change:** checks that cannot be run here are removed from scoring and from the release gate. The list is in `01-PROJECT-OVERVIEW.md`. Everything else keeps the original standard.
