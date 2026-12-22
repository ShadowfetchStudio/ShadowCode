# Regression report · ShadowCode for Mac

Written on 22 December 2026. It covers the corrections from tag `board1-before-fixes` to `adff15ec` on `review/sc-ui`.

**These are the engineers' own runs. No reviewer has repeated them.** The records officer ran nothing and read the totals from the run logs. "Engine" means ShadowCodeKitTests and "app" means ShadowCodeAppTests. Totals include opt-in tests that were skipped: 36 in the complete run at `314ca9bf`, and 33 in the baseline.

## Complete runs

| Code | Engine tests | App tests | Result | Log |
|---|---|---|---|---|
| Baseline `92eb5ffc` | 483 | 89 | 1 engine issue, a test fault (SC-060) | `code-tests` |
| Documents and build, `f89cb632` | 515 | 99 | Passed | `fix-sc-docs-34019` |
| Setup, before `fcc31148` | 511 | not in this run | Passed | `fix-sc-setup-43637` |
| Setup, final code | not in this run | 113 | Passed | `fix-sc-setup-51573` |
| Storage and adapters, `0f8ddca7` | 551 | 89 | Passed | `fix-sc-data-59136` |
| Coordinator, `bd28687d` | 572 | 89 | Passed | `fix-sc-core-76123` |
| First merge on `review/board-1`, 11:57 | none | none | **The test build failed.** Corrected in `55355d32` | `fix-code-int-80623` |
| Coordinator, `f0f8ed1a` | 575 | 89 | Passed | `fix-sc-core-87297` |
| All branches merged, `b66504af` | 581 | 159 | Passed | `fix-sc-ui-7915` |
| Interface, about `a8187f53` | 581 | 166 | 1 app issue: the picture suite refused the plain runner, as SC-045 intends | `fix-sc-ui-5376` |
| Interface, `a8187f53` | 581 | 166 | Passed | `fix-sc-ui-17816` |
| Interface, `f765bb91` | 581 | 168 | **1 engine failure**, Approve against Stop (SC-079) | `fix-sc-ui-27604` |
| SC-079 before its commit | 586 | 168 | **Failed:** 4 engine and 12 app issues. The new check refused cards with no running task | `fix-sc-core-72816` |
| SC-079, `314ca9bf` | 586 | 168 | Passed | `fix-sc-core-98587` |
| Interface with SC-080, `adff15ec` | 600 | 174 | Passed | `fix-sc-ui-4709` |

`review/board-1` at `650db6ca` has the same content as `b66504af`. No complete run on `review/board-1` itself is recorded after the failed build.

## Intermittent failures

| Test or fault | Seen | Outcome |
|---|---|---|
| `approveAndStopAtTheSameMomentNeverWritesAfterStop` | Once in a complete run at `f765bb91`. Under load, 75 of 83 runs were flagged | A test fault, and a real gap beside it. Both were corrected in `314ca9bf`. After that, 300 runs under load had no failure |
| A room with one request opens blank (SC-077) | Now and then at 760 by 560 | Corrected in `ac332c9f`. 36 combinations drew |
| `oneMoreWordInALongReplyIsCheap` (SC-050) | No failure recorded | It measures time, so a very busy Mac may make it fail |

The interface engineer also cites a failure of the first test on `review/sc-core`, in `fix-sc-core-37976`. That log ends four minutes before the SC-002 correction was committed, and five other tests of that correction fail in it. It looks like the planned run on the old code, so it should not be counted as a second intermittent failure.

`15-CORRECTION-LOG.md` has the full account, and a list of faults that the corrections caused and then removed.

## Existing tests that were changed

| Test file | Change | Reason |
|---|---|---|
| AgentDirectoryTests | `recommendedModelFitsTheBudget` was replaced by `recommendedModelFitsTheMac` | The old test required a model to be offered even when it does not fit. That was the defect (SC-009) |
| GrokBotTests | Two checks required the room title. They now require that it is absent | SC-067 |
| OpenInterpreterTests | Compares the 300 characters that are logged, with a short and a long folder | SC-060 |
| SnapshotTests | Runs only in a runner stamped like the app. Eleven more screens | SC-045, SC-061 |
| HistoryTests, CrucibleR2AppTests, SessionPermissionTests | One line each, to match a changed function | SC-069, SC-041, SC-079 |
| CrucibleR21Tests | One check added | SC-080 |
| OnboardingTests | The stand-in agent was extended | Setup and agent corrections |

`approveAndStopAtTheSameMomentNeverWritesAfterStop` was new in SC-002. SC-079 changed its check from "any earlier Stop" to "a Stop in the same turn".

## Where the evidence is weaker

- **No failing result on the old code is recorded:** SC-031, SC-045, SC-046, SC-049, SC-051, SC-052, SC-061, SC-062, SC-064, SC-065, SC-074.
- **Only part was shown failing, or it was shown another way:** SC-010, SC-017, SC-018, SC-020, SC-027, SC-028, SC-030, SC-032, SC-037, SC-040, SC-066, SC-075, SC-077, SC-079, SC-080.
- **Parts with no test:** SC-065; the unreadable waiting task and the sidebar's deletion check in SC-075.

## Behavior that changed on purpose

A reviewer should check that these do not surprise people.

- Deny is Command-D, not Command-Delete. Command-Z no longer undoes a conflict decision.
- After an answer or a change in the list of requests, clicks on approval buttons wait 750 ms, or longer if the Mac's double-click time is longer.
- A key on a request that is out of view shows it first. A second press answers.
- OpenClaw can no longer read outside the project, which includes its own skill files.
- Grok Bot refuses a message over 20,000 characters.
- A retry asks again for commands, and for edits it can't confirm.
- Approving an edit whose file has changed asks first (SC-080, being corrected).
- Release builds always start clean and take several minutes longer.

## Not tested

- The older Swift 6 compiler on GitHub's macos-15 runner, and the new CI job.
- Real agents, real VoiceOver, an installed app, a real sleep and a real model download.
- The packaged room probe for SC-048.
- The packaged test app was built, checked and started at `0a37a6c8` only, before the damage screen and before the branches were merged.
