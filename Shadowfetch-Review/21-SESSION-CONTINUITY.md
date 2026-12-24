# Session continuity · ShadowCode

- The review ran on branch `review/board-1`, from 92eb5ffc, and is merged. After that its worktree was removed. It was made again from GitHub's `main`, at `a4e51b78`, for the first start and SC-140 to SC-144. If the folder is gone again: `git worktree prune`, then `git worktree add --detach <path> main`, after a fetch.
- The owner authorized review, corrections, tests and documentation. On 23 December the owner also authorized the warnings, the merge to `main` and the publication of 3.0.2. Not authorized: Apple submission or installation. Every further release needs a new go-ahead.
- Tests need an isolated HOME and data folders. Studio also needs `STUDIO_PYTHON` set to a Python environment that has the engine requirements. One build or test at a time, because media tests are timing-sensitive.
- The workspace drive is nearly full. Put build products on the internal disk.
- Eleven reviewers work independently and do not edit the product. Findings are merged into `13-DEFECT-REGISTER.md`, and no one verifies their own correction.

## Status on 24 December 2026

- Phase 2 started on 22 December 2026. Round 1, the corrections, Round 2 and the later checks are done. The reviewed version is `7ad464d2`.
- **3.0.2, build 1214, is published and is the current version.** The owner decided on 23 December to publish it. The board's conditions for a release were not all met. Not met when it was published: 1 (the scores), 3 (SC-138), 4 (one reply each from the real goose and Open Interpreter), 6 (Apple's approval, and the first start of the final package) and 8 (the Chief's confirmation). It comes from `fc80c2c8`, tag `v3.0.2`, and `main` then got only these records and the texts for SC-140. It was at `9e597594` on 24 December. In the app only the version number changed since `7ad464d2`. It is not notarized, was started once after the publication, with an empty library, and is not installed on the owner's Mac.
- `final29`, the complete local check of `7ad464d2`, passed every step on macOS 27.3: 1,214 tests listed, 36 skipped, none failed. `final30` on `9568e8fb` and `final31` on `fc80c2c8` passed too. They do not stand for macOS 15. `final24` and `final28` were not complete (SC-138).
- **GitHub's run 51479829152 on `7ad464d2`: all 10 jobs passed in both attempts.** At `bb0e7d7a` all 10 jobs passed (run 51489256435). At `9568e8fb` one job failed (SC-139), and at `fc80c2c8` all 10 passed, once. File 16 has every run.
- **SC-117, a P1, is closed in the source by the Chief.** Its test passed on macOS 15.8.3, last at `7ad464d2`. 3.0.0 and 3.0.1 have the fault. Their release pages warn people with macOS 15 and point to 3.0.2, which corrects it.
- SC-118 to SC-144 are new. SC-139, a failed test, is P4 and corrected. SC-140 to SC-144 are about going back to an older version: SC-140 and SC-141 are P3 and closed, SC-143 and SC-144 are P4 and closed, SC-142 is P4 and closed by owner direction after [two recovery trials](SC-142/README.md) in `d83944eb`. Five are P2 and corrected. A part of SC-130 is open, and so is SC-138. File 13 has the states.
- `5deeb98b` was never sent to GitHub, and its complete check was stopped, because `3c30d5f8` replaced it. The scores for it were provisional.
- `dcbed274` has SEC-C24 and should not be used. `52cb8547` and `46a5b9c9` must not be used on macOS 15.
- The checks `final3` to `final7` were stopped because the code changed. They are not results. Product has closed CPO-C12 to CPO-C14, and CPO-C15 is corrected.
- **The Chief's verdict:** **3.0.2 as published is NOT APPROVED FOR RELEASE. It was published by the owner's decision.** She gave it 96.0 points at publication and 96.25 after the check of its first start, and does not ask for a withdrawal. The Chief's conditional approval for the owner's own use, on the owner's own Mac with macOS 27 only, continues. Since the check of its first start it covers the published 3.0.2 too, with a new condition 10. Her decision on `7ad464d2`, with 96.5 points, is the basis. Do not write that the board approved 3.0.2.
- The weighted total for `7ad464d2` is 96.525. All ten reviewers approve. The CTO and Reliability are at 94.5.
- Her rulings and conditions are in `20-FINAL-RELEASE-DECISION.md`, and `00-MASTER-DASHBOARD.md` has them in short. If the product code changes, the complete check starts again.
- **Next steps, in this order.**
  1. What she requires at once: the rest of the first start: a library with a room that has an agent, and a second start with it, after a copy of the library and settings; the licence questions; and watching the reports. File 00 has the list, and the one for 3.0.3.
  2. After any change to the scrolling code (`PagePlace.swift`), both macOS 15 app-test jobs must pass twice in really separate runs, and check in the start times that each job really ran again.
  3. If a test program ends early again, read the record of who ended it (SC-138).
  4. A reviewer other than the Chief reads the failed log of SC-139.
  5. If ShadowCode itself ever closes by itself, stop using it and report it. The approval is then suspended.
- **Still open after the publication:** one reply each from goose and Open Interpreter, Apple's approval, the rest of the published app's first start, SC-138, the scores and the licence texts. The guide lists the three P3s marked in file 19.
- **For the next version:** check the links on the page of 3.0.2 before `main` describes it (file 20, requirement 7).
- Whenever an agent's fixed version changes, someone must check again whether it can use one of the six P3s from the CISO's check of SEC-C24.
- App tests must also run in the control style customers get: `macos/scripts/shipped-style-tests.sh`. The ordinary runner hides contrast and VoiceOver faults.
- Do not run the Rust tests in `data_care.rs` with `OPENAI_API_KEY` set. They would print it (SC-099).
- Owner's decisions are listed in `19-REMAINING-IMPROVEMENTS.md`. The owner allowed changes in five Rust test files (SC-095), and nothing else in the 2.x code.

**Owner's scope change:** checks that cannot be run here are removed from scoring and from the release gate. The list is in `01-PROJECT-OVERVIEW.md`. Everything else keeps the original standard.
