# SC-142 recovery trial · 24 December 2026

**Recovery tested locally.** Both cases passed on disposable libraries. The [recovery steps](../../docs/USER_GUIDE.md#recover-a-library-moved-aside-by-301) apply to the newer-format warning only. The review decision and published guidance have not changed.

## Recovery results

The source was an instrumented 3.0.2 build. Both original snapshot sets passed SHA-256 verification after testing. The 3.0.1 test build and plain 3.0.2 test bundle ran under a test identifier with private home and data paths, sandbox write restrictions and outbound networking denied.

In both runs 3.0.1 reported schema 8. Before confirmation the WAL was already empty and the main files were 311,296 and 299,008 bytes respectively. Choosing **Move Damaged Database Aside…** and **Move Aside & Keep Backup** renamed all three files with a shared dated stem. We quit, preserved the folder and copied the matching set back under its original names. For the forced termination case we first reopened 3.0.1, verified an empty start, quit and set the new three files aside separately.

Both sets passed integrity checks and matched every row in all 24 tables before opening in 3.0.2. Both windows showed Review, one agent, 30 open tasks and the message “Waiting 18”. Both exited normally.

- Normal quit baseline retained identical rows after reopening.
- Forced termination triggered an interruption warning. Six tables changed during startup. A separate direct 3.0.2 launch from the untouched forced termination baseline reproduced the warning and all changes except timestamps in activity, approvals, task_transitions and tasks. All 73 messages and 31 tasks matched that control.

No test covered actual corruption, partial moves, multiple backup sets or merging new work. No production library was used.

## Original baselines

| Exit | Main file bytes | WAL bytes | Messages with WAL | Tasks with WAL |
| --- | ---: | ---: | ---: | ---: |
| Normal quit | 4,096 | 2,682,152 | 73 | 31 |
| Forced termination | 4,096 | 2,607,992 | 73 | 31 |

In both trials the main file alone passed SQLite integrity checks but had no application tables and reported user_version 0. The complete file set passed integrity checks with user_version 8 and 24 application tables. An integrity check alone would miss the loss.

## Comparison tool

From a disposable test directory containing evidence/LABEL/copy/shadowcode.sqlite and its matching -wal and -shm files, run `python3 /path/to/compare.py BEFORE AFTER` with the two labels. Use only trusted synthetic inputs. The tool opens temporary copies under build/tmp. Row values are hidden by default. Keep any --details output private.

Each baseline matched itself. Comparing the two independent runs detected differences in 11 of 24 tables, as expected for distinct runs. This checks the comparator only. It does not establish recovery. The tool compares rows and column names, and assumes stable row order for tables without primary keys.
