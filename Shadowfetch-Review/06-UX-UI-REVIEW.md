# ShadowCode · 25 December 2026 · UX · Isabella Laurent

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

# 05 · Isabella Laurent · ShadowCode UX/UI · Round 2

**84 → 93/100. VERIFICATION INCOMPLETE.** Same five 20-point criteria. Hierarchy and typography 18 → 18, navigation 18 → 18, responsive layout 16 → 19 for full project labels, onboarding and recovery 17 → 19 for agent availability and local-file recovery, feedback 15 → 19 for verification status and attributed requests. Compact Models still puts every acquisition action below the first viewport. No inference about completion times.

**Independent checks.** I compared PNGs under scratch/board25/sc/first and sc/after, inspected the changed Mac sources and tests in projects/shadowcode-board25, and checked existing logs. I did not run the application or tests. scratch/board25/logs/sc-ui-shipped:10–21 reports the following focused tests passing, with exit status 0.

- **SC25-10 / SC-UX-1 verified for the reported defect.** The previously absent Muse Glimmer row appears below Qwen in models-default-dark.png. ModelsView.swift:38–40,124–130,146–157 now enumerates the catalog, identifies local files and gates Download. Coordinator.swift:2774–2776 asks for another local copy. BoardWorkflowTests.fileOnlyModelHasProgressAndLocalRecovery checks the filename, alternative action, injected verifying state and a rejected wrong file. Only the top of that second row is in the PNG. The tests cover text and state, not successful import of a 12.8 GB file or automatic scrolling to progress on Finder open.
- **SC25-11 / SC-UX-2 visually verified.** projects-compact-dark and projects-compact-light at 820×560 now show both complete action titles and Show in Finder below the path. The regular light view retains all three. WorkspaceViews.swift:213–231,249–266 adapts the row. projectActionsKeepTheirFullWidthInACompactList compares hosted control widths.
- **SC25-12 verified for request identity.** work-default-light and work-compact-dark show “Hermes · Edit notes.md”. approvalLinksIdentifyTheirTargetsWithoutShowingDetails exercises two agents, repeated filenames and distinct targets. At compact size, the inspector covers Review and Approve while open. RootView.swift:169–179 closes it on reveal. Test that transition in a live window before claiming the full flow.

**Challenge to Product.** SC25-13 is a valid semantic defect. The original setup-choose-compact-light already omitted the selection circle and showed unavailable reasons. The screenshot alone cannot prove an enabled no-op. The old Button and toggle guard establish it. OnboardingView.swift:171–178 now disables those tiles. Both new compact appearances dim AutoGPT and OpenHands, and unavailableTilesAreDisabledAndPreviewRemainsSelectable checks hosted press behavior against Grok Bot and Hermes controls. The lighter unavailable badges warrant a legibility check. No evidence supports a claim about abandonment or reordering the catalog.

**Release advice.** Hold. Settings tabs are still blank in settings-compact-dark and mostly blank in settings-default-light. Verify all seven tabs and faint sidebar icons in an active composited window before classifying the bitmap effects. Keyboard focus, VoiceOver, motion, compact reveal and successful local-file setup remain unverified by this pass.

## Independent intake

# 05 · Isabella Laurent · ShadowCode · Initial UX/UI review

1. **Executive summary.** Room setup and approval are legible and purposeful. The model picker understates accepted files, and compact project controls lose part of their labels.
2. **Initial score.** 84/100. Hierarchy and typography 18/20 (strong diff grouping, faint section labels), navigation 18/20 (clear destinations, compact Models pushes every action below the fold), responsive layout 16/20 (agent grid adapts, project controls compress), onboarding and recovery 17/20 (good recovery choices, misleading import path), action feedback 15/20 (clear approval scope, missing import progress for one model). Domain judgment. Coverage follows separately.
3. **Areas inspected.** Mac main 2b883589. Welcome, Room, Agents, Models, Projects, Settings, Activity, Inbox, Memory, recovery and approval. Source paths below start at macos/Sources.
4. **Evidence.** Viewed synthetic PNGs in scratch/board25/sc/first including welcome in all four combinations, room-compact-dark, agents-default-light, models-compact-light, models-default-dark, projects-compact-{light,dark}, projects-default-light, settings-compact-{light,dark}, settings-default-light, recovery-compact-dark and work-default-light. The latter separates Deny and Approve Once and marks added and removed lines. Older scratch/crucible-r28/shadowcode/compare/B4/room-x8odakio agent and queue images served as historical context only.
5. **Confirmed deficiencies.**
   - SC-UX-1 · P2 · Model discovery and feedback. Open Models before importing. The visible sentence says only listed models work. Only Qwen appears. ShadowCodeApp/Views/ModelsView.swift:33–41 filters out uninstalled import-only entries, including Muse Glimmer in ShadowCodeKit/Inference/ModelCatalog.swift:53–74. Dropping a matching file enters verification via ShadowCodeApp/Model/AppModel.swift:1392–1407. Its progress lives in a row that is still hidden (ModelsView.swift:132,169–183). ShadowCodeKit/Coordinator/Coordinator.swift:2771–2776 sends checksum failures to a download that does not exist. The hidden progress and failure path are source findings. No large file was imported.
   - SC-UX-2 · P3 · Compact layout. Open Projects with the sidebar at 820×560. Both appearances truncate “New Conversat…” and “Remove Projec…” despite unused space below. The 1180×760 control shows full labels. ShadowCodeApp/Views/WorkspaceViews.swift:213–230 puts three actions beside project details in a single row. Users must infer which object they are removing.
6. **Potential concerns.** The captured Settings tabs largely disappear (SettingsView.swift:8–18). In the compact welcome PNG, ICC-converted sRGB relative luminance gives strongest Search icon pixel/background 1.18:1 dark and 1.93:1 light at x15–39 y50–74 (SidebarView.swift:21–41). Text labels remain. Recheck in a key, composited window before attributing either effect to the app.
7. **Recommended corrections.** Show import-only file guidance and progress without offering Download, preserve checksum validation and tailor recovery. Move project actions below details when intrinsic widths cannot fit.
8. **Required tests.** Extend SetupScreensTests.swift:167 with the full catalog, a simulated verifying and failed import, and absence of Download for import-only files. Compare both project sizes and themes using long names, confirm all button titles and keyboard order. Recheck all seven Settings tabs in a real window.
9. **Unverified areas.** Motion, actual onboarding completion, active-window contrast, native tabs, assistive navigation, timing and real imports. Static PNG inspection cannot establish these.
10. **Initial release recommendation.** VERIFICATION INCOMPLETE. Hold for SC-UX-1 and live checks. Findings open for independent retest.

---

## Earlier board record

# UX and UI review: ShadowCode

Reviewer 05, Isabella Laurent, Senior UX/UI Design Director. Round 1.

## 1. Executive summary

ShadowCode looks like a serious native Mac app. The approval card is the best thing in it: who is asking, what will change, and three clear choices. Dark mode is strong, empty states tell you what to do next, and first-run setup is calm.

It is not yet a premium app. The composer, which is the most used surface, floats in about 140 points of empty space. Several coloured status labels in light mode are too faint to read comfortably. Two shortcuts attached to the most consequential controls misbehave: Command-Z can rewrite a project file while you are typing, and the documented Deny shortcut does nothing.

**Initial score: 74/100. Recommendation: reject for release until UX-C1 to UX-C4 are corrected and verified.**

Would a customer immediately recognise a thoughtfully designed premium application? On the approval card, yes. On the main conversation window in light mode, no.

## 2. Scoring criteria and initial score

These criteria are locked for later rounds. Work removed by the owner's scope change carries no weight here, so no redistribution was needed.

| Criterion | Weight | Score | Reason |
| --- | ---: | ---: | --- |
| First impression and brand | 15 | 13 | Clear welcome line and restrained surfaces. The empty main window has little of the brand in it. |
| Hierarchy, composition and spacing | 20 | 14 | Approval cards and Settings are well built. Composer (UX-C2), agent grid (UX-C5) and diff box (UX-C6) are not finished. |
| Typography, colour and contrast | 15 | 9 | Good type scale and good dark contrast. Light status text measures 2.17 to 2.72:1 (UX-C4). |
| Consistency and platform conventions | 15 | 12 | Native structure and controls. Command-Z breaks a rule the product sets for itself (UX-C1). |
| Feedback and states | 15 | 13 | Empty, waiting, stopped and conflict states exist and offer an action. Conflict wording is impersonal (UX-C7). |
| Navigation and safe interaction | 15 | 9 | Easy to find things. Two consequential shortcuts are wrong (UX-C1, UX-C3). |
| Responsive layout, light and dark | 5 | 4 | Compact holds together, but the composer waste costs a quarter of the compact height. |
| **Total** | **100** | **74** | |

## 3. Areas inspected

First-run setup, main window, room and composer, approval and conflict cards, inspector, Agents, Models, Projects, Memory, Inbox, Activity, Search and Settings, at default and compact sizes in light and dark. I also read the matching views, the UI kit tokens and the documented shortcuts.

## 4. Evidence collected

- Viewed all 40 snapshot images from the baseline, individually or on contact sheets.
- Rendered extra states the project does not snapshot: a populated conversation with an approval, light and dark, default and compact; the inspector; the resolved-conflict banner; two setup pages. These are named `talk-*`, `onboard*` and `b` below.
- Sent real key events to the real room view for Command-Z, Command-Delete and Command-Y.
- Measured contrast from image pixels: the most common colour is the background and the strongest differing pixel is the ink.
- Not counted as defects: solid black selected rows, black sidebar text in dark images, grey prominent buttons, missing toolbars and the generic folder icon. These come from rendering offscreen.
- Baseline tests: 483 tests ran with one issue in one bundle; 89 passed in the other. I did not investigate the issue.

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Defect |
| --- | --- | --- | --- | --- |
| UX-C1 | P2 | Interaction safety | InspectorView.swift:471 | Command-Z triggers conflict undo while the composer has focus |
| UX-C2 | P2 | Composition | Composer.swift:248-249 | Composer takes 180 points for a 40 point field |
| UX-C3 | P2 | Shortcuts | InspectorView.swift:167 | Documented Command-Delete for Deny does nothing |
| UX-C4 | P2 | Contrast | ModelsView.swift:169-173 and others | Light status text at 2.17 to 2.72:1 |
| UX-C5 | P3 | Alignment | AgentsView.swift:338-340 | Agent cards in a row differ in height and top edge |
| UX-C6 | P3 | Spacing | InspectorView.swift:304 | Short diffs leave about 60 points blank |
| UX-C7 | P3 | Copy | EditConflict.swift:12 | Banner says "first agent" instead of the agent's name |

### UX-C1: Command-Z is taken from the composer
- **Evidence:** in the real room view, with the composer focused and a resolved conflict showing, a Command-Z event was consumed by the view. The draft was unchanged and the app attempted the conflict undo. The fixture was not in the database, so the attempt ended with "no longer available to undo".
- **Repro:** resolve an edit conflict, type in the composer, press Command-Z.
- **Expected:** the typing is undone.
- **Actual:** the app tries to reverse the conflict decision, which rewrites a project file (AppModel.swift:1245, Coordinator.swift:1901).
- **Impact:** an everyday key changes a file the user was not looking at. The banner has no expiry or close button and is reloaded at launch (AppModel.swift:501), so the exposure can last for days. Documented: the README lists Command-Z for this Undo.
- **Root cause:** a window-wide shortcut on the banner's Undo button. RootView.swift:208 rejects exactly this for the delete banner because "it would take text undo away from the composer".
- **Correction:** remove the shortcut from the banner button and update the README. Keep the visible button. Add a way to dismiss the banner.
- **Regression test:** with a resolved conflict and a focused composer, send Command-Z; assert no conflict undo is requested.
- **Severity note:** I hold this at P2 because the undo is refused when it cannot be applied safely and the change was a recent decision by the user. I did not execute the full file rewrite.

### UX-C2: the composer floats in dead space
- **Evidence:** `room-default-light`, `room-default-dark`, `room-compact-light`, `room-compact-dark` and all `talk-*` images. The text sits about 79 points above the window's bottom edge, with about 70 points empty above the field and 70 below.
- **Repro:** open any room.
- **Expected:** a short field anchored near the bottom, growing with the text.
- **Actual:** the container always takes its 180 point maximum and centres the field. That is about 140 wasted points, a quarter of a 560 point compact window.
- **Impact:** less conversation is visible, and the first screen looks unfinished.
- **Root cause:** a flexible maximum height with nothing limiting the container to its content.
- **Correction:** size the container to its content vertically within the 84 to 180 limits, aligned to the bottom.
- **Regression test:** render a room with an empty draft; assert composer height is at most 100 points, and that a long draft stops at 180.

### UX-C3: the Deny shortcut is dead
- **Evidence:** a genuine Delete key event with Command was not consumed and nothing was denied, with the composer focused or not. Command-Y, sent the same way as a control, was consumed and acted.
- **Repro:** with an approval waiting, press Command-Delete.
- **Expected:** the request is denied, as README line 160 states.
- **Actual:** nothing happens and no feedback appears.
- **Impact:** approving works from the keyboard and refusing does not. That is the wrong asymmetry for a permission prompt.
- **Root cause:** likely a mismatch between the declared key and the character a Mac Delete key sends (code 127). A synthetic event with code 8 did trigger it in a small replica.
- **Correction:** choose a combination that dispatches, avoiding text editing keys, and update the README. Check that it does not steal Command-Delete from the composer.
- **Regression test:** dispatch the real key event for each documented approval shortcut and assert the decision.

### UX-C4: light status text is too faint
| Label | Image | Measured | Minimum |
| --- | --- | ---: | ---: |
| Preview badge | `onboard2-false` | 2.17:1 | 4.5:1 |
| Runs well on this Mac | `models-default-light` | 2.19:1 | 4.5:1 |
| Stopped badge | `talk-default-light` | 2.47:1 | 4.5:1 |
| Waiting for approval | `talk-default-light` | 2.72:1 | 4.5:1 |

- **Expected:** at least 4.5:1 for small text. **Actual:** about half that. The same labels in dark measure 7.15 and 7.75:1.
- **Impact:** the labels that say whether a model fits, or that an agent is blocked on you, are the hardest words to read.
- **Root cause:** system green and orange used as text colours. The UI kit already defines darker light-mode inks: success `#23784C` and warning `#946013`.
- **Locations:** ModelsView.swift:106, 169, 170, 173; RoomView.swift:370, 644; AgentsView.swift:70, 249; InspectorView.swift:151, 157; the OnboardingView badge; AddAgentWizard.swift:215, 274, 395, 622.
- **Correction:** add shared success, warning and danger text colours from the kit and use them for every coloured label.
- **Regression test:** assert each token reaches 4.5:1 on light and dark backgrounds, and forbid raw green or orange as text colour.

### UX-C5: the agent grid does not line up
- **Evidence:** `agents-default-light` and the compact version. Grok starts at y 85 and Grok Bot at y 78; AutoGPT at y 330 and its neighbours at y 337.
- **Repro:** open Agents. **Expected:** equal cards on one line. **Actual:** ragged tops and unequal heights.
- **Impact:** a visible lack of finish on the page that introduces the product.
- **Root cause:** centre-aligned grid items with natural heights.
- **Correction:** align to the top and let each card fill its row.
- **Regression test:** render cards with short and long text; assert equal frames per row.

### UX-C6: short diffs sit in a tall box
- **Evidence:** `talk-default-light`, `talk-compact-light` and `talk-compact-dark`: about 60 blank points below an eight-line diff.
- **Repro:** request approval for a short edit. **Expected:** the box ends with the diff. **Actual:** a blank block pushes the buttons down.
- **Impact:** on a compact window the decision buttons move further from the change.
- **Root cause:** height assumes 18 points per line; lines render at about 13.
- **Correction:** size to content up to the maximum.
- **Regression test:** assert blank space below the last line is under 20 points.

### UX-C7: the conflict banner hides who won
- **Evidence:** image `b` and EditConflict.swift:12, "Keep first agent's edit".
- **Repro:** resolve a conflict in favour of the first agent. **Expected:** "Kept Hermes's edit". **Actual:** the user must remember who was first.
- **Impact:** small, but it appears where the user decides whether to undo.
- **Root cause:** fixed text with no agent name. **Correction:** use the agent's display name in the past tense.
- **Regression test:** assert the banner contains the chosen agent's name.

## 6. Concerns needing verification

- Placeholder text (1.88:1) and secondary grey text such as "Idle" (3.94:1) measured low in light images. Both are system colours and may differ in a live window. Measure on screen.
- Command-Z was shown to reach the conflict undo. A full run with a real stored conflict should confirm the file is rewritten.

## 7. Preferences and P4 enhancements

- The composer and task strip span the full width while the transcript is a centred 760 point column. Sharing one column would be calmer.
- Agents and Models use different maximum widths (900 and 860), so their left edges shift by 20 points.
- "Ranked by GitHub stars (2026-12-15)" should use a localised date.
- The empty main window could carry one quiet brand moment.

## 8. Required tests

1. The four tests for UX-C1 to UX-C4.
2. Snapshots of a populated conversation, waiting approval, open and resolved conflict, and each setup page, in light and dark. Today's snapshots cover only first-run and empty states, which is why UX-C2 and UX-C6 survived.
3. A keyboard test covering every documented shortcut with real key events.

## 9. Unverified areas

Motion and transition quality, live accent colours, real toolbars and hover states. Offscreen images cannot show them.

Out of scope: the owner's excluded list, including spoken VoiceOver review, first-time human users and paid agent accounts.

## 10. Initial release recommendation

**Reject for this round.** The score is 74 against a minimum of 95. The structure is right and the faults are contained. UX-C1 to UX-C4 come first; UX-C5 to UX-C7 are short finishing work.

## Round 2 (final)

Version reviewed: `9ab34eae`, compared with `111b4ca0` and with Round 1. The criteria and weights are the ones locked in section 2.

**Score: 98/100. Recommendation: approve from the interface side.** All four conditions of Round 1 (UX-C1 to UX-C4) are met. One new P3 is open and does not block a release.

### Score

| Criterion | Weight | Round 1 | Round 2 | Reason |
| --- | ---: | ---: | ---: | --- |
| First impression and brand | 15 | 13 | 14 | The room, setup and Models pages look finished. One point held: no live window was seen. |
| Hierarchy, composition and spacing | 20 | 14 | 20 | Composer, agent grid and change box are corrected. |
| Typography, colour and contrast | 15 | 9 | 14 | Status words, badges, links and code read in both styles. Small explanations in light mode do not (UX-C8). |
| Consistency and platform conventions | 15 | 12 | 15 | Command-Z belongs to the text again. |
| Feedback and states | 15 | 13 | 15 | A changed file and a library that is already open are both explained, with a next step. |
| Navigation and safe interaction | 15 | 9 | 15 | One press answers one request, and Deny has a working key. |
| Responsive layout, light and dark | 5 | 4 | 5 | Compact and default sizes hold in both appearances. |
| **Total** | **100** | **74** | **98** | |

### Remaining deductions

| Points | Reason | What would restore them |
| ---: | --- | --- |
| 1 | Not checked: the real toolbar, sidebar material and motion in a live window | One look at the packaged test app on screen, light and dark |
| 1 | UX-C8: caption-size explanations at 3.75 to 3.85:1 in light mode | Use the existing hint ink for them |

No points are held for the owner's decisions, for GitHub not having run, or for P4 ideas.

### Results

| ID | Result | Evidence |
| --- | --- | --- |
| SC-007 | VERIFIED | Held keys, double presses, quick clicks and requests out of view, in the room and the Inbox. Real key and mouse events in hosted windows, both control styles. |
| SC-010 | VERIFIED | The announcer tests pass in both styles: requests, replies, failures and expiry are each announced once, and streaming text never. Not heard with VoiceOver. |
| SC-033 | VERIFIED | An empty composer is 84 to 100 points high and a long draft stops at 180. The field stays in view with 14 agents in the mention list. |
| SC-035 | VERIFIED | All contrast tests pass in the customers' style. My own measurements are below. The remaining captions are UX-C8. |
| SC-072 | VERIFIED | The row test passes, and the final Agents and setup pictures show equal cards. |
| SC-073 | VERIFIED | 1, 7 and 60 lines, short and long: less than 20 blank points, and no last line cut off. |
| SC-077 | VERIFIED | The blank-room test ran eight extra times in the customers' style: 48 rooms at three sizes, none blank. |
| SC-080 | VERIFIED | Click, key and review sheet, in the room and the Inbox. Return and Escape leave the request waiting. A repeated press never approves. The pictures are clear in light and dark. |
| SC-092 (message) | VERIFIED | The screen says that ShadowCode is already open, where to look and what to do. It offers no repair. |
| SC-093 (text) | VERIFIED | The caption promises no warning and says what to do. It wraps cleanly in the final Settings picture. |

**SC-077 severity: I propose P2.** A waiting request could be invisible in its room, so a person could miss it until it expired. It came and went, no data was lost, and the Inbox still showed the request.

**The waiting hand (`9ab34eae`).** The project's test uses a plain list, so I drew the same row in a sidebar list with the app's design version:

| Row | Light before | Light now | Dark before | Dark now |
| --- | ---: | ---: | ---: | ---: |
| Not selected | 2.08 | 4.73 | 6.76 | 8.79 |
| Selected | 1.71 | 3.89 | 4.19 | 5.44 |
| Selected, list has the keyboard | 1.53 | 3.57 | 2.03 | 3.96 |

A symbol needs 3:1. In the final room pictures the hand on the selected row measures 4.71 and 6.55, and the selected room's name 5.98 in light.

### New defect

**UX-C8 (P3): small explanations are still too faint in light mode.**
- **Where:** `SettingsView.swift:532` and the other captions on that page, `InspectorView.swift:46`, and the captions on Models, Agents and setup.
- **Evidence:** measured in the final pictures, in the customers' style. Settings, including the new shortcut advice: 3.85:1. Models: 3.75 and 3.80. Agents: 3.80. Setup: 3.76 and 3.80. The minimum for small text is 4.5. Settings in dark mode measures 5.58.
- **Why it counts:** cross-examination X-25 left secondary grey alone except for caption-size instructions, which were to take the darker ink. The composer hint and the approval note did, and the note measures 7.04. These captions did not.
- **Not a regression:** they were this grey in Round 1, where I listed secondary grey as a concern.
- **Smallest correction:** use `.hintInk` for captions that explain or instruct. Leave times, counts and names as they are.

### Tests

- My run at this version: 149 tests in 17 suites passed in the ordinary style.
- My run in the customers' style: 75 tests, 74 passed. `oneMoreWordInALongReplyIsCheap` missed its 16 ms limit on the busy Mac. Alone it passed three times out of three, at 4.4, 12.7 and 8.5 ms. I do not count it as a defect.
- The coordinator's complete run: 619 engine and 212 app tests passed in the ordinary style, and 214 app tests in the customers' style.

### Small notes, no points

- The "already open" message ends with "open this one again". That window is still open, so the person has to press Quit in it first. "Quit both, then open this one" would be exact.
- The conflict banner still says "Keep second agent's edit" (UX-C7, rated P4).

### Not checked

- A live window on screen: real toolbar, sidebar material, hover, motion, and accent colours other than this Mac's.
- VoiceOver speech.
- Real agent accounts.
- A picture of the "already open" screen. I read its text and layout in the code, and its test passed.

## Final review

Added from the reviewer's own record on 23 December 2026. The follow-up at the end gives the final score, 99.

Version reviewed: `dd54dc81`, compared with `9ab34eae`. Pictures: the complete check of `49554e3e`, in the control style customers get. Same criteria and weights.

**Score: 98/100. Recommendation: approve from the interface side.** One new P3 is open. It does not block a release.

| Criterion | Weight | Round 1 | Round 2 | Final | Reason |
| --- | ---: | ---: | ---: | ---: | --- |
| First impression and brand | 15 | 13 | 14 | 14 | One point still held: I have not seen a live window. |
| Hierarchy, composition and spacing | 20 | 14 | 20 | 20 | No new fault in the pages I viewed. |
| Typography, colour and contrast | 15 | 9 | 14 | 15 | UX-C8 is corrected. |
| Consistency and platform conventions | 15 | 12 | 15 | 15 | No change. |
| Feedback and states | 15 | 13 | 15 | 14 | A request ShadowCode declines itself is not explained in view (UX-C9). |
| Navigation and safe interaction | 15 | 9 | 15 | 15 | No new fault found. |
| Responsive layout, light and dark | 5 | 4 | 5 | 5 | No new fault found. |
| **Total** | **100** | **74** | **98** | **98** | |

### UX-C8: VERIFIED

Measured in light mode. The minimum is 4.5:1.

| Text | Round 2 | Now |
| --- | ---: | ---: |
| Settings captions | 3.85 | 6.23 |
| Models explanations | 3.75 to 3.80 | 5.33 to 6.63 |
| Agents explanations and status | 3.80 | 5.33 to 5.80 |
| Setup explanations | 3.76 to 3.80 | 5.59 to 5.80 |
| Request title and time left | not measured | 7.04 |

The same texts measure 5.26 to 7.20 in dark mode. The five sentences changed in `dd54dc81` are read in the code only: the pictures are older. They use the same ink.

### What changed since Round 2

| Change | Result | Evidence |
| --- | --- | --- |
| Card says a file is replaced, or why its text can't be shown | Good | `replaced-true`: "Replaces an existing file. Its current content isn't shown, because it isn't text." A new file still says "(new file)". |
| Card that can only be denied | Good | `card-hidden-text`: the reason is clear and Approve Once is off. The reasons for unusual names were read in the code. |
| Request declined without a card | **UX-C9** | Trace |
| No local model | Good, by reading | Says why and what to do. It offers Open Models only when a download can help. |
| Remove Project | Good, by reading | Counts what is deleted, says it can't be undone, that project files stay, and when older library copies remain. The button was seen, the question was not. |
| Search | By reading | The interface is unchanged. I did not test the results or speed. |
| Memory filter with nothing under it | Good, by reading | Says other notes exist and offers Show All. |

### New defect

**UX-C9 (P3, 1 point): when ShadowCode declines a request itself, the room does not say so, and one message blames the person.**
- **Repro, by trace:** an agent that uses this connection asks for a file change that ShadowCode can't show in full. ShadowCode declines without a card. An agent that then ends its turn as "cancelled", as Grok Build does, takes the path below.
- **Actual:** the explanation is only in Activity and inside the folded "1 tool call" line. The task becomes Done with the reason "stopped after you denied a request". If the agent wrote nothing, the finish notification says "Stopped after you denied a request."
- **Expected:** the room says that ShadowCode declined the change and why. Nothing says that the person did it.
- **Cause:** `ACPSession.swift:264` sets the same mark as a person's Deny. Line 377 turns it into "denied", and `Coordinator.swift:1335` writes the sentence.
- **Smallest correction:** keep the two cases apart, and put the existing "Declined, because ShadowCode couldn't show the change" sentence in the room as a notice.
- **Regression test:** decline a change without a card, end the turn as "cancelled", and check the room's text and the task's reason.
- **Not a regression:** the same code was in `9ab34eae`, and I missed it.

### SC-077 severity

P2, because a waiting approval could be invisible in the room where the person must answer it, and it is denied when its time runs out.

### Small notes, no points

- The inspector's "Ada and Bo: Keep first agent's edit." still uses the old grey: 3.80:1 in light mode. The banner says the result in readable text.
- A card that can only be denied still ends with "Approve Once allows this action only."

### Not checked

- A live window: real toolbar, sidebar material, hover and motion.
- Any test or app run of my own on this version. UX-C9 was not reproduced by running it.
- Pictures of the no-local-model page, the Remove Project question, search results, and the five texts changed in `dd54dc81`.
- Search results and speed.

Out of scope: the owner's excluded list, including spoken VoiceOver review and real agent accounts.

## Follow-up: UX-C9 checks

**First correction (a0c2166a): not fully verified, 98/100.** Read in full. The room notice was right for ACP agents, Pi and OpenClaw. Open Interpreter's own refusals still did not reach the room (P3, 1 point). Two P4 notes: notices were drawn as Markdown, and Pi was told that a person had declined.

**Second correction (cb4a3862): UX-C9 VERIFIED.** Read in full.

- Both Open Interpreter file-change refusals now reach the room, each with its own reason. A test checks the room notice for blanket write access. I found no test for the missing-details refusal.
- Notices are plain text in the room and Quick Chat, with no Retry button. No test covers how they are drawn.
- Pi's wording no longer blames the person.
- Test evidence is the coordinator's log, not a run of mine: 676 kit tests and 20 selected app tests passed.

**Quiet command refusal in Open Interpreter: not the same fault. P4, no points.** With commands off, the refusal follows the person's own setting, and the attempted command is still listed as a tool call. A request with no command text is a rare malformed case. Suggestion: add an Activity line such as "Declined: commands are off for this agent".

Other P4 notes, no points: the missing-details notice ends in the generic "Change files", and the doc comment for `AgentEvent` now sits above `DeclinedRequest`.

**Final score: 99/100.** The point for UX-C9 is returned. One point stays held because I did not see a live window.

Not checked: a live window or picture of the notice, any build or test run of my own on cb4a3862, and a full run from refusal to the end of a turn.

## Final word: approval card texts at 8a129e64

Added from the reviewer's own record on 23 December 2026.

**99/100 stands**, by the same criteria. No P0 to P2 and no regression found in these texts. Read only: the change to the card, folder and preview code, the card's view, and the guide. I ran and drew nothing.

- **"The agent didn't say which folder this runs in." helps; keep it.** It is one plain line under the command, with no warning icon or colour, and it does not block approval. The effect of a command such as `rm -rf ./*` depends on the folder, and the guide promises to show it. Leaving the line out would hide a real gap. On Hermes and OpenClaw it will become familiar and be read less. The line that matters more, "Outside the project folder.", stands first, above the command, so the repeated line does not bury it.
- **"In PATH" and "Outside the project folder."** are short, clear and in the right order.
- **"There is already something at PATH. This move may replace it."** names the place and claims only what is known.
- **"…because the request names too many large files."** gives a reason a person can understand.
- **The two "can only be denied" sentences** say why, and appear with Approve Once turned off.
- **The guide** matches the cards for Hermes and OpenClaw. It does not match Pi (below).

P4, no points:

- Pi's command card shows neither a folder nor the "didn't say" line, though the guide says a card shows one or the other. This was so before, so it is not a regression. Open Interpreter's card is also silent if it sends no folder.
- A folder value that isn't text (malformed) gets "The agent names more than one folder", which is untrue, and an empty "In " line. The request is still safely denied-only.

The held point is unchanged: I did not see a live window. Not checked: a picture of the new cards, or any test run of my own on 8a129e64.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met. In run 51470115919 on `56372a6c` only the plain app-test job ran twice. The shipped-style result of the second attempt was carried over from the first.

#### Re-score at 1690a8c8

**Score changed: 95/100 (was 99).** Same criteria and weights. All three deductions are for older faults, not for this version's corrections. I missed UX-C10 and the search fault in earlier rounds. Read only; I ran nothing.

| Criterion | Was | Now | Reason |
| --- | ---: | ---: | --- |
| First impression and brand | 14 | 14 | Still held: no live window seen. |
| Feedback and states | 15 | 14 | UX-C12: a search result can lead nowhere, without a word. |
| Navigation and safe interaction | 15 | 12 | UX-C10 (2 points), UX-C11 (1 point). |
| All others | 55 | 55 | No change. |

**Corrections judged**

- Following a growing reply on macOS 15: good. Slow scrolling up is tested in four step sizes, and following resumes at the end. The tests imitate a scroll; no real trackpad was tried.
- Opening at the message asked for: good, with and without a waiting request.
- Text in code: good. I calculated 4.96:1 on macOS 15's window colour (was 4.48; minimum 4.5).
- SC-117, the crash: the two views no longer contain each other. Its test ran on macOS 15 in the 252 passing app tests.

**Open defects**

- **UX-C10, P2, older, new to this review. A new message or request takes the page away from someone reading back.** `RoomView.swift`, the two `onChange` lines for `model.messages.count` and `waiting.count`, scroll to the end whenever Find has no match and no message was asked for. They don't check whether the person has scrolled up. An agent's empty reply is stored as a new message when its turn starts (`Coordinator.swift`, about line 1799), so each agent that starts moves the page. This contradicts the comment above them, "A person who has scrolled away keeps their place". The tests only grow an existing reply; none adds a message. Found by tracing the code, not reproduced. If a test shows that the place is kept, I withdraw it and return the 2 points. Correction: scroll only when the person was at the end or has just sent a message.
- **UX-C11, P3, older. The Inbox link opens the room at the last request.** Likely cause, by reading: the requests are on the page before the messages. The target is used up, then the messages arrive and the same `onChange` scrolls to the end. The person can answer in the Inbox itself, each card names its request, and the quick-click guard works.
- **UX-C12, P3, older. A search result from another version opens the room at its end and says nothing.** Search reads every version; the room shows one. The person can't tell that the text is in another version. The later jump when the version is switched is new and P4 by itself.
- The slow long code block on macOS 15 (P3) is a performance matter and is not deducted here.

None is a P0 or P1. Not checked: a live window, macOS 26, a real Mac with macOS 15.

#### Re-score at 5deeb98b

**UX-C10, UX-C11 and UX-C12: VERIFIED. Score 99/100**, on condition that the complete check passes. Read only; the test evidence is the coordinator's logs. The four points are returned (Navigation 15, Feedback 15). One point stays held: no live window seen.

- **UX-C10:** the page goes to the end only if the person is there, or for what they just sent. The test failed on the old code for a reply and for a request, on both scrolling routes, and passes now.
- **UX-C11:** the target waits until the room's messages are read. The test failed on the old code on the macOS 27 route and passes now on both.
- **UX-C12:** the alert appears and the target is dropped, so nothing jumps later.

**Is a request noticeable while someone reads back? Yes.** The strip above the message box shows an orange raised hand with "Waiting for approval". The room's sidebar row shows a hand, the Inbox badge counts it, and VoiceOver announces it as urgent. The inspector links to the card, and the first press of Command-Y or Command-D only brings it into view. Weakest case: with more than three open tasks the strip scrolls, so its row can be out of view; the sidebar signs remain.

**The alert's words:** the first sentence is clear. The second is good but incomplete (below).

P4, no points:

- The arrows are also on regenerated replies, not only on edited messages. Suggested: "Use the arrows on an edited or regenerated message to see its other versions."
- If a request is answered or runs out just as its link is chosen, the same alert calls it "this message" in another version. Rare. Suggested for requests: "This request is no longer waiting."
- The strip's "Waiting for approval" row could take the person to the card.

A full app run at 14:58, before this commit, failed `aRoomOpenedAtAnOlderMessageStaysThere` once on the macOS 15 route (144 points off). Later logs show it passing in all 40 repeated runs. The complete check of this commit had not finished when I wrote this.

Not checked: a live window, GitHub's macOS 15 on this commit, macOS 26, a real trackpad.

#### Final check at 3c30d5f8

Read only; test evidence is the coordinator's logs.

1. **Nothing wrong at P0 to P3 in my field.**
   - **Removed animation: right choice.** It lasted 0.15 s and could end about 144 points off. Landing on the right message matters more, and everyone now gets what Reduce Motion users had. P4, no points: Find highlights its match, but a pinned message, search result or request is not marked after the jump. A brief highlight would replace the lost cue, most of all near the end, where the message can't reach the top.
   - **Long code without colours before macOS 27: right choice.** Colours help reading, but a window that waits for seconds is worse. The text stays complete and can be selected as one block when finished. The guide and changelog say so. P4, no points: macOS 26 gets the limit without having been measured, and the block itself doesn't say why it has no colours.
   - **Drawing in pieces:** the text is the same. While a block is still arriving, a selection probably can't cross from one piece to the next. It can once the block is finished.
2. **Earlier items: closed.** The note's words now cover regenerated replies and answered requests. UX-C10, UX-C11 and UX-C12 stay verified. Switching versions no longer moves someone reading back. The strip's row that could open the card stays an optional P4.
3. **Score: 99/100 if all ten GitHub jobs pass.** The last point is held because I did not see a live window. If a scrolling or jump test fails on macOS 15: 95, because UX-C10 and UX-C11 would not be proven there. If only a code-time limit fails: 98. A flatpak failure does not change my score.
4. **Approve, on condition that both app-test jobs pass.** If one fails, I object until the cause is known.

Not checked: a live window, macOS 26, a real Mac with macOS 15, a real trackpad.

#### Final confirmation at 56372a6c

Read only: the diff, the local logs of final26 and both macOS 15 app-test logs. I ran nothing.

1. **Does it change my area? Yes, scrolling in a room.** Only `RoomView.swift` changed. No text, colour or layout changed.
2. **Approve. No P0 to P3 found.** UX-C10 holds: `whatArrivesDoesNotMoveSomeoneReadingBack` passed in both macOS 15 jobs, now with a second request too. UX-C11 also passed in both.
   - The listed exceptions are P4: they need two things within 0.3 to 0.4 s and move the page about one line, or drift slowly.
   - The request that once opened 311 points from the top on `e8b44c0a` stays open as an unexplained P4. The log doesn't show whether its card was fully in view. No points, because it was seen once and the card names its own request. If it is seen again, it becomes P3 and costs the UX-C11 point.
   - P4 risk, no points: following now depends on several short time windows. The tests cover them, but later changes here need care and a macOS 15 run.
3. **Score: 99/100 if the second macOS 15 run passes.** The held point is for no live window seen. If it fails: 95 if a reader loses their place or a room opens at the wrong message or request; 98 if it is a small offset of about a line, or a time limit. In either case I hold my approval until the cause is known.
4. **SC-117: I support closing it.** Neither view contains the other any more, and `avatarsAndLogosDoNotContainEachOther` and the full app suites passed on macOS 15 in both control styles. Limit: a virtual Mac, not a real one.

Not checked: a live window, macOS 26, a real Mac with macOS 15, a real trackpad.

#### Reconfirmation at 7ad464d2

Read only. The GitHub logs of 7ad464d2 were not in the folder, so its results are the coordinator's word. I read the logs of the failed run on cad1c172.

**Score: 99/100. Pass, on condition that final29 is complete, with a summary from both app-test suites.** The held point is still for no live window seen.

**My approval of 56372a6c was too early.** That version could stop following on macOS 15. In the failed run the page was left 390 and 541 points from the end. I rate that fault P3: someone waiting at the end would miss new text until they scrolled down. It is corrected here, by reading.

**Is the correction proven enough?** The scrolling code of 56372a6c and cad1c172 is the same. Its test passed in four jobs and failed in two. On 7ad464d2 it ran five times in each of four jobs, and all passed. At the old failure rate that would be very unlikely by luck, although repeats in one job are not fully independent.

**The three open P4s, for someone in a room (no points)**

| P4 | What the person notices |
| --- | --- |
| Last line about 31 points short | Small. The page has 20 points of empty space at its end, so about 11 points of content are hidden: part of the last line, or the edge of a card below its buttons. The next line or a small scroll corrects it. Following goes on. Command-Y first brings a card fully into view. |
| First slow step of up to 1.5 points taken back once | Practically nothing. The next step counts. |
| Visible jumps back in a burst | The one most likely to be noticed: text flickers while someone reads at the end. It passes, and no place or text is lost. How often it happens on a real Mac is unknown. If it is seen in ordinary use, it becomes P3. |

**New findings:** none in the interface. The early end of the test program with exit 0 is unexplained. It is outside my field and I take no points, but it should stay on record as open, not as a test fault, until the cause is known.

**SC-117 can close.** The avatar test passed in all the macOS 15 logs I read, also in the runs that failed for scrolling.

Not checked: a live window, macOS 26, a real Mac with macOS 15, a real trackpad.
