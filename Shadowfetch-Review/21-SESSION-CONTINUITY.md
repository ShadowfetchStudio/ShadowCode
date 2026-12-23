# Session continuity · ShadowCode

- Branch `review/board-1`, from 92eb5ffc. It is a git worktree on the internal disk. If that folder is gone, the branch still holds every commit: `git worktree prune`, then `git worktree add <path> review/board-1`.
- The owner authorized review, corrections, tests and documentation. Not authorized: publishing, deployment, Apple submission or installation.
- Tests need an isolated HOME and data folders. Studio also needs `STUDIO_PYTHON` set to a Python environment that has the engine requirements. One build or test at a time, because media tests are timing-sensitive.
- The workspace drive is nearly full. Put build products on the internal disk.
- Eleven reviewers work independently and do not edit the product. Findings are merged into `13-DEFECT-REGISTER.md`, and no one verifies their own correction.

## Status on 23 December 2026

- Phase 2 started on 22 December 2026. Round 1, the corrections, Round 2 and the later checks are done. The version under review is `52cb8547`. After it only the release notes, the guide and the records changed.
- `final9`, the complete check of `52cb8547`, passed every step: 1,174 tests listed, 36 skipped, none failed. The guide's own 10 tests passed again on the texts of `c7cdc2a2`.
- `c7cdc2a2` is on GitHub on `review/board-1`. The jobs there run only for a pull request or a push to `main`, so there is no result from GitHub. `dcbed274` has SEC-C24 and should not be used.
- The checks `final3` to `final7` were stopped because the code changed. They are not results. Product has closed CPO-C12 to CPO-C14, and CPO-C15 is corrected.
- **The Chief's verdict on `52cb8547`: CONDITIONALLY APPROVED, for the owner's own use on the owner's own Mac only.** The release gate is not met: the weighted total is 96.675 and her score is 96.0, and both must reach 97. Every weighted reviewer is at 95 or more. No P0, P1 or P2 is open.
- Her rulings and conditions are in `20-FINAL-RELEASE-DECISION.md`, and `00-MASTER-DASHBOARD.md` has them in short. If the product code changes, the complete check starts again.
- **Next steps toward a release.** The owner allows a pull request or a push to `main`, and both GitHub jobs pass. The CTO, Principal Engineer, CISO and QA score again. goose and Open Interpreter each give one reply. README's table of live runs is renewed. The two P3s marked in file 19 are corrected or listed in the guide. The signed package is checked. The Chief decides again.
- Whenever an agent's fixed version changes, someone must check again whether it can use one of the six P3s from the CISO's check of SEC-C24.
- App tests must also run in the control style customers get: `macos/scripts/shipped-style-tests.sh`. The ordinary runner hides contrast and VoiceOver faults.
- Do not run the Rust tests in `data_care.rs` with `OPENAI_API_KEY` set. They would print it (SC-099).
- Owner's decisions are listed in `19-REMAINING-IMPROVEMENTS.md`. The owner allowed changes in five Rust test files (SC-095), and nothing else in the 2.x code.

**Owner's scope change:** checks that cannot be run here are removed from scoring and from the release gate. The list is in `01-PROJECT-OVERVIEW.md`. Everything else keeps the original standard.
