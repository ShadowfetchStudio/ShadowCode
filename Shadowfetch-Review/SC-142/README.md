# SC-142 recovery trial · 24 December 2026

**Open.** These are baseline observations from the instrumented 3.0.2 app with synthetic data. The 3.0.1 “Move Damaged Database Aside” action and subsequent recovery have yet to be tested. This checkpoint provides no customer recovery procedure.

| Exit | Main file bytes | WAL bytes | Messages with WAL | Tasks with WAL |
| --- | ---: | ---: | ---: | ---: |
| Normal quit | 4,096 | 2,682,152 | 73 | 31 |
| Forced termination | 4,096 | 2,607,992 | 73 | 31 |

In both trials the main file alone passed SQLite integrity checks but had no application tables and reported user_version 0. The complete file set passed integrity checks with user_version 8 and 24 application tables. An integrity check alone would miss the loss.

## Comparison tool

From a disposable test directory containing evidence/LABEL/copy/shadowcode.sqlite and its matching -wal and -shm files, run `python3 /path/to/compare.py BEFORE AFTER` with the two labels. Use only trusted synthetic inputs. The tool opens temporary copies under build/tmp. Row values are hidden by default. Keep any --details output private.

Each baseline matched itself. Comparing the two independent runs detected differences in 11 of 24 tables, as expected for distinct runs. This checks the comparator only. It does not establish recovery. The tool compares rows and column names, and assumes stable row order for tables without primary keys.

Next, verify launch isolation for 3.0.1 before trying its button on disposable duplicates. Compare each recovered library against its own untouched baseline. Check the visible room and messages in 3.0.2 before drafting instructions.
