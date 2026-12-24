# Regression report · ShadowCode for Mac

Updated on 24 December 2026. It covers the corrections from tag `board1-before-fixes` to `fc80c2c8`, version 3.0.2.

**Every step of the complete check passed on the product version, `7ad464d2`,** on this Mac with macOS 27.3 on 23 December 2026. It is called `final29`. It lists 1,214 tests: 1,178 ran and passed, 36 were skipped, and none failed. **`final30` on `9568e8fb` and `final31` on `fc80c2c8`, the source of the published 3.0.2, passed every step too,** with the same numbers. In the app only the version number changed after `7ad464d2`.

**A local pass on macOS 27 does not stand for macOS 15.** `final18` and `final19` passed every step on commits whose app tests failed on GitHub's macOS 15. So did `final25` and `final27`.

**GitHub found faults on macOS 15 that no check here had shown,** first of all SC-117, a P1. **At `7ad464d2` all 10 jobs passed twice, and every job really ran twice.** One green run was not enough before: `80f1a50a` and `56372a6c` passed, and the same scrolling code or the next version failed. The runs are in "Runs on GitHub" below.

**The Chief's ruling for `7ad464d2`:** builds and tests on this Mac: met, with SC-138 open. GitHub: met. After any change to the scrolling code, both macOS 15 app-test jobs must pass twice, in runs that are really separate. For 3.0.2 she says that GitHub is met: all 10 jobs passed on `fc80c2c8`, and one macOS 15 pass is enough, because the scrolling code had not changed. If an app test fails in the run on `main`, she must see the log.

**The last round was not the last.** The first of the new corrections, `fbc0b89f`, brought three regressions: one P2, one P3 and one P4. `2690ef3f`, which corrected them, brought two small ones. Reviewers caught all five. The same round also found four older P2s on approval cards. `13-DEFECT-REGISTER.md` lists them. A sixth P2, SEC-C24, came to light after `dcbed274`. It is older and not a regression.

**Our corrections caused regressions. All that were rated P2 or P3 are corrected and verified. CX-R4-1, CX-R4-2, SC-121, SC-124 and SC-125 were checked by reading only. So were SC-132 and SC-137. Three later ones for macOS 15 have no number and no severity, and file 20 does not rule on them one by one. Five P4s remain.** The table is below.

The records officer ran nothing and read the totals from the run logs and records. "Engine" means ShadowCodeKitTests and "app" means ShadowCodeAppTests. Totals include opt-in tests that were skipped: 36 in the complete run at `314ca9bf`, and 33 in the baseline. In `final29`, 31 of the 684 engine tests were skipped, 2 of the 264 app tests, and 3 of the 266 in the shipped style. They are mainly tests with real agents, real downloads or the login Keychain, and long measurements. Two of the 31, the queue benchmark and the long export, ran as steps of their own and passed.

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
| On macOS 15 a growing reply was not followed. 3.0.1 followed it in another way, by Product's reading | Not rated | This branch, commit not recorded | `1690a8c8` | Its test passed on macOS 15.8.3 |
| The page was taken back from someone who scrolled up slowly | Not rated | `1e65397a` | `6f60f247` | Found by the Principal Engineer. A test covers it |
| Following stopped on macOS 15 | Not rated | `6f60f247` | `1690a8c8` | Found by GitHub, and passed there after the correction |
| **A scroll during a layout could make SwiftUI lay out a page forever** (SC-121) | P2 | `1e65397a` | `5deeb98b`, which left a second way: SC-132 | Verified by trace |
| **An automatic scroll together with a new message could do the same** (SC-132) | P2 | `5deeb98b` | `986f11f4` | Verified by trace |
| The way back undid a jump or the scroll to one's own message (SC-133) | P3 | `a9fb5169` | `986f11f4` | Verified |
| Small steps down were taken back while a reply grew (SC-134) | P3 | `48d150db` | `80f1a50a` | Verified |
| Crossed scrolls to the end stopped the following (SC-135) | P3 | The follower for macOS 15 | `e8b44c0a`, `e180b3fe`, `56372a6c` | Verified |
| The first small scroll up was taken back on macOS 15 (SC-136) | P3 | `e8b44c0a` | `e180b3fe` | Verified |
| One point up while a line was coming stopped the following on macOS 15 (SC-137) | P3 | `56372a6c` | `7ad464d2` | Verified by trace |
| Small steps up with the keyboard were taken back on the way used before macOS 27 (SC-125) | P3 | The follower for macOS 15 | `5deeb98b` | Verified by trace |
| A test's limit was too loose (SC-124) | P3 | `ac091a35` | `5deeb98b` | Verified by trace |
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
| **`dada19b4`** | 684 | 245, and 247 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final10-code` |
| `d940f244` | 684 | 248, and 250 in the shipped style | **1 app test failed** in the ordinary style: `aQuickDoublePressAnswersOneRequest`, a test fault on a busy Mac. Every other step passed | `final13-code` |
| **`6f60f247`** | 684 | 250, and 252 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final15-code` |
| **`1690a8c8`** | 684 | 250, and 252 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final16-code` |
| `3c30d5f8` | 684 | 259, and 261 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final18-code` |
| `68715032` | 684 | 260, and 262 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final19-code` |
| `e8b44c0a` | 684 | Plain: not finished. 266 in the shipped style | **Not a complete pass.** Every step reported success, but the plain app tests stopped after 55 tests, without a summary and without a failure (SC-138). The shipped-style app tests and every other step passed | `final24-code` |
| `e180b3fe` | 684 | 264, and 266 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final25-code` |
| `56372a6c` | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final26-code` |
| `cad1c172` | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final27-code` |
| `7ad464d2` | 684 | 264. Shipped style: not finished | **Not complete.** The shipped-style app tests stopped in `SnapshotTests`, without a summary and without a failure (SC-138). This time the check noticed it. Every other step passed | `final28-code` |
| **Product version, `7ad464d2`** | 684 | 264, and 266 in the shipped style | Passed, every step, as for `dcbed274`. The check of the owner's folders was clean | `final29-code` |
| `9568e8fb`, 3.0.2 build 1213 | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final30-code` |
| **Published version, `fc80c2c8`**, 3.0.2 build 1214 | 684 | 264, and 266 in the shipped style | Passed, every step. The check of the owner's folders was clean | `final31-code` |
The checks `final3` to `final7`, on `fbc0b89f`, `0e2ca9aa`, `2690ef3f`, `94074667` and `8a129e64`, were stopped because the code changed. They are not results, although some of their steps had passed.

`final11` on `1e65397a`, `final12` on `ac091a35`, `final14` on `33c7123d` and `final17` on `5deeb98b` did not run to the end and are not results either. In `final11` one app test, `quickClicksAnswerOneRequest`, had failed. `final17` was stopped because `3c30d5f8` replaced `5deeb98b`, which was never sent to GitHub. So `5deeb98b` has no complete check of its own.

`final20` on `a9fb5169`, `final21` on `986f11f4`, `final22` on `48d150db` and `final23` on `80f1a50a` were stopped because the code changed. They are not results.

`review/board-1` at `650db6ca` has the same content as `b66504af`. No complete run on `review/board-1` itself is recorded after the failed build.

## Runs on GitHub

Pull request 2, merged on 23 December, on runners with macOS 15.8.3 for the Mac jobs.

| Commit | Run | Result |
|---|---|---|
| `46a5b9c9` | 51323425649 | **Both Mac jobs crashed** (SC-117): the tests, and the tool that draws the app's pictures while the Release app was assembled. The other jobs passed |
| `dada19b4` | 51331341711 | Assemble and start passed. The single Swift test job was cancelled at its 45-minute limit, so it gave no test result |
| `c27ac60d` | 51338652519 | Engine tests, assemble and start, ui, flatpak and packaging passed. **Both app-test jobs gave no result:** the coordinator cancelled the run at 13:35 UTC on 23 December because the shipped-style job had stood still for 30 minutes. See below |
| `162bf444` | 51349284446 | **6 app tests failed,** the same ones in both control styles. The other jobs passed. See below |
| `1e65397a` | 51373186123 | **2 app tests failed** in both styles: `aGrowingReplyIsFollowedOnlyFromTheEnd` and `oneMoreWordInALongReplyIsCheap`. The other jobs passed |
| `ac091a35` | 51387497555 | **1 app test failed** in both styles: `aRoomOpenedAtAnOlderMessageStaysThere`. The other jobs passed |
| `d940f244` | 51393866211 | All 10 jobs passed |
| `6f60f247` | 51407134774 | **1 app test failed** in both styles: `aGrowingReplyIsFollowedOnlyFromTheEnd`. The other jobs passed |
| `1690a8c8` | 51414611497 | **All 10 jobs passed.** App tests in each style: 252 listed, 246 ran and passed, 6 skipped. Engine tests: 684 listed |
| `3c30d5f8` | 51436066857 | **1 app test failed** in both styles: a new request moved the page by 27 points (SC-131). The other jobs passed |
| `68715032` | 51442350224 | **The same failure, with the same number,** in both styles. The first correction did not work. The other jobs passed |
| `a9fb5169` | 51451366330 | **2 app tests failed** in both styles: the same one, now 54 points off, and the new `anotherWindowHeightDoesNotPushWhatSomeoneReads`. The second correction did not work. The other jobs passed |
| `986f11f4` | 51455648688 | **The same 2 tests failed** in both styles, with the same rule. The other jobs passed |
| `48d150db` | 51456243462 | **1 app test failed** in the plain style: `messagesRightAfterEachOtherAreFollowed`, once, 540 points from the end (SC-135). The other 9 jobs passed. SC-131's tests passed in both styles |
| `80f1a50a` | 51459272772 | **All 10 jobs passed,** as reported by the coordinator |
| `e8b44c0a` | 51462514991 | **App tests failed** in both styles: `aSlowScrollUpIsNotTakenBack` (SC-136). In the shipped style also `aRoomOpensAtTheRequestAskedFor`, once, not explained. The other jobs passed |
| `e180b3fe` | 51465785720 | **1 app test failed in each style.** Plain: `messagesRightAfterEachOtherAreFollowed`, 510 points from the end (SC-135). Shipped: `whatArrivesDoesNotMoveSomeoneReadingBack`, 31 points from the end, limit 24, cause not proven. The other 8 jobs passed |
| `56372a6c` | 51470115919 | All 10 jobs passed. In a second attempt only the plain app-test job ran again, and it passed. The shipped-style result was carried over, so that style passed once |
| `cad1c172` | 51475713016 | **1 app test failed** in both styles: `messagesRightAfterEachOtherAreFollowed`, 541 and 390 points from the end (SC-137). The scrolling code is that of `56372a6c`. The other 8 jobs passed |
| **`7ad464d2`** | 51479829152 | **All 10 jobs passed in both attempts,** and all really ran twice. App tests: 266 listed in each of four jobs. Engine tests: 684 listed both times. `messagesRightAfterEachOtherAreFollowed` passed 20 times out of 20 |
| `bb0e7d7a` | 51489256435 | All 10 jobs passed, as reported by the coordinator. Only the checks and one README sentence had changed |
| `9568e8fb` | 51491961467 | **1 app test failed** in the shipped style: `anOlderScrollToTheEndDoesNotStopFollowing`, the case 0 (SC-139). The other 9 jobs passed |
| **`fc80c2c8`**, 3.0.2 | 51495175044 | All 10 jobs passed, once, as reported by the coordinator. Only that test had changed |
| `fc80c2c8` on `main` | 51498691735 | Passed: the six jobs that run there passed, with both macOS 15 app-test jobs, and three packaging jobs were skipped |

**A run without a summary.** From `a8df5cf1` the two app-test jobs fail if the test program ends without its summary. The engine tests, the queue benchmark and the long export do so only from `bb0e7d7a`. The engine logs of `7ad464d2` have their summaries.

**The app tests at `c27ac60d`.** Before it stood still, the shipped-style job showed that `avatarsAndLogosDoNotContainEachOther` passed on macOS 15.8.3. Then all four cases of `quickClicksAnswerOneRequest` failed, because no simulated click answered a request. `aDoubleClickInTheReviewSheetDoesNotReachTheCardBehindIt` never ended. The log of the other app-test job had no test output.

The likely cause is the tests' simulated click, not the app. A control can wait for the end of a click in an event loop of its own. The simulated click told such a control in the main window that the button came up outside it, and told one in a sheet nothing. SwiftUI's own buttons on macOS 27 do not wait that way, so nothing failed here. `ClickHarnessTests` has a button that always waits. On macOS 27 it failed in both kinds of window with the old click and passes with the corrected one. With the corrected click, `quickClicksAnswerOneRequest` no longer failed on GitHub.

**The six at `162bf444`.** `aGrowingReplyIsFollowedOnlyFromTheEnd` and `codeWordsReadOnTheirBlock` showed faults of the app on macOS 15. `findReadsTheMessagesOncePerChange`, `iconMenusSayWhatTheyAreFor`, `localAgentsWaitForAModelAndGrokAsksToSignIn` and `oneMoreWordInALongCodeBlockCostsLess` depended on the Mac, by the commit message of `1e65397a`. The slow code blocks behind the last one are SC-129.

The baseline `92eb5ffc` had passed on a macOS 15 runner on 22 December, with the loop already present. The Chief's explanation is that this run drew the pictures one at a time and skipped the picture suite. A passing job proves only what its tests draw.

## Intermittent failures

| Test or fault | Seen | Outcome |
|---|---|---|
| `approveAndStopAtTheSameMomentNeverWritesAfterStop` | Once in a complete run at `f765bb91`. Under load, 75 of 83 runs were flagged | A test fault, and a real gap beside it. Both were corrected in `314ca9bf`. After that, 300 runs under load had no failure |
| A room with one request opens blank (SC-077) | Now and then at 760 by 560 | Corrected in `ac332c9f`. 36 combinations drew |
| `oneMoreWordInALongReplyIsCheap` (SC-050) | Once, in UX's run in the shipped style on a busy Mac | It measures time. Alone it passed three times out of three |
| `findReadsTheMessagesOncePerChange`, `attachedFilesStayWithTheDraftAndMissingOnesAreMarked`, `thePaletteSpeaksResultsAndMoves` | With the load above 100, also on the starting code | They use fixed waits, so they can fail again on a very busy Mac. They passed at ordinary load |
| `quickClicksAnswerOneRequest`, `aQuickDoublePressAnswersOneRequest` | Once each on this Mac, at `1e65397a` and `d940f244` | On a busy Mac the presses came more than 0.75 s apart, so the app rightly took them as separate. The tests now have their own time (`ac091a35`, `33c7123d`). With the app's guard taken out they fail. QA read this and calls them test faults |
| `aRoomOpenedAtAnOlderMessageStaysThere` | Once in an app run before `5deeb98b`, and in 25 of 60 repeated runs by the coordinator's count | A fault of the app (SC-126). Corrected. QA saw 40 repeated runs that passed |
| `messagesRightAfterEachOtherAreFollowed` | On GitHub at `48d150db`, `e180b3fe` and `cad1c172` | Two faults of the app (SC-135, SC-137). Corrected. It passed 20 times out of 20 at `7ad464d2` |
| `aRoomOpensAtTheRequestAskedFor`, on the way used before macOS 27 | Once on GitHub, at `e8b44c0a`: the card was 311 points from the top, and the limit is 120 | **Not explained.** It passed in the plain job of the same run, in 14 other logs by the coordinator's count, and in every later log that was read |
| `whatArrivesDoesNotMoveSomeoneReadingBack` | Once on GitHub, at `e180b3fe`, 31 points from the end with a limit of 24 | **Not proven.** By QA's record a try that lands short is possible. It passed in every later log that was read |
| The app-test program ended early, without a failure (SC-138) | Twice on this Mac: `final24`, plain, during `aChangedFileAsksAndReturnLeavesItWaiting`; `final28`, shipped style, during `mainInterfacesInLightAndDark` | **Not explained.** It did not come back in 20 repeats in the shipped style, nor in `final29`, `final30` and `final31`. The record of who ends the program exists for that style only |
| `anOlderScrollToTheEndDoesNotStopFollowing`, the case 0 (SC-139) | Once on GitHub, at `9568e8fb`, shipped style | The Chief: a fault of the test, P4. The exact cause is not proven, and another reviewer should read the log. It passed at `fc80c2c8`, after the test was changed |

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
| InterfaceRoomTests | The limit for one more word in a long reply became a share of the time for the whole reply, and later got a fixed limit of 20 ms on macOS 27 again | It failed on GitHub's slower Mac. QA found the first change too loose (SC-124) |
| InterfaceRoomTests | The place kept after scrolling up may start elsewhere. The limit of 2 points is the same | It depended on when SwiftUI does its work |
| InterfaceRoomTests | `aSlowScrollUpIsNotTakenBack` also runs with the system's notice sent late | macOS 15 sends it that way (SC-136) |
| InterfaceRoomTests | `anOlderScrollToTheEndDoesNotStopFollowing` waits up to 0.5 s more for the page to reach the end | It failed on GitHub (SC-139) |
| SetupScreensTests | One check names 3.0.2 | The version changed |
| ApprovalKeyTests, InterfaceDetailTests, InkTests, InterfaceHarness | Quick presses have their own time, a menu may be another kind of control, code has its own ink, and the simulated click waits | See "Runs on GitHub" |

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
- A new message or request no longer moves the page for someone who is reading back.
- Jumps to a message or a request are not animated.
- Before macOS 27, a finished code block over 8 KB has no colours.
- Only the first waiting request's buttons name the keys.
- A room asked for something that isn't in the conversation shown there says so.

## The first start of the published 3.0.2

Done by the coordinator on 23 December 2026, after the publication and with the owner's agreement: one start, on the owner's Mac with macOS 27.3. The ZIP came from the public release page. The Chief read the record, compared the checksums and opened copies of the library from before and after. She did not see the app run. The evidence is in the coordinator's evidence folder outside the repository.

| Checked | Result |
|---|---|
| Package | The checksum is the published one, and the signature is valid |
| Start | It ran for about two minutes. The start, Agents, Models, Activity and Settings pages were looked at |
| Version | Settings shows 3.0.2 (build 1214) |
| Library | It was empty. The app wrote its own copy in format 7 first, then moved the library from format 7 to 8. Both are intact, with the same numbers of rows, apart from one new settings row |
| Quit | Through the menu. No process was left, and no crash report was found |

The owner's library was put back afterwards, and the installed 3.0.1 was not touched.

**Not covered:**

- What a person meets after a download with a browser. The ZIP had no download mark, so the "Open Anyway" step was not seen. The system's own check, `spctl`, rejects the app, as expected for one that is not notarized.
- A clean account or a second Mac.
- A library with content. No agent was started, no model was downloaded and no message was sent.
- A second start.
- Older versions with a library in format 8. What is said about them comes from reading the source (SC-140). That includes 3.0.1's button **Move Damaged Database Aside…** (SC-141): nobody ran it.

**Two corrections to the coordinator's first record.** It said that the 3.0.1 installed on the owner's Mac would refuse format 8, and that the release page said nothing about going back. The Chief corrected both. The installed 3.0.1 is build 985, not the public build 885. Its source already has format 8, so by reading it would open the library. The release page has warned about going back since the publication.

**After the publication** only documents changed, in `4e654060` and `9e597594` (SC-140). `HelpDocumentsTests`, 10 tests, passed at both commits on this Mac. No complete check was run for them.

## Not tested

- GitHub's Mac is a virtual one. Nobody tried macOS 26, a real Mac with macOS 15, or a real trackpad or VoiceOver there.
- The released 3.0.0 and 3.0.1 on macOS 15. They contain SC-117.
- The published 3.0.2 beyond one start with an empty library. See the section above.
- VoiceOver's output for agents' pictures after `dada19b4`. By reading, it is unchanged.
- Real agents, real VoiceOver, a real sleep, a truly full disk, a network drive and a real model download.
- goose and Open Interpreter with their new web settings. Both reach their local model over plain http and depend on the exception for this Mac. The Chief wants one reply from each before the owner relies on it, and before a release.
- Two packaged copies of the app side by side. The lock was tested with two processes that use the real engine.
- The complete Rust test suite. Five of its files were run in isolation for SC-095.
- A notarized build. The packaged test app was built, checked and started at `7ad464d2`, and the room probe passed. A release needs the real signature, Apple's approval and a checked first start.
