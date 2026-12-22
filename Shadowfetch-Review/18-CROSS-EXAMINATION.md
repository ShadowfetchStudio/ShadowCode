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
