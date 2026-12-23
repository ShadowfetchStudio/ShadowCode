# Session continuity · ShadowCode

- Branch `review/board-1`, from 92eb5ffc. It is a git worktree on the internal disk. If that folder is gone, the branch still holds every commit: `git worktree prune`, then `git worktree add <path> review/board-1`.
- The owner authorized review, corrections, tests and documentation. Not authorized: publishing, deployment, Apple submission or installation.
- Tests need an isolated HOME and data folders. Studio also needs `STUDIO_PYTHON` set to a Python environment that has the engine requirements. One build or test at a time, because media tests are timing-sensitive.
- The workspace drive is nearly full. Put build products on the internal disk.
- Eleven reviewers work independently and do not edit the product. Findings are merged into `13-DEFECT-REGISTER.md`, and no one verifies their own correction.

## Status on 23 December 2026

- Phase 2 started on 22 December 2026. Round 1, the corrections, Round 2 and the later checks are done. The version under review is `52cb8547`.
- `final9`, the complete check of `52cb8547`, is running. Its result belongs in the last row of "Complete runs" in file 16. Then update files 00, 14 and 17.
- Every step of `final8` passed on `dcbed274`. That version is on GitHub on `review/board-1` and still has SEC-C24. The jobs there run only for a pull request or a push to `main`, so there is no result from GitHub.
- The checks `final3` to `final7` were stopped because the code changed. They are not results. The Chief's score, verdict and rulings in files 12 and 20 are for `dcbed274`. She decides again on `52cb8547`. Product still has to read CPO-C12 and CPO-C13.
- The weighted total is 96.675 and the Chief's last score is 95.0. The board requires 97 for both, so both fail. Every weighted reviewer is at 95 or more. No P0, P1 or P2 is open.
- Her verdict and conditions are in `20-FINAL-RELEASE-DECISION.md`. If the product code changes, the complete check starts again.
- App tests must also run in the control style customers get: `macos/scripts/shipped-style-tests.sh`. The ordinary runner hides contrast and VoiceOver faults.
- Do not run the Rust tests in `data_care.rs` with `OPENAI_API_KEY` set. They would print it (SC-099).
- Owner's decisions are listed in `19-REMAINING-IMPROVEMENTS.md`. The owner allowed changes in five Rust test files (SC-095), and nothing else in the 2.x code.

**Owner's scope change:** checks that cannot be run here are removed from scoring and from the release gate. The list is in `01-PROJECT-OVERVIEW.md`. Everything else keeps the original standard.
