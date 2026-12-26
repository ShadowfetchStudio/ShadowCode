# ShadowCode · 25 December 2026 · Support · Sophia Mitchell

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

# Sophia Mitchell · ShadowCode · Round 2

**92/100, up from 80. VERIFICATION INCOMPLETE.** Same five 20-point criteria. First success 17→18 (inactive tiles), accurate settings and consent 13→18 (network and timeout qualifications), recovery and cancellation 15→18 (failed restore retry), export and removal 16→19 (both formats and notice), help and escalation 19→19 (public/private distinction retained).

Independent check of the board worktree against 2b883589. I reran three BoardWorkflowTests from scratch/board25/sc/bridge/debug with an isolated home. All three passed and exited zero despite the runner's worker-exit trace. Logs sc-ui-check and sc-ui-shipped also record 7/7 each, both status zero. Paths below relative to macos.

* SC-CX1 and SC-CX2 verified for bundled source. Resources/Help.html:31,44 distinguishes local computation from tool traffic and names the default, override and earlier termination. Tests/ShadowCodeAppTests/BoardWorkflowTests.swift:172 onward checks these topics and a five-minute override. **Residual P3** in README.md:52 of the repository. The 15-minute claim lacks “by default” despite the override. Align the README and check both documents.
* SC-CX3 verified. Sources/ShadowCodeApp/Model/AppModel.swift:1185–1192 wires the warning to the panel. The same test confirms old and revised text and instructions in Markdown and JSON. Native save-panel legibility remains unchecked.
* SC-CX4 verified for the reported failure. AppModel.swift:1292–1308 retains the pending deletion on throw and rejects duplicate operations. BoardWorkflowTests.swift:9–37 forces a failed update, retries and checks transcript, draft and the other pending room. Expiry at the 30-second boundary remains untested here.

**Challenge to Charlotte Bennett.** SC-PROD-01 was valid. OnboardingView.swift:172 disables the tile and BoardWorkflowTests.swift:155–170 verifies hosted activation for four entries. This does not establish live VoiceOver discovery or speed to first reply. The original 19/20 trust judgment underweights local network and export expectations. Welcome still generalizes file approvals (OnboardingView.swift:97) while README.md:54–56 describes the optional command exception. Test comprehension before granting full credit. No live provider, speech or upgrade session.

## Independent intake

# Sophia Mitchell · Customer experience and support · ShadowCode

## Executive summary and initial score

**80/100 · VERIFICATION INCOMPLETE.** The Mac user can reopen setup, export a room and preview diagnostics. Help overstates local privacy and the save panel understates what a transcript contains. A failed room restore also loses the visible retry before the operation succeeds. Hold release.

Fixed criteria for each review round, 20 points each, require independently usable paths and clear expectations. First success **17** (setup available again, new and existing projects behave differently). Accurate settings and consent **13** (contradictory help). Recovery and cancellation **15** (safe active-room guard, retry defect). Export and removal **16** (clear project confirmation, ambiguous save scope). Help and escalation **19** (offline help, public/private distinction and preview). Scores judge source evidence. Unknown tests earn no pass.

## Areas inspected and evidence

Static customer simulations at main 2b883589. Mac 3.x paths below are relative to macos/Sources unless stated. No app, external service, credential, installed profile or actual deletion used. No live tests claimed.

* First run after skipping setup → File → Set Up Agents → Open Project Folder. ShadowCodeApp/ShadowCodeScene.swift:279–286 exposes both. ShadowCodeApp/Model/AppModel.swift:1230–1244 reopens an active room or creates one with all agents. docs/USER_GUIDE.md:7–15 distinguishes provider sign-in and local inference. README.md:3 advertises a free app. No first-party payment or cancellation journey identified. Provider costs and account closure remain external.
* Participant leaves → rejected send → copy before closing. docs/USER_GUIDE.md:43–45 explains clipboard lifetime. Grok Bot cancellation leaves the remote run under provider control (lines 27–33). Verify actual sheets and clipboard on an isolated build.
* Remove a project → inspect confirmation → cancel. ShadowCodeApp/Views/WorkspaceViews.swift:227–243 suppresses removal during active work. docs/USER_GUIDE.md:114–123 distinguishes irreversible history removal, files, preferences, Keychain and separately saved results.
* Report a problem → preview diagnostics → save manually. ShadowCodeApp/Views/SettingsView.swift:389–400 warns about public reports. ShadowCodeApp/ShadowCodeScene.swift:243–261,353–362 routes help and reporting separately.

## Confirmed deficiencies, corrections and required tests

All open. Independent retest pending.

* **SC-CX1 · P2 · Privacy expectations.** Compare bundled macos/Resources/Help.html:44 with ShadowCodeApp/Views/SettingsView.swift:349–352 and docs/USER_GUIDE.md:10. Local inference is described as keeping writing on the Mac even though tools and connected services can use the network. Scope that promise to inference and name the exceptions in Help. Check packaged Help against Settings for both local and provider-backed cases. This is conflicting advice, with no observed disclosure.
* **SC-CX2 · P3 · Timeout guidance.** Set five minutes under Permissions and consult macos/Resources/Help.html:31. It states 15 minutes as a rule. ShadowCodeApp/Views/SettingsView.swift:304–315 offers five intervals and ShadowCodeKit/Coordinator/Coordinator.swift:2028–2031 reads the choice. Describe the default and earlier agent deadlines. Check nondefault values and early withdrawal.
* **SC-CX3 · P2 · Export scope.** Choose Room → Export after revising text. ShadowCodeApp/Model/AppModel.swift:1185–1193 says “conversation only” and “no keys”. ShadowCodeKit/Persistence/Store.swift:851–869 selects every revision. ShadowCodeKit/Domain/RoomExporter.swift:60–83 emits project name, objective, instructions and message bodies verbatim. App-managed keys are separate, yet private text pasted into chat can remain. Warn about revisions, room details and checking the file before sharing. Test both formats with synthetic old/new text and instructions, with no real secrets.
* **SC-CX4 · P2 · Retry after error.** Delete an idle room, then model a transient write error on Undo. ShadowCodeApp/Model/AppModel.swift:1264–1299 removes the pending item before the throwing call. Its catch at 578–581 sets only an error. ShadowCodeApp/ShadowCodeScene.swift:288–292 disables Undo for an empty list. ShadowCodeKit/Persistence/Store.swift:728–740 and ShadowCodeKit/Coordinator/Coordinator.swift:436–465 distinguish restore from scheduled purge. Keep the retry until restore succeeds or expires, preventing duplicate attempts. Inject one failing update in a disposable library, retry within 30 seconds and verify messages, draft, expiry and a second pending deletion. Control flow confirmed, no runtime loss demonstrated.

## Ten hypothetical one-star reviews and prevention

These are plausible reactions to the paths above, not customer reports or ten additional defects.

1. “I skipped setup and couldn’t get back.” Surface File → Set Up Agents in the empty state.
2. “My old folder didn’t start a fresh chat.” Explain reopening and New Conversation together.
3. “I thought local meant offline.” Align Help with network exceptions.
4. “I came back in ten minutes and approval was gone.” Name the effective deadline.
5. “I stopped waiting and the bot kept running.” Repeat the remote status guidance at Stop.
6. “I dismissed the alert and needed my text.” Emphasize Copy Unsent Text before dismissal.
7. “The export included my earlier wording.” Warn about prior revisions before saving.
8. “Undo failed and I couldn’t retry.” Retain the action until the deadline.
9. “I removed the project expecting a reversible hide.” Offer Archive Room guidance beside removal.
10. “I nearly posted diagnostics publicly.” Retain preview and the private reporting route.

## Potential concerns and unverified areas

Check live first-run discoverability, keyboard response to rejection, denied saves, packaged Help, transient restore errors and provider cancellation comprehension. Screen reader, account sign-in, other platforms and real support destinations remain unverified. No inference of refunds or user frequency.

---

## Earlier board record

# ShadowCode: customer experience and support review

Reviewer 10, Sophia Mitchell, Director of Customer Experience and Support. Round 1. Mac app only.

## 1. Executive summary

What would make a customer uninstall this? Losing track of what they told it, and finding nobody to ask. Two problems cause that today.

- The Memory page always shows the oldest project. In any other project, "Remember This" sends you to a page that says "Nothing remembered yet". The note exists, but you can't review it, so agents never see it.
- There is no way to contact support from the app, its help page or the Mac part of the guide, and nothing explains uninstalling.

The rest is better than average. Destructive actions use clear confirmations, approvals show the change, a damaged database has a real recovery screen, and most errors say what to do next. Four errors or documents point to controls that do not exist or do not work.

**Initial score: 68 / 100. Recommendation: do not release until CX-C1 is fixed.** CX-C2 to CX-C8 should follow in the same round.

## 2. Scoring criteria and initial score

Criteria and weights are locked for later rounds. Checks the owner removed from scope carry no weight.

| # | Criterion | Weight | Score | Why |
| --- | --- | ---: | ---: | --- |
| 1 | First run: next step is obvious, terms are explained | 15 | 13 | The welcome screen offers two clear choices. Permission wording is too broad (C6). |
| 2 | Actions do what their labels promise | 20 | 12 | Memory opens the wrong project (C1). The Deny shortcut does nothing (C3). |
| 3 | Error messages say what happened and what to do | 15 | 12 | Most do. Two name settings that do not exist (C4), and some have no next step (C11). |
| 4 | Undo, confirmation and recovery | 20 | 15 | Strong confirmations and database recovery. A promised undo can vanish (C2), and typed notes can be lost (C9). |
| 5 | Help and documents match the app | 10 | 6 | Help matches most menus. The guide is mostly for another product (C10). |
| 6 | Support path, diagnostics, uninstall | 10 | 4 | Diagnostics export exists. Contact and uninstall do not (C7). |
| 7 | Control over data: export, delete, disconnect | 10 | 6 | Room and memory export are good. Projects cannot be removed (C8) and agents cannot be reconnected (C5). |
| | **Total** | **100** | **68** | |

## 3. Areas inspected

Welcome and onboarding, sidebar, rooms, composer, approvals, Inbox, Activity, Memory, Projects, Models, Agents, agent wizard, Grok Bot setup, room editor, Settings, Quick Chat, menu bar panel, menus, error text across the core library, recovery screen, `Help.html`, `README.md`, `USER_GUIDE.md`, `MAC_PARITY.md` and the reporting section of `SECURITY.md`. The conflict resolution sheet and the end of the agent wizard were only skimmed.

## 4. Evidence collected

- **Executed:** a small program linked to the built app modules, using temporary folders, an in-memory secret store and no agents. It opened projects A and B, remembered a message in B, then deleted two rooms. Output:
  - `Memory page project: ProjectA | records shown: 0`, then `stored in B: 1 state: needsReview`
  - `undo offered for: second room only`, then `first room back: false | undo still offered: false`
- **Executed:** an offscreen SwiftUI button declared like Deny. A hardware-style Command-Delete event (character 7F) was not handled. Command-Return on a neighbouring button was. A button declared with character 7F responded to Command-Delete.
- **Viewed:** light, dark or compact renders of Welcome, Room, Memory, Projects, Agents, Models, Inbox, Activity, Settings and Recovery. Selected sidebar rows render as black blocks in these images. I treat that as a capture limitation, not a finding.
- **Read:** the coordinator's baseline. 483 core tests ran with one failure, in the Open Interpreter activity test, and 89 app tests passed. I did not run the suite myself.
- **Checked by search:** every control named in `Help.html` against the source.

## 5. Confirmed deficiencies

| ID | Severity | Category | Defect |
| --- | --- | --- | --- |
| CX-C1 | P1 | Wrong result | Memory page only shows the oldest project |
| CX-C2 | P2 | Undo | A second room deletion removes the first room's promised undo |
| CX-C3 | P2 | Shortcut | Documented ⌘⌫ for Deny does nothing |
| CX-C4 | P2 | Errors | Two errors send people to settings that do not exist |
| CX-C5 | P2 | Recovery | A broken agent stays "connected" and cannot be reconnected |
| CX-C6 | P2 | Safety wording | Command permission is described three different ways |
| CX-C7 | P2 | Support | No contact path or uninstall instructions |
| CX-C8 | P2 | Data control | A project cannot be removed |
| CX-C9 | P2 | Lost input | Memory editor closes before the save succeeds |
| CX-C10 | P2 | Documents | Mac customers get a guide mostly about another app |
| CX-C11 | P3 | Feedback | Several failures are silent or have no next step |
| CX-C12 | P3 | Accuracy | Models page ignores the customer's own limits |

### CX-C1. Memory page only shows the oldest project (P1)
- **Files:** `ShadowCodeApp/Model/AppModel.swift:278-281`, `:88-89`, `:682-684`, `:1120-1125`; `Views/ActivityInboxMemory.swift:380-387`, `:452-458`; `Views/WorkspaceViews.swift:95-97`; `ShadowCodeKit/Persistence/Store.swift:347-348`.
- **Repro (executed):** open project A, then B. In B's room choose Remember on a message.
- **Expected:** Memory opens on B with the new note awaiting review. **Actual:** it opens on A with "Nothing remembered yet".
- **Impact:** with two or more projects, notes for all but the oldest cannot be reviewed, edited, exported or deleted. Unreviewed notes are never shared with agents, so the feature fails. "New Memory" on that page saves to the wrong project. Search results lead to the same dead end.
- **Root cause:** without a selected room, the current project falls back to the first project in creation order, and Memory is never a room.
- **Smallest complete correction:** store a memory project ID. Set it from the last room, from Remember and from search results, load that project's records on entry, and add a project picker to the page.
- **Regression test:** the executed scenario above, plus search and New Memory in project B.

### CX-C2. Second deletion removes the first undo (P2)
- **Files:** `AppModel.swift:1095-1118`; `Views/SidebarView.swift:231`; `Views/RootView.swift:198-221`; purge at `Coordinator.swift:347-379`.
- **Repro (executed):** delete room A, then room B within 30 seconds, then Undo. Only B returns. **Expected:** both are recoverable for the promised 30 seconds.
- **Impact:** a room is lost although the dialog said "You can undo for 30 seconds". Dismissing the banner also removes the only undo.
- **Root cause:** one pending deletion slot. The core could still restore A, but no control reaches it.
- **Correction:** keep a list of pending deletions, and show Undo for each or for all. Add Undo to the Edit menu.
- **Regression test:** delete two rooms, undo twice, and expect both back.

### CX-C3. The Deny shortcut does nothing (P2)
- **Files:** `Views/InspectorView.swift:166-168`; `Resources/Help.html:31`; `docs/MAC_PARITY.md:30`.
- **Evidence:** the shortcut uses SwiftUI's `.delete`, which is character 8. The Delete key sends 7F. In the isolated host the button did not respond, while a 7F variant did. This was not tested in the running app.
- **Impact:** the tooltip and Help promise a quick refusal. A keyboard user presses it and the request keeps waiting.
- **Correction:** pick a shortcut that works and does not clash with text editing. ⌘⌫ normally deletes to the start of the line, so simply making it work would let someone deny a request while typing. Update Help and the tooltip.
- **Regression test:** send a hardware-style event to a hosted approval card with the composer focused and unfocused.

### CX-C4. Errors name settings that do not exist (P2)
- **Files:** `ShadowCodeKit/Inference/Gateway.swift:166-167`; `ShadowCodeKit/Process/ManagedProcess.swift:109-110`; actual settings at `Views/SettingsView.swift:104-137`.
- **Trace:** if the gateway cannot open a port, the error says "Choose another port in Settings › Local Models". That page has only a memory limit and an unload time. If an agent program has moved, the error says "Check the path in Settings". No path setting exists.
- **Impact:** a support ticket for each occurrence, because the instruction cannot be followed.
- **Correction:** for the port, say to quit and reopen ShadowCode, then restart the Mac. For the path, send people to a working reconnect action (CX-C5).
- **Regression test:** a table of every "Settings ›" reference in error text checked against real page and control names.

### CX-C5. A broken agent cannot be reconnected (P2)
- **Files:** `Views/AgentsView.swift:235-244`; `Coordinator.swift:552`, `:596-627`, `:1498-1520`; `Model/WorkspaceSetupAction.swift:25`; `docs/USER_GUIDE.md:9`.
- **Trace:** connecting stores the state as connected. A failed task records the task failure and closes the session, but never changes the agent. The profile offers only "Remove Agent…". The welcome text says to "reconnect one", and the guide says to "check the disconnected agent".
- **Impact:** after an agent update moves its program, the customer must remove it and lose its name, role and instructions.
- **Correction:** add Check Again to the profile, which finds the program, tests it, and updates the path and state. Mark the agent as needing attention when its program is missing.
- **Regression test:** connect a fixture agent, move its program, send a message, then expect a warning and a working Check Again.

### CX-C6. Command permission is described inconsistently (P2)
- **Files:** `README.md:85-89`; `Views/SettingsView.swift:203-211`; `Views/OnboardingView.swift:95`; `Views/AgentsView.swift:223`; scope at `Coordinator.swift:445-448`.
- **Trace:** the README says allowed commands "ask too". Settings says Hermes "runs other commands without asking". Onboarding promises "every change waits for your approval". The switch sits under "Hermes" but applies to every agent type, and every agent's profile describes Hermes.
- **Impact:** a command can change files. Someone who trusts the README will grant more than they intended.
- **Correction:** name the section "Commands" and write one accurate sentence per agent type. Reuse it in Settings, profiles and the README. Qualify the onboarding promise.
- **Regression test:** compare the text for each agent type with a shared table built from its real behavior.

### CX-C7. No contact path or uninstall instructions (P2)
- **Files:** `ShadowCodeScene.swift:205-210`; `Resources/Help.html`; `README.md`; `docs/USER_GUIDE.md`. `SECURITY.md:5-6` covers security reports only.
- **Trace:** the Help menu has one item. Neither Help nor the Mac guide says where to report a problem, where data lives, or how to remove the data folder, Keychain keys and the Grok Bot drop folder. Export Diagnostics does not say where to send the file.
- **Correction:** add Help › Report a Problem with a link to the issues page and a reminder to review diagnostics. Add "Get help" and "Remove ShadowCode" sections to Help.
- **Regression test:** assert that the menu item exists and that Help contains both sections.

### CX-C8. A project cannot be removed (P2)
- **Files:** `Views/WorkspaceViews.swift:168-194`; unused `Coordinator.swift:237`.
- **Repro:** open the wrong folder. Projects offers New Conversation and Show in Finder only, as the render confirms. The removal function has no caller. Saved room templates have the same gap.
- **Impact:** a mistake stays forever, and if it was the first project it is also the one Memory shows (CX-C1).
- **Correction:** add "Remove Project…" with a confirmation that counts rooms and memories and says the folder is not touched. Add template deletion.
- **Regression test:** remove a project, and check that its rooms and memories go and its folder stays.

### CX-C9. A failed memory save loses the text (P2)
- **Files:** `Views/WorkspaceViews.swift:36-38`; limit at `PathGuard.swift:84`.
- **Trace:** Save starts the write and closes the sheet in the same step. A body over 8,000 characters is then rejected. An alert appears, but the text is gone.
- **Correction:** wait for the save and close only on success. Show the limit in the sheet.
- **Regression test:** save 8,001 characters and expect the sheet and text to stay.

### CX-C10. The guide is mostly for another app (P2)
- **Files:** `docs/USER_GUIDE.md:74` to the end of its 1,370 lines; `README.md:3-9`.
- **Trace:** Mac sections fill the first 73 lines. The rest covers the earlier desktop product with Ctrl shortcuts and controls the Mac app lacks. One heading marks the change. The README opens with internal round numbers and test counts.
- **Correction:** move the older guide to its own file. Start the README with what the app does, how to install it and how to get help.
- **Regression test:** check that every shortcut and bold control in the Mac guide exists in the Mac source.

### CX-C11. Silent failures and dead-end messages (P3)
- **Files:** `Views/SettingsView.swift:29`, `:165`; `Views/SidebarView.swift:138`; `Coordinator.swift:2041`.
- **Trace:** a setting that fails to save still looks changed, including the command switch. "Issue New Key" has no confirmation or result, and it ends that agent's running work. A failed deletion check returns without a word. "That message is gone." and "Invalid waiting task." offer no next step.
- **Correction:** report save errors and revert the control. Confirm key replacement and show the result. Give every error a next step.
- **Regression test:** use a failing store and expect a visible error and the old value.

### CX-C12. Models page ignores the customer's limits (P3)
- **Files:** `Views/ModelsView.swift:69`, `:167`; `Views/SettingsView.swift:104-137`.
- **Trace:** the "Runs well on this Mac" label uses the default budget, not the chosen limit. With a 4 GB limit, the 7.68 GB model still says it runs well and is then refused. The page also says "15 quiet minutes" when the setting may be 5 to 240.
- **Correction:** read both saved values.
- **Regression test:** set 4 GB and 60 minutes and check both texts.

## 6. Concerns needing verification

- The Memory page shows an empty search result when a saved filter, such as Rejected, has no matches (`ActivityInboxMemory.swift:388-389`). The wording may read as a fault.
- "Add an Agent" and "Open a Project Folder" inside the room editor close it without mentioning typed changes (`RoomEditorSheet.swift:34`, `:69`).
- The published 3.0.1 download is documented as not notarized, and there is no update check. Expect "can't be opened" tickets until that changes.

## 7. Preferences and P4 enhancements

- Mention Presentation Mode and the Quick Chat shortcut in Help.
- Replace "gateway" and "127.0.0.1" on the Models page with "stays on this Mac".
- Show the date of the star ranking more quietly, because it ages quickly.

### Ten hypothetical one-star reviews

These are invented examples. No customer wrote them.

1. **"It forgets everything."** "I hit Remember and the page says nothing is remembered." Observed, CX-C1. Prevent: open the right project.
2. **"Undo is a lie."** "I tidied up two chats and only got one back." Observed, CX-C2. Prevent: undo for each room.
3. **"Deny doesn't deny."** "The help says ⌘⌫. The request just sat there." Observed in isolation, CX-C3. Prevent: a tested shortcut.
4. **"Go to a setting that isn't there."** "It told me to choose another port. There is no port setting." Observed, CX-C4. Prevent: check error text against real controls.
5. **"Agent updated, everything broke."** "I had to delete it and retype all my instructions." Observed, CX-C5. Prevent: Check Again.
6. **"It ran commands without asking."** "The README said it would ask." Observed wording, CX-C6. Prevent: one accurate explanation.
7. **"No support. At all."** "The Help menu has one item and no contact." Observed, CX-C7. Prevent: Report a Problem.
8. **"Stuck with the wrong folder."** "I opened my Downloads folder by mistake and can't remove it." Observed, CX-C8. Prevent: Remove Project.
9. **"Ate my notes."** "I pasted a long style guide, pressed Save and got an error. The text was gone." Observed, CX-C9. Prevent: close after success.
10. **"The manual is for a different app."** "Half the guide says Ctrl and shows buttons I don't have." Observed, CX-C10. Prevent: a Mac-only guide.

## 8. Required tests

- Memory with two projects: remember, search, new note, review, export and delete.
- Two and three room deletions within the undo window.
- Approval shortcuts with hardware-style events, with the composer focused and unfocused.
- Every control named in errors, Help and the Mac guide exists.
- Missing agent program, then reconnect without losing the profile.
- Settings and memory saves against a failing store.

## 9. Unverified areas

- CX-C3 in the packaged app, the conflict resolution sheet, and the last steps of the agent wizard.
- Out of scope by the owner's decision: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review, and first-time human users.

## 10. Initial release recommendation

**Reject for this round.** CX-C1 breaks a headline feature for anyone with two projects. Fix it, then CX-C2 to CX-C10, and rescore against the same criteria.

## Round 2 (final)

Version reviewed: `9ab34eae`, compared with `111b4ca0`. This is the second scored round of this report, after Round 1.

**Score: 94 / 100** (Round 1: 68). It would be 94.5 with the publication step below done. All nine assigned corrections hold. I found four older gaps (P3), all outside the corrections themselves.

### Score by criterion

| # | Criterion | Weight | Round 1 | Round 2 |
| --- | --- | ---: | ---: | ---: |
| 1 | First run: next step is obvious, terms are explained | 15 | 13 | 14.5 |
| 2 | Actions do what their labels promise | 20 | 12 | 19 |
| 3 | Error messages say what happened and what to do | 15 | 12 | 14.5 |
| 4 | Undo, confirmation and recovery | 20 | 15 | 19 |
| 5 | Help and documents match the app | 10 | 6 | 9 |
| 6 | Support path, diagnostics, uninstall | 10 | 4 | 8 |
| 7 | Control over data: export, delete, disconnect | 10 | 6 | 10 |
| | **Total** | **100** | **68** | **94** |

### Remaining deductions

| Points | Criterion | Reason | What would restore them |
| ---: | --- | --- | --- |
| 0.5 | 1 | I judged setup from tests, code and pictures. Nobody walked it in a running app for this review | One observed walk through setup in the packaged test app |
| 1 | 2 | CX-R2-1, a remembered note can be hidden by a saved filter | Show the new note |
| 0.5 | 3 | A few refusals still give no next step, such as "That message isn't in the version of the conversation you're looking at." | Add one sentence to each |
| 1 | 4 | CX-R2-2, no way to point an existing agent at its moved program | Locate in the profile |
| 1 | 5 | README still puts round numbers and test counts straight after its first paragraph. The Mac part of the guide has nothing on Memory, Models or removing the app, and sends readers to README | Move the build notes down, and link the guide to the matching Help topics |
| 1 | 6 | CX-R2-3, no support route when the app can't start | Help links on the failure screen |
| 0.5 | 6 | CX-R2-4, the diagnostics file lacks the build number | Write both numbers |
| 0.5 | 6 | Owner's step: Report a Problem opens a README section that is not on the public main branch yet | Push it before the release |

### Results

| ID | Result | Evidence |
| --- | --- | --- |
| SC-005 (second verifier) | VERIFIED | Remember, search, the project picker, New Memory, review and delete were run with two projects. All stayed on the right project. CX-R2-1 is a separate cause with a similar symptom |
| SC-027 | VERIFIED | The three Help links, the build label and both Help sections exist, and their tests pass. Limits: CX-R2-3 and CX-R2-4 |
| SC-038 | VERIFIED | Both errors name real actions. A test compares each "Settings ›" direction with the real pages |
| SC-039 | VERIFIED | A moved program gives a warning. Check Again reconnects the agent and keeps its role. Saving the open profile afterwards does not restore the old path (read in the code). Limit: CX-R2-2 |
| SC-064 | VERIFIED | The guide's first line says where the Mac part ends. README opens with what the app is, how to install it and where to get help. I compared every bold control name in Help, the Mac part of the guide and the Mac part of README with the source. None named a missing ShadowCode control |
| SC-075 | VERIFIED | A refused save restores the old value, explains why and works again later. A new key reports its result. The deletion check and the unreadable waiting message have no test, so I checked those two by reading |
| SC-076 | VERIFIED | With 4 GB and 60 minutes saved, Models shows both and says "Over your memory limit" |
| SC-092 (message) | VERIFIED | The second copy says that ShadowCode is already open, where to look, and to quit the other copy first. It offers no repair. The first copy's work and approval stay usable. The library opens after a quit or a kill. README explains it |
| SC-093 | VERIFIED | The caption says another app can share the shortcut without a warning and what to do then. The refusal text names no invented cause. The known-issues entry agrees |

My test run: 131 tests passed (54 engine, 77 app), and the owner check was clean. An earlier attempt overlapped another build in the same folder ("database is locked") and failed two source-guard tests, with 16 issues. The repeat passed, so I don't count it as a defect. The complete run for this version reports 619 engine and 212 app tests passed.

### New defects

**CX-R2-1. A remembered note can be hidden by the saved Memory filter (P3, older fault).** `Views/ActivityInboxMemory.swift:352`, `:370-376`, `:394-395`; `Model/AppModel.swift`, `remember` and `showMemory`. Trace: choose Show › Approved in Memory. The choice is stored. Later choose Remember This… on a reply. The note is saved as awaiting review and Memory opens, but the filter leaves the note out. If the project has other notes but none approved, the page shows the system's empty search result although nothing was searched. The subtitle does say "1 awaiting review", which limits the harm. Smallest correction: `remember` sets the filter to All, and an empty filter gets its own text with a Show All button. Round 1 listed the empty result as a concern.

**CX-R2-2. An agent added with Locate can't be pointed at its new place (P3, older fault, recorded as a limit of SC-039).** `Views/AgentsView.swift:309-320`; `Coordinator.swift:674-688`; `Views/AddAgentWizard.swift:558`. Trace: add Hermes, Grok or OpenCode with Locate from an unusual folder, then move that folder. Check Again searches only the usual places. It answers that the old path "isn't a program ShadowCode can run", with no next step. The only way on is to remove the agent and type its name, role and instructions again. Smallest correction: offer Locate beside Check Again when the program is missing.

**CX-R2-3. No support route when the app can't start (P3, older fault).** `ShadowCode/ShadowCodeMain.swift:61-63`; `Views/RootView.swift`, `StartupFailureView`. Trace: a library that can't be opened leads to the failure screen. The app's commands, Help menu included, exist only after a successful start. The screen offers Reveal Data Folder, Quit and, for damage, the repairs. ShadowCode Help, Report a Problem and Export Diagnostics are missing when a customer most needs them. Smallest correction: keep the Help commands in both cases, or add Report a Problem to the screen.

**CX-R2-4. The diagnostics file does not name the build (P3, older fault).** `Views/SettingsView.swift`, `PrivacySettings`; `Coordinator/Storage.swift:73`. Trace: Export Diagnostics passes only the short version, so the file says "Version: 3.0.1". The Settings code itself notes that several builds share one version and that support needs both numbers. Smallest correction: pass `GeneralSettings.versionText`.

P4, no points: removing the data folder leaves appearance, shortcut and notification choices in macOS preferences, while Help says that step removes the settings too. The empty Memory page says "Remember", and the menu says "Remember This…".

I found no regression caused by the corrections.

### Not checked

- The packaged app, clicked through by hand, including the second-copy window and the Help menu on the failure screen.
- The Help links on the public site, and any result from GitHub.
- The new-key confirmation as pressed on screen.
- The parts of the guide about 2.x.
- Real agents and accounts, a clean second Mac and spoken VoiceOver.

### Recommendation

**Approve from customer support, on one condition:** publish README's "Get help" section before or with the release, because Report a Problem opens it. CX-R2-1 to CX-R2-4 are small and can follow in the next update.

## After Round 2

Version reviewed: `e18b7b44`, compared with `9ab34eae`. Scope: SC-102, SC-113, SC-114, SC-115 and SC-116, and the sentences they added.

**Score: 96.5 / 100** (Round 1: 68, Round 2: 94).

| # | Criterion | Weight | Round 1 | Round 2 | Now |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | First run: next step is obvious, terms are explained | 15 | 13 | 14.5 | 14.5 |
| 2 | Actions do what their labels promise | 20 | 12 | 19 | 19.5 |
| 3 | Error messages say what happened and what to do | 15 | 12 | 14.5 | 14.5 |
| 4 | Undo, confirmation and recovery | 20 | 15 | 19 | 19.5 |
| 5 | Help and documents match the app | 10 | 6 | 9 | 9 |
| 6 | Support path, diagnostics, uninstall | 10 | 4 | 8 | 9.5 |
| 7 | Control over data: export, delete, disconnect | 10 | 6 | 10 | 10 |
| | **Total** | **100** | **68** | **94** | **96.5** |

### Results

| ID | Result |
| --- | --- |
| SC-102 | VERIFIED. Deleting a room, project or memory says when library copies may still hold it |
| SC-113 | VERIFIED. A remembered note is always listed, and an empty filter names itself and offers Show All |
| SC-114 | VERIFIED for Hermes, Grok, OpenCode, goose, Pi and Open Interpreter (Hermes and Pi run with stand-ins, the rest traced). It does not work for OpenClaw or for nanobot's own program (CX-R3-1). A failed check keeps the agent's settings and saved program |
| SC-115 | VERIFIED. The failure screen has Report a Problem |
| SC-116 | VERIFIED. The diagnostics file shows version and build |

59 selected app tests passed. I also ran the engine's check against stand-in programs. I did not use a real agent, click through the packaged app or open the real file panel.

### New defects

**CX-R3-1. Locate is offered where it can't work (P3, new with SC-114).** OpenClaw accepts only the copy its own search finds, so a chosen file elsewhere always fails, with a message that calls the new file the old place. For nanobot, the panel asks for the nanobot program, but ShadowCode needs the Python behind it. Correction: make both work, or hide Locate for them and explain the way back.

**CX-R3-2. A different agent's program can pass as this agent (P3).** A Hermes agent accepted a stand-in that named itself OpenCode, and the profile said "Hermes answered through the local model." The other program then runs without its own limits, and Locate is gone, so only removing the agent undoes it. The Add Agent wizard has the same older gap. It needs a mistaken choice of file. Correction: compare the name given in the handshake, and keep Locate available. The CISO should confirm the severity.

### Remaining deductions

| Points | Criterion | Reason | Can work in this code remove it? |
| ---: | --- | --- | --- |
| 0.5 | 1 | Nobody walked setup in the running packaged app for this review | No. It needs one observed walk with the test app |
| 0.5 | 2 | CX-R3-2 | Yes. Check the handshake name and keep Locate available |
| 0.5 | 3 | A few refusals still give no next step, such as "That message isn't in the version of the conversation you're looking at." | Yes. Add one sentence to each |
| 0.5 | 4 | CX-R3-1 | Yes. Make Locate work for OpenClaw and nanobot, or hide it there |
| 1 | 5 | README still puts round numbers and test counts straight after its first paragraph. The Mac part of the guide has nothing on Memory, Models or removing the app | Yes, in the documents. Move the build notes down and link the matching Help topics |
| 0.5 | 6 | Report a Problem opens a README section that is not on the public main branch yet | No. The owner has to publish it |

### Recommendation

**Approve from customer support,** on the same condition as before: README's "Get help" section must be public before or with the release. Correct CX-R3-1 and CX-R3-2 next. Nothing I found blocks the release.

### Check of the last corrections

Version reviewed: `be3790e4`. **Score: 99 / 100** (96.5 before). I ran 22 selected tests and gave stand-in programs to the built engine. No real agent was used.

| Item | Result | Evidence |
| --- | --- | --- |
| CX-R3-1, OpenClaw (`7f7d0390`) | VERIFIED up to the start of a session | A copy in an unusual folder is recognized by its package and paired with a supported Node.js. A file without that package is refused with what to choose. OpenClaw's own session was not run |
| CX-R3-1, nanobot (`7f7d0390`) | VERIFIED | A launcher that names its Python passes, with the approval step loaded. Launchers that start with `env` or a shell line are refused. Following the message and choosing the Python then passes |
| CX-R3-2 (`4274fb13`) | VERIFIED | A Hermes agent refuses programs named OpenCode, goose, Grok, OpenClaw and nanobot: "That is OpenCode, not Hermes. Choose the Hermes program." The saved program stays, and Locate stays until a check passes. The test covers Add Agent too. Names that contain "hermes" pass |
| Refusals (`be3790e4`) | VERIFIED | The refusal I quoted now names the arrows beside a message, which exist. The new sentences I checked are true. The short ones that remain mostly explain themselves |
| README | VERIFIED | No round numbers or test counts before Install and First run. First run names real actions |
| Mac guide | VERIFIED | Memory, Models and removal are there. I compared their controls and folders with the source |

**Stated limits.** All three are acceptable.

- *An unknown name is accepted.* Refusing it could lock out a real agent that changes or omits its name. The mistake must also answer the same protocol and give the check phrase.
- *Pi and Open Interpreter are not compared.* They use other protocols, so mixing them with the agents above should fail at the start (by reading).
- *An `env` launcher for nanobot is refused.* ShadowCode can't know which Python it means, and the message gives a step that worked.

**New defects:** none at P3 or above. P4, no points: a program that only echoes its input still gives "ShadowCode doesn't offer initialize."

| Points left | Criterion | Reason | Who can remove it |
| ---: | --- | --- | --- |
| 0.5 | 1 | Nobody walked setup in the running packaged app for this review | Not a code change. One observed walk with the test app |
| 0.5 | 6 | README's "Get help" section is not on the public main branch yet | The owner, by publishing it |

Scores by criterion: 14.5, 20, 15, 20, 10, 9.5 and 10.

**Approve from customer support,** if README's "Get help" section is public before or with the release.

## Final review at ef06da3b

Added from the reviewer's own record on 23 December 2026. The last check below replaces its score.

Read at `ef06da3b` on review/sc-data. Reading only: I ran no tests, app or agent.

**Score: 98/100 (99 at be3790e4). No P0, P1 or P2. Recommendation: approve. The three P3 points below are small text or message corrections.**

### What was asked

| Item | Result |
| --- | --- |
| CHANGELOG sentence from a0c2166a | **True for the seven agents named in the next row, not for nanobot** (CX-R4-1). The second half, about "you denied", is true: the outcome now reads "stopped after a request was denied", and no "you denied" text is left in the app or documents |
| UX-C9, the room says when ShadowCode declines | **Works by reading** for Hermes, OpenCode, goose, Grok, Pi, OpenClaw and Open Interpreter. One notice per turn, every case in Activity, shown as plain text. The gap is nanobot |
| Texts in a6832dfc | **Accurate where I checked.** OpenClaw's limit is 580 seconds, Hermes's is 30 minus 3 = 27 seconds, a redirect from https to http is refused, and the Remove Project steps match the button and dialog |
| Chief's P4, "no longer at" | **Confirmed by reading.** I rate it P3 (CX-R4-2) |

### Findings

#### CX-R4-1, P3: nanobot's unclear changes are declined without a word in the room

- `Adapters/Nanobot/NanobotGate.swift`, `describe`: when nanobot wants to write over a file that isn't readable text or is over 2 MB, the gate refuses inside nanobot's own process. ShadowCode gets no request, so it adds no notice. Activity can show the step as failed, without the reason. The customer hears why only if nanobot says so.
- Nothing is changed or lost. The CHANGELOG sentence is what is wrong.
- **Replace** "The room then says so, and a task that ends because of it no longer says that you denied the request."
- **With** "The room then says so, except with nanobot, where only the agent is told why. A task that ends because of a declined request no longer says that you denied it."
- Better later: send these refusals to the room as well. Then the present sentence is right.

#### CX-R4-2, P3: an agent file that can't be run is reported as gone

- `Coordinator.swift:1579`. `programIsMissing` really tests whether the file can be run. A file that is there but has lost that permission gives "Its program is no longer at PATH." The customer finds it there. The next step, Check Again, still leads to a correct explanation and to Locate.
- **When the file exists, say** "ShadowCode can't run its program at PATH." Keep the present sentence when it doesn't exist.

#### CX-R4-3, P3: nanobot is told that the person declined when nobody did

- `NanobotGate.swift:283` sends this for every refused request, including one that ran out of time or that ShadowCode declined itself. nanobot may repeat it to the customer. cb4a3862 corrected the same wording for Pi.
- **Replace** "The person declined this in ShadowCode, so nothing changed. Don't try it again."
- **With** "This was declined in ShadowCode, so nothing changed. Don't try it again."
- No separate points: same place and same cause as CX-R4-1.

#### CX-R4-4, P4, no points: the notice gives no next step

- `AgentAdapter.swift`, `DeclinedRequest.notice`. It says what happened and why, but not that the change wasn't made.
- **Unclear change:** "ShadowCode declined a request from NAME without asking you, because it couldn't show exactly what would change: TITLE. That change was not made. You can ask the agent to name the file and the exact change."
- **Whole folder:** "ShadowCode declined a request from NAME without asking you, because it also asked for write access to a whole folder: FOLDER. That change was not made. You can ask the agent for only the change you need."

#### CX-R4-5, P4, no points: rare silent refusals

- Pi: a request that belongs to no known tool call. Open Interpreter: a command when commands are off, or an empty one. The room says nothing. I saw no document that promises otherwise for commands.

### Score

| Criterion | Weight | be3790e4 | Now | Deduction, and who can remove it |
| --- | ---: | ---: | ---: | --- |
| First run and setup | 15 | 14.5 | 14.5 | 0.5: nobody walked setup in the running packaged app. A check, not a code change |
| Labels and wording | 20 | 20 | 20 | |
| Error messages | 15 | 15 | 14.5 | 0.5: CX-R4-2. Developer |
| Undo, confirmation, recovery | 20 | 20 | 20 | |
| Help and documents | 10 | 10 | 9.5 | 0.5: CX-R4-1, the CHANGELOG claim. Developer, one sentence |
| Support path, diagnostics, uninstall | 10 | 9.5 | 9.5 | 0.5: "Get help" in the README isn't on the public main branch yet. Owner, by publishing |
| Control of own data | 10 | 10 | 10 | |
| **Total** | **100** | **99** | **98** | |

CX-R4-2 was already there at be3790e4. I missed it then, so that half point corrects my earlier score. It is not a new regression.

**Not checked:** the running app, real agents, how the notice looks, the "@" file-name rule for OpenClaw and Pi, and the rule for read-only agents.

## Last check at fbc0b89f

Added from the reviewer's own record on 23 December 2026. The score, 99, replaces the ones above.

Read at `fbc0b89f`. Reading only: no build, test or app run by me.

**Final score: 99/100 (98 at ef06da3b). No P0, P1 or P2, and no regression found in the changed texts. Recommendation: approve.**

| Item | Verdict | Evidence |
| --- | --- | --- |
| CX-R4-1, CHANGELOG line 12 | **Closed by reading** | Names the nanobot exception. The new sentence about moves agrees with the code for Open Interpreter, OpenClaw and the ACP agents. An ACP move sent without a diff shows the text that would be replaced instead of the sentence |
| CX-R4-2, program that can't be run | **Closed by reading** | A file that exists but can't be run gives "ShadowCode can't run its program at PATH." A missing one keeps the old sentence, and any other failure keeps its own reason. The next step is unchanged. No test covers it |
| CX-R4-3, nanobot's refusal | **Closed by reading** | "This was declined in ShadowCode, so nothing changed." No copy of the old sentence is left |
| CX-R4-4, CX-R4-5 | Open, P4, file 19 | No points held |

### New card texts

- **"There is already something at PATH. This move may replace it."** Good. It says what is there, what may happen and where. "Something" is right, because it can be a file, a folder or a link. "May" is right, because ShadowCode doesn't know what the agent does. The new test covers a text file, a picture, a locked file and a folder, and no warning for a free name or a change of capitals.
- **"... because the request names too many large files."** Good. It reads well after both openings, "Its current content isn't shown" and "Its content can't be shown". The customer knows that the content is unseen and can deny.
  - P4, no points, file 19: it gives no next step, and it also appears when one file is named many times. Possible text: "the request covers more text than one card can show. You can deny it and ask for fewer files at a time".

### Score

| Criterion | Weight | ef06da3b | Now | Deduction |
| --- | ---: | ---: | ---: | --- |
| First run and setup | 15 | 14.5 | 14.5 | 0.5: nobody walked setup in the running packaged app |
| Labels and wording | 20 | 20 | 20 | |
| Error messages | 15 | 14.5 | 15 | |
| Undo, confirmation, recovery | 20 | 20 | 20 | |
| Help and documents | 10 | 9.5 | 10 | |
| Support path, diagnostics, uninstall | 10 | 9.5 | 9.5 | 0.5: the README's "Get help" isn't on the public main branch. Owner, by publishing |
| Control of own data | 10 | 10 | 10 | |
| **Total** | **100** | **98** | **99** | |

**Not checked:** test results for this commit, the cards on screen, and real agents.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met.

### ShadowCode at 1690a8c8 · Customer Support (number 11)

Reading only: no build, test or app run by me.

**Score: 96.5/100 (99 at fbc0b89f, my last score). The macOS 15 corrections hold by reading and by GitHub's log. I object to one thing: the README sends people with macOS 15 to a version that can crash there, without a warning (CX6-1, P2). It is a text correction. With the texts below the score is 98.**

SC-117 was already in the version that I scored 99. I missed it. That score was too high for macOS 15.

#### What a person with 3.0.0 or 3.0.1 on macOS 15 needs to know

1. The app can quit by itself, and why. It is not their Mac, their library or an agent.
2. It may happen each time the app opens. The sidebar draws the agents' pictures of every room, and 3.0.1 has the fault there. This is my reading of the 3.0.1 source. Nobody ran it on macOS 15.
3. Not to delete or move the ShadowCode folder. Removing the app and its data is what people try first, and here it costs them their rooms and does not correct the fault.
4. What to do now, and that no setting is known to avoid it.

The Chief's text covers point 1. It leaves out 2, 3 and 4.

##### Exact words for the 3.0.0 and 3.0.1 release pages (owner's decision) and for the README

*Records officer's note:* the owner decided on 23 December. Both public release pages now start with Support's warning. Text below that calls this open is older. **Later on 23 December:** 3.0.2 was published on the owner's decision, from `main`, with README's warning and "Get help" section. The pages of 3.0.0 and 3.0.1 now point to it. It is not notarized. Support has not scored again since.

In the README, put it directly under "### Install on a Mac":

> **Known problem on macOS 15:** ShadowCode 3.0.0 and 3.0.1 can quit by themselves when they show agents' pictures, for example for a room in the sidebar. This may happen each time you open the app. We know of no setting that avoids it. We have not seen it on macOS 27, and we have not tested macOS 26. If you have macOS 15, wait for the next version before you install. If it already happens to you, keep the folder `~/Library/Application Support/ShadowCode`. It holds your rooms and settings, and deleting it does not solve the problem. The fault is corrected in the source, and the next version will contain the correction.

After the release, replace the last sentence and "wait for the next version before you install" with the number of the corrected version.

**README, Requirements.** Replace "Release testing ran on macOS 27.2 (Mac mini, 24 GB); older macOS versions were not tested." with:

> Release testing of 3.0.1 ran on macOS 27.2 (Mac mini, 24 GB). Versions 3.0.0 and 3.0.1 have a [known problem on macOS 15](#install-on-a-mac). The current source also passes its automated tests on macOS 15.8.3, on GitHub's virtual Mac. macOS 26 was not tested.

**CHANGELOG, line 8.** True. Add at its end:

> Your rooms and settings are not the cause. Keep them when you update.

#### Known faults: yes, put them in the Guide

Three can puzzle a customer, and each has a way round. Add this to `docs/USER_GUIDE.md` before "## Remove a project on Mac":

> ## Known problems on Mac
>
> - **Several requests are waiting in one room.** The room link in **Inbox** can open the room at the last request instead of the one you chose. Read the file or command on the card before you answer. You can also answer on the card in **Inbox** itself.
> - **A search result opens the room but not the message.** The message belongs to another version of the conversation. Use the arrows beside **2 of 3** on an edited message to change the version. The page may then move to the message you searched for.
> - **The window is slow while a very long code block arrives or opens.** Wait a few seconds. In our tests this was worst on a virtual Mac with macOS 15.

Add to "Get help" in the README: "The guide lists [known problems](docs/USER_GUIDE.md#known-problems-on-mac)."

The README already links `.ai-learning/KNOWN_ISSUES.md` as "the full list". That file is a working record for developers, and a customer can't use it.

#### Defects

| ID | Severity | Defect | Correction |
| --- | --- | --- | --- |
| **CX6-1** | **P2** | The README says "macOS 15 Sequoia or later", links to 3.0.1 and gives the install steps, but does not mention the crash. Only the CHANGELOG does, under "Unreleased". A person can follow every step and get an app that quits, with no explanation. P2, not P1, because the fault itself is counted as SC-117 | The two README texts above. The release pages are the owner's decision and don't hold points here |
| **CX6-2** | P3 | The known faults are nowhere in the customer documents | The Guide section above |
| **CX6-3** | P3 | A search result from another version opens the room and then says nothing. The page can move to that message later, when the person changes the version for another reason | Forget the target when the messages are loaded and it is not among them. Say "This message is in another version of the conversation." |
| **CX6-4** | P4 | The CHANGELOG doesn't mention two corrections that people will notice | Add: "On Mac, a room opens at the message you chose, also while a request is waiting. On macOS 15, it also stays at the end while a reply grows, and text in code blocks is easier to read." |

The Inbox fault (P3) and the slow code block (P3) are already known. I agree with both ratings. The Inbox fault stays P3 only because each card names its own request and the same card can be answered in Inbox.

#### Score

| Criterion | Weight | fbc0b89f | Now | Deduction, and who can remove it |
| --- | ---: | ---: | ---: | --- |
| First run and setup | 15 | 14.5 | 14 | 0.5: nobody walked setup in the running packaged app. 0.5: on macOS 15 the assembled app was started only with an empty library. The app tests drew rooms there, the packaged app didn't. A check, not a code change |
| Labels and wording | 20 | 20 | 20 | |
| Error messages | 15 | 15 | 14.5 | 0.5: CX6-3. Developer |
| Undo, confirmation, recovery | 20 | 20 | 20 | |
| Help and documents | 10 | 10 | 8.5 | 1: CX6-1. 0.5: CX6-2. Developer, text only |
| Support path, diagnostics, uninstall | 10 | 9.5 | 9.5 | 0.5: "Get help" isn't on the public main branch. Owner, by publishing |
| Control of own data | 10 | 10 | 10 | |
| **Total** | **100** | **99** | **96.5** | |

#### What I checked myself, by reading

- The product changes from 52cb8547 to 1690a8c8, and the customer documents from fbc0b89f.
- **SC-117:** the two views no longer contain each other. The loop is in the source of the v3.0.0 and v3.0.1 tags, and the 3.0.1 sidebar draws up to three pictures for each room.
- **GitHub's three logs:** macOS 15.8.3, 252 app tests passed twice, 684 engine tests passed, and avatarsAndLogosDoNotContainEachOther ran and passed in both app jobs.
- **Local check:** the app-test log in the shipped style, with 252 tests passed.
- README, CHANGELOG and Guide for macOS 15, 3.0.x and known problems.

#### Taken from the brief, not checked

- That all 10 GitHub jobs passed, that every local step returned 0 and that the owner check was clean.
- The Inbox fault, the search fault and the slow code block with its times. I read the code of the first two but did not reproduce them.
- That the scroll faults are gone, and the new contrast value.

**Nobody tried:** the released 3.0.0 or 3.0.1 on macOS 15, a real Mac with macOS 15, macOS 26 and a real trackpad.

### ShadowCode at 5deeb98b · Customer Support (number 11)

Reading only: no build, test or app run by me.

**Score: 98.5/100 (96.5 at 1690a8c8). No P0 to P3 left from Support. My objection is withdrawn. Condition: the complete check and GitHub's macOS 15 jobs pass on this commit.** When I looked, the local check was still running (ten steps recorded, all 0, no result yet for the Swift tests), and I had no GitHub result for it.

| ID | Verdict | Evidence |
| --- | --- | --- |
| CX6-1, README warning | **Closed** | The warning is before the first install step, and the download line and Requirements link to it. The shortening lost nothing important: macOS 26 is named under Requirements |
| CX6-2, known problems | **Closed** | The section exists, the README links to it, and both entries are true. Leaving out the two corrected faults is right |
| CX6-3, search result from another version | **Closed by reading** | The alert appears, the target is forgotten, and a test covers an open and a closed room. The statement is true for messages: the whole conversation is read, and nothing deletes single messages |
| CX6-4, CHANGELOG | **Closed in the main** | The sentences about opening, scrolling back, versions and shortcut keys agree with the code. It doesn't mention that a room on macOS 15 now stays at its end while a reply grows. No points |

#### The alert

"This message isn't in the version of the conversation shown here. Use the arrows on an edited message to see its other versions." It is clear, and says what happened and what to do.

#### New, all P4, no points, for file 19

1. **CX7-1, the arrows are also on regenerated replies.** If only a reply was regenerated, there is no edited message to find. Replace the second sentence with: "Use the arrows on an edited message or a regenerated reply to see the other versions."
2. **CX7-2, a request can get the words for a message.** The same function handles requests. If someone opens a request from Inbox and it is answered or ends before the room is read, the alert speaks of a message and of versions. The time is very short. For a request, say nothing, or: "This request is no longer waiting." Traced, not run.
3. **CX7-3, the CHANGELOG says "so update if you use macOS 15".** Until the next release there is nothing to update to, and the README says to wait. Replace with: "Versions 3.0.0 and 3.0.1 contain this fault. If you use macOS 15, update as soon as a later version is available."

#### To remember

- **Requirements** says that the current source passes its automated tests on macOS 15.8.3. I saw that for 1690a8c8. This commit changes the scrolling code for macOS 15, so the sentence needs GitHub's result for it.
- **At the release,** "wait for the next version before you install" and "Don't use 3.0.0 or 3.0.1" need the number of the corrected version, and the download links must change with them.
- The release pages of 3.0.0 and 3.0.1 still need the warning. That is the owner's decision.

#### Score

| Criterion | Weight | 1690a8c8 | Now | Deduction |
| --- | ---: | ---: | ---: | --- |
| First run and setup | 15 | 14 | 14 | 0.5: nobody walked setup in the running packaged app. 0.5: on macOS 15 the packaged app was started only with an empty library. Both are checks |
| Labels and wording | 20 | 20 | 20 | |
| Error messages | 15 | 14.5 | 15 | |
| Undo, confirmation, recovery | 20 | 20 | 20 | |
| Help and documents | 10 | 8.5 | 10 | |
| Support path, diagnostics, uninstall | 10 | 9.5 | 9.5 | 0.5: "Get help" isn't on the public main branch. Owner, by publishing |
| Control of own data | 10 | 10 | 10 | |
| **Total** | **100** | **96.5** | **98.5** | |

**Not checked:** the alert and the scrolling on screen, the released 3.0.x on macOS 15, macOS 26, and a real Mac with macOS 15.


### Confirmation for 3c30d5f8

Reading only. I also read the local check's summary.

1. **Wrong in the diff, in my field:** nothing at P0 to P3. One P4, no points: the Guide's "very long block can still make the window wait" gives no next step, but none is needed.
2. **Earlier items:** CX7-1, CX7-2 and CX7-3 are closed by reading. The alert now names requests and regenerated replies and is true in both cases. The CHANGELOG no longer tells people to update to a version that doesn't exist yet. The Guide and CHANGELOG agree with the code about long code blocks: over 8 KB, before macOS 27.
3. **Score:** 98.5 if all ten GitHub jobs pass. **98** if a job fails for a reason outside the product, because the README then says something unproven: that the current source passes its tests on macOS 15.8.3. If a job fails because of the product, I must score again.
4. **Approve**, on condition that all ten GitHub jobs pass on this commit.

The other deductions are unchanged: setup not walked in the running packaged app (0.5), the packaged app started on macOS 15 only with an empty library (0.5), and "Get help" not on the public main branch (0.5).


### Confirmation for 56372a6c

Reading only.

1. **My area:** the README, CHANGELOG and Guide have not changed since 3c30d5f8, and only `RoomView.swift` changed in the product. One sentence is now slightly too strong, CHANGELOG line 10: "no longer moves the page". Before macOS 27 the page can still move by about one line in the rare cases that the coordinator lists as P4. **P4, no points.** The proposed sentence is true and clearer. Use it: "If you scroll up, a new reply or request no longer takes you away from what you are reading." The rest still describes the behaviour truthfully. The rare small movements need no entry in the Guide.
2. **Approve.** No P0 to P3 in my area. The correctness of the scrolling code is for the Principal Engineer and QA to judge.
3. **Score:** 98.5 if the second macOS 15 run passes. If it fails because of the product, 98 and no approval until it is corrected, because someone reading back would then be moved, against the CHANGELOG. If it fails for a reason outside the product, 98.5 stands, because the first run passed on this commit.
4. **SC-117:** I support closing it. The loop is gone, and its test ran and passed on macOS 15.8.3. The warning about 3.0.0 and 3.0.1 must stay, because closing it does not correct those versions.

Deductions as before: setup not walked in the running packaged app (0.5), the packaged app started on macOS 15 only with an empty library (0.5), "Get help" not on the public main branch (0.5).


### Confirmation for 7ad464d2

Reading only. I saw no GitHub log for this commit, so its results are from the coordinator's page.

**Score: 98.5, confirmed. Approve, if final29 is complete, with a summary for all three test suites.** My earlier condition was not met by 56372a6c: the same scrolling code failed later on GitHub. My 98.5 for it was therefore too early. The fault is corrected here, and by the page both app-test jobs then passed twice.

| Text | Accurate? |
| --- | --- |
| README line 77, tests on macOS 15.8.3 | **Yes for this commit, by the page.** P4, no points: "the current source" becomes unproven with every new commit, as cad1c172 showed. Better: "The source of 23 December 2026 also passed its automated tests on macOS 15.8.3, on GitHub's virtual Mac." |
| CHANGELOG, scrolling | **Yes.** The new sentence is in. The listed P4s (up to 31 points short of the end, a first step of 1.5 points taken back once) don't take anyone away from what they read. They need no customer text |
| Warnings about 3.0.0 and 3.0.1 | **Yes,** in the README, CHANGELOG and Guide. They must stay after SC-117 closes |

**No new finding at P0 to P3.** The early end of a test run (final24 and final28) is unexplained, and nobody has seen it in the app. I take no points and want no customer text for it. It must stay in the records as an open question, because an app that ends itself would look to a customer like SC-117. If it is ever traced to the product, I score again.

**SC-117 can close.** The avatar code has not changed since I saw its test pass on macOS 15.8.3.

## Check of the texts for SC-140

*Written by the records officer on 24 December 2026, from the Chief's ruling in file 20 and the coordinator's report. Support's two reports themselves are not copied here.* By reading only.

- **`4e654060`: not confirmed. Score for these texts: 98.5.** The changelog and the guide said that 3.0.0 and 3.0.1 leave the newer library alone. Support found that 3.0.1 offers **Move Damaged Database Aside…** for it, as its main button.
- **`9e597594`: confirmed. Score for these texts: 99.** The changelog, README and guide now say not to choose that button, and how to go back with one's own copy.
- The 99 is for the customer texts at `9e597594` only. It does not replace Support's 98.5 for `7ad464d2`, and the weighted score stays 96.525.

## Check of the live release page of 3.0.2

*Written by the records officer on 24 December 2026, from the coordinator's relay of Support's report. The report itself is not copied here.* By reading only.

**Confirmed:**

- The warning about 3.0.1's button is in "Install or update", after "don't go back to an older version with it".
- The link to the README on `main` works.
- Nothing on the page contradicts the texts at `9e597594`.
- The release is still the latest one, and not a draft or a prerelease. It has the same tag and the same two files. The ZIP's checksum at GitHub matches the page.

**Score: 99, for the customer texts only.** It does not replace Support's 98.5 for `7ad464d2`. The remaining point: setup walked in the running packaged app, and the packaged app started on macOS 15 with a library that isn't empty.

**Still open at that check:** the links to the tag and the order of the steps. Both were corrected later that day (see below). SC-142 remained open at that point.

**Not checked by Support:** the page before the change, the ZIP's contents (only checksums), 3.0.1 when it runs, and the page in a browser.

## Check of the links and the order on the release page

*Written by the records officer on 24 December 2026, from the coordinator's relay of Support's report. The report itself is not copied here.* By reading only. It covers the first of the two later changes of the page.

**Confirmed:**

- The three links lead to `main`, and their targets exist.
- The README, changelog and guide there are the same as at `9e597594`.
- Only four lines of the page changed. The release and its files are unchanged.

**Score: 99, for the customer texts only.**

**Support found a fault in the new step:** "before you update" was missing. Support proposed the sentence that is now on the page. The Chief checked that second change, not Support.

Support's note on the next version is in file 20, requirement 7.

**Not checked by Support:** the page in a browser, the ZIP's contents, and 3.0.1 when it runs. Support took the text from before the change from the coordinator's evidence folder outside the repository.

## SC-142 closure · 24 December 2026

The README now links to [recovery after the 3.0.1 button](../docs/USER_GUIDE.md#recover-a-library-moved-aside-by-301). The guide covers a fresh replacement library and preserving matching sidecars. Stop if the set is incomplete or ambiguous. [Both synthetic trials passed](SC-142/README.md). Closed at the owner's direction without a new Support score.
