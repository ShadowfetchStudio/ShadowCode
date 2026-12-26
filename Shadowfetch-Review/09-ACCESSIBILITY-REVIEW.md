# ShadowCode · 25 December 2026 · Accessibility · Amelia Foster

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

## Round 2 · Amelia Foster · Independent accessibility check

**90/100, up from 81.** The unchanged rubric gives 23/25 for names and semantics (+4, distinct approval actions), 17/20 for keyboard and focus (+2, shortcut isolation and activation), 17/20 for legibility and sizing (+2, compact project labels), 14/15 for motion and non-color cues (unchanged) and 19/20 for feedback and recovery (+1, actionable local-file guidance).

**Original P2 verified in the reported scenario.** In scratch/board25/sc/after/conflict-compact-dark.png and conflict-default-light.png the two links now identify OpenCode and Hermes. Under macos/, Sources/ShadowCodeApp/Views/InspectorView.swift:41–50,81–97 preserves IDs, names each request and numbers repeats. Sources/ShadowCodeKit/Persistence/Store.swift:1500–1507 redacts the stored title. Tests/ShadowCodeAppTests/BoardWorkflowTests.swift:132–152 presses both hosted controls via ScreenText.swift:26–35 and asserts their distinct targets, retained pending requests and no private detail. A third simultaneous request tests name uniqueness at the helper level. Reviewed scratch/board25/logs/sc-ui-check:12–26 and sc-ui-shipped:7–21,34. Each run passed the same seven cases with exit zero despite a worker-exit diagnostic. sc-images1:9–13 records 84 renders.

**Challenge to UX.** Both new projects-compact renders show whole action names. Tests at BoardWorkflowTests.swift:84–130 establish model text, simulated progress, checksum failure and button widths. The compact Models capture still ends above the actions, so it cannot establish discoverability by keyboard or spoken feedback. Settings tabs and sidebar symbols remain faint or absent in synthetic dark renders. Check a frontmost window before redesigning native controls or certifying contrast.

**VERIFICATION INCOMPLETE.** The compact callback at RootView.swift:169–185 closes the overlay. The hosted test omits that callback. Its setter also writes the inspector preference (Model/AppModel.swift:215–216,236–238). Test activation and focus on the intended card, resize and relaunch behavior, VoiceOver reading order, long labels, enlarged text and Reduce Motion in a key window. No live session or additional app was launched in this review.

### Independent recheck · 88d1f88a

- **SC25-13 verified for the tested states.** The first candidate dimmed unavailable cards below 4.5:1 (sc-app1:417–458 and sc-shipped1:403 onward). OnboardingView.swift:134–140,165–186 keeps native disabled semantics and changes opacity only during a press. BoardWorkflowTests.swift:155–169 checks accessible names, help and press availability for AutoGPT, OpenHands, Grok Bot and Hermes. sc-tile2:32–40 and sc-tilestyle2:7–15 pass both tests in each style. InkTests.swift:586–625 still requires every badge in both appearances and both selection configurations to reach 4.5:1 and stay below 12:1. Earlier screenshots predate this fix.
- **SC25-10 verified for guidance and failure handling.** The first candidate lost the tested retry phrase (sc-app1:378–385). ModelsView.swift:38,94–97,124–155 restores it while retaining local-file recovery, progress and conditional downloads. sc-model2:17–53 and sc-modelstyle2:7–43 each pass 15 tests, including light and dark instruction contrast, simulated verification and a real wrong-file rejection. InkTests.swift:410–435 still requires the phrase and at least 4.5:1 contrast. Git confirms unchanged InkTests, ScreenText and StartupFailureTests versus 2b883589. No weakened expectations found.

These targeted results leave the score and live VoiceOver checks unchanged. Successful large-model import remains unverified.

## Independent intake

# 08 · Amelia Foster · Accessibility · ShadowCode 2b883589

1. **Summary.** Conflict review identifies both agents and marks changes with signs as well as color. The inspector loses that distinction exactly where the user chooses a request.
2. **Initial judgment 81/100, weight 5%.** Fixed criteria for this and subsequent rounds are unambiguous control names and semantics 19/25, keyboard and focus continuity 15/20, legibility and scalable layout 15/20, motion and non-color cues 14/15, accessible task feedback and recovery 18/20. The duplicate labels cost points. Focus, constrained layouts and state feedback lack end-to-end proof. Coverage is a separate gate.
3. **Inspected.** Mac room, pending approvals, compact inspector, conflict sheet, diff, shortcuts, rendering and contrast tests.
4. **Evidence.** Reviewed synthetic renders in scratch/board25/sc/first, specifically work-compact-light.png, conflict-compact-dark.png, conflict-default-light.png and conflict-review-compact-dark.png. Reviewed scratch/board25/logs/sc-images showing 2 shipped-style render tests passed. No personal VoiceOver session. Under macos/, Sources/ShadowCodeApp/Views/InspectorView.swift:404–405,594–615 gives diff text and agent choices. RootView.swift:169–179 respects Reduce Motion and provides Escape. Tests/ShadowCodeAppTests/InkTests.swift:119–133 defines a 4.5 contrast threshold. No full-suite conclusion from the in-progress baseline.
5. **Confirmed P2 · ambiguous pending approval links.** Reproduce with Tests/ShadowCodeAppTests/SnapshotTests.swift:219–243, two agents editing notes.md. In both conflict renders, Waiting for you contains two identical “Edit notes.md” links. InspectorView.swift:38–45 uses the same title for both, with only a different target ID. Users must navigate to each card to discover its requester. The links should identify their intended request before activation. This does not prove a wrong approval or a VoiceOver failure.
6. **Check further.** At 820×560 the overlay covers Review and Approve Once. RoomView.swift:315–335 scrolls without explicitly dismissing the panel. Test whether focus follows and Escape works from the selected control. The overlay itself is intentional.
7. **Correct.** Include agent and stored redacted title in visible and accessible link names, with a stable distinguishing detail if these still collide. Preserve target IDs and avoid exposing raw request text.
8. **Tests required.** Repeat same-file conflicts including long names, keyboard-only and VoiceOver link navigation, verify each destination, dismissal and focus return, no implicit approval. Repeat shipped-style light, dark, stronger contrast, enlarged text and reduced motion checks.
9. **Unverified.** Live assistive audio, rotor order, keyboard completion and recovery after a denied request, motor targeting, full contrast sweep, enlarged text and macOS version parity. No timed media in these screens.
10. **VERIFICATION INCOMPLETE.** Hold release pending correction, independent retest and manual checks.

---

## Earlier board record

# 09 · Accessibility review · ShadowCode for Mac

Reviewer 08, Amelia Foster, Accessibility Engineering Director. Round 1, baseline commit 92eb5ffc. Paths are under `macos/Sources/ShadowCodeApp/`.

## 1. Executive summary

The static accessibility work is good: native controls, thorough labels, spoken diff rows, menu commands for most actions and Reduce Motion support. The weak part is change over time. The app never tells VoiceOver that anything happened.

**Who would struggle, and what removes the barrier?**

| Customer | Barrier | What removes it |
|---|---|---|
| Blind developer using VoiceOver | No spoken cue for an approval request, a finished or failed reply, or a failed check. An unanswered approval is denied after 15 minutes by default | Announce those events (C1) |
| Same person, answering in time | The countdown reads as a label with no time (C2) | Expose the remaining time as the value |
| Same person, mentioning an agent | Suggestions open and change silently, and Return changes meaning (C3) | Announce the count and the highlighted agent |
| Keyboard-only developer | The documented Deny shortcut does not respond to the Delete key (C4). ⌘Z in the message box can revert a file instead of typing (C5) | Fix the key and scope the shortcut |
| Low-vision developer in light mode | Orange warnings are 2.31:1 and the message placeholder is 1.88:1 (C6) | Darker semantic inks |

Score: **66 / 100**. Recommendation: **reject for release until C1 to C6 are closed**.

## 2. Scoring criteria (locked) and initial score

Scope note: spoken review by a person is out of scope by the owner's decision. It has no weight here. Its share of criterion 1 was reassigned to what the accessibility tree and source can show.

| # | Criterion | Weight | Score | Why |
|---|---|---:|---:|---|
| 1 | Names, roles and values in the accessibility tree | 20 | 16 | Labels are thorough. Three countdowns lose their value, tool status is misnamed |
| 2 | Status changes and errors announced | 20 | 6 | No announcement call exists. Points are for system alerts and a labelled Inbox badge |
| 3 | Keyboard completion and shortcut safety | 20 | 14 | Broad menus and shortcuts. Deny is dead, ⌘Z collides, ⇧⌘C is declared twice |
| 4 | Contrast (4.5:1 text, 3:1 non-text) | 15 | 9 | Primary text passes. Orange, green and tertiary text fail in light mode |
| 5 | Meaning without colour | 10 | 9 | Diffs say Added and Removed, states carry words. Tool rows rely on a symbol |
| 6 | Reduce Motion, Reduce Transparency, Increase Contrast | 8 | 7 | Reduce Motion honoured. Colours are system colours with no stronger custom inks |
| 7 | Text size and target size | 7 | 5 | System text styles, but captions down to 10 pt and some small borderless icons |
| | **Total** | **100** | **66** | |

## 3. Areas inspected

Room, composer, find bar, sidebar, inspector, approval card, diff rows, conflict and undo banners, Mission Control, Companion, Quick Chat, Inbox, Activity, Memory, command palette, Settings, Add Agent (most of it), menus, notifications. Partly read: onboarding. Searched but not read in full: Agents, Models, Grok setup, room editor, runtime install.

## 4. Evidence collected

- Baseline images viewed: room (light default, dark compact) and Inbox (light default). Pixels sampled from them.
- Search of the app, kit and app-shell sources for announcement and accessibility notification calls: none.
- Existing tests filtered by Accessibility, Contrast and Onboarding: 6 tests in 1 suite passed.
- Standalone fixtures that repeat the product's declarations, without launching the product:
  - accessibility tree of a timer text with a label, and of the status symbols
  - key events sent to an in-process window containing a text editor and the same shortcut buttons
  - WCAG ratios for resolved system colours
- **Refuted:** the near-black sidebar rows and black selection in the baseline images. A plain system sidebar with no ShadowCode code renders the same way through the same capture method. This is a capture artefact, not a product defect.

| Colour on white, light mode | Ratio | On dark text background |
|---|---:|---:|
| System orange | 2.31 | 7.47 |
| System green | 2.22 | 8.25 |
| Tertiary label | 1.88 | 2.26 |
| Secondary label | 3.95 | 5.89 |
| System red | 3.57 | 4.86 |

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Summary |
|---|---|---|---|---|
| A11Y-C1 | P1 | Announcements | `Model/Notifications.swift:104` and all of the app | No event is announced to VoiceOver |
| A11Y-C2 | P2 | Values | `Views/InspectorView.swift:131`, `Views/RootView.swift:205`, `Views/Companion.swift:367` | Countdown labels hide the time |
| A11Y-C3 | P2 | Announcements | `Views/Composer.swift:274`, `Views/WorkspaceViews.swift:108` | Suggestion and palette highlights are silent |
| A11Y-C4 | P2 | Keyboard | `Views/InspectorView.swift:167` | Documented ⌘⌫ Deny does not respond to the Delete key |
| A11Y-C5 | P2 | Keyboard | `Views/InspectorView.swift:471` | ⌘Z while typing reverts a resolved file conflict |
| A11Y-C6 | P2 | Contrast | several, listed below | Warning and hint text fails in light mode |
| A11Y-C7 | P3 | Names | `Views/RoomView.swift:470` | Tool status symbols read as "Selected" and "Dotted Circle" |

### A11Y-C1 · P1 · Nothing is announced
- **Evidence:** no `AccessibilityNotification` or `NSAccessibility.post` in any app source. `Notifications.swift:104` returns early when the app is active, and notifications are off by default (line 75).
- **Reproduction (code trace):** default settings, app in front, VoiceOver focus in the message box. An agent asks to edit a file. The card appears at the end of the conversation and the badge changes. No announcement or notification is posted. After 15 minutes the request is denied.
- **Expected:** a short announcement for a new approval, its expiry, a finished or failed reply, find results, and check results in Add Agent.
- **Actual:** silence. The user has to go looking.
- **Impact:** the core loop, ask then approve then read, cannot be followed without repeated manual checking.
- **Root cause:** foreground feedback was designed for sight only. The comment says the badge and room already show the change.
- **Correction:** one announcer fed by the same planned events as notifications, active when the app is in front. Approvals at high priority. Coalesce, and never announce streaming text.
- **Regression test:** inject a recording announcer. Assert exactly one message for a new approval, a finished reply, a failed reply and an expiry, and none for streamed chunks.

### A11Y-C2 · P2 · Countdown without the time
- **Evidence:** executed. With the label, the tree reads "Time left before it is denied automatically" and no time. The same text without a label reads "9:59".
- **Expected:** label plus remaining time. **Actual:** label only, on the approval, delete-undo and model-queue timers.
- **Impact:** a timed decision without knowing the time left.
- **Root cause:** `accessibilityLabel` on text replaces its content.
- **Correction:** keep the label and add an `accessibilityValue` with the remaining time or the end time.
- **Regression test:** walk the tree of an approval card with a known expiry and assert that the time is present.

### A11Y-C3 · P2 · Silent suggestion lists
- **Evidence:** code trace. Focus stays in the text view while ↑ and ↓ change only `highlighted` (Composer 324 to 343). Return then inserts a suggestion instead of sending. The palette uses the same pattern.
- **Reproduction:** type `@`, press ↓, press Return. Nothing reports that a list opened or which agent was chosen.
- **Expected:** count and highlighted item spoken. **Actual:** only a selected trait on an unfocused element.
- **Root cause:** the selection moves without a focus change or an announcement.
- **Correction:** announce "3 agents, Name" on open and the name on each move, using C1's announcer. Do the same for the palette and its result count.
- **Regression test:** drive `handle(.down)` with a recording announcer and compare messages.

### A11Y-C4 · P2 · Deny shortcut does not work with the Delete key
- **Evidence:** executed with the same button declaration. A real Delete key event carries character 0x7F. The button did not take it, with or without text focus. It took a synthetic 0x08, and the ⌘Y control worked in every case.
- **Expected:** ⌘⌫ denies, as the tooltip and README say. **Actual:** no response.
- **Impact:** keyboard users can approve by shortcut but not refuse.
- **Root cause:** `KeyEquivalent.delete` is 0x08 and is not matched to 0x7F for buttons inside a view.
- **Correction:** do not simply make ⌘⌫ work, because it is also "delete to start of line" in the message box. Move Deny to a menu command with a key that text editing does not use, and update the help and README.
- **Regression test:** send the real key code and character to a hosted card, once with the composer focused and once without.

### A11Y-C5 · P2 · ⌘Z reverts a file while typing
- **Evidence:** executed. With a text editor focused, the window's button took ⌘Z before the editor. `undoLastConflictResolution` then rewrites the file on disk. The offer is reloaded from saved history at launch (`Model/AppModel.swift:501`) and has no dismiss button.
- **Reproduction:** resolve a conflict, type a message, press ⌘Z to undo a word.
- **Expected:** the word is undone. **Actual:** the file resolution is undone.
- **Mitigation already present:** the undo preserves unrelated edits and is recorded in Activity.
- **Root cause:** a window-wide text-editing shortcut. The delete banner avoids this on purpose (`RootView.swift:208`).
- **Correction:** remove the shortcut from the banner button and add a dismiss button.
- **Regression test:** with the composer focused and the banner visible, send ⌘Z and assert that no undo call reaches the coordinator.

### A11Y-C6 · P2 · Low-contrast text in light mode
- **Evidence:** computed ratios above. Sampled placeholder pixels: 1.88:1 light, 2.25:1 dark.
- **Where, orange text (2.31):** `InspectorView.swift:151,157`, `RoomView.swift:370,644`, `Companion.swift:316,344`, `AddAgentWizard.swift:274,395,622`, `AgentsView.swift:249`, `RuntimeInstallPanel.swift:70`, `OnboardingView.swift:183,279,343,345,404`.
- **Where, green text (2.22):** `ModelsView.swift:106,169`, `OnboardingView.swift:182,257,278`.
- **Where, tertiary text (1.88):** `Composer.swift:214,291`, `RoomView.swift:474`. The placeholder is the visible explanation for a disabled Send button.
- **Expected:** at least 4.5:1. **Impact:** the least readable text carries the warnings.
- **Root cause:** vivid system colours used as text ink.
- **Correction:** add warning, success and hint inks with light and dark values of at least 4.5:1. Keep vivid colours for symbols that have text beside them.
- **Regression test:** compute the ratio of each ink against window and text backgrounds in both appearances.

### A11Y-C7 · P3 · Misnamed tool status
- **Evidence:** executed. `checkmark.circle` is exposed as "Selected" and `circle.dotted` as "Dotted Circle".
- **Expected:** "Completed", "In progress", "Failed". **Impact:** misleading history in the tool log.
- **Correction:** hide the symbol and add the status as the row's value, as the plan list already does (`InspectorView.swift:101`).
- **Regression test:** assert the row value for each status.

## 6. Concerns needing verification

1. ⇧⌘C is declared on both the conflict banner and the approval card (`InspectorView.swift:161,456`). Both open the same conflict in the usual case. The outcome with two conflicts was not tested.
2. Secondary labels measure 3.95:1 in light mode, sampled in empty states and the 10 pt status line. This is Apple's own colour, so it is listed here and not as a defect.
3. Messages have no heading or rotor structure, so moving between replies in a long room may be slow.
4. Find reports "Not found" only on screen. It should be covered by C1.

## 7. Preferences and P4

- An in-app text size control for conversations.
- Larger hit areas for the small borderless chevrons and remove buttons.
- Header traits on the remaining sheet titles.

## 8. Required tests

- The regression tests listed for C1 to C7.
- An accessibility-tree walk of every baseline fixture that fails on an unnamed control.
- A contrast test over semantic inks.
- Keyboard-event tests with the composer focused for every window shortcut that text editing also uses.

## 9. Unverified areas

Full reading of Agents, Models, Grok setup, room editor and runtime install views. Rendered Increase Contrast and Reduce Transparency states. An end-to-end keyboard run in the packaged app: the results for C4 and C5 come from fixtures that hosted the same button declarations.

Out of scope: spoken VoiceOver review by a person, first-time human users, paid agent accounts.

## 10. Initial release recommendation

**Reject.** One P1 and five P2 defects are open. All have contained corrections, and C1 to C3 share one small component.

## Round 2 (final)

Version 9ab34eae. Same criteria and weights as Round 1. Score: **93 / 100** (Round 1: 66). No decision that belongs to the owner costs points here.

| # | Criterion | Weight | Round 1 | Round 2 | What is still missing |
|---|---|---:|---:|---:|---|
| 1 | Names, roles and values | 20 | 16 | 19 | Icon-only menus carry the label "More" or "filter" and the right words only as a title. Which one VoiceOver speaks is not known |
| 2 | Status changes and errors announced | 20 | 6 | 18 | Results of several setup steps are silent (A11Y-R2-1) |
| 3 | Keyboard completion and shortcut safety | 20 | 14 | 19 | No complete keyboard-only run in the packaged app |
| 4 | Contrast | 15 | 9 | 14 | Small secondary text with facts, such as the time left on a request, is 3.84:1 in light mode |
| 5 | Meaning without colour | 10 | 9 | 10 | |
| 6 | Reduce Motion, Reduce Transparency, Increase Contrast | 8 | 7 | 7 | Increase Contrast and Reduce Transparency were never drawn and looked at |
| 7 | Text size and target size | 7 | 5 | 6 | The explanation under Approve Once is about 10 pt |
| | **Total** | **100** | **66** | **93** | |

### Evidence
- My own run: `fix-test.sh sc-core` with the approval key, announcer, ink, interface, setup and approval warning suites. 85 tests passed (3 engine, 82 app), exit 0. The owner check was clean.
- The coordinator's complete check of this version: 619 engine and 212 app tests passed in the ordinary style, 214 app tests passed in the shipped style (SDK stamp 15.0).
- I measured pixels in the shipped-style pictures and computed the ink ratios again.
- Element listings made by an earlier checker in both styles. I read them and did not make them again.

### Results

| ID | Result | Evidence |
|---|---|---|
| SC-007 | VERIFIED | One press plus 14 repeats answers one request, for Approve and Deny, in a room and the Inbox. Double presses, quick clicks, the review sheet and the conflict sheet are covered |
| SC-010 | VERIFIED | A request, a finished reply, a failure and an expiry are each spoken once. Streamed text is never spoken. Find and the Add Agent check are spoken. Setup results outside this correction are A11Y-R2-1 |
| SC-032 | VERIFIED | Command-Z stays with the text while the banner is shown. Undo stays in the inspector after the banner is closed |
| SC-034 | VERIFIED | Command-D denies with and without the message box focused. Command-Delete stays with the text |
| SC-035 | VERIFIED | Ink tests pass in both styles. The waiting hand on the selected row measures 4.71 light and 6.55 dark in the shipped-style pictures. In a focused list it takes the selected-text colour, which is tested |
| SC-036 | VERIFIED | The time left is the spoken value |
| SC-037 | VERIFIED | Mention list and palette speak the count, the first name and each move |
| SC-074 | VERIFIED | In the shipped style a tool row is text with the value Completed, In progress, Failed or Waiting. Room rows say Pinned, Paused and Archived. The agent's picture in a memory's details is now hidden. That one line was checked by reading; no test covers it |
| SC-080, the warning | VERIFIED | The alert's title and message are in the accessibility tree. Return and Escape leave the request waiting. Command-Y never picks Approve Anyway, and a press made too early asks again |
| SC-092, the message | VERIFIED BY TRACE | The test covers the refusal and that no repair is offered. By reading: a heading, plain text in the primary colour and two named buttons. It says where to look and what to do. Command-Q works. I did not draw this screen |

### New defect

**A11Y-R2-1 · P3 · The result of several setup steps is not announced.** Not caused by a correction.
- **Where:** `GrokBotSetupModel.swift:53-84` with `GrokBotSetupView.swift` (`status`), `BridgeModel.swift:141` with the T3 Code sheet, `OnboardingView.swift` (`status`), `RuntimeInstallPanel.swift` (`status`, failure set at `AppModel.swift:460`), and the damage screen in `RootView.swift` (`recovery.result` and `recovery.note`).
- **What happens:** the person presses Test Connection for Grok Bot. The state goes from testing to connected or failed, and only text on the screen changes. The same happens after the T3 Code connection test, after agents connect in first setup, when a download fails, and when a library copy was or was not restored. A VoiceOver user has to search for the answer.
- **Evidence:** complete trace. None of these files calls the announcer, and none of these results is sent through the planned events or an alert. The Add Agent and agent profile checks do call it.
- **Smallest correction:** call the existing announcer once when each of these states becomes final. The damage screen has no app model, so it needs an announcer of its own.
- **Test:** a recording announcer, one message for each final result.

### Remaining deductions
Seven points: 2 for A11Y-R2-1, and 1 each for menu names, the missing keyboard run, small secondary text, the undrawn display settings and the 10 pt explanation.

These cost nothing: link buttons that do not change while pressed, code words under a yellow accent, and the dotted "working" symbol of a chosen thread in a list without the keyboard (2.79, measured by the engineer; its name is spoken).

### Not checked
- Speech. Nobody listened to VoiceOver; attributes and recorded announcements were read.
- A keyboard-only run of the packaged app, and the outcome of Shift-Command-C with two conflicts.
- Increase Contrast, Reduce Transparency, and accent colours other than this Mac's.
- The picture of the "already open" message.
- The accessibility tests on GitHub: this version has not run there. I hold no points for it.

### Recommendation
**Approve for release from the accessibility side.** All my Round 1 defects are closed and none was reopened. A11Y-R2-1 is a P3 and can follow in the next update.

## After Round 2

Version e18b7b44, compared with 9ab34eae. Same criteria and weights. Score: **95 / 100** (Round 2: 93, Round 1: 66). No open P0, P1 or P2 from accessibility.

| # | Criterion | Weight | Round 1 | Round 2 | Now | Why |
|---|---|---:|---:|---:|---:|---|
| 1 | Names, roles and values | 20 | 16 | 19 | 19 | The new controls are named. Two icon menus are still unclear |
| 2 | Status changes and errors announced | 20 | 6 | 18 | 19 | Setup results are spoken, except when they end behind another app |
| 3 | Keyboard completion and shortcut safety | 20 | 14 | 19 | 19 | The new controls work with Space. No complete keyboard run |
| 4 | Contrast | 15 | 9 | 14 | 14 | Captions and the time left now pass. Larger instructions do not |
| 5 | Meaning without colour | 10 | 9 | 10 | 10 | |
| 6 | Reduce Motion, Reduce Transparency, Increase Contrast | 8 | 7 | 7 | 7 | Increase Contrast was drawn for the first time and showed a fault |
| 7 | Text size and target size | 7 | 5 | 6 | 7 | See the scoring note |
| | **Total** | **100** | **66** | **93** | **95** | |

**Scoring note.** The point in criterion 7 corrects my own Round 2 scoring. It is not an improvement in the product. I took it because the note under Approve Once is about 10 points. That is the size of the system's caption style on macOS, and no rule sets a larger one. The product itself earned one point, in criterion 2.

### Results

| ID | Result | Evidence | Limits |
|---|---|---|---|
| SC-109 | VERIFIED while ShadowCode is in front | The recording-announcer tests pass: first setup, Grok Bot, T3 Code test, failed download and library repair each speak one message per result. By reading: every result is set and spoken in one place, and a cancelled or replaced check says nothing | The T3 Code result normally ends while the browser is in front, and is then lost: A11Y-R3-1. Successful installs have no test |
| SC-035, second part | VERIFIED for captions and the time left | I measured 24 screens in the shipped style, light and dark. Every caption that explains, and the time left on a request, is at least 4.5:1. They were 3.3 to 3.8:1 in light mode | Explanations above caption size, and the title of a request, keep the system grey: A11Y-R3-2 |
| SC-113, Show All | VERIFIED for name and keyboard | Button named "Show All". With the focus on it, Space shows all notes | See the keyboard limit below |
| SC-114, Locate | VERIFIED for name and keyboard | Button named "Locate Pi…". Space opens the file choice once. The result of the check is spoken | The real file panel was not opened. I checked access only, not every agent |
| SC-115, Report a Problem | VERIFIED for name and keyboard | Button named "Report a Problem". Space opens the help address once | The address was caught, not opened |

**Spoken twice, or without being asked?** I found neither. "Pi is installed." followed by "Pi: Connected." are two results. An agent that waited for a model speaks when it connects after the download the person started. Closing setup silences its remaining checks. I traced every announcement call in the app.

### New defects

**A11Y-R3-1 · P3 · The T3 Code connection result is lost when the browser is in front**
- **Where:** `Model/Announcer.swift:32` and `:58`, used by `Model/BridgeModel.swift:144` and `:152`.
- **What happens:** the connection test opens the sign-in page in the browser, and the person answers there. ShadowCode never brings itself forward. The announcer drops any message while another app is in front, and no notification replaces it. So the usual result, passed or failed after sign-in, is not spoken. The same happens to an agent download if the person switches apps while waiting.
- **Evidence:** a message given in the background was not spoken after the app came forward again (run). The sign-in path is a complete trace. The tests miss it because they always say that the app is in front.
- **Who is affected:** VoiceOver users. The result is on screen when they return.
- **Correction:** keep the last setup result and speak it once when ShadowCode comes forward. Test with the app in the background, then in front.

**A11Y-R3-2 · P3 · Larger instructions and the title of a request are still 3.3 to 3.4:1 in light mode**
- **Where, what to do after a failure:** `ModelsView.swift:97`, `MissionControlView.swift:528,566`, `RuntimeInstallPanel.swift:73`, `AddAgentWizard.swift:652`.
- **Where, what will happen or cost:** `AddAgentWizard.swift:326` (the test may be billed), `RoomView.swift:559`, and the introductions in setup, Agents, Models and Add Agent.
- **Where, the request:** `InspectorView.swift:150`, the line that says what the agent wants to do, 3.41:1 at caption size.
- **Evidence:** measured on the drawn screens, except `ModelsView:97`, `RuntimeInstallPanel:73`, `AddAgentWizard:326` and `:652`, `RoomView:559` and `MissionControlView:528`, which use the same grey and were read. Dark mode passes.
- **Not a failure of SC-035**, which named captions only. The colour is the system's own.
- **Correction:** use the hint ink for these lines. Times, counts, names and paths can stay.

**A11Y-R3-3 · P3 · With Increase Contrast, some words get harder to read**
- **Where:** `Views/Inks.swift` (`InkColors.ink`), seen on the model boxes in Models.
- **What happens:** the system makes the boxes stronger, but the app's own inks stay the same. In light mode "Runs well on this Mac" falls to 3.88:1 and the licence and source links to 3.95:1. In dark mode the links fall to 3.69:1. All pass with the setting off.
- **Evidence:** drawn with SwiftUI's own increased-contrast switch in the shipped style. I did not change the Mac's setting, so the exact numbers may differ. In the code, the inks have only a light and a dark value.
- **Correction:** give the inks a stronger value for the two high-contrast appearances, and repeat the ink tests with the switch on.

### Remaining deductions

| Points | Reason | Can work in this code remove it? |
|---:|---|---|
| 1 | Two icon menus expose "filter" or "More" as their label and the right words only as the title: the Inbox room filter (seen again now) and the thread actions in Mission Control (seen in Round 2) | **Yes.** Setting `accessibilityLabel` on the menu or its icon does not help; I tried both. An `NSImage` made with the words as its accessibility description gives the right label; I tried that on the room filter's design. Memory's Export menu should be checked too |
| 1 | A11Y-R3-1 | **Yes.** Keep the result until the app is in front |
| 1 | No complete keyboard-only run of the packaged app | **No.** It needs one recorded run of ask, approve, review, deny and conflict in the packaged test app |
| 1 | A11Y-R3-2 | **Yes.** Use the existing hint ink on the listed lines |
| 1 | A11Y-R3-3. Reduce Transparency was also not drawn | **Yes** for the inks. Reduce Transparency needs a look at the running app. The code uses only system materials there, so I expect no fault |

### Limits
- Nobody listened to VoiceOver. I read the elements and the recorded announcements.
- For the new controls I put the focus on each button in a hidden window and pressed Space. The Tab order could not be tested that way: no button in that window could be reached with Tab, old or new.
- System buttons and accent swatches also gave low readings in my scan. I did not count them: the system draws the buttons, the scan reads thin or disabled labels too low, and each swatch has a name.
- The sidebar and the pages inside the main window did not respond to the increased-contrast switch, so they are not covered by A11Y-R3-3.

### Recommendation
**Approve for release from the accessibility side.** The three new defects are P3. Four of the five points can be won back in the code.

### Last batch, checked at be3790e4

Score: **98.5 / 100** (95 before this batch). Recommendation: **approve**. No open P0, P1 or P2 from accessibility.

| Item | Verdict | Evidence |
|---|---|---|
| A11Y-R3-1, `17abb758` | VERIFIED | I ran the whole T3 Code sign-in against a local stand-in server, with another app in front from the moment the browser opened. Nothing was spoken there. "Connection test passed." was spoken once on return, and not again on a second return. Requests and finished replies are still not repeated |
| A11Y-R3-2, `e8439a8c` | VERIFIED | I repeated my scan of 24 screens and added the edit sheet, a failed install and a failed model. Every line I listed that these screens show is now 4.5:1 or better, light and dark, including the title of a request. The billing notice and OpenClaw's next step were read in the code. They use the same ink |
| A11Y-R3-3, `9999bd38` | VERIFIED with simulated settings | The words on the model boxes, 3.69 to 3.95:1 before, are 4.5:1 or better in light and dark. On a badge's own wash the stronger inks are 6.75:1 or better (calculated). One small remainder is A11Y-R4-2 |
| Icon menus, `422a30ea` | VERIFIED | The labels are now "Room filter, All Rooms" and "More actions for this thread". The thread menu's symbol still draws normally |

**Regressions in ordinary light and dark:** none found. Comparing the two scans, no text became fainter. With Increase Contrast off, the ordinary and the translucent system appearances still get the ordinary inks. The project's ink, announcer, connection and menu tests passed in the shipped style (33 tests).

**Reduce Transparency**, drawn for the first time: with the setting simulated, the floating inspector gets a solid background and all its text is 4.5:1 or better, light and dark.

#### New findings

**A11Y-R4-1 · P3 · The explanations on empty pages are still 3.34:1 in light mode**
- **Where:** the descriptions in the empty pages, for example `ActivityInboxMemory.swift:310` ("Requests to change files…") and `:402`, `MissionControlView.swift:572` ("Add a project in T3 Code, then choose Refresh.") and `QuickChat.swift:119`.
- **Evidence:** measured in the Inbox, Memory and an empty room. The others use the same system style and were read. Dark mode passes.
- **Note:** older than this batch. My earlier scan showed it and I did not report it, so it is not a fault in the correction. The colour is the system's own.
- **Correction:** use the hint ink for these descriptions.

**A11Y-R4-2 · P4 · Numbers in a code block in Quick Chat are 4.26:1 in dark mode with Increase Contrast**
- **Evidence:** drawn and measured with the simulated setting. They are 4.66:1 with it off. Not caused by the new inks: the block gets lighter.
- **Correction:** a slightly lighter strong value for numbers in code. No points taken.

#### Score

| # | Criterion | Weight | Before | Now |
|---|---|---:|---:|---:|
| 1 | Names, roles and values | 20 | 19 | 20 |
| 2 | Status changes and errors announced | 20 | 19 | 20 |
| 3 | Keyboard completion and shortcut safety | 20 | 19 | 19 |
| 4 | Contrast | 15 | 14 | 14.5 |
| 5 | Meaning without colour | 10 | 10 | 10 |
| 6 | Reduce Motion, Reduce Transparency, Increase Contrast | 8 | 7 | 8 |
| 7 | Text size and target size | 7 | 7 | 7 |
| | **Total** | **100** | **95** | **98.5** |

#### Remaining deductions

| Points | Reason | Can work in this code remove it? |
|---:|---|---|
| 1 | No complete keyboard-only run of the packaged app | No. It needs one recorded run |
| 0.5 | A11Y-R4-1 | Yes. Use the hint ink |

#### Limits
- Both display settings were simulated. The Mac's own settings were not changed, so someone should look at Models once with Increase Contrast on.
- The sidebar and the pages inside the main window do not follow the simulated setting.
- Nobody listened to VoiceOver. On return to the app it also reads the window, and may talk over the result.
- The label of Memory's Export menu could not be read, because it is in the window's toolbar.

### Empty pages, checked at dc3909e3

**A11Y-R4-1: PARTLY CORRECTED. One explanation was missed. Score: 98.5 (unchanged).**

I read every empty page in the app and measured the ones below in a throwaway copy, in the control style the app ships with. Every description uses the hint ink except the one in the last row. The system's own search page is left as it is, which is fine.

| Page | Light | Dark |
|---|---:|---:|
| Empty room | 5.03 | 6.01 |
| First page (its "choose a room" text) | 5.03 | 6.01 |
| ShadowBridge: no threads, choose projects, sign-in ended | 5.03 | 6.01 |
| Add Agent, model step: "Download a free model first…" | 5.03 | 6.01 |
| **Add Agent, model step: the memory limit is too low, or the Mac has under 16 GB** | **3.34** | 5.52 |

**What remains (P3, light mode only):** `AddAgentWizard.swift:292` shows `ModelShortageText` in the empty page without the hint ink, beside the corrected line 293. This is the text that says why no model can be used and where to raise the limit.
- **Correction:** add `.foregroundStyle(.hintInk)` to `ModelShortageText` on that line. First-time setup also uses this text, outside an empty page, and needs no change.
- **Test:** `emptyPagesExplanationsRead` passed, light and dark. It covers the Inbox, Memory and Activity, so it does not catch this one.

**New defects:** none. A11Y-R4-2 (P4, no points) was not looked at again.

**Score:** contrast stays at 14.5 of 15 until that line is corrected, which would make the total 99. The other point still needs one recorded keyboard-only run of the packaged app.

### Last grey text, checked at 49554e3e

**A11Y-R4-1: VERIFIED. Score: 98.5.** One new finding takes the half point that this one gives back.

I opened Add Agent at its model step in a throwaway copy, in the control style the app ships with.

| Model step, no local model | Light | Dark |
|---|---:|---:|
| A model fits: "Download a free model first…" | 5.03 | 6.01 |
| The memory limit is too low | 5.03 (was 3.34) | 6.01 |
| The Mac has under 16 GB | 5.03 (was 3.34) | 6.01 |

Open Models still shows only when a model fits. `emptyPagesExplanationsRead` passed, light and dark. It now covers this page with room for a model and on a small Mac.

**The search.** I listed every use of the system grey in the app's views, and every place where the system applies it by itself. All empty-page descriptions now use the hint ink, except the system's own search page. `ModelShortageText` has one other use, in first-time setup, in the ordinary text colour. Most of the remaining grey is times, counts, names, paths, short states and field labels, which I have accepted throughout. A few lines are not:

**A11Y-R4-3 · P3 · Some whole sentences outside empty pages are still 3.3:1 in light mode**
- **Measured:** the reason a task failed, in Activity (`ActivityInboxMemory.swift:173`, 3.34); quoted text in an agent's reply (`MarkdownView.swift:65`, 3.34); "Download cancelled. Nothing was installed." (`ModelsView.swift:185`, 3.33). All pass in dark mode, at 4.99 or better.
- **Read, same grey:** a room's instructions (`InspectorView.swift:52`) and the text of an earlier memory version (`ActivityInboxMemory.swift:598`).
- **Note:** older than this correction. My earlier lists should have included them.
- **Impact:** light mode only. The failure reason can also be read in the task's details in the inspector, in the danger ink.
- **Correction:** use the hint ink on these five lines.

**Remaining deductions:** 0.5 for A11Y-R4-3, and 1 because there is no recorded keyboard-only run of the packaged app, which code cannot remove. A11Y-R4-2 (P4) takes no points.

### Last five sentences, checked at dd54dc81

**A11Y-R4-3: VERIFIED. Score: 99.** This replaces the score and the deductions above.

The five lines were measured in a separate copy, in the control style the app ships with. The minimum is 4.5:1.

| | Light | Dark |
|---|---:|---:|
| Range over the five lines | 4.67 to 6.23 | 5.26 to 7.82 |

The highest light value, 6.23, is the text of an earlier memory version. It was read from the picture, and so was its dark value, 6.31. The automatic measure had also picked up the bold label beside it, which gave 12.15 and 9.90.

The tightest is "Download cancelled. Nothing was installed.", at 4.67 in light mode.

**Suggestion, P4, no points:** no test covers these five lines.

**Remaining deduction:** 1 point, because there is no recorded keyboard-only run of the packaged app. A11Y-R4-2 stays open as P4 and takes no points.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met. In run 51470115919 on `56372a6c` only the plain app-test job ran twice. The shipped-style result of the second attempt was carried over from the first.

### Accessibility: ShadowCode 3c30d5f8

Reading only. The one local check record quoted here is evidence/final18-code.

1. **Diff:** nothing at P3 or above. One P4, by reading, not tried with VoiceOver:
   **A11Y-R6-1.** When a code block's end arrives, the pieces are replaced by one text, even when there was only one piece.
   Someone reading inside the block with VoiceOver at that moment can lose their place, once. Before, the same text stayed.
2. **VoiceOver while a block arrives:** up to 100 lines it is one text, as before. A longer block is several texts of 100
   lines, in order, whole lines only. Finished pieces no longer change, so reading an earlier one is calmer than before.
   Nothing says that a text is a piece. Selecting reaches only one piece until the block ends; Copy takes everything so far.
   New code is not spoken by itself.
3. **Earlier items:** A11Y-R5-1 is closed by reading; a real key press is still not proven. Its code is unchanged here.
   Only the first card names its keys, now ⇧⌘C too. Jumps have no animation, which also suits Reduce Motion.
   Long blocks without colours lose no meaning, and plain text has more contrast.
   Still open, P4, no points: a change ShadowCode declines itself is not spoken; A11Y-R4-2.
4. **Score:** 99 if all ten GitHub jobs pass. The missing point is the keyboard-only run of the packaged app.
   If a job fails, 99 stands only when the failure has nothing to do with accessibility, and my approval waits either way.
5. **Approve**, if all ten jobs pass.

### Accessibility: ShadowCode 56372a6c

Reading only. Nothing was built or run, and nobody tried VoiceOver.

1. **My area:** yes, how scrolling by keyboard and assistive tools is told from the app's own scrolling (`PagePlace` in
   `RoomView.swift`), before macOS 27 only. Names, colours, announcements and Reduce Motion are unchanged.
   End, Page Down and the down arrow now count as the person's keys too. That is right.
2. **Approve.** No P3 or above.
   **A11Y-R7-1 · P4 · An assistive scroll can be taken back in three narrow cases.**
   - Reading further up, within 0.3 s of a new or leaving task row: only a step in the direction the row pushes the page,
     and at most 1.5 times the row's change (about 33 points for 22). A larger step or the other direction stays.
   - Following a reply: a step up of 24 points or less, as before. More than 24 points lets go.
   - Following a reply: a longer step up that lands within 1 point of an end the page had in the last half second.
   Why P4: the VoiceOver cursor and the keyboard focus do not move, nothing is lost or answered, and a longer or later
   scroll works. It matters most to people who see the page and scroll with Switch Control or Voice Control.
   It becomes P3 if a real tool is found that scrolls in steps of 24 points or less: it could not leave the end until
   the reply stops.
   Still open, P4: A11Y-R6-1, A11Y-R4-2, and a change ShadowCode declines itself is not spoken.
3. **Score:** 99 if the second macOS 15 run passes. 99 also if it fails for a reason outside accessibility, but my approval
   then waits for the cause. 98.5 if someone's place while reading back, or a keyboard step, is what fails.
   The missing point is the keyboard-only run of the packaged app.
4. **SC-117:** I support closing it. The logo tile contains neither view, and pictures and logos keep their spoken names.

### Accessibility: ShadowCode 7ad464d2

Reading only. Nothing was built or run, and no assistive tool was tried.

- **Score 99, unchanged. Approve**, once the complete local check of this commit has finished with every suite's summary.
  The missing point is the keyboard-only run of the packaged app. No objection, nothing at P3 or above.
- **Can the 1.5-point rule take back more assistive scrolls (A11Y-R7-1)? Yes, a little. It stays P4.**
  - One step of more than 24 points: no change, it still lets go.
  - One step of 24 points or less: no change, it could already be taken back.
  - New: a scroll reported in moves of 1.5 points or less each, with no live scroll and no key. Before, it let go once it
    was 24 points from the end. Now it does not let go at any distance while every move is that small, about 90 points a
    second at 60 reports a second. Before macOS 27 the next line of a reply takes the page back to the end. On every
    version a new message or request does.
  - New, smaller: an animated scroll of a little over 24 points that slows down as it passes 24.
  - A normal animated page scroll has larger moves in it and lets go as before.
  - I know of no assistive tool that scrolls so slowly without wheel events. If one is found, this is P3.
  - Possible later correction: add up the small moves up, and let go when they make more than 24 points together. The one
    point that caused the fault stays far below that.
- **Still open, P4:** A11Y-R6-1, A11Y-R4-2, and a change ShadowCode declines itself is not spoken.
- **SC-117 can close.** This change does not touch it.
- The early end of the test program (final24, final28) is outside my area. I have no evidence that the app does it.
