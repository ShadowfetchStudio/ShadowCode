# Regression report · ShadowCode for Mac

Updated on 23 December 2026. It covers the corrections from tag `board1-before-fixes` to `dada19b4`, and the later changes to the CI jobs and release notes.

**Every step of the complete check passed on the product version, `dada19b4`,** on this Mac with macOS 27.3 on 23 December 2026. It is called `final10`. It lists 1,176 tests: 1,140 ran and passed, 36 were skipped, and none failed. After it only the CI jobs, the release notes and the records changed.

**GitHub found a crash on macOS 15 that no check here could show: SC-117, a P1.** It is older than this review and not a regression. It is corrected in the code and awaits confirmation on macOS 15. The runs are in "Runs on GitHub" below.

**The Chief's ruling on this row of the gate:** met on this Mac; on GitHub not complete. If the product code changes, the full local check must also pass again. Her verdict, CONDITIONALLY APPROVED for the owner's own use on macOS 27 only, is in `20-FINAL-RELEASE-DECISION.md`.

**The last round was not the last.** The first of the new corrections, `fbc0b89f`, brought three regressions: one P2, one P3 and one P4. `2690ef3f`, which corrected them, brought two small ones. Reviewers caught all five. The same round also found four older P2s on approval cards. `13-DEFECT-REGISTER.md` lists them. A sixth P2, SEC-C24, came to light after `dcbed274`. It is older and not a regression.

**Our corrections caused regressions. All that were rated P2 or P3 are corrected and verified. CX-R4-1 and CX-R4-2 were checked by reading only. Five P4s remain.** The table is below.

The records officer ran nothing and read the totals from the run logs and records. "Engine" means ShadowCodeKitTests and "app" means ShadowCodeAppTests. Totals include opt-in tests that were skipped: 36 in the complete run at `314ca9bf`, and 33 in the baseline. In `final10`, 31 of the 684 engine tests were skipped, 2 of the 245 app tests, and 3 of the 247 in the shipped style. They are mainly tests with real agents, real downloads or the login Keychain, and long measurements. Two of the 31, the queue benchmark and the long export, ran as steps of their own and passed.

## Regressions that our corrections caused

Reviewers found these after the corrections were merged. Faults that engineers removed before anyone else saw them are in `15-CORRECTION-LOG.md`.

| Regression | Severity | Caused by | Corrected by | Status |
|---|---|---|---|---|
| **Unusual spaces.** Files such as screenshots counted as outside the project, and the card said so (PSE-R3-1) | P2 | SC-100, `7564dd7a` | `f1af426f` | Verified |
| **Unusual spaces, second fault.** One rare space mark let a read leave the project without a card (part of SC-022) | P2 | The correction above, `f1af426f` | `5a8b5a3c` | Verified |
| **Search speed.** Searching in other alphabets became about 130 times slower and held up saving (SC-105) | P3 | SC-059, `88fd4060` | `8b0178d3` | Verified |
| **Search results.** Whole words in Burmese, Kannada and Sinhala were missed (PERF-C9) | P3 | SC-105, `8b0178d3` | `e1c34487` | Verified |
| **Slow drive.** Opening a folder made every save wait for the slowest project drive (SRE-C8, CTO-C7) | P3 | CPO-C9, `75626722` | `10449dff` | Verified |
| **Link mix-up.** A link pointed elsewhere opened another folder's project and memories (CPO-C10) | P3 | CPO-C9, `75626722` | `68134c44` | Verified |
| Deleted rooms stayed in the new library copies, and the dialog did not say so (SC-102, SEC-C17) | P3 | SC-018 | `0f0cfebb` | Verified |
| Long code blocks were redrawn about 20% more slowly (part of SC-107) | P3 | SC-035 | `b2a26cc3` | Verified. Finished blocks keep the small extra cost |
| The inspector said commands are off when two agents can run them (SC-110) | P3 | SC-008 | `48804468` | Verified |
| Setup promised that a waiting agent connects, also after setup closed (SC-111) | P3 | The sentence came with SC-026. The fault is older | `13f2bb70` | Verified |
| Words lost contrast with Increase Contrast on (A11Y-R3-3) | P3 | SC-035's inks | `9999bd38` | Verified, with simulated settings |
| Locate was offered where it couldn't work (CX-R3-1) | P3 | SC-114, `58e3b4c0` | `7f7d0390` | Verified |
| The start check started a probe build (SC-088) | P3 | SC-062's new script | `9b11da42` | Verified |
| **"Replace all".** A card could show fewer changes than were requested (PSE-R4-2) | P2 | PSE-R4-1's first correction, `fbc0b89f` | `2690ef3f` | Verified |
| A request that named hundreds of files took seconds to check (PERF-C15) | P3 | `fbc0b89f` | `0e2ca9aa` | Verified |
| A preview of "replace all" became slower (PERF-C16) | P4 | `fbc0b89f` | `0e2ca9aa`, `2690ef3f` | Verified. It is now faster than before |
| An edit that named only where the file goes lost its warning (PSE-X2) | P3 | `2690ef3f` | `8a129e64` | Verified |
| A move of a file to its own name gave a needless warning (PSE-X3) | P4 | `2690ef3f` | `8a129e64` | Verified |
| A small request could load any amount of text for replaced files (part of PERF-C13, SRE-C9) | P3 | SEC-C18, `00c68ba3` | `fbc0b89f` | Verified. The same fault for deleted files is older |
| The release notes promised too much for nanobot (CX-R4-1) | P3 | UX-C9, `a0c2166a` | `fbc0b89f` | Verified by trace |
| An agent file that can't be run was reported as gone (CX-R4-2) | P3 | SC-039, `d8246619` | `fbc0b89f` | Verified by trace |
| Approval cards and long rooms wait for a running search (PERF-C10) | P4 | SC-105 | None | **Open** |
| An unfinished code block can lose its colour once (PERF-C11) | P4 | SC-107 | None | **Open** |
| A few Kannada and Sinhala words are still missed (PERF-C12) | P4 | SC-105 | None | **Open** |
| Reading the list of approvals takes 5 to 8 times as long (PERF-C14) | P4 | SC-071, `7b065800` | None | **Open** |
| The notice about a refusal gives no next step (CX-R4-4) | P4 | UX-C9 | None | **Open** |

UX-C9 is older and not a regression. PSE-R3-2 and PSE-R3-3 were gaps that SC-108 left open. No source calls them regressions.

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
| Isolation work, `ce0c3a22` | 615 | 192 | Passed | `fix-sc-core-7518` |
| **Round 2 version, `9ab34eae`** | 619 | 212, and 214 in the shipped style | Passed. The coordinator's complete check | Reports 05 to 11 cite it |
| Path, retry and memory corrections, `cc9f4693` | 642 | not in this run | Passed | `sc-core-final-kit` |
| Search and speed corrections, `b2a26cc3` | 637 | 216 | Passed | `fix-sc-data-93923` |
| Setup corrections, `be3790e4` | 636 | 241, and 241 in the shipped style | Passed. Product repeated the ordinary run | `fix-sc-setup-53450` |
| Path rule, `e8a46458` | 657 | not in this run | Passed | `r4-kit2` |
| Agents' own field names, `2bbd977f` | 669 | not in this run | Passed | `r6-kit` |
| **All branches but the last three changes, `49554e3e`** | 667 | 244, and 246 in the shipped style | Passed, with every script, both packages, the start check and the room probe. The check of the owner's folders was clean | `rehearsal-code` |
| **`dd54dc81`** | 673 | 244, and 246 in the shipped style | Passed, every step, as above. The check of the owner's folders was clean | `final-code` |
| UX-C9, `cb4a3862` | 676 | 20 selected | Passed. The coordinator's run | Report 06 cites it |
| **`ef06da3b`** | 676 | 244, and 246 in the shipped style | Passed, every step, as for `dd54dc81`. The check of the owner's folders was clean | `final2-code` |
| Approval cards, the sources of `8a129e64` before the commit | 683 | not in this run | Passed. The engineer's run | `fix-sc-data-17721` |
| **`dcbed274`** | 683 | 244, and 246 in the shipped style | Passed, every step: the scripts, the pictures, both packages, the start check, the queue benchmark, the long export and the room probe. The check of the owner's folders was clean | `final8-code` |
| **`52cb8547`** | 684 | 244, and 246 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final9-code` |
| The guide's tests on the texts of `c7cdc2a2` | 10 selected | not in this run | Passed | `c32` |
| **Product version, `dada19b4`** | 684 | 245, and 247 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final10-code` |
The checks `final3` to `final7`, on `fbc0b89f`, `0e2ca9aa`, `2690ef3f`, `94074667` and `8a129e64`, were stopped because the code changed. They are not results, although some of their steps had passed.

`review/board-1` at `650db6ca` has the same content as `b66504af`. No complete run on `review/board-1` itself is recorded after the failed build.

## Runs on GitHub

Pull request 2, on runners with macOS 15.8.3 for the Mac jobs.

| Commit | Run | Result |
|---|---|---|
| `46a5b9c9` | 51323425649 | **Both Mac jobs crashed** (SC-117): the tests, and the tool that draws the app's pictures while the Release app was assembled. The other jobs passed |
| `dada19b4` | 51331341711 | Assemble and start passed. The single Swift test job was cancelled at its 45-minute limit, so it gave no test result |
| `c27ac60d` | 51338652519 | Engine tests, assemble and start, ui, flatpak and packaging passed. **Both app-test jobs gave no result:** the coordinator cancelled the run at 13:35 UTC on 23 December because the shipped-style job had stood still for 30 minutes. See below |

**The app tests at `c27ac60d`.** Before it stood still, the shipped-style job showed that `avatarsAndLogosDoNotContainEachOther` passed on macOS 15.8.3. Then all four cases of `quickClicksAnswerOneRequest` failed, because no simulated click answered a request. `aDoubleClickInTheReviewSheetDoesNotReachTheCardBehindIt` never ended. The log of the other app-test job had no test output.

The likely cause is the tests' simulated click, not the app. A control can wait for the end of a click in an event loop of its own. The simulated click told such a control in the main window that the button came up outside it, and told one in a sheet nothing. SwiftUI's own buttons on macOS 27 do not wait that way, so nothing failed here. `ClickHarnessTests` has a button that always waits. On macOS 27 it failed in both kinds of window with the old click and passes with the corrected one. That macOS 15 uses such buttons here is an inference until the jobs pass there.

The baseline `92eb5ffc` had passed on a macOS 15 runner on 22 December, with the loop already present. The Chief's explanation is that this run drew the pictures one at a time and skipped the picture suite. A passing job proves only what its tests draw.

## Intermittent failures

| Test or fault | Seen | Outcome |
|---|---|---|
| `approveAndStopAtTheSameMomentNeverWritesAfterStop` | Once in a complete run at `f765bb91`. Under load, 75 of 83 runs were flagged | A test fault, and a real gap beside it. Both were corrected in `314ca9bf`. After that, 300 runs under load had no failure |
| A room with one request opens blank (SC-077) | Now and then at 760 by 560 | Corrected in `ac332c9f`. 36 combinations drew |
| `oneMoreWordInALongReplyIsCheap` (SC-050) | Once, in UX's run in the shipped style on a busy Mac | It measures time. Alone it passed three times out of three |
| `findReadsTheMessagesOncePerChange`, `attachedFilesStayWithTheDraftAndMissingOnesAreMarked`, `thePaletteSpeaksResultsAndMoves` | With the load above 100, also on the starting code | They use fixed waits, so they can fail again on a very busy Mac. They passed at ordinary load |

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
- Approving an edit whose file has changed asks first (SC-080).
- A second copy of the app does not open a library that is already open.
- A change with an odd file name, or with field names the agent's tool doesn't use, can only be denied or is declined without a card.
- A change can also only be denied when a path is too long to show, or when ShadowCode's own notes about its files don't fit on the card. A command that names two different folders can only be denied.
- One card shows at most 8 MB of existing files. Past that, it says why a file isn't shown.
- A request that is neither a command nor a change lists what the agent sent, and can only be denied if that doesn't fit. The gaps that are known are in `19-REMAINING-IMPROVEMENTS.md`.
- goose and Open Interpreter get settings meant to stop their own web requests from leaving this Mac, now also over plain http. A command that the person approves can still use the web.
- Code is one colour while it is being written.
- Agents have to be signed in again inside a test build.
- Release builds always start clean and take several minutes longer.

## Not tested

- The app tests on macOS 15 for the corrected version: the jobs had not finished. macOS 26 was not tested at all.
- The released 3.0.0 and 3.0.1 on macOS 15. They contain SC-117.
- VoiceOver's output for agents' pictures after `dada19b4`. By reading, it is unchanged.
- Real agents, real VoiceOver, the released app, a real sleep, a truly full disk, a network drive and a real model download.
- goose and Open Interpreter with their new web settings. Both reach their local model over plain http and depend on the exception for this Mac. The Chief wants one reply from each before the owner relies on it, and before a release.
- Two packaged copies of the app side by side. The lock was tested with two processes that use the real engine.
- The complete Rust test suite. Five of its files were run in isolation for SC-095.
- A notarized build. The packaged test app was built, checked and started at `dada19b4`, and the room probe passed. A release needs the real signature, Apple's approval and a checked first start.
