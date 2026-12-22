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
