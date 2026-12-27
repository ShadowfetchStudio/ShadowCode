## Build 1300 local diagnostics

| Scope | Evidence actually obtained | Next acceptance check |
| --- | --- | --- |
| Draft atomicity | 3/3 failed on old code, then 3/3 passed on the first proposal. Both commit and rollback cases passed on i. | Repeat on exact packaged source and validate restarts |
| Bridge, history, agents, setup and recovery | 268 core passes, one conditional export separately passed. App checks included 20 passes in four suites and 17 passes on the later proposal. | Rerun all Debug and Release identities and cleanup scenarios |
| Light and dark Mac controls | First SDK 15 selection passed 10 of 11 methods. The setup image harness rejected a valid missing-agent action before checking bounds. | Fresh snapshot run, real keyboard and assistive technology checks |
| Portable web | Offline install and typecheck passed. First Vitest run failed after 748 passes. Second ran all 877. Vite and bundle isolation passed, main chunk 616.79 kB minified. | Native OS packaging, real desktop controls and performance |
| Portable engine | Formatting and 15 targeted cases passed in the complete test copy, 712 filtered in those three targets. | Broader suites and real save behavior on supported systems |
| Local scripts | 52 Python tests passed. Build-input and probe checks succeeded. | Repeat against the frozen source and artifact |

Each row is diagnostic. Do not sum the rows or assume them equivalent to a single full run.

---

# Test matrix · 1299 intake

| Area | Observed evidence | Still needed |
| --- | --- | --- |
| Test-only release artifact | 38 files matched, three native executables | Release distribution, actual upgrade and removal |
| Portable baseline | UI 870 passed. Rust 1,522 passed, 20 ignored across 95 suites. Three separate ignored cases passed, including real built-project cleanup | Reconcile remaining identities and run supported desktop operating systems |
| Native inventory | 845 Kit and 320 App in Debug and two Release inventories | Full serial and parallel outcomes |
| SDK 15.0 presentation | 318 passed and two skipped, 139 main plus 20 setup images validated | Independent visual review, real keyboard and VoiceOver |
| Paused queue switch | 514 messages and tasks returned in 55.089 ms in the complete stamped selection | Recheck in the whole regression |
| Room durability | 30 reopens, no duplicate work, approval or write after cancellation | Sustained work, recovery and larger adverse conditions |
| Session lifetime | Started path exceeded 60 seconds in the first full regression | Separate storage from retention, reproduce before correcting |
| Environment | Mac M6 with 24 GiB on macOS 27.3.1 arm64 | Other hardware, 13 external opt-ins, two model cases and five installer cases, exact hosted SHA |

Detailed receipts are under board97/evidence/sc. Prior matrices below retain their original scopes.

---

# ShadowCode · 25 December 2026 · test coverage

| Check | Baseline | Candidate |
|---|---|---|
| Source | `2b883589` | `88d1f88a` |
| Weighted | 74.25 | 88.15 |
| Chair | 54 | 81 |
| Primary Mac tests | 973 listed, 936 passed, 37 skipped, 0 failed | 985 listed, 948 passed, 37 skipped, 0 failed |
| Shipped control style | See prior hosted run | 275 listed, 269 passed, 6 skipped, 0 failed |

A long room still misses the 50 ms return target. The historical early test exit remains unexplained. No candidate GitHub jobs, full legacy cross-platform suite, real provider matrix, physical Assistive Technology pass, clean upgrade or production distribution trial.

The matrix below is the intake test design. Use [the results by execution and explicit skips](16-REGRESSION-REPORT.md) for actual coverage. No unlisted device or OS combinations are credited.

# ShadowCode · QA matrix

Scope at intake is the native Apple silicon Mac application. Treat all rows as pending end-to-end confirmation unless an execution record names the case, revision and result. The named fixtures identify available coverage, not a pass. The coordinator's initial Swift retry reached debug build completion. Record skipped or unavailable variants separately.

For every row, run fresh and returning profiles against synthetic projects in isolated .test copies. Enumerate every visible button, menu and context item, shortcut, picker value, toggle and form field on the named surface. Compare enabled states and results across pointer, keyboard and VoiceOver. Include empty, loading, failure, retry, boundary, double submit, cancel, close and reopen. Record actions, elapsed time, focus, final UI and persisted state. Check minimum macOS 15, 26 and current on Apple silicon, low and normal memory, compact and expanded windows, light/dark/system, increased contrast, reduced motion, long Unicode and right-to-left text, alternate region and keyboard layout.

| Case | Exercise | Expected evidence | Coverage route |
|---|---|---|---|
| C01 | New install, replace, interrupted upgrade, revert, remove and reinstall | Verified .test identifier, old copy restorable, existing library unchanged | test_install.sh, test_build.sh, check-start.sh, isolated device |
| C02 | First open, onboarding, skip, setup again, invalid or unavailable project folders | No dead end, errors name recovery, no spurious profiles | OnboardingTests, WorkspaceSetupActionTests |
| C03 | Locked library, second launch, schema upgrade, interrupted migration, malformed store, backup restore | Refusal or correct prior state, no silent reset | TwoCopiesTests, LibraryStorageTests, RecoveryCopyTests |
| C04 | Projects, new conversation, rename, edit, pin, duplicate, archive, restore, delete and undo | Correct membership, folder, history and selection on reopen | RoomLifecycleTests, InterfaceRoomTests |
| C05 | Agent setup, runtime install/cancel, reconnect and removal across adapters | Distinct profiles, no cross-room dispatch, explicit offline status | RuntimeInstallTests, adapter fixtures, isolated live checks pending |
| C06 | Models, local import/download, disk full, pause/cancel, retry, memory cap, unload, gateway contention | Complete file only, clear queue owner, no silent cloud routing | ProfileAndModelTests, ProcessAndGatewayTests |
| C07 | Compose, paste, mention one/all, change participants, submit twice, navigate during delayed send | Ordered single task per accepted send, next draft survives | InterfaceRoomTests, ParticipantTests, room-quit.py --slow-send |
| C08 | Inbox and room edit/command requests, changed file, repeated Return, deny, timeout and stop | No stale write, decision reflected once on both surfaces | ApprovalWarningTests, ApprovalConsentTests |
| C09 | Pause, resume, stop, retry, handoff, Activity, Mission Control and long queues | No replay, visible limits and accurate terminal summaries | CoordinatorHandoffTests, QueueAndInboxTests, QueueFillBenchmark |
| C10 | Quit, forced exit, sleep, clock change, restart during save and approval | Draft, order and interruption labels retained before and after reopening | room-quit.py --draft --correct-clock, --resume, CoordinatorSleepTests |
| C11 | Memory approval, rejection, changes and removal | Provenance shown, only active approved records surface | ActivityAndMemoryTests |
| C12 | Find, global search, sidebar, inspector, presentation, Help, window and Room menus | Exact result focus, dismissal and navigation match shortcuts | ShadowCodeScene.swift:276–360, InterfaceDetailTests |
| C13 | General appearance, notifications denied, menu bar and Quick Chat record, change focus, disable/reset | Notifications route correctly, other windows keep typing, old binding preserved on cancellation | CompanionTests, SystemPresenceTests, recorder gap in QA review |
| C14 | Local Models limits, Agents budgets and key reissue, Permissions expiry and command toggle | Saved values match active behavior, failed writes revert visibly | SettingsStoreTests, SessionPermissionTests |
| C15 | ShadowBridge and T3 connection, invalid address, cancel, disconnect, restart | Prior settings restored after failure, no stalled waits | BridgeModelTests, BridgeRollbackTests, synthetic endpoint |
| C16 | Privacy & Storage, recalculate, export diagnostics, Finder, Advanced runtime and gateway | Redacted export, cancel leaves target intact, metrics reflect runtime | SettingsView.swift:380–490, FileExportTests |
| C17 | Markdown and JSON room exports, Unicode, 100k+ history, conflicting target, permission denial | Decode and compare full ordered transcript, prior destination retained on failure | FileExportTests, exportBeyondOneHundredThousand |
| C18 | Rebuild, both SDK styles, scripted room under load, launch and helper shutdown | Nonzero finished suites, skips itemized, latency and residual processes recorded | swift test, shipped-style-tests.sh, endurance.sh, room-quit.py |
| C19 | Legacy 2.x Linux and Windows | Separate evidence required for those clients, excluded from Mac results | Native, Tauri and UI suites pending under separate platform scope |

---

## Earlier board record

# ShadowCode: comprehensive test matrix

Prepared by Reviewer 04, Rebecca Lawson. Companion to `05-QA-REVIEW.md`.

## How to read this

- **Passed**: the named test or probe ran, and `code-tests.log` or `code-window.log` shows it passing. Every test name was read from a log.
- **Passed in my targeted run**: a gated test I switched on and ran separately; it is not in the baseline log.
- **Reproduced defect**: I ran the condition and the product gave the wrong result.
- **Failed**: an executed test reported an issue.
- **Not run**: the behavior can be checked here, but no execution evidence exists. The row either names a gated test or says MISSING.
- **Out of scope**: removed by the owner (real agent accounts, microphones, a second Mac and so on). These rows carry no weight.
- A passing test proves only the condition in its row.

Baseline totals: 483 ShadowCodeKit tests in 105 suites with 1 issue, and 89 ShadowCodeApp tests in 24 suites with none. Totals include gated tests that reported "skipped". The packaged-app probe exited 0.

## Update of 23 December 2026

Sections 1 to 8 below are the Round 1 baseline, kept as it was. This section shows what changed. "Passed" here means passed in the complete check of `7ad464d2`, `final29`, on macOS 27.3: 684 engine and 264 app tests, and 266 app tests in the control style customers get. These totals include 36 skipped opt-in tests: 653, 262 and 263 really ran. "Passed" says nothing about macOS 15. See "macOS 15" below. A commit in a row says where the tested correction was made. `final31` passed with the same numbers on `fc80c2c8`, version 3.0.2. `16-REGRESSION-REPORT.md` has every complete run.

### Baseline rows that were open

| Row | Condition | Round 1 | Test now | Result now |
| --- | --- | --- | --- | --- |
| 1. Migration | Filled library from each older format | Not in the matrix before | None in the project beyond version 7. The CTO ran versions 1 to 6 in a check of its own | Not run by the project |
| 1. Update | New app over old app, library kept | Not run | MISSING | Not run |
| 1. Uninstall | What remains and how to remove it | Not run | `theMacGuideCoversMemoryModelsAndRemoval` checks the text only | Text passed. The removal itself was not run |
| 2. Open project | Only an archived room exists | Not run | `openingAKnownFolderSkipsArchivedRooms` | Passed |
| 2. Remove project | Any | Not run | `removingAProjectTakesItsRoomsAndMemoriesButNotItsFolder`, `aProjectWithWorkIsNotRemoved` | Passed |
| 2. Duplicate setup | Titles of 76 and 80 characters | Reproduced defect | `copiesOfLongRoomNamesFinishAndStayUnique` | Passed |
| 2. Delete | Second room within the undo window | Reproduced defect | `everyDeletedRoomKeepsItsUndo` | Passed |
| 2. Export | Title containing "/" in the save panel | Not run | MISSING | Not run |
| 3. Edit message | Mention changed from A to B | Reproduced defect | `anEditedMessageGoesOnlyToTheAgentsItNames` | Passed |
| 3. Edit message | Addressed agent has left | Reproduced defect | `aMessageCanBeEditedAfterItsAgentLeftTheRoom` | Passed |
| 3. Draft | Attachments after leaving the room | Not run | `attachedFilesStayWithTheDraftAndMissingOnesAreMarked` | Passed |
| 4. Activity | Declined blanket-access request | Failed in the baseline | `activityShowsSandboxedCommandsAndBlanketAccessDeclines` | Passed |
| 6. Keychain | Real login Keychain | Not run | Gated | Not run |
| 6. Room session | Timed soak | Not run | Gated | Not run |
| 7. Memory | Expires on, default date accepted | Not run | `turningOnExpiresSavesTheDateShown` | Passed |
| 7. Search | Accented letters, other case | Reproduced defect | `messageSearchIgnoresCaseInEveryAlphabet` | Passed |
| 8. Sidebar | Selected row readable | Not run | UX and Accessibility measured the shipped-style pictures: 4.71 light, 6.55 dark | Measured in pictures. Not seen in a live window |
| 8. Localization | Non-English region formats | Not run | MISSING | Not run |

### New conditions

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Stop | Approval on its way when Stop is pressed | `stopBeatsAnApprovalTheSessionHasNotTakenYet` | Passed |
| Approval | File changed since the card was made | `aChangeAfterTheProposalIsNotReplacedSilently`, `aSecondAgentsEditDoesNotReplaceTheFirst` | Passed |
| Approval | Held keys and quick clicks | `aHeldKeyAnswersOneRequest`, `quickClicksAnswerOneRequest` | Passed |
| Approval | Odd spellings of a path, in Swift and in Pi's gate | `aDoubtfulSpellingIsNeverInsideTheProject`, `piAsksAboutEveryDoubtfulRead` | Passed |
| Approval | Names with unusual spaces or a leading "@" | `aChangeToANameTheyRewriteCanOnlyBeDeniedAndSaysWhy`, `aChangeThatCouldReachAnotherFileCanOnlyBeDenied` | Passed |
| Approval | A file that would be replaced | `aReplacedFileIsNeverCalledNew` | Passed |
| Approval | Library can't save the end of a request | `anEndedCardThatCannotBeSavedStillAnswersTheAgent`, `aRequestTheAgentWasRefusedIsNeverRecordedAsApproved` | Passed |
| Retry | Person put the file back | `anEditThePersonUndidIsLeftAloneAndSaidSo` | Passed |
| Library | Two open copies | `aSecondCopyLeavesTheFirstCopysWorkAlone`, `aLibraryOpensAgainAfterTheCopyThatHadItWasKilled` | Passed |
| Library | Copy before a format change, and restore | `aCopyIsMadeBeforeTheFormatChangesAndCanBeRestored` | Passed |
| Library | Slow project drive | `savesDoNotWaitForASlowProjectDrive` | Passed |
| Projects | Known folder through a link, other capitals, twice at once | `aKnownFolderIsFoundHoweverItsPathIsWritten`, `openingAFolderTwiceAtOnceMakesOneProject` | Passed |
| Projects | Link pointed at another folder | `aLinkThatLeadsElsewhereKeepsProjectsApart` | Passed |
| Search | Speed in other alphabets, and saving meanwhile | `messageSearchIsFastInEveryAlphabet`, `searchReadsMessagesBesideTheWriter`, `messageSearchFindsTheStartOfAJoinedWord` | Passed |
| Memory use | Checksum of a large file | `aChecksumDoesNotKeepTheFileInMemory` | Passed |
| Agents | Moved program, and another agent's program | `locateReconnectsAnAgentWhoseProgramMovedToAnUnusualFolder`, `anotherAgentsProgramIsRefusedInLocateAndInAddAgent` | Passed |
| Memory | Remembered note under a saved filter | `aRememberedNoteIsListedWhateverMemoryShowedLast` | Passed |
| VoiceOver text | Setup results, also behind another app | `firstSetupSpeaksHowEachAgentsConnectionEnded`, `aResultThatCameInTheBackgroundIsSpokenWhenTheAppIsInFrontAgain` | Passed |
| Contrast | Explanations, badges, links, code, Increase Contrast | `smallExplanationsReadWhereTheAppDrawsThem`, `emptyPagesExplanationsRead`, `inksReadOnTheStrongerFillsOfIncreaseContrast` | Passed |
| Release | Released app and real library | `onlyTheReleasedAppUsesTheRealLibrary`, `noTestReachesWhatTheInstalledAppUses` | Passed |
| Approval | Field names that the agent's own tool doesn't use (SEC-C20) | `eachAgentIsReadByItsOwnNamesOnly`, `namesPiIgnoresNeverReachACard` | Passed |
| Room | ShadowCode declines a change itself (UX-C9), `cb4a3862` | `theRoomSaysOnceThatShadowCodeDeclinedAndNobodyIsBlamed`, `openClawsRefusedChangeIsReportedToo` | Passed |
| Approval | A move onto a name in use (PSE-R4-1), `8a129e64` | `aMoveSaysThatItMayReplaceWhatIsThere` | Passed |
| Approval | "Replace all" beside line ends and inside emoji (PSE-R4-2), `8a129e64` | `replacingEveryMatchFindsLineEndsAndPartsOfEmoji` | Passed |
| Approval | A path too long to show (SEC-C21), `8a129e64` | `aNameTooLongForTheCardCanOnlyBeDenied` | Passed |
| Approval | Notes about files that don't fit (SEC-C22), `8a129e64` | `notesThatDoNotFitCanOnlyBeDenied` | Passed |
| Approval | The folder of a command, for ACP agents, Pi and Open Interpreter (SEC-C23, CTO-C8), `dcbed274` | `aCommandSaysWhichFolderItRunsIn` | Passed |
| Memory use | Many large files in one request (PERF-C13, SRE-C9), `8a129e64` | `aShortRequestCannotLoadAnyAmountOfText` | Passed |
| Speed | 400 moves in one request (PERF-C15), `8a129e64` | `manyMovesInOneRequestAreCheckedQuickly` | Passed |
| Approval | A request that is neither a command nor a change, and extra input beside one (SEC-C24), `52cb8547` | `aRequestThatIsNeitherCommandNorChangeShowsAllItsInput` | Passed |
| Approval | A listed place is not taken for the folder of a command (CPO-C14), and Open Interpreter's folder must be text, `52cb8547` | `aCommandSaysWhichFolderItRunsIn`, with new cases | Passed |
| Agents | Web access closed for goose, `52cb8547` | `environmentIsPrivateLocalAndAsksFirst` | Passed. It checks the setting, not the real program |
| Pictures | An agent's picture in a list or a stack (SC-117), `dada19b4` | `avatarsAndLogosDoNotContainEachOther` | Passed on macOS 27.3, and on macOS 15.8.3 at `1690a8c8`. With the old code put back it failed on macOS 27.3 |
| Room | A growing reply is followed only from the end; a slow scroll up is not taken back, `6f60f247`, `1690a8c8` | `aGrowingReplyIsFollowedOnlyFromTheEnd`, `aGrowingPageIsFollowedWithoutTheSystem`, `aSlowScrollUpIsNotTakenBack` | Passed. The scroll is simulated |
| Room | Opens at the message asked for, also while a request waits, `d940f244`, `6f60f247` | `aRoomOpenedAtAnOlderMessageStaysThere`, `aRoomWithARequestOpensAtTheMessageAskedFor` | Passed |
| Room | A new reply, a request or another version doesn't move someone reading back (SC-118, SC-127) | `whatArrivesDoesNotMoveSomeoneReadingBack` | Passed. On macOS 15.8.3 the case of a request failed up to `986f11f4` and passed from `48d150db` (SC-131) |
| Approval | Only the first card names the keys (SC-119), `5deeb98b` | `onlyTheFirstCardNamesTheKeys` | Passed |
| Inbox | The link opens the room at the chosen request (SC-122) | `aRoomOpensAtTheRequestAskedFor` | Passed. `3c30d5f8` also checks that the chosen card is near the top |
| Search | A result from another version says so (SC-123) | `aMessageOfAnotherVersionIsNotSilentlyMissed` | Passed |
| Room | Jumps while a reply grows arrive, and the page doesn't freeze (SC-121, SC-126) | `aJumpWhileThePageGrowsArrives`, `aRoomJumpsWhileAReplyGrows` | Passed, with a time limit of one minute |
| Room | Small steps up with the keyboard (SC-125) | `smallStepsWithTheKeyboardAreNotTakenBack` | Passed. The test states that a scroll key was pressed. No real key press |
| Speed | One more word in a long reply (SC-124) | `oneMoreWordInALongReplyIsCheap` | Passed: 10.2 and 8.8 ms on macOS 27.3. The limit there is 20 ms |
| Speed | Long code blocks (SC-129), `3c30d5f8` | `oneMoreWordInALongCodeBlockCostsLess`, `codeInPiecesTakesTheSameSpace`, `aLongBlockIsPlainWhereColoursAreSlow` | Passed on macOS 27.3 and 15.8.3 |
| Tests | The simulated click works with a button that waits, `a8df5cf1` | `aClickPressesAButtonThatWaitsForItsEnd` | Passed, also on macOS 15.8.3 |
| Room | Another window height doesn't push what someone reads (SC-131) | `anotherWindowHeightDoesNotPushWhatSomeoneReads` | Passed, also on macOS 15.8.3 from `48d150db` |
| Room | A new row doesn't undo a jump or the way to one's own message (SC-133) | `aJumpIsNotUndoneByAnotherWindowHeight` | Passed, also on macOS 15.8.3 |
| Room | Messages one right after the other are followed, without a freeze (SC-132) | `messagesRightAfterEachOtherAreFollowed` | Passed, with a time limit of one minute. It now runs five times. On macOS 15.8.3 it failed at `48d150db` and `e180b3fe` (SC-135) and at `cad1c172` (SC-137), and passed 20 times out of 20 at `7ad464d2` |
| Room | A growing reply doesn't mix up later moves (SC-134) | `aGrowingReplyDoesNotMixUpLaterChanges` | Passed, also on macOS 15.8.3 at `e8b44c0a` |
| Room | An older scroll to the end, one or two steps back, or a single point up doesn't stop the following (SC-135, SC-137) | `anOlderScrollToTheEndDoesNotStopFollowing`, three cases | Passed, also on macOS 15.8.3 at `7ad464d2`. At `9568e8fb` the case 0 failed there in the shipped style (SC-139). The test was changed, and passed there at `fc80c2c8` |
| Room | The first small scroll up stays, also when the system says so late (SC-136) | `aSlowScrollUpIsNotTakenBack`, with new cases | Passed on macOS 27.3. It failed on macOS 15.8.3 at `e8b44c0a`, and passed there from `e180b3fe` |

### macOS 15

GitHub's runner is a virtual Mac with macOS 15.8.3. **At `1690a8c8` all 10 jobs passed.** The two app-test jobs listed 252 tests each: 246 ran and passed and 6 were skipped. The engine job listed 684, of which 30 were skipped, by QA's count. **At `7ad464d2` all 10 jobs passed twice.** The four app-test jobs listed 266 tests each and none failed. The engine job listed 684 both times.

All 10 also passed at `bb0e7d7a` and, once, at `fc80c2c8`.

The tests run both ways of scrolling on macOS 27, also the one that is used before macOS 27. Four picture tests never run on macOS 15. Not tried: macOS 26, a real Mac with macOS 15, and a real trackpad.

### Still without a test

- The five sentences of A11Y-R4-3, and the picture of the "already open" message.
- Open Interpreter's "Change files" refusal, and how ShadowCode's notices are drawn.
- The 8 MB limit for one card through an ACP agent itself. The shared code is tested.
- The message "ShadowCode can't run its program at …".
- Many cards waiting at once (SRE-C10).
- The new web settings with the real goose and Open Interpreter. Neither has been started with them. The Chief wants one reply from each before the owner relies on it, and before a release.
- Extra input beside a change that the agent attached itself. The card doesn't list it. The Chief says that the test should come with the correction.
- Text sent with a move, and extra input of a "fetch" request.
- An upgrade of a filled library from formats 1 to 6.
- The confirming click of Delete Template.
- A successful agent install being spoken.
- The packaged app with the keyboard only, a real sleep, a full disk and a network drive.
- That a new line, two or three tries and a late notice from macOS 15 together leave the page at its end (QA-C18, QA-C19).
- The pause after the page itself moves the cards (SC-130). Taking it out would fail no test.
- The real key codes for Page Up, Home and the up arrow, and a real trackpad.
- The four picture tests on macOS 15.
- The released 3.0.0 and 3.0.1 on macOS 15. The published 3.0.2 was started once, on macOS 27.3, with an empty library. File 16 has the check.
- The published 3.0.2 with content in the library, with a room that has an agent, or a second time.
- The 3.0.0 response to format 8 remains untested. The 3.0.1 test copy was exercised below.
- Loops between other views than `AgentAvatar`, `DirectoryLogo` and `DirectoryTile`. The Principal Engineer searched the source and found none.
- The empty message after a reply without text.
- The time to a usable window has no test. Performance measured it by hand in the packaged test app: see file 17.

The corrections of SC-140 changed only documents. `HelpDocumentsTests`, 10 tests, passed at `4e654060` and at `9e597594`. Nothing else was run. They passed with the wrong text of `4e654060` too, so they don't show that a text is true.

The Chief let the gaps known at `dada19b4` stay for the owner's own use. For `7ad464d2` she lets the open P3s and P4s stay for the owner's own use. The web settings, never tried with the real programs, may stay open for that use but not for a release. `20-FINAL-RELEASE-DECISION.md` says which corrections and tests would return points.

## 1. Launch, setup and migration

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| First launch | Nothing configured | `firstLaunchShowsWelcomeWithNothingSelected`, `freshInstallOffersSetupWithoutForcingADownload` | Passed |
| Guided setup | Connect, first room, starter prompt | `connectNeedsARealReplyThenTheFirstRoomGetsTheAgentAndAStarterPrompt` | Passed |
| Guided setup | Cancel before download, then retry | `cancellingBeforeDownloadsStartSkipsSetupAndPermitsRetry` | Passed |
| Guided setup | Late search result after a choice | `aLateSearchCannotChangeAnExplicitChoiceOrAnEmptyConnectionStep` | Passed |
| Startup | Data folder unusable | `anUnusableDataFolderNeedsNoFallbackDatabase` | Passed |
| Startup | Full disk | `fullDiskOffersRecoveryWithoutMovingAValidLibrary` | Passed |
| Startup | Damaged database, five kinds | `aDamagedDatabaseFailsWithAnErrorNotACrash` | Passed |
| Migration | Older schema opens once | `migratesOnceAndRefusesNewerSchemas` | Passed |
| Downgrade | Newer library | `newerLibraryOffersUpdateWithoutMovingFiles` | Passed |
| Packaging | Release-configuration test bundle | `code-package.log` | Passed |
| Update | New app over old app, library kept | MISSING | Not run |
| Uninstall | What remains and how to remove it | MISSING | Not run |

## 2. Projects and rooms

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Open project | Folder creates project and room | `openingAFolderCreatesAProjectAndARoomAndSelectsIt` | Passed |
| Open project | Only an archived room exists | MISSING | Not run |
| Remove project | Any | MISSING (no control in the app) | Not run |
| Create room | Limits and invalid values | `createValidatesAndKeepsPurposeInstructionsAndLimits`, `limitsValidateNamesAndMessages` | Passed |
| Duplicate setup | Short title | `duplicateCopiesSetupNotConversation` | Passed |
| Duplicate setup | 80-character title, first copy | MISSING; QA-C1 repro | Reproduced defect |
| Duplicate setup | 76-character title, second copy | MISSING; QA-C1 repro | Reproduced defect |
| Archive | Refused while work is queued; restore | `archiveIsRefusedWhileWorkIsQueuedAndRestoreBringsItBack` | Passed |
| Delete | Hide, undo, purge, files kept | `deleteHidesAtOnceCanBeUndoneAndPurgesWithoutTouchingFiles` | Passed |
| Delete | Second room within the undo window | MISSING; QA-C3 repro | Reproduced defect |
| Delete | Room with working agent | `roomWithWorkingAgentCannotBeDeletedAndDeletionKeepsProjectFiles` | Passed |
| Order | Pinned, then recent | `pinnedRoomsComeFirstInUserOrderThenRecentActivity` | Passed |
| Export | Content and senders | `exportKeepsSendersAndContainsOnlyTheConversation` | Passed |
| Export | Write failure, then retry | `writeFailureCancelsQuitAndAllowsRetry` | Passed |
| Export | Title containing "/" in the save panel | MISSING | Not run |

## 3. Composer, messages and versions

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Mentions | One agent addressed | `mentionsAddressOneAgent` | Passed |
| Mentions | Removed while composing | `droppedMentionsAreNotSent` | Passed |
| Edit message | Original kept, branch made | `editingAPromptBranchesAndNeverRewritesTheOriginal` | Passed |
| Edit message | Mention changed from A to B | MISSING; QA-C2 repro | Reproduced defect |
| Edit message | Addressed agent has left | MISSING; QA-C2 repro | Reproduced defect |
| Draft | Per room, cleared when empty | `draftsAreKeptPerRoomAndClearedWhenEmpty` | Passed |
| Draft | Long rejected message, full store | `aRejectedLongMessageKeepsItsUnsentDraft`, `aFullStorePreservesTheDraftAndAllowsOneExplicitRetry` | Passed |
| Draft | Attachments after leaving the room | MISSING; QA-C5 trace | Not run |
| Send | Room switched mid-send | `pendingSendSurvivesSwitchingRoomsWithoutSubmittingTheNextDraft` | Passed |
| Send | Failed sends recoverable | `simultaneousFailedSendsStayRecoverableUntilBothAreReviewed` | Passed |
| Regenerate | New version beside the old | `regenerateAddsANewReplyVersionNextToTheOld` | Passed |
| Dictation | Microphone | None applicable | Out of scope |

## 4. Queue, approvals and file changes

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Pause and resume | Order kept | `longQueueKeepsOrderThroughPauseStopAndQuit` | Passed |
| Stop | Right after sending; during launch | `stopRightAfterSendingIsNotLost`, `stopDuringAgentLaunchDoesNotDeliverAPrompt` | Passed |
| Budget | Turns, tokens and time | `turnBudgetStopsARunawayTask`, `tokenBudgetStopsTheTask`, `deadlineBudgetStopsTheTask` | Passed |
| Approval | Denied edit leaves no file | `approvalCardGatesTheWriteAndDenialLeavesNoFile` | Passed |
| Approval | Expiry | `anUnansweredApprovalExpiresAndTheAgentIsToldNo` | Passed |
| Approval | Outside the project | `changesOutsideTheProjectCanOnlyBeDenied` | Passed |
| Save | External save during publication | `externalSaveDuringPublicationSurvivesAndRelaunchAgrees` | Passed |
| Conflict | Overlapping edits, undo | `overlappingEditsDetectBothAuthorsResolvePreservingUnrelatedEditsAndUndoCleanly` | Passed |
| Activity | Declined blanket-access request | `activityShowsSandboxedCommandsAndBlanketAccessDeclines` | Failed in the baseline; passed three times with a short temporary path (QA-C7) |

## 5. Termination and restoration

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Quit | 230 queued turns: Cancel, then Quit, then reopen | Packaged-app probe | Passed: 230 paused, 1 interrupted, 0 writes |
| Forced kill | 230 queued turns, then reopen | Packaged-app probe | Passed: 230 paused, 1 interrupted, 0 writes |
| Unclean exit | Work is not resent | `anUnexpectedExitIsReportedAndInterruptedWorkIsNotResent` | Passed |
| Agent crash | Failure has a reason | `agentCrashFailsTheTaskWithAReason` | Passed |
| Helpers | Parent killed | `helpersEndWhenTheirParentIsKilled` | Passed |

## 6. Agents, models, gateway and offline use

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Agent removal | History keeps name | `removingAnAgentKeepsATombstoneAndNeverRewritesMessages` | Passed |
| Model file | Unknown file | `anUnknownModelFileIsRefusedWithANextStep` | Passed |
| Download | Cancel, interrupted, mismatch | `cancellingDuringTransferOrVerificationKeepsThePreviousVersionAndAllowsRetry`, `interruptedAndMismatchedDownloadsLeaveNoPartialFile` | Passed |
| Gateway | Token and loopback only | `listensOnLoopbackOnlyAndRequiresAToken` | Passed |
| Gateway | Backend crash | `modelCrashMidTrafficRecovers` | Passed |
| Gateway | Mixed-traffic storm | `manyAgentsMixedTrafficLeavesNothingBehind` (gated) | Passed in my targeted run |
| Bridge | Offline, resumed, revoked | `externalThreadIDsSurviveARestartAndShowWhileOffline`, `aDroppedStreamResumesFromItsCursor`, `aRevokedSignInStopsAndAsksToReconnect` | Passed |
| Live agents | Real accounts and runtimes, 13 gated suites | `Live*Tests` | Out of scope |
| Keychain | Real login Keychain | `writesReadsUpdatesAndDeletesInTheLoginKeychain` (gated) | Not run |
| Room session | Timed soak | `keepOneCoordinatorAliveAcrossRooms` (gated) | Not run |

## 7. Memory, search, activity and settings

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Memory | Provenance, edit, delete | `memoryRecordsKeepProvenanceAndCanBeEditedAndDeleted` | Passed |
| Memory | Expires on, default date accepted | MISSING; QA-C4 trace | Not run |
| Search | Rooms, agents, memories, messages | `searchFindsRoomsAgentsMemoriesAndMessages` | Passed |
| Search | Accented letters, other case | MISSING; QA-C6 repro | Reproduced defect |
| Diagnostics | Secrets removed | `diagnosticsRemoveCredentialsAndTheHomeFolder` | Passed |
| Global shortcut | Invalid and duplicate | `aShortcutNeedsCommandOptionOrControl`, `registeringTwiceTheSameShortcutIsRefusedByMacOS` | Passed |
| Clock | Set backwards | `freshTextAfterTimeCorrection` | Passed |

## 8. Presentation

| Feature | Condition | Test | Result |
| --- | --- | --- | --- |
| Main screens | Default and compact, light and dark | `mainInterfacesInLightAndDark` (40 images) | Passed as a render check only |
| Sidebar | Selected row and dark text readable | MISSING; the offscreen images are inconclusive | Not run |
| Localization | Non-English region formats | MISSING | Not run |
| Spoken VoiceOver review | Person listening | None applicable | Out of scope |

## Gated tests and what they leave open

Benchmarks (`SHADOWCODE_BENCH`) leave speed regressions unguarded in the ordinary suite. The timed session, endurance tests cover leaks that only build up over time. Four real-release install tests cover archive layout changes. The login-Keychain test covers the one path where a real credential is stored.

## SC-142 · Passed on 24 December 2026

The [trial record](SC-142/README.md) covers the 3.0.1 warning, confirmation, recovery with and without a replacement library, and reopening in a 3.0.2 test bundle. Both restored databases matched all 24 tables before launch. The interrupted case matched a direct launch except for timestamps. Actual corruption and partial moves remain untested.
