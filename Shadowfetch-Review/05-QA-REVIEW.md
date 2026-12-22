# ShadowCode: quality assurance review

Reviewer 04: Rebecca Lawson, Director of QA. Round 1.

## 1. Executive summary

ShadowCode handles failure well. Queues, forced termination, damaged databases and competing file saves have specific tests, and those tests pass. The weak area is ordinary use that no one anticipated: a long room name, a corrected mention, or two rooms deleted in a row.

I confirmed seven issues: two P1, three P2 and two P3. One is a test fault rather than a product fault. The worst is that duplicating a room with a long name locks up the app's coordinator permanently. The second sends work to an agent the customer has just removed from the message.

**Initial score: 77 / 100. Recommendation: reject for release until QA-C1 and QA-C2 are fixed.**

## 2. Scoring criteria and initial score

These criteria are locked for later rounds. Checks the owner removed carry no weight. None of my criteria depended on them, so no weight moved.

| Criterion | Weight | Score | Justification |
| --- | ---: | ---: | --- |
| Core workflow correctness | 25 | 19 | Main paths pass. Editing a message can run the wrong agent (QA-C2), and an expiry date can be discarded (QA-C4). |
| Boundaries and unexpected input | 20 | 12 | Damaged data and mangled requests are well covered. A permitted room name hangs the app (QA-C1). |
| State, persistence and recovery | 20 | 17 | 230 queued turns survived Quit and a forced kill. Undo and attachments are lost in ordinary navigation (QA-C3, QA-C5). |
| Automated coverage and regression protection | 15 | 13 | 572 tests. All six product defects sit in conditions with no test. One test depends on its folder path. |
| Empty, loading and error states | 10 | 9 | Startup failure, setup and empty states have tests and renders. |
| Localization and window sizes | 10 | 7 | Compact and dark renders exist. Message search is case-insensitive only for ASCII letters. |
| **Total** | **100** | **77** | |

## 3. Areas inspected

Rooms, duplication, archive, deletion and undo; composer, drafts, mentions and message editing; memory; search; onboarding; startup failure; export; queues; approvals; persistence; test suites, skipped tests and the packaged-app probe.

## 4. Evidence collected

- Read `code-tests.log`, `code-package.log` and `code-window.log`.
- Built a small program against the compiled baseline modules, with a temporary library and home folder and no agents. It ran the real `Coordinator` and `AppModel` for QA-C1, C2, C3 and C6.
- Viewed three rendered screens: the compact light room, compact dark Inbox and compact light recovery screen.
- Compared 572 test names with the features they cover.
- Ran the Open Interpreter suite three times (16 tests passed each time) and the gated gateway storm suite once (4 passed).

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Evidence type |
| --- | --- | --- | --- | --- |
| QA-C1 | P1 | Hang | `ShadowCodeKit/Coordinator/Coordinator.swift:309-318` | Executed |
| QA-C2 | P1 | Wrong recipient | `ShadowCodeApp/Model/AppModel.swift:921-923` | Executed |
| QA-C3 | P2 | Broken undo | `ShadowCodeApp/Model/AppModel.swift:216, 1101-1109` | Executed |
| QA-C4 | P2 | Setting not saved | `ShadowCodeApp/Views/WorkspaceViews.swift:23-43` | Complete trace |
| QA-C5 | P2 | Lost input | `ShadowCodeApp/Views/Composer.swift:171`, `RoomView.swift:17` | Complete trace |
| QA-C6 | P3 | Localization | `ShadowCodeKit/Persistence/Store.swift:836-843` | Executed |
| QA-C7 | P3 | Test reliability | `ShadowCodeKitTests/OpenInterpreterTests.swift:257` | Executed |

Paths are relative to `macos/Sources` or `macos/Tests`.

### QA-C1: Duplicating a room with a long name hangs the app's coordinator

- **Evidence:** a 40-character title copied three times in under a millisecond each. An 80-character title never finished its first copy, and a 76-character title never finished its second. Each run was stopped after 15 seconds.
- **Reproduction:** name a room with 80 characters, which is allowed, and choose Duplicate Setup. With 75 to 79 characters, do it twice.
- **Expected:** a copy with a unique, shortened name.
- **Actual:** an endless loop inside the coordinator actor.
- **Impact:** the actor that handles sending, approving and stopping never returns, so none of those can proceed. The customer must force-quit.
- **Root cause:** the loop appends " 2", " 3" and so on, then cuts the result to 80 characters. The cut removes the number, so the candidate never changes.
- **Smallest complete correction:** build the suffix first, shorten the source title to leave room for it, then join them.
- **Regression test:** duplicate titles of 74 to 80 characters, including multi-byte characters, three times each. Require unique names within the limit.

### QA-C2: An edited message still goes to the agent that was removed

- **Evidence:** I sent "@Ada review the plan", then edited it to "@Bob review the plan". Tasks were created for **both** Ada and Bob. After Ada left the room, editing the message to "@Bob only you" failed with "A selected agent left this room. Review the recipients before sending again."
- **Expected:** the edited text decides the recipients.
- **Actual:** the original recipients are always added. If one has left, the message can never be edited, and the edit sheet offers no recipient control.
- **Impact:** an agent the customer deliberately removed does the work and may ask to change files.
- **Root cause:** `editMessage` passes the stored `message.mentions` unchanged. The composer filters its mentions against the text, but the edit path does not.
- **Smallest complete correction:** keep only stored mentions whose agent name is still in the new text, using the same filter as the composer.
- **Regression test:** edit A to B, remove the only mention, and edit after A has left.

### QA-C3: Deleting a second room removes Undo for the first

- **Evidence:** deleting A and then B replaced A's banner with B's. Undo restored only B, and no banner remained for A.
- **Expected:** each deletion can be undone for 30 seconds, as the confirmation promises.
- **Actual:** A can no longer be restored from the interface and is then purged.
- **Impact:** permanent loss of a conversation inside the promised recovery period.
- **Root cause:** a single `pendingDeletion` value holds the undo state.
- **Smallest complete correction:** keep a list of pending deletions and show the newest, returning to the previous one after Undo or expiry.
- **Regression test:** delete two rooms, then undo twice and require both back.

### QA-C4: A memory's expiry date can be shown but not saved

- **Reproduction:** edit a memory, turn on Expires, leave the suggested date and save.
- **Expected:** the visible date is stored.
- **Actual:** nothing is stored and the memory never expires.
- **Evidence:** the date picker's getter supplies "30 days from now" when no date exists. Only moving the picker writes a value. Save clears the date when the switch is off but never fills it when on, and `saveMemory` adds no default.
- **Impact:** information the customer meant to expire continues to be shared with agents.
- **Smallest complete correction:** assign the default date when the switch turns on.
- **Regression test:** turn the switch on, save without touching the date, reopen and compare.

### QA-C5: Attachments disappear when the customer leaves the room

- **Reproduction:** attach a file, type a message, open Inbox, then return.
- **Expected:** the text and the attachment both remain.
- **Actual:** the text returns and the attachment does not.
- **Evidence:** attachments live only in the composer's view state, which is discarded with the view. The saved draft holds only text and mentions. I found no note of this in the user guide or known issues.
- **Impact:** the message can be sent without the file it refers to.
- **Smallest complete correction:** store attachment references in the draft and mark any that have since gone missing.
- **Regression test:** save and reload a draft with two files, one deleted in between.

### QA-C6: Message search ignores case only for ASCII letters

- **Evidence:** for the message "ÜBERSICHT der Änderungen", searching "ÜBERSICHT" found it, but "übersicht" and "änderungen" found nothing. Room search found "Ärger" from "ärger".
- **Impact:** customers writing in German, French, Spanish, Greek or Russian are told that nothing matches.
- **Root cause:** SQLite's built-in `LIKE` folds only ASCII case.
- **Smallest complete correction:** register a Unicode-aware comparison function, or search a stored folded copy of the text.
- **Regression test:** the four queries above.

### QA-C7: One test fails when the temporary folder has a long path

- **Evidence:** the full suite exits 1 because of this test alone. It expects the whole folder path in the activity log. The app deliberately shows the first 300 characters. The baseline's temporary folder prefix was 270 characters, and the test adds about 70 more. With a shorter temporary folder, the same test passed three times out of three.
- **Impact:** the suite reports failure when the product is correct, which hides real failures.
- **Smallest complete correction:** compare against the same 300-character prefix.
- **Regression test:** run the test with short and long temporary folders.

## 6. Concerns needing verification

- **Sidebar rendering:** in offscreen images, the selected row is a black block without visible text, and dark-mode sidebar text is nearly invisible. The offscreen renderer may be the cause, so check a real window.
- Opening a project may select an archived room, because the first room is chosen without checking its state.
- Opening an existing project that has no rooms may try to add the same folder twice.
- A room title containing "/" may give an unexpected file name in the save panel.

## 7. Preferences and P4 enhancements

- Allow a message that contains only an attachment.
- Offer a way to remove a project from the list.

## 8. Required tests

1. A regression test for each of QA-C1 to QA-C6, and the assertion fix for QA-C7.
2. An app update over an existing library, checking rooms, drafts and settings.
3. Real-window captures of the sidebar in light and dark, with a contrast check.
4. The timed session and endurance tests on a fixed schedule. The storm test passed in my run.
5. Opening a project whose only room is archived.

## 9. Unverified areas

App update and uninstall, non-English region formats, the real login Keychain, long sessions and the real-window sidebar appearance. QA-C4 and QA-C5 are complete code traces; I did not click through them.

Out of scope: real agent accounts, microphones, a second or older Mac, power loss, drive removal, a spoken VoiceOver review and first-time users.

## 10. Initial release recommendation

**Reject.** Fix QA-C1 and QA-C2 first, then QA-C3 to QA-C5. All five corrections are small and local, and the recovery work beneath them is strong. I will rescore against the same criteria once the regression tests run.
