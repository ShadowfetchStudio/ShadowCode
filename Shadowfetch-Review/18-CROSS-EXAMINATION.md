# ShadowCode · 25 December 2026 · cross-examination

Ten independent domain reviews and the independent chair intake preceded the exchange. The table summarizes challenges. The reviewer reports provide individual replies and evidence.

| Challenge | Objection |
|---|---|
| Sterling → Hayes | A loop fix in tool discovery does not prove the project list terminates. Exercise cycle and exhaustion separately. |
| Hayes → Sterling | A typo reaches the wrong identity, but a stub never signed anything. Fail before selection and leave both supported invocations intact. |
| Lawson → Brooks | The partial deletion used a real directory and stubbed SQL. Require real SQLite plus a full retention set on migration failure. |
| Brooks → Chen | Zero long delays in one benchmark does not supersede older loaded-run outliers. Separate queue measurements from packaged interactive latency. |
| Chen → Hayes | Cycle detection alone leaves infinitely many different cursors. Enforce a page ceiling too. |
| Laurent → Bennett | Is the local model promise discoverable if import-only choices are hidden? Inspect the model list and recovery copy. |
| Bennett → Laurent | A screenshot cannot establish keyboard or live-window behavior. Do not infer missing tabs from captures alone. |
| Foster → Laurent | Repeated notes links need identity in the accessible name. Check the labels at compact width. |
| Mitchell → Bennett | Explain what an export actually includes and whether a failed undo can be retried. |
| Morgan → platform decisions | The macOS login Keychain and a protection class are distinct. No evidence shows exposed credentials. |

### Resolution by evidence

A failed library upgrade could delete an unrelated sibling and retire a recovery point. New cleanup checks ownership and file type and rotates backups only after success. The bridge now rejects stalled pagination and mismatched replies. Regression tests caught two issues introduced during this review, in recovery text and disabled badge contrast. The final changes preserve the original test thresholds. A response needs the correct request ID. Export warnings now cover private text and revisions. Help describes external tools even with a local model. Keychain documentation limits claims to the mechanisms in use. No credentials were migrated or exercised. No guarantee about locked-device behavior follows.

| ID | Source commit | Independent verifier | Verification method and result |
|---|---|---|---|
| SC25-01 | `3f848d15` | Nathan Brooks | sc-sre-final · db.partial-notes, unmarked UUID, file and directory sentinels survive, marked orphan removed. Locally verified. |
| SC25-02 | `3f848d15` | Nathan Brooks | sc-sre-final · three real copies, four failed migrations and version 7 retained. Locally verified. |
| SC25-03 | `35f17495` | Alexander Hayes | sc-bridge · cycles, 200 distinct cursors, valid pages and cancellation. Locally verified. |
| SC25-04 | `3f848d15` | Nathan Brooks | sc-sre-final · injected sidecar failure retained both files and identified the damaged copy. sc-recovery initially lost reassurance on a rejected backup, corrected and rechecked. Locally verified. |
| SC25-05 | `35f17495` | Alexander Hayes | sc-bridge · stale and absent JSON/SSE IDs, session binding and normal replies. Locally verified. |
| SC25-06 | `35f17495` | Alexander Hayes | sc-bridge · synthetic capability list and persisted fallback after restart. Locally verified. |
| SC25-07 | `96f9366f` | Victoria Sterling | sc-script1 · argument checks before building. sc-package2 · isolated test identity. Locally verified. |
| SC25-08 | `96f9366f` | Evelyn Morgan | Source comparison and Apple TN3137. Documentation corrected. No credential migration or protection-class guarantee. Locally verified. |
| SC25-09 | `88d1f88a` | Rebecca Lawson | sc-ui-check, sc-ui-shipped · synthetic key ownership, loss of key status, cancellation and cleanup. Locally verified. |
| SC25-10 | `88d1f88a` | Isabella Laurent, Amelia Foster | Model list before and after. sc-model2 and sc-modelstyle2 · retry instructions in both appearances after fixing wording. Locally verified. |
| SC25-11 | `88d1f88a` | Isabella Laurent | Compact Projects PNGs at 820×560, BoardWorkflowTests and full-size comparison. Locally verified. |
| SC25-12 | `88d1f88a` | Amelia Foster | sc-ui-shipped · approval Links, two agents and matching filenames. Work renders show requester. Locally verified. |
| SC25-13 | `88d1f88a` | Charlotte Bennett, Amelia Foster | sc-tile2 and sc-tilestyle2 · original disabled state dimmed the badge. Custom button style restored contrast without enabling unsupported agents. Locally verified. |
| SC25-14 | `88d1f88a` | Sophia Mitchell | sc-ui-check · help compared with external-tool behavior. No real network traffic needed. Locally verified. |
| SC25-15 | `88d1f88a` | Sophia Mitchell, Rebecca Lawson | sc-ui-check · README and Help match 15-minute default, user setting and agent cutoff. Locally verified. |
| SC25-16 | `88d1f88a` | Sophia Mitchell | sc-ui-check · revised plaintext and instructions in Markdown and JSON exports, warning verified in source. Locally verified. |
| SC25-17 | `88d1f88a` | Sophia Mitchell | sc-ui-shipped · failed write, retry, draft and deadline identity. Locally verified. |

### Independent ruling

## Catherine Blackwood · Independent final assessment of ShadowCode

**81/100 · VERIFICATION INCOMPLETE. Release veto.** I examined the changes from 2b883589 to 88d1f88a, both rounds of the ten independent reports, the challenges, register, carry-forward record and raw local results. I made no implementation changes and did not run the tests. I checked commands, outcomes and assertions against the source. The weighted score moved from 74.25 to 88.15. All ten scores remain below 95. Both the weighted result and this separate assessment miss 97.

| Fixed chair criterion | Initial | Revised | Basis for change |
|---|---:|---:|---|
| Implementation correctness | 19/30 | 26/30 | Three bridge failures addressed with positive and negative cases. Scope transitions and large lists remain open. |
| Recovery and data protection | 17/25 | 22/25 | Real SQLite retention, ownership, restore failure and room retry checks. Combined failure and live permissions remain open. |
| Regression protection | 12/20 | 18/20 | Both final control styles passed after catching two UI regressions with the existing checks. Repeated release-commit verification remains open. |
| Release reproducibility | 6/15 | 10/15 | Invalid flags rejected, test bundle checked and started. No release-identity archive or current hosted certification. |
| Demonstrated end-user workflows | 0/10 | 5/10 | Packaged quit, forced termination, reopening and hosted control activation. Live agent and assistive journeys remain open. |

### Chair challenges and rulings

1. **Sterling.** Argument rejection before selecting a signing identity stands. A receipt from a dirty test build cannot attest to the final distribution package. Interrupt promotion between app and receipt and verify a stale pair is rejected.
2. **Hayes.** Accept SC25-03, 05 and 06 for the failures reported. In macos/Sources/ShadowCodeKit/Bridge, ShadowBridge.swift:350–386 and MCPClient.swift:189–208 now correlate replies before updating session state, persist the actual fallback and reject stalled cursors. The original unbounded sign-in path merits P1 despite the fixture stopping early. A nonterminal page at 1,000 projects still returns a subset. Test that boundary and cancellation during a reply. Do not infer complete coverage from pre-cancellation.
3. **Morgan.** SC25-08 narrows a claim. The Keychain implementation is unchanged. Require isolated lock, denied access, update, deletion and upgrade evidence before relying on credential lifecycle behavior. The baseline scan cannot certify new files.
4. **Lawson.** Shortcut capture checks are component tests using simulated windows. Physically change tabs and windows, close Settings, then verify ordinary typing and restoration of the prior global shortcut. The two first app runs each have ten issues across two tests. Corrected focused runs cannot replace complete reruns.
5. **Laurent.** Accept the compact Projects and local-file guidance corrections. A partial row and simulated verification cannot establish that a user sees progress after Finder import. Verify a successful large import and all Settings tabs in an active window.
6. **Chen.** Coordinator latency omits return to the UI. The later packaged measurements below supersede any inference that zero coordinator outliers clears SC-048. No trace identifies a specific blocking function.
7. **Brooks.** Accept the P0 sibling preservation, P1 failed migration retention and reported rollback case. LibraryBackup.swift:123–139 and ShadowCodeScene.swift:140–148 still use existence or readability as proxies. Exercise inaccessible WAL/SHM, lost backup access during rollback, forced death and relaunch. Confirm file contents and the actual alert before claiming unconditional recovery.
8. **Foster.** Distinct request names and targets stand. The hosted test omits the compact overlay callback in RootView.swift:169–179. Check keyboard focus on the intended card, subsequent inspector preference, VoiceOver order, enlarged text, contrast and Reduce Motion.
9. **Bennett.** Unavailable controls are correctly disabled. First success and trust still need actual directed replies, selective cancellation, two simultaneous edits and reopening in fresh and returning profiles. No retention or comparative speed finding follows from button states.
10. **Mitchell.** README.md:52–54 now says “by default”, resolving the interim P3. Preserve the export warning and verify its native panel at compact width. Test restore at the 30-second expiry boundary and check whether users understand optional command access.

### Evidence and outstanding gates

- The named files below are under scratch/board25/logs. sc-bridge:81–92,107–110 and BridgeTests.swift:233–303 cover stale JSON/SSE, preserved sessions, repeated and 200 distinct cursors, known projects and polling after reopening. sc-sre-final reports 13 startup and 28 storage cases. sc-core1 lists 710 tests, with 679 pass lines and 31 skips. sc-package2 verifies and launches the isolated test app. These are separate scopes.
- sc-app1 and sc-shipped1 failed the retry phrase and badge contrast. sc-model2, sc-modelstyle2, sc-tile2 and sc-tilestyle2 passed the corrected focused cases without relaxing InkTests. At chair inspection sc-app2 and sc-shipped2 had no terminal summaries or exit records. Use the final test matrix for their later disposition. Do not count filtered reruns twice.
- SC-048 remains open. In sc-room10000 and sc-instrumented-1/2, six immediate 230-send fills with 10,000 prior messages recorded **3 of 1,380 above 50 ms**, up to 56.83 ms. The four sc-settled-build-1/2 fills recorded **0 of 920** after a diagnostic two-second delay verified in the scratch RoomProbe.swift diff. The delayed variant changes the workload. Separately, sc-diagnostic recorded **5 of 1,000**, up to 83.59 ms with 83.05 ms on return. The sample has an empty call graph. Repeat immediate fills on an idle candidate and correlate slow returns with main-thread work. Keep the original threshold.
- Keep SC-138 open pending explanation of early exits or the prior three consecutive complete checks on a single release commit with both exit traces and written acceptance. Six selected legacy tests reused prior binaries. They give no platform-wide result. Keep the prior numbered and unnumbered backlog distinct.
- Complete the fresh and returning five-job matrix, real provider checks including goose and Open Interpreter under authorized test conditions, disconnect and scope-change races, durable deletion under storage failure, and supported-OS checks. Require exact-commit hosted builds, a signed and notarized candidate, first launch, rollback and a final review of package contents and disclosures. No prior conditional decision transfers to this candidate.

The later sc-images2 log records 84 renders, one completed snapshot test and a separate skip. I inspected sc/latest/projects-compact-dark.png and setup-choose-compact-light.png. All three project actions are legible and unsupported entries retain status badges. The dark sidebar symbols remain faint in this capture. Check them in a live foreground window.

### Final reconciliation · 88d1f88a

**81/100 · VERIFICATION INCOMPLETE. Release veto stands.** This update supersedes the pending runs above. Regression protection rises one point from the provisional assessment. Both sc-app2 and sc-shipped2 exited zero with 269 passes and six skips each, including both corrected InkTests. Each worker exit followed its completed summary. The ordinary Kit and app total is 948 passed, 37 skipped. The shipped rerun and opt-ins are separate. sc-images2 rendered 84 images and sc-captures-final passed all three supplemental cases. sc-secrets2 reported no matches in 1,743 tracked files.

sc-stress-final passed three short workloads including 3,006 turns and 251 undos. The clock, delayed-send and stale-quit rechecks exited zero, including resumption of 12 tasks. All 17 new corrections have local evidence within the register's stated limits.

**SC-048 remains open.** In sc-idle-room, 2 of 920 sends exceeded 50 ms. In sc-trace-room, 5 of 1,000 did, including one coordinator delay. The new sample captured stacks but cannot assign them to individual sends. In sc-wal-room, none of the 3 slow sends among 2,000 overlapped the measured hard-limit checkpoint. Both idle and WAL runs passed all four reopen checks apiece. Keep the durability bound and trace individual UI returns. SC-138 still lacks repeated full checks and acceptance on one release commit. Prior backlog, live workflows, accessibility, compatibility, hosted and distribution gates remain as recorded above.

---

## Earlier board record

# Cross-examination record · ShadowCode for Mac

Round 1. This file records each material disagreement between reviewers. Defect numbers refer to `13-DEFECT-REGISTER.md`. Points about Shadow Studio are left out.

**Round 1 scores were not changed by cross-examination.** The weighted score stays 74.95.

The Chief gave rulings on the disputed ratings and on the Coordinator design. They are applied here. Points that no one ruled on are marked.

## 1. Severity disagreements

| No. | Defect | Claim | Challenge | Evidence | Resolution |
|---|---|---|---|---|---|
| X-01 | SC-008 | Product rated CPO-C1 P1. CISO and Support rated the same fault P2 | CISO and Support re-rated to P1, and UX upheld P1. Product then re-rated its own finding to P2, because commands are off by default and Add Agent states the exception | `Models.swift:127` and `AgentsView.swift:223` contradict `SettingsView.swift:211`. Traced. Hermes was not run | **P1, one item.** The Chief: off by default makes it less likely, not less false. The scope label, SC-024, stays a separate P2 in the same change |
| X-02 | SC-007 | Accessibility raised it in cross-examination at P2 and asked security to confirm | The Chief tested the real view and coordinator | Executed: one held key approved 3 of 3 requests in the Inbox and 2 of 3 in a room | **P1.** Why the third room card escaped is open |
| X-03 | SC-046 | CTO: P2, the accidental SDK stamp selects older appearance rules | Principal Engineer: P3, an unrecorded choice with a cosmetic effect. The CTO made no change | Measured by both: control sizes differ and nothing is shown broken | **P3.** The Chief: record and assert 15.0, and do not move to 27.0 in this cycle |
| X-04 | SC-045 | Principal Engineer: test images use a different stamp from the shipped app, P2 | No one opposed it. The Chief narrowed it | Runner stamps measured. A host-stamp test was executed | **P2**, as a test-validity fault, not a customer defect |
| X-05 | SC-064 | Support rated CX-C10 P2. Product rated the same fault P3 | Support re-rated its own to P3 | The guide labels the change of product, and the app opens its own Help page | **P3** |
| X-06 | UX-C7 | UX: P3, the banner hides who won | Product: P4, the banner already prints both names in order | `InspectorView.swift:466` confirms it | **P4**, listed as an enhancement. The Chief calls it taste or not worth fixing now |
| X-07 | SC-065 | Product: P3, README describes a tile that does not match | The Chief lists it as taste or not worth fixing now, with no new rating. Support took no position | Traced by Product only | Stays P3. **Open:** whether to fix it this round |
| X-08 | SC-032 | UX and Accessibility: P2 | None on the rating. Product upheld P2 and called it the UX item that matters most | The shortcut was executed. No file rewrite was executed | **P2**, agreed |

## 2. Disagreements about the correction

| No. | Defect | First proposal | Challenge | Evidence | Resolution |
|---|---|---|---|---|---|
| X-09 | SC-002 | Principal Engineer: expire the cards before answering the waiter | CTO: that adds a wait, and an approval already saved could reach the agent after Stop | `Coordinator.swift:1056-1057, 1677-1691`. Traced | **CTO's order.** The Chief: record the cause, answer nil, cancel, then expire. `decide` refuses after an end request |
| X-10 | SC-002, SC-013 | Principal Engineer: once Stop is requested, record Stopped whatever the agent says | Performance and CTO: the time limit sets the same flag, so limits would be shown as user stops | `Coordinator.swift:1490, 1528`. Traced. The CTO executed the stream ending | **One recorded cause per task, first cause wins.** The Principal Engineer adopted a matching order |
| X-11 | SC-002 | Principal Engineer tested only a card already on screen | CTO: Stop while a card is opening leaves it pending too | `Coordinator.swift:1598-1602, 1614-1618`. Traced | **Accepted.** Every early return expires its card |
| X-12 | SC-003 | Principal Engineer: skip only when the file now holds the approved text | CTO: the existing duplicate test changes the file after completion and still requires the skip | `CrucibleR6Tests.swift:113-142`. The records officer read it and it supports the CTO | **CTO's completion record is needed.** The Chief ruled "current match only" wrong |
| X-13 | SC-003 | Chief: match a completed tool call to its approval | Principal Engineer: the two share no ID. The CTO still wanted a completed call for commands | Traced | **The Chief withdrew her proposal.** Commands always ask again |
| X-14 | SC-003 | "The file contains the approved text" as proof | Performance: some cards hold only joined fragments | `OpenClawToolPreview.swift:32-33`. Traced | **Whole file against a full-file text only** |
| X-15 | SC-013 | Principal Engineer: add the 10-second fallback to all three limits | CTO: incomplete. It would record the wrong reason, could be scheduled repeatedly and could close another task's session | `Coordinator.swift:1072-1076, 1488-1494` | **Accepted.** Schedule once per task and close only that task's session |
| X-16 | SC-016 | Principal Engineer: skip a pair when the later edit starts from the earlier result | Performance and CTO: three agents in sequence still give a false conflict | Performance executed it: 3 false conflicts, 1 after the first rule | **Follow the chain.** Two edits from one original must still conflict |
| X-17 | SC-011 | Chief: map the stop reasons to an incomplete state | Principal Engineer: it sends more people to Retry, which today refuses approved work | Traced | **Group B lands before or with it** |
| X-18 | SC-017 | Reliability: use a clock that pauses during sleep | QA and Principal Engineer: the same scheduler closes idle sessions, and approval expiry must stay on elapsed time | `Coordinator.swift:1270-1271, 1577-1597` | **Change the work limit only, after Group A** |
| X-19 | SC-055 | Reliability: leave the record pending | QA: the store then refuses that request's approvals for the whole session | `Store.swift:1454-1462`. Traced | QA's correction is recorded. Not ruled on, and not opposed |
| X-20 | SC-058 | Reliability: clean up at the next install | QA: also at launch, and OpenClaw has the same fault | `OpenClawInstall.swift:162`. Traced | QA's correction is recorded. Not ruled on, and not opposed |
| X-21 | SC-051 | Performance: add the indexes in a migration | Reliability: a numbered migration makes every existing build refuse the library | `Store.swift:162-200, 249-260`. The failed build in a full library was executed | Reliability's correction is recorded. The Chief set the same rule for the new completion record |
| X-22 | SC-032 | UX: remove the shortcut and add a way to dismiss the banner | Accessibility: the banner is the only route to Undo, although README says the inspector has one. Product: a dismissed banner needs a way back | `InspectorView.swift:469` is the only caller. The records officer confirmed it | **Remove the shortcut now.** Add Dismiss only with an inspector row |
| X-23 | SC-034 | UX and Support: choose a working key | Accessibility: Command-D. Not Command-Delete, Shift-Command-Y or Escape | Executed in a fixture, focused and unfocused | **Command-D.** No one opposed it |
| X-24 | SC-035 | UX: use the kit inks and forbid raw orange or green | Accessibility: the inks fail on the badge's 14% wash, a source scan cannot tell text from symbols, and more places are affected | Computed: warning 4.42 and success 4.48 on the badge | **Accessibility's version.** Lighter wash, test on the real background |
| X-25 | SC-035 | UX treated the faint placeholder and secondary grey as concerns | Accessibility confirmed the placeholder at 1.88:1. Product said secondary grey was treated differently in the two apps | Measured by UX and Accessibility | **The placeholder is part of the defect.** Secondary grey stays a concern, apart from caption-size instructions |
| X-26 | SC-009 | Product: return no recommendation when nothing can load | UX: requiring `fits` would remove the only model from 16 GB Macs, and an empty result leaves a blank step | `ModelCatalog.swift:92-98`, `OnboardingModel.swift:137` | UX's limits are recorded. No one opposed them |
| X-27 | SC-026 | Product: show progress on Connect and retry waiting rows | UX: retry only those rows, once, and keep Continue enabled. Support: return to the model step instead of finishing setup | Traced | UX's design is recorded, with Support's limit that chosen agents are kept. **Open:** no one ruled between the two. The difference is small |
| X-28 | SC-020 | CISO: show the original command live and store a redacted copy | The CISO added a smaller step: allow only Deny when a command was changed | Executed for the redaction | Both are recorded. The engineer may take the smaller step first |
| X-29 | SC-054 | Principal Engineer: refuse, or send in full | CTO: refusing is safer, because the service's limit is unknown | Traced | Refusing is recorded as the preferred fix |
| X-30 | SC-044 | CTO: build into a clean folder for releases | Principal Engineer: do not force every development build to recompile | Traced | Both are met: clean for releases, keyed cache for development |

## 3. Disagreements about facts

| No. | Topic | Claim | Challenge | Evidence | Resolution |
|---|---|---|---|---|---|
| X-31 | SC-001, affected lengths | QA and Principal Engineer: names of 75 to 79 characters hang on a later copy | CTO: 79 does not hang. 72 and 73 do, after more copies. 74 and 79 make identical names | The CTO executed a copy of the loop. The records officer read `Coordinator.swift:311-315` and `PathGuard.swift:87`, which agree | **CTO's list** |
| X-32 | SC-042 | CTO: README does not say the variable must be set | Principal Engineer: README line 296 mentions it, but only as the output location | The records officer confirmed the line | **Both are right.** The defect stands |
| X-33 | SC-060 | Reliability: the failing test "compares exact paths" | QA: the product shows the first 300 characters, and the test expects all of them | `AppServerSession.swift:252`. Reruns passed from a shorter folder | **Test fault**, agreed by every reviewer who examined it |
| X-34 | SC-048 | Known Issues ties the stall to 10,000-message rooms | Performance: it appears at every size, and shortening history will not fix it. Reliability: the evidence is thin for an empty room | 18 measured fills. One of six passed 50 ms with no history | P3 stands. **Open:** the view responsible |
| X-35 | SC-008, exposure | Product: Hermes is a preselected agent, and the profile caption is wrong | UX: it is preselected only when already installed, and the caption does mention dangerous commands | `OnboardingModel.swift:102-108`, `AgentsView.swift:223` | **UX's narrower wording** is recorded |
| X-36 | SC-027 | Support: nothing says where data lives | Support corrected itself: Settings shows the folder with a Show button | `SettingsView.swift` | Corrected. Help still lacks it |
| X-37 | SC-064 | Product: a later section returns to Mac instructions | Support could not verify it | `USER_GUIDE.md:425, 1311`, read by the records officer | **Product is right** |
| X-38 | SC-073 | UX: about 60 blank points below eight lines | Product: about 50 points below seven rows | The same rendered image | **Open**, but it changes neither the rating nor the fix |
| X-39 | Dark sidebar and black rows | QA and Chief: a real window is needed | Accessibility: a plain system sidebar renders the same way offscreen | Executed in a fixture | Treated as a capture artifact. A real-window picture is still missing |
| X-40 | SC-022 | CISO raised it as a concern in Round 1 | The CISO then confirmed that ShadowCode checks nothing | `OpenClawProfile.swift:155`, confirmed by the records officer | **P2 defect** for the missing check. Whether OpenClaw reads outside is unverified |
| X-41 | SC-057 | Principal Engineer listed it as an unverified concern | CTO: the code settles it | `Coordinator.swift:2174-2188`, confirmed by the records officer | **P3 defect**, traced |
| X-42 | Splitting `Coordinator.swift` | CTO: split it along its sections | Principal Engineer and Chief: size alone is no reason | None needed | Preference only |
| X-43 | SC-023 | Known Issues says late approvals are guarded for other agents | CISO: wrong for OpenClaw, whose limit ShadowCode sets itself | `OpenClawProfile.swift:156`. Traced | **P2 defect.** The note must be corrected |

## 4. Defects found only in cross-examination

- SC-007, by Accessibility. The UX report and the Accessibility report both missed it in Round 1.
- SC-045, by the Principal Engineer.
- SC-070, SC-023 and SC-071, by the CISO. SC-070 was a Principal Engineer concern first.
- SC-022, by the CISO, raised from a concern.
- SC-057, by the CTO, raised from a Principal Engineer concern.
- SC-047, by the Chief.

## 5. Score disagreements

No score was changed. These notes are for Round 2.

| Score | Challenge | By | Answer on file |
|---|---|---|---|
| Reliability 80 | Backup, migration and rollback got 10 of 15 with no library backup at all. It should not score above Studio's 9 | QA, Chief | None |
| Reliability 80 | The lifecycle and recovery scores do not reflect SC-001, which the report missed | QA | None |
| CTO 77 | Platform got 10 of 15. The Principal Engineer says it has the same problem as Studio's, where 12 or 13 fits, because the stamp is P3 | Principal Engineer | The CTO made no change |
| Product 66 | It credits "approved memory" as a strength without SC-005 | Support | None |
| CISO 76 | SEC-C5 was rated from README alone, and no approval card was viewed | Chief | The CISO agrees that the first rating was too low |
| Principal Engineer 72 | None. It fits three P1 defects | Performance | Upheld |
| Performance 81 | None. It fits the findings | Reliability | Upheld |
| UX 74 | None. Safe interaction at 9 of 15 follows from two wrong shortcuts. SC-007 was not known then | Accessibility | Upheld |

## 6. Process notes

- Performance started the installed app by accident while setting up a trace. This broke the review rules. The reviewer disclosed it, and the trace is not used as evidence. The Chief recorded it.
- The Chief found no reviewer who used the owner's scope change to skip something testable.

## 7. Still open

1. Whether SC-065 is worth fixing this round (X-07).
2. The exact setup design for SC-026 (X-27).
3. The view that causes SC-048 (X-34).
4. The size of the blank space in SC-073 (X-38).
5. Why the third room card escaped in SC-007 (X-02).
6. A real-window picture of the sidebar (X-39).
