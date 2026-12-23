# Session continuity · ShadowCode

- Branch `review/board-1`, from 92eb5ffc. It is a git worktree on the internal disk. If that folder is gone, the branch still holds every commit: `git worktree prune`, then `git worktree add <path> review/board-1`.
- The owner authorized review, corrections, tests and documentation. Not authorized: publishing, deployment, Apple submission or installation.
- Tests need an isolated HOME and data folders. Studio also needs `STUDIO_PYTHON` set to a Python environment that has the engine requirements. One build or test at a time, because media tests are timing-sensitive.
- The workspace drive is nearly full. Put build products on the internal disk.
- Eleven reviewers work independently and do not edit the product. Findings are merged into `13-DEFECT-REGISTER.md`, and no one verifies their own correction.

## Status on 23 December 2026

- Phase 2 started on 22 December 2026. Round 1, the corrections, Round 2 and the later checks are done. The version under review is `dd54dc81`.
- The final complete check of `dd54dc81` was running when this was written. `49554e3e` is the last version that passed one.
- **Still to do:** record the result of that check in files 00, 16 and 17, then the Chief's report and `20`. The verdict is pending.
- The weighted total is 96.4, below the 97 that the board requires. No P0, P1 or P2 is open.
- Reports 02 and 04 do not yet hold their reviewers' last sections (scores 95 and 96.5).
- `a6832dfc` changed the README, SECURITY.md, the Mac guide and the release notes. No reviewer's record covers it yet.
- App tests must also run in the control style customers get: `macos/scripts/shipped-style-tests.sh`. The ordinary runner hides contrast and VoiceOver faults.
- Do not run the Rust tests in `data_care.rs` with `OPENAI_API_KEY` set. They would print it (SC-099).
- Owner's decisions are listed in `19-REMAINING-IMPROVEMENTS.md`. The owner allowed changes in five Rust test files (SC-095), and nothing else in the 2.x code.

**Owner's scope change:** checks that cannot be run here are removed from scoring and from the release gate. The list is in `01-PROJECT-OVERVIEW.md`. Everything else keeps the original standard.
