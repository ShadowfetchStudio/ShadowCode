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

## Round 2 (final)

Version `9ab34eae`, 22 December 2026, compared with `111b4ca0`. Same criteria and weights as Round 1.

**Score: 96.5 / 100. Recommendation: approve on quality grounds.** All 18 corrections assigned to me hold. I found two new P3 defects. Both are in older code; no correction caused them.

| Criterion | Weight | Round 1 | Final | What is still missing |
| --- | ---: | ---: | ---: | --- |
| Core workflow correctness | 25 | 19 | 24 | QA-C8 |
| Boundaries and unexpected input | 20 | 12 | 19.5 | QA-C9 |
| State, persistence and recovery | 20 | 17 | 19.5 | No filled library from each older format was updated |
| Automated coverage and regression protection | 15 | 13 | 14 | No GitHub run of this version (0.5); test gaps (0.5) |
| Empty, loading and error states | 10 | 9 | 10 | |
| Localization and window sizes | 10 | 7 | 9.5 | Other region formats were not tried |
| **Total** | **100** | **77** | **96.5** | |

### Remaining deductions

| Points | Reason | What would restore them |
| ---: | --- | --- |
| 1 | QA-C8: opening a known folder can make a second project | The correction and a test |
| 0.5 | QA-C9: Remember fails on a message whose first line is blank | The correction and a test |
| 0.5 | Updating a filled library from each older format is not tested | One stored sample per format, opened by the current app |
| 0.5 | This version has not run on GitHub, because it has not been pushed. That is the owner's decision; with it settled and green the score is 97 | One green run |
| 0.5 | No test opens a known project that has no active room. The confirming click of Delete Template is not tested. The isolation guard exempts whole files, not single lines | Three small tests or changes |
| 0.5 | No screen was checked with another region's dates and numbers | One interface run with a non-English region |

### Results

My runs: the main suites (213 tests), the setup and isolation suites (150 tests), and the approval, Stop, changed-file and two-copy suites (37 tests) five times in all. One of those was with 24 extra busy processes, at a load of up to 27. No test failed. One of three simultaneous runs ended with an error because I had started three builds in one folder; its 37 tests passed. Every run left the owner's folders clean.

| ID | Result | Evidence |
| --- | --- | --- |
| SC-002 | Verified | The table of endings passes. The end is recorded before anything is awaited, and every early return expires its card |
| SC-004 | Verified | A to B, an agent that left, and a renamed agent all pass |
| SC-005 | Verified | Remember, search and the project picker pass. The picture shows the second project's note |
| SC-006 | Verified | 21 files with the last one outside, for both routes, can only be denied. 21 inside files are all shown |
| SC-029 | Verified | Two and three deletions all come back, also after the banner is closed |
| SC-030 | Verified | The test turns the switch on, saves without touching the date and reads it back |
| SC-031 | Verified | Draft files survive. My program also kept a draft that holds only a file |
| SC-040 | Verified | Rooms, memories and conflict records go, the folder stays, and a busy project is refused |
| SC-041 | Verified | The sheet stays open with its text when saving fails |
| SC-053 | Verified | An old message can be remembered. A neighbouring case fails: QA-C9 |
| SC-059 | Verified | My program found accented German in its other Unicode form, Greek and Russian in the other case |
| SC-079 | Verified | Five runs, one under load. No approval reached an agent after Stop |
| SC-080 | Verified | Second agent, manual change, deleted, created and changed again after the warning. In the room and in the Inbox, by click, key and review sheet |
| SC-081 | Verified | The complete check ran 214 app tests in the shipped style and all passed. The CI step runs the project's own script. By reading, it fails on a failed test, an early stop and no tests; I ran its exit-status line alone and it kept the failure. The GitHub step itself has not run |
| SC-087 | Verified | The documented setup clears every live variable in bash and zsh. The person's own home needs a separate consent |
| SC-090 | Verified | Node gets PATH and a temporary home only. The shared folders are left out of the tests. The app still looks there |
| SC-091 | Verified | The listener is bound to this Mac and checked before it starts |
| SC-092 | Verified | The second copy is refused. The first copy's task keeps running and its waiting card can still be approved. My program and a killed holder confirmed the lock |

### New defects

**QA-C8 (P3): opening a known project folder can make a second project, or open an archived room.** `ShadowCodeApp/Model/AppModel.swift:1179-1187`. Round 1 listed both as unverified concerns. Both are now executed.
- Delete the only room of a project, then open its folder again. The app then has two projects with the same name and folder. The approved memory of the first is not shared in the new room, and no message says so.
- With an older archived room and a newer active one, opening the folder shows the archived room.
- Root cause: a known project is reused only if it has a room, and the first room is taken whatever its state.
- Smallest correction: look for the project by folder first. Open its first active room, or make a room in that same project. Setup's folder step (`OnboardingModel.swift:312`) needs the same lookup; that part is from reading.

**QA-C9 (P3): Remember fails when a message's first line holds only spaces.** `ShadowCodeKit/Coordinator/Coordinator.swift:2547`. The message "  ⏎Plan: ship it" gives "Title can't be empty.", although the customer was never asked for a title. Replies are stored without trimming, so an agent can cause this. Nothing is lost, and the note can be typed by hand. Smallest correction: trim the message before taking its first line.

### Not checked

- Real agents and accounts, the login Keychain, and two packaged copies opened side by side.
- An update over a library made by each earlier release, uninstall, and drives that cannot lock.
- Other region formats.
- The GitHub workflow, and the older compiler it uses.
- The speed of non-English search in a very large library.
- I read the coordinator's complete check but did not repeat it. I did not click through the packaged app.

## Final check

Added from the reviewer's own record on 23 December 2026. This score replaces the one above.

Tested at `a0c2166a`, 23 December 2026, in my own copy. `cb4a3862` and `ef06da3b` came during this review. I read `cb4a3862` but did not run it.

**Score: 98/100 (96.5 in Round 2), 98.5 once GitHub passes. Recommendation: approve on quality grounds, if the final complete check passes.**

### Verified

| Item | Result | Evidence |
| --- | --- | --- |
| QA-C8 (SC-103) | **Closed** | After its only room was deleted, the folder kept its project. I opened it with a trailing slash, through `..`, in the other Unicode form, in capitals and through a link: one project and one room each time. An archived room is skipped |
| QA-C9 (SC-104) | **Closed** | Six of my own messages that start with blank lines, direction marks, form feeds or 5,000 invisible characters all give "Plan: ship it" |
| SEC-C20, `ChangeNamesTests` | **Good tests** | With the check for foreign names removed, four of its tests fail |
| `ExistingFileCardTests` | **Pass** | By reading they cover files that are not text, too large or locked, and folders, for OpenClaw, Pi and Open Interpreter |
| UX-C9, `DeclinedChangeTests` | **Works, one gap at `a0c2166a`** | One notice per turn, nobody blamed, a secret in the title is hidden. The agent's reply is kept |
| Helper change in `ApprovalConsentTests` | **Honest** | `reply` now skips ShadowCode's own notices. It still requires the agent's exact answer, and an absent answer fails |

I also put five faults into my copy, one for each correction. Each made at least one of the new tests fail.

- **Gap at `a0c2166a`:** Open Interpreter's refusals still didn't appear in the room. `cb4a3862` corrects it, and tests the case of a request for a whole folder. I found no test for its other refusal, "Change files".

### New findings (all P4, no points taken)

1. **A test can hang instead of fail.** When I removed the refusal, `aChangeThatCannotBeShownIsDeclinedNotAsked` got a card and waited for an answer forever. A real regression would stop the whole run without saying why. Give it a time limit, or stop at the first card.
2. **Titles of an agent's tool calls are stored and shown without hiding secrets.** The approval card, the activity log and the new notice hide them. `Store.recordToolCall` doesn't. Older than these commits. I saw it with a made-up key in a title.
3. **Opening a known folder twice at once makes two rooms** when it has no active room. The project stays one. Older.

### Score

| Criterion | Weight | Round 2 | Final | Missing |
| --- | ---: | ---: | ---: | --- |
| Core workflow correctness | 25 | 24 | 25 | |
| Boundaries and unexpected input | 20 | 19.5 | 20 | |
| State, persistence and recovery | 20 | 19.5 | 19.5 | No filled library from each older format is updated in a test. Format 7 to 8 is |
| Automated coverage and regression protection | 15 | 14 | 14 | No GitHub run (0.5). Small gaps (0.5): the confirming click of Delete Template, an isolation guard that exempts whole files, and finding 1 |
| Empty, loading and error states | 10 | 10 | 10 | |
| Localization and window sizes | 10 | 9.5 | 9.5 | No screen checked with another region's formats |
| **Total** | **100** | **96.5** | **98** | |

### Complete checks (read, not repeated)

- `49554e3e`: every step passed. 667, 244 and 246 tests.
- `dd54dc81`: every step passed. 673, 244 and 246 tests.
- `ef06da3b`: still running when I last looked, no failure so far.

**For the score to hold:** the complete check passes on the final version, including `cb4a3862`. Any product change after that needs its own check.

**Not checked:** real agents and accounts, the packaged app by hand, and how the plain-text notices look.

## Addendum: ef06da3b to 2690ef3f

Added from the reviewer's own record on 23 December 2026. The check it speaks of was stopped because the code changed. The sections after it cover the later commits.

**Score: 98/100. Approve on quality grounds, if the complete check of `2690ef3f` passes.** By reading only. I found no new P0 to P2 and no regression.

### Would the tests catch each fault again?

| Correction | Answer | Why |
| --- | --- | --- |
| PSE-R4-1: a move may replace a file | **Yes** | Exact sentence for Open Interpreter, OpenClaw and ACP, with a text file, a picture, a locked file and a folder. ACP also in 18 combinations of diff, places and input. A free name, a change of capitals and a place outside the project must give no warning |
| PSE-R4-2: "replace all" by exact bytes | **Yes** | The old Swift replacement misses a line feed after a carriage return and part of an emoji. Both are tested byte for byte |
| PERF-C13, SRE-C9: too much text on one card | **Yes** | Repeated files, 40 files of 2 MB and a growing "replace all" are held to the limit, for OpenClaw and Open Interpreter. The reason on the card is checked too |
| PERF-C15: one look for each source | **Yes, by time** | 400 moves must take under 3 seconds of processor time. The complete check needed 0.35 seconds in all. The engineer's note gives over 10 seconds for the old way. I didn't repeat that |
| My finding: a test that could hang | **Closed** | `aChangeThatCannotBeShownIsDeclinedNotAsked` now has a limit of one minute |

### Small gaps (P4, no points taken)

- The move warning for a request of the kind "edit" has its own rule and no test. All ACP cases use "move".
- The limit for one card isn't tested through ACP itself. The shared code is.
- The new message "ShadowCode can't run its program at …" has no test.

### Complete check

Still running when I wrote this. Its ten script checks and the first group of 680 tests passed, including the four new tests. It is **not** counted as passed.

### Score

The half point for small gaps stays. The hanging test is corrected, but the confirming click of Delete Template and the isolation guard's exemptions remain.

| Result | Score | Meaning |
| --- | ---: | --- |
| Complete check passes | 98 | Approve |
| GitHub passes too | 98.5 | |
| Complete check fails | 97 or lower | No approval until it is explained and a full check passes. Severity decides |

## Final: 2690ef3f to dcbed274

Added from the reviewer's own record on 23 December 2026.

**Score: 98/100. Approve on quality grounds.** By reading. I built nothing and found no new P0 to P2.

### Complete check

Every step of `final8` passed on exactly `dcbed274`, and the owner's folders were unchanged. A skipped test is not a pass, so the real numbers are:

| Suite | Listed | Skipped | Ran and passed |
| --- | ---: | ---: | ---: |
| Core | 683 | 31 | 652 |
| App, plain | 244 | 2 | 242 |
| App, in the shipped style | 246 | 3 | 243 |

The skips are tests with real agents and accounts, real installs, the login keychain, long loads and timing measurements. The app tests in the shipped style skip only two timing tests and the setup pictures.

### No test was weakened

Six older expectations changed. Each still compares the whole text and now also requires the line about the folder. Nothing was removed, loosened or newly skipped in the four commits.

### Would the tests catch each fault again?

| Correction | Answer | Why |
| --- | --- | --- |
| SEC-C21: a very long name could show another file | **Yes** | Both sides of the length limit, for OpenClaw, Pi and Open Interpreter, relative and full |
| SEC-C22: ShadowCode's own notes could be cut off | **Yes** | 300 moves can only be denied. 10 or 20 stay approvable with the warning visible. A long reason from the agent may still be cut |
| SEC-C23, CTO-C8: which folder a command runs in | **Yes** | Whole card text for ACP, Pi and Open Interpreter: inside, outside, home, another machine, not said, two folders, not text |
| The move warning for the kind "edit" | **Yes** | My gap from last time is closed. A file moved to itself gives no warning |

### Small gaps (P4, no points taken)

- An ACP command request that has only the agent's own description, and no command ShadowCode can read, can still be approved without the line about the folder. The refusal without any text is older and still there.
- Notes that are too long are not tested through ACP itself. The shared rule is.
- "ShadowCode can't run its program at …" still has no test.

### Score

| Missing | Points |
| --- | ---: |
| No GitHub test run of this commit. The branch runs none | 0.5 |
| Small test gaps: Delete Template's confirming click, the isolation guard's exemptions | 0.5 |
| No filled library from each older format is updated in a test | 0.5 |
| No screen checked with another region's formats | 0.5 |

It becomes 98.5 when GitHub's checks pass on this code.

## SEC-C24: 9ccffd78 and 52cb8547

Added from the reviewer's own record on 23 December 2026. `final9` ended after it was written, and every step passed on `52cb8547`. So the condition is met and the 98 holds.

**98/100 holds if `final9` passes on `52cb8547`.** By reading. I built nothing. No new P0 to P2.

### Would the tests catch each part again?

| Part | Answer | Why |
| --- | --- | --- |
| Only the cut title was shown | **Yes** | The whole address must be on the card, also when a user name hides the server. An address too long for the card can only be denied |
| The CISO's point 1: a field hidden because its value was shown elsewhere | **Yes** | `query` and `to` with the same value both appear |
| Point 2: extra fields beside a command or a change | **Yes** | `url` and `cmd` beside a command, `url` beside a change, `args` sent as text, and text sent with a delete |
| Point 3: places and content that isn't text | **Yes** | Each has its own exact text, and so has "sent no details" |
| Plain http open for goose and Open Interpreter | **Yes, as a setting** | All six proxy names must point to the closed port |
| Open Interpreter's folder must be text | **Yes** | A number can only be denied, with the reason |

### Older expectations

None was weakened.

- **ApprovalConsentTests (CPO-C14):** the meaning changed, and the new one is more truthful. The card says that the agent didn't name a folder and lists the location by itself. The warning about a place outside the project is still required. A second case covers a location inside the project.
- **GooseTests:** "no `HTTP_PROXY`" became "`HTTP_PROXY` is closed". The old line required the fault.
- **OpenInterpreterTests:** two names became six.

### Still untested (P4, no points taken)

1. **The proxy change with the real goose and Open Interpreter.** Their local model is reached over plain http, so they now depend on the exception for this Mac (`NO_PROXY`). The tests check the setting, not that the programs follow it. If one didn't, it would get no answers at all. Nanobot already uses the same settings. One reply from each through the gateway would settle it.
2. **A change whose diff the agent attached itself.** Other input fields are deliberately not listed on that card, and no test records this. The guide's sentence covers only requests that are neither a command nor a change.
3. **Text sent with a move**, and extra fields of a "fetch" request. The shared rule is tested in other cases.

### Score

| `final9` | Score |
| --- | ---: |
| Passes | 98. The missing points are the same four halves as before |
| Fails | No approval until it is explained and a full check passes. Severity decides |

When I last looked, its ten script checks had passed and the Swift tests were running. It is not counted as passed here.
