# Session continuity · ShadowCode

- Branch `review/board-1`, from 92eb5ffc. It is a git worktree on the internal disk. If that folder is gone, the branch still holds every commit: `git worktree prune`, then `git worktree add <path> review/board-1`.
- The owner authorized review, corrections, tests and documentation. Not authorized: publishing, deployment, Apple submission or installation.
- Tests need an isolated HOME and data folders. Studio also needs `STUDIO_PYTHON` set to a Python environment that has the engine requirements. One build or test at a time, because media tests are timing-sensitive.
- The workspace drive is nearly full. Put build products on the internal disk.
- Eleven reviewers work independently and do not edit the product. The coordinator merges findings into `13-DEFECT-REGISTER.md`, and no one verifies their own correction.

## Status

Phase 2 started 22 December 2026.

**Owner's scope change:** checks that cannot be run here are removed from scoring and from the release gate. The list is in `01-PROJECT-OVERVIEW.md`. Everything else keeps the original standard.
