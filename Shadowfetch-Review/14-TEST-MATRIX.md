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
