# Build 1299 · Product · Initial independent review, 27 December 2026

Charlotte Bennett gave **70/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/09/ with SHA-256 `4ca153c1d25fad4c6dac0376942c3c84444b2f00d9fcf7d755e30130e66b89a1`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode 3.0.2 (1299) · Initial enterprise review

**09 · Charlotte Bennett · Product Officer · 27 December 2026**
**BLOCKED · 70/100 raw · Private**

## Executive judgment

The strongest reason to use ShadowCode is to assign two independent agents different jobs, inspect their competing edits in one place and keep the good work if one fails. The candidate demonstrates that sequence with test agents. The next question a user will ask is “Can the second agent check what the first one just said?” The answer depends on whether the second agent’s session stayed open. That inconsistency weakens the central reason to adopt rooms. First setup also treats a potentially billable test as a side effect of Continue, and a user who follows the model download guidance can reach a room without the selected local agent.

Hold acceptance for 09-A through 09-C. The findings concern what the client passes to an agent, the decision it presents and the state it retains. I observed no actual provider charge, wrong model answer, data loss or unintended transmission. Production remains paused.

## Score and deductions

| Frozen check | Raw | Supported value and remaining deduction |
| --- | ---: | --- |
| Value and positioning | 14/20 | A free Apache 2.0 harness coordinates distinct owners, competing changes and reversible decisions. The reused-session handoff is incomplete (−4). No controlled evidence shows time saved against separate agent sessions (−2). |
| First success | 13/20 | Guided selection, hardware advice, a connection check and a draft make the first safe action clear. Advancing during download can strand the agent (−3). Clean installation through useful work with two real agents is unmeasured (−4). |
| Repeat use | 16/20 | Restored rooms, independent outcomes, duplicate retry suppression and recovery of paused work are demonstrated. Some diagnostic sends stall (−1). Sustained human effort, recovery and retention remain unknown (−3). |
| Discoverability | 15/20 | Search, named approvals, visible turns and mention suggestions expose frequent actions. A selected memory can disappear behind a saved filter (−2). Unaided discovery and understanding of who receives context remain unverified (−3). |
| Trust and upgrade clarity | 12/20 | Manual update, recovery, redaction and account controls have useful guidance. The initial Grok check bypasses the equivalent cost decision (−4), review labels differ from the build (−1) and customer update and rollback lack direct proof (−3). |

Each deduction is assigned once. These are judgments under the frozen Product checks. No normalization, historical credit, credit for proposed changes or release certification.

## What the evidence establishes

**Applicability and pricing.** README.md lines 3–21, 42–86, 152–177 and 199–234 separate the free app from agent installation, subscriptions and local inference. Apple silicon, macOS 15+, a catalog model and enough memory matter. A 2.5 GB suggested download and the 8 GB limit make “All models” a poor literal buying guide. Agents can progress independently, but local inference takes turns. A team already running compatible agents gets the clearest benefit when edits overlap. A solo user with one agent pays setup time without the same coordination benefit. The latter is product judgment. No dollar cost or measured savings is inferred.

**First and returning jobs.** In `evidence/sc/runs/opt-scq07-sc-shots/stdout.log` lines 328–334, the five-job test passed on both phases. These are the recorded seconds inside the test, including its polling. They exclude human reading, installation, provider sign-in and model downloads.

| Job | New | Returning | What was timed |
| --- | ---: | ---: | --- |
| Open workspace | 0.029245833 | 0.277087208 | First project open after startup versus a fresh coordinator and profile reload |
| Connect agents | 0.207818292 | 0.127178042 | Check and add two fixtures versus recheck restored agents |
| Divide work | 0.070200583 | 0.06881275 | Two directed tasks reach success |
| Resolve and undo | 0.143576542 | 0.148666292 | Insert competing approvals, keep Beta’s edit, preserve an unrelated user edit through Undo |
| Isolate failure | 0.131613708 | 0.1377075 | Alpha fails while Beta completes |

`macos/Tests/ShadowCodeAppTests/CrucibleR6AppTests.swift` lines 11–70, 73–130 and 140–215 use fake ACP processes, programmatic actions and constructed approval records. Two returning retry calls converge on one task that fails again in 0.1941295 s. Its sibling stays successful and later fresh work succeeds. The first row uses different start conditions. The timings cannot establish a user speedup. The test never requires Beta to act on Alpha’s answer.

**Recovery and return.** I matched the executable inside the ZIP to each of the 22 trial records, checked their log and result hashes, compared every raw ROOM-CYCLE with its saved fill, recomputed slow sends and read all reopen checks. Each of 80 cycles held 230 accepted, returned, queued, visible, ordered sends with zero duplicates. The 40 quit and 40 kill reopens each show 230 paused, one interrupted, zero approvals and zero writes. That protects a user from silent replay. It does not prove all these tasks were later resumed successfully.

| Group | Sends | Above 50 ms | Interpretation |
| --- | ---: | ---: | --- |
| scq07-q-1 through q-3 | 6,900 | 0 | Qualification, 10,000 prior messages |
| scq07-m, 16 subtrials | 7,360 | 2 | Diagnostic first sends of 426.372042 and 208.731542 ms in m-lwiu and m-lwit |
| scq07-r, three depths | 4,140 | 1 | Diagnostic first send of 81.151417 ms at 1,000 prior messages |

See the corresponding `run.log` lines 33, 35 and 115 in those three diagnostic directories. These were the cycles later ended by kill. That does not establish the cause. Separately, `opt-scq07-sc-queue/stdout.log` lines 6–8 show 98.202292 ms at size 500 despite a passing benchmark. The 230-send case had no such miss. Lines 6–17 of the shipped queue log cover stopping the right repeated prompt and keeping approvals visible. Lines 77–85 of the stress log record 565 rooms, 1,695 turns and 142 undos. Lines 5–8 of the export log cover ordered export beyond 100,000 messages.

**Discovery.** `ShadowCodeApp/Model/WorkspaceSetupAction.swift` lines 8–27 and `Views/RootView.swift` lines 315–338 route an empty workspace to the next applicable action. The compact mention list gives arrow and Return guidance. The compact approval room distinguishes Bo’s command from Ada’s file diff and shows both waiting tasks. An empty Inbox explains what belongs there. Lines 51–69, 522–542, 640–654, 763–792 and 995–1001 of the stamped log support finding requests across rooms, locating memory by project, preserving failed text and identifying the waiting agent.

**Portable 2.3.1.** README.md lines 386–403 and 435–439 distinguish the older Linux and Windows workflow and warn that packages are unavailable there. `ui/src/components/Onboarding.tsx` lines 40–83 defaults to asking and checks model readiness. `ModelSetup.tsx` lines 124–153 explains pay-per-use versus existing subscriptions. `settings/AccountsPage.tsx` lines 587–592 exposes unknown billing. In the completed `sc_6f5e7957_f433_001-*` runs, lines 107–109 and 196–207 of the UI log record model recovery, billing consent and 870 passing tests in 154 files under happy-dom. Lines 153–156, 660–667, 1505 and 1868–1870 of the legacy log cover context handoff consent, attachment preservation, untrusted workspaces and uncertain billing. I summed 95 Rust result lines to 1,522 passed, zero failed and 20 ignored. Separate builtui, loopback and savedpage cases passed in their own scopes. No packaged Windows or Linux journey follows from those runs.

## Confirmed findings and adverse cases

Locations below are in `projects/shadowcode-board97`. App and Kit mean `macos/Sources/ShadowCodeApp` and `macos/Sources/ShadowCodeKit`. A–D are independent static traces. The listed runtime reproductions have not been run. E was executed on the saved files.

### 09-A · P2 · Collaboration and shared context

1. Start Beta in a two-agent room. Keep the ACP session alive on the same branch with unchanged permissions.
2. Ask only Alpha for a short unique decision that appears solely in its reply. Wait for completion. Ask only Beta to quote that decision without repeating it.
3. Compare the outbound prompt with the same follow-up on a fresh Beta session.

**Expected.** The reviewer receives the relevant decision under the room’s sharing policy, or the user learns that a handoff is required. README.md line 333 and docs/USER_GUIDE.md lines 41–45 tell users other participants can see the history.

**Actual and cause.** Kit `Coordinator/Coordinator.swift` lines 1028–1043, 1122–1138 and 1152–1161 send the directed objective to its owner. Lines 1774–1786 return a matching live session with isNew false. Lines 1918–1926 and 2213–2219 allow ten minutes of idle reuse. Lines 1380–1383 and 1443–1445 give an ordinary new task no retry context. Lines 1945–1975 and 2098–2120 add room history only to a new non-webhook session. `Adapters/ACPSession.swift` lines 399–418 forwards that text. Alpha’s intervening reply is absent from the reused Beta prompt. The UI can show the decision while the reviewer lacks it. The tested independent tasks never check this handoff.

**Correction and verification.** Give the user a clear way to include the relevant reply, or deliver bounded, attributed, previously unseen history within the permitted scope. Keep webhook restrictions and avoid silently expanding cloud sharing. Capture two adapters’ inputs across reuse, restart, queued messages and branch changes. Assert the unique reply appears exactly once when shared, never on another branch, and that omitted context is explained.

### 09-B · P2 · Account use and cost transparency

1. In a controlled test fixture, present an installed Grok with a valid session but no saved ShadowCode connection. Select it alone on first setup and choose Continue.
2. Compare this with Add Agent and the profile’s Check Again.

**Expected.** Before sending the test, explain cloud use and possible plan consumption, then obtain a specific decision. **Actual.** The tile identifies a subscription and own sign-in. Continue drives the test without the cost dialog. This is a fixed check prompt in a check workspace. There is no evidence of an actual charge or project upload.

**Cause and impact.** App `Views/OnboardingView.swift` lines 67–76, 114–116 and 199–206 plus `Model/OnboardingModel.swift` lines 142–151, 205–212 and 280–318 reach Kit `Coordinator/Coordinator.swift` lines 777–799. Kit `Adapters/OtherAdapters.swift` lines 3–12, 31–37 and 71–73 explicitly describe the cost and invoke ConnectionCheck. `Adapters/HermesAdapter.swift` lines 215–239 sends the prompt after session startup. App `Views/AddAgentWizard.swift` lines 341–361 and `Views/AgentsView.swift` lines 302–305 provide the missing choice elsewhere. The first path can consume account usage before the user expects a test.

**Correction and verification.** Reuse that decision for first setup and retries. Count test prompts with a fake account adapter. Selection, Back, denial and Skip must send zero. One explicit confirmation should send one. Include mixed local and subscription choices. The stamped log at lines 750–753 covers a sign-in problem, not this signed-in case.

### 09-C · P2 · First room during a local download

1. Choose an installed local agent without a model and start the recommended download. Continue While Downloading. Let the initial check finish waiting for the model.
2. On Connect choose Continue, leave Your First Room open until installation completes, then go Back.

**Expected.** Following “Keep setup open” connects the agent or presents an explicit retry. **Actual.** The model event is ignored on the room step. Back changes only the step. With sufficient memory the row can still direct the user to download the already installed model and offers no retry. Finishing now can create an empty room. The room does warn when empty. Going back again and re-entering connection can recover.

**Cause and impact.** App `Model/OnboardingModel.swift` lines 38–55, 149–184, 216–242, 263–269 and 390–394 allow Continue while waiting, restrict model events to Connect and include only connected IDs. `Model/AppModel.swift` lines 1009–1013 forwards the event. `Views/OnboardingView.swift` lines 70–83, 287–295, 334–339, 398–400 and 422–425 expose the conflicting states. README.md lines 165–170 makes the same promise. A user can wait through a large download and still have no one to answer.

**Correction and verification.** Reconcile waiting local choices on return and explicitly offer to connect them on the room step, preserving the option to continue empty. Extend `macos/Tests/ShadowCodeAppTests/SetupScreensTests.swift` lines 219–255 beyond Connect. Inject completion before, during and after navigation. Require one check, correct membership, an unsent draft and zero checks after Skip. Stamped log lines 892–897 cover the neighboring cases.

### 09-D · P3 · Memory search loses the selected result

Leave Approved selected in a project containing an approved note and a distinct pending note. From a room, use ⌘K to find and open the pending note by its unique title. **Expected.** The selected note is visible. **Actual.** Only the approved note appears. The list is nonempty, so the empty-state Show All action never appears. Changing the filter manually recovers it.

Kit `Coordinator/Coordinator.swift` lines 1293–1297 searches all states. App `Views/WorkspaceViews.swift` lines 118–126 passes only the workspace ID. `Model/AppModel.swift` lines 186–189, 361 and 381–395 retain the filter. `Views/ActivityInboxMemory.swift` lines 363–381 and 400–414 exclude the result. Open the selected ID in Details or reveal it temporarily without losing the filter. Test keyboard and mouse selection across projects with duplicate titles and unrelated visible records. `InterfaceDetailTests.swift` lines 449–475 and stamped log lines 532–534 cover project switching and remembering a reply separately.

### 09-E · P3 · Upgrade identification

**Executed offline.** Compare the archived Info.plist and Git commit count with README.md line 9, CHANGELOG.md line 3 and docs/USER_GUIDE.md line 5. Expected an unambiguous way to identify the reviewed build. Both machine values say 1299. All three labels name 1275. The README distinguishes the earlier public 3.0.2, but testers can still cite the wrong review build. `macos/scripts/build-app.sh` lines 77–78 derives the number from Git while the text uses fixed numbers. Identify the review branch separately from historical entries and generate the build mapping with the archive. Check the next package, Settings, diagnostics and version-specific notes together. No hosted page was queried.

## Unverified concerns and next evidence

- Opening a new folder supplies all current agent IDs (App `Model/AppModel.swift` lines 1451–1465). Typing no recognized mention targets the room. Opening alone sends nothing. Settings and bundled Help explain online context. Test whether users can predict the recipients and distinguish directing a reply from restricting history, including Quick Chat and a path-like mention, before any send. No unintended disclosure is alleged.
- Run the five jobs with clean and returning users on the same sample project. Measure actions, switches, repeated explanations, waiting, failures and time to the first correct two-agent outcome. Include a day-later return and a user who wants no paid service. Check the 8 GB route, a failed download and a removable agent. Compare with two separate sessions and a manual transfer of the same decision.
- README.md lines 116–128 and 271–298 explain the manual backup, format change, rollback losses and separate 2.x data. App `ShadowCodeScene.swift` lines 266–285 links to releases and main-branch notes. Stamped log lines 924–927 and 959–970 and named log lines 23–30 and 36–49 support recovery controls. Still needed are an actual distribution build, clean install, version-specific upgrade, rollback from a preserved copy, retained portable history, and checks on supported target systems. No production or provider operation was attempted.

## Strategic proposals, separate from defects

My preference is to lead with one concrete job such as having one agent draft a change and a second check it before approval. Show prerequisites and account use alongside that choice. Keep the option to browse by popularity. Test this against the present greeting with the same task and equipment. The preference itself carries no deduction. Repeat use and willingness to adopt remain hypotheses.

## Evidence boundaries and provenance

The candidate at `6f5e79574318a3016e974d0062c5f4f386e1cabd` was clean on `review/board97-sc`. I verified every freeze reference and compared the archived Help file directly with source. The ad hoc test bundle executable SHA-256 is `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484`. The adjacent JSON binds the ZIP, rubric, raw logs and this report. Its references are relative to board97.

The stamped runner recorded 318 passed and two skipped among 320 identities. The two benchmarks have separate optimized passes at bench log lines 73 and 101. The focused record reports 38 executions across 34 unique tests. Discovery of 1,165 identities is inventory only. I excluded the incomplete live core run at the 16:27 UTC evidence cutoff. No builds, GUI sessions, test launches, external services or other reviews were used.

The shots plan at lines 56–57 identifies both output folders. I checked counts and modification times against the 14:35–14:58 UTC run, then read the seven PNGs below. The counts match 139 and 20. The run receipt binds the plan and logs. These image hashes capture my observations, without implying a prior per-image attestation. SetupSnapshotTests.swift lines 21–43 injects download progress and memory limits. The images show the controls and copy only.

| Saved image under opt-scq07-sc-shots | SHA-256 observed |
| --- | --- |
| `shots/setup-choose-compact-dark.png` | `d939426b3b59b64511f93083a1194239e8a464e99109c40521034cd011ee1ec6` |
| `shots/setup-room-compact-light.png` | `69bdf106f3deeff73a66c5d5fde36aa86e9e81f6ef919eb77f8160a6030a949e` |
| `setup-shots/setup-connect-downloading.png` | `8f61bda1d6fd10bb3693689e4c5b38b0574317cd9a40595914b812723cbf838f` |
| `setup-shots/setup-connect-8gb.png` | `73302f8f7f70313cafc0dc581ae2d43a6e45b0f13067e3101d7c571007dc11fb` |
| `shots/room-approval-compact-light.png` | `bde5f6f0c0cd856632a39f131dfcb1c9c0824ef823de172e331a75d6df2ff6f4` |
| `shots/room-mention-list-compact-light.png` | `0c3faf3aa74d297bf8ecc02a85286db62b87d151830ebbe4ea52aaa2974301ca` |
| `shots/inbox-compact-dark.png` | `1c7d394555b64fb3913850f053b513081be1701244617f768605b05c673259f5` |

---

# ShadowCode · 25 December 2026 · Product · Charlotte Bennett

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

# Charlotte Bennett • ShadowCode • Product round 2

**93/100, up from 88. VERIFICATION INCOMPLETE.** Same five equally weighted criteria. Value and positioning 19 unchanged. First success 17 (+1) for clearer file-only setup. Repeat use 19 (+1) for preserving both undo and draft after a failed restore. Discoverability 19 (+3) for unavailable choices, the full catalog and legible project actions. Trust and upgrades 19 unchanged. No new product defect confirmed.

**SC-PROD-01 verified at the control level.** OnboardingView.swift:171–178 disables unsupported tiles while preserving help and labels. The candidate setup-choose-compact-light and dark renders distinguish both unavailable options while retaining Grok Bot Preview and installed choices. BoardWorkflowTests.swift:155–169 and ScreenText.swift:26–35 check the accessibility labels and whether a press is available for all four cases. Reviewed passing logs sc-ui-check:15–22 and sc-ui-shipped:6–21. This checks assisted activation in a hosted view. Dimmed reasons still merit a live readability and VoiceOver check.

**Challenge to UX 05.** The compact Models screenshot cannot establish whether an import row or its progress exists below the fold. ModelsView.swift:20–50,124–155 and BoardWorkflowTests.swift:84–113 establish catalog inclusion, simulated progress, rejection of a wrong file and local retry. Accept this correction. The first viewport still ends at the introduction in sc/after/models-compact-dark.png. A dropped file offers no automatic scroll to progress in that handler. Verify actual user discovery before changing the layout. The project controls are readable in projects-compact-light and the width test passed. A very long project title and keyboard traversal remain unverified.

**Remaining evidence.** Logs and synthetic renders support specific corrections. Time a fresh setup through first reply and repeat directed work, selective cancellation, overlapping edits and reopening on the candidate. Verify provider boundaries and upgrade preservation. No measured retention or competitor advantage claimed.

## Independent intake

# Charlotte Bennett • Chief Product Officer • ShadowCode 2b883589

1. **Executive summary.** A room that keeps the history, diffs and decisions of several agents could spare developers the repeated context transfers of separate terminals. A novice still has to distinguish availability, installation and connection before the first reply.
2. **Initial product score 88/100.** Fixed criteria for both rounds, each worth 20. Value and positioning 19 (shared model and attributed review), first success 16 (skip and resume work in the design, configuration burden remains), repeat use 18 (directed replies and conflict recovery), discoverability 16 (inactive choices look actionable), trust and upgrade clarity 19 (free app, account boundaries and library preservation documented). This is a board judgment. No customer timings inferred.
3. **Areas inspected.** Native Mac first run, account and local alternatives, returning room, permissions, interrupted work, export and upgrades. No app purchase or restoration flow identified. External subscriptions belong to providers.
4. **Evidence.** README.md:3–19,45–67,74–93,207–223 and docs/USER_GUIDE.md:35–63 explain model costs in resources, provider exposure, mention scope and review. macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:56–84,114–117 offers skip, model deferral and conditional room creation. Inspected synthetic images in scratch/board25/sc/first including setup-choose-compact-light, setup-connect-compact-dark, welcome-default-light and room-compact-dark. These show eligibility badges, model size, reply status and recovery actions. The simulated reply time is not performance evidence.
5. **Confirmed deficiency SC-PROD-01 • P3 • onboarding.** In Choose Agents, press AutoGPT or OpenHands. Their badges communicate unavailability but each tile is an enabled Button with a button trait. Pressing it silently returns. Expected an unavailable control or informational tile with its reason. The deliberate choice to keep logos vivid leaves false actions for keyboard and assistive users. See OnboardingView.swift:139–178,182–205, macos/Sources/ShadowCodeApp/Model/OnboardingModel.swift:114–117 and macos/Sources/ShadowCodeKit/Domain/AgentDirectory.swift:103–108,114–118. Confirmed by source and visible status, no live AX claim.
6. **Concerns.** Verify novice expectations of the general approval promise against optional Hermes command behavior (OnboardingView.swift:96–98, README.md:54–56). Popularity may distract from readiness. No measured abandonment.
7. **Correction.** Expose unavailable choices as disabled or static while keeping reasons readable. Retain the model guard and selectable Preview. Separately consider prioritizing ready agents only if user trials support it.
8. **Required tests.** Check keyboard, pointer and VoiceOver semantics on unavailable, preview and supported tiles. Use isolated stand-ins to time setup to first reply, direct a second task, cancel one participant, reconcile an overlap and reopen/export the room. Repeat as a returning user and count switches and retyped context.
9. **Coverage and unknowns.** Source, guides and four renders reviewed. No live accounts, purchases, migration, retention, competitive timing or full journey exercised by this reviewer. Legacy 2.x excluded from this Mac judgment.
10. **Initial recommendation.** VERIFICATION INCOMPLETE. Below 95. Verify first and repeat outcomes before approval.

---

## Earlier board record

# Product review · ShadowCode for Mac

Reviewer 09, Charlotte Bennett, Chief Product Officer. Round 1, independent review of baseline 92eb5ffc.

## 1. Executive summary

**Initial score: 66/100. Recommendation: do not release yet.**

The idea is good and uncommon: several independent agents in one room on one project, sharing one local model, with each file proposal shown as a diff. Approval review, conflict resolution, durable queues and private agent profiles are real features. They are reasons to choose the product.

The promise is weaker than the wording. The app tells people a supervised agent asks before it runs any command. For Hermes, a preselected agent, the app itself says elsewhere that this is false. Setup recommends a 2.5 GB model to 8 GB Macs that can never load it. It also says other models a person already owns are available, when the app accepts exactly two known files. There is no route inside the app to a fix, a release or a problem report.

**Why choose it?** Multi-agent rooms with a local model and per-change approval, free and open source.
**Why keep using it?** Saved rooms, approved memory and safe recovery.
**Why recommend it?** Not yet. A first-time user faces about 18 actions and two downloads, and the consent wording must be exact before anyone can vouch for it.

Pricing: not applicable. The app is free and Apache 2.0, with no purchase or subscription. Grok uses the customer's own paid account.

## 2. Scoring criteria (locked) and initial score

| Criterion | Weight | Score | Reason |
|---|---:|---:|---|
| Value and differentiation | 20 | 15 | Rooms, shared model and approvals are distinctive. Provider coverage is narrow |
| Truthful claims and trust | 20 | 11 | C1, C3 and C4 affect consent and expectations. Limits are often disclosed candidly elsewhere |
| Time to first successful outcome | 20 | 13 | Clear steps and real connection checks, held back by C2, C5 and a long install |
| Completeness of the core job | 15 | 11 | Review, conflicts and recovery are strong. One downloadable model, no change rewind |
| Discoverability and simplicity | 10 | 8 | Good empty states, command search and menus. Customer documentation is hard to use |
| Updates, support and retention | 15 | 8 | Good local durability. No update or support route in the app |
| **Total** | **100** | **66** | |

No criterion depends on a check removed by the owner's scope change, so no weight moved.

## 3. Areas inspected

README, Mac user guide, bundled Help, parity document, changelog, onboarding, Add Agent, agent directory, model catalog and import, Models, Settings, menus, Hermes adapter, runtime installation, and the welcome, room, models, agents and settings renders.

## 4. Evidence collected

- Compiled the shipped `ModelCatalog.swift` with a small harness and printed the recommendation for five memory sizes.
- Searched for 19 labels and support strings. All 17 documented interface labels exist. "Report a Problem" and any project repository address do not.
- Viewed five baseline renders. The Models render shows one model card.
- Read the baseline results: 483 tests in one bundle with one failure, and 89 in another passing. I did not run the suite.

**Steps to a first reply**, counted from the documentation and source for someone with no agent:

| Stage | Customer actions |
|---|---|
| Get the public build | Download ZIP and checksum, run a Terminal check, unzip, move the app |
| Pass Gatekeeper | Open, dismiss, visit System Settings, Open Anyway, confirm |
| Setup | Get Started, pick an agent, Continue, download 2.5 GB, wait, Continue, install the agent, wait, Continue |
| First room | Choose a project folder, send the starter prompt |

This is about 18 actions, two downloads and no account. Hermes and Grok must be installed outside the app first. Grok also needs an account.

## 5. Confirmed deficiencies

| ID | Severity | Category | Summary |
|---|---|---|---|
| CPO-C1 | P1 | Trust, consent | The app and README say commands always ask. Hermes runs many without asking |
| CPO-C2 | P1 | Onboarding | 8 GB Macs are told to download a model that cannot load |
| CPO-C3 | P2 | Trust, settings | The switch labelled Hermes also grants commands to other agents |
| CPO-C4 | P2 | Overclaim | Setup says models you already have are available. Two exact files are accepted |
| CPO-C5 | P2 | Onboarding | Continuing during the model download ends in a dead end |
| CPO-C6 | P2 | Updates, support | No release, update or problem-report route in the app |
| CPO-C7 | P3 | Documentation | The Mac guide is mostly another product, and 2.x download claims conflict |
| CPO-C8 | P3 | Overclaim | README says the setup tile shows licence and Supported status. It shows neither |

### CPO-C1 · Supervised agents do not always ask before commands
- **Files:** `macos/Sources/ShadowCodeKit/Domain/Models.swift:127`; `macos/Sources/ShadowCodeApp/Views/AgentsView.swift:217,223`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:203,211`; `macos/Sources/ShadowCodeKit/Adapters/HermesAdapter.swift:101`; `README.md:85-89`.
- **Evidence and trace:** The Supervised text says "Asks you before it changes a file, runs a command or uses the network. You decide each request." The agent profile adds "Changes to files always need your approval." Settings says Hermes "runs other commands without asking, inside your user account." Allowing commands adds the `terminal` toolset, and ShadowCode sees only the requests Hermes chooses to send. README says allowed commands "ask too" and names Open Interpreter as the only exception.
- **Repro:** Open a Hermes profile, keep Supervised and select Allow running commands. Compare the two captions with Settings › Permissions.
- **Expected:** One accurate statement wherever consent is given. **Actual:** Contradictory statements, with the reassuring one beside the per-agent control.
- **Impact:** A person can grant unsandboxed command access believing every command and file change will be shown. A shell command can change files without a diff.
- **Root cause:** Generic autonomy text ignores adapter behavior.
- **Smallest complete correction:** Make the explanation depend on agent kind and command access. Correct the profile caption, the "Always on" line and README. Forcing Hermes to ask for every command would be better, but is a larger change.
- **Regression test:** For Hermes with commands allowed, assert that no consent text promises approval for each command or file change.
- **Limits:** The off-by-default switch and the accurate Settings caption reduce exposure. I traced this and did not run Hermes.

### CPO-C2 · Setup recommends a model an 8 GB Mac cannot load
- **Files:** `macos/Sources/ShadowCodeKit/Inference/ModelCatalog.swift:80-84,92-98`; `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:235,261`; `macos/Sources/ShadowCodeKit/Inference/InferenceProvider.swift:140-143`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:116`.
- **Executed result:** 8 GB gives a budget of 0 GiB, a model needing 7.68 GiB, fit `tooLarge`, and still a recommendation. The slider stops at 4 GB, so the error's advice to raise the limit cannot work. 16 GB is `tight`; 18, 24 and 32 GB fit.
- **Repro:** On 8 GB, choose any local agent. Setup shows "Recommended for this Mac" and Download.
- **Expected:** Say before the download that local agents need more memory, and offer an account-backed agent. **Actual:** A 2.5 GB download followed by a refusal.
- **Impact:** The local workflow is unavailable on a supported Mac after the customer has invested the most effort. README documents the memory need, but setup contradicts it. The model summary also says "any Apple silicon Mac".
- **Root cause:** The fallback returns the smallest model regardless of fit, and setup omits the fit label.
- **Smallest complete correction:** Return no recommendation when nothing can load, show the reason in setup, fix the summary and fix the error advice.
- **Regression test:** At 8 GB, expect no recommendation and no Download button. Replace the test that currently expects Qwen at a 1 GiB budget (`AgentDirectoryTests.swift:95`).

### CPO-C3 · A Hermes switch controls every agent's command access
- **Files:** `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:208-212`; `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift:445-449`.
- **Trace:** The switch sits under "Hermes" and its caption describes only Hermes. The coordinator applies the same setting to any agent without an override. OpenCode, Pi, nanobot, OpenClaw and Open Interpreter all read the result.
- **Repro:** Enable the switch, then start a supervised Pi agent that inherits the default. Its tool list includes `bash`.
- **Expected:** The label names its scope. **Actual:** Consent for one agent extends to others. Those agents are configured to ask, which limits the harm.
- **Root cause:** The setting outgrew its first agent.
- **Smallest complete correction:** Rename the section "Commands", state that it is the default for all agents, and describe the Hermes difference.
- **Regression test:** Verify the inherited value per adapter and the visible scope text.

### CPO-C4 · "Models you already have" are not accepted
- **Files:** `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:249`; `macos/Sources/ShadowCodeKit/Inference/ModelCatalog.swift:41,60,76`; `macos/Sources/ShadowCodeApp/Model/AppModel.swift:1208-1214`; `README.md:9`.
- **Trace:** Setup says "Other models, including ones you already have, are in Models." Import accepts a file only when its size and SHA-256 match one of two catalog entries. One is downloadable. The other is a community 30B file hidden until imported. The Models render shows one card.
- **Repro:** Drop any other valid GGUF on Models. The app says it doesn't know the file.
- **Expected:** Accurate choice before setup continues. **Actual:** A likely Ollama or LM Studio user is promised support that does not exist. The headline "One harness. All models." amplifies this.
- **Root cause:** Copy describes a planned catalog.
- **Smallest complete correction:** Say that this version supports the listed models only, and qualify the headline for the Mac app. Wider import is a P4 decision.
- **Regression test:** Assert setup copy against the number of downloadable entries.

### CPO-C5 · Continuing during the download strands setup
- **Files:** `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:69,342,358-359`; `macos/Sources/ShadowCodeApp/Model/OnboardingModel.swift:156-164,220-226,308-312`; `macos/Sources/ShadowCodeApp/Model/AppModel.swift:209,685-688`.
- **Trace:** The button stays enabled as "Continue Without a Model" while the file downloads. Connect then marks each local agent `needsModel`. Its only action, Open Models, finishes setup and discards the choices. When the download completes, `modelsChanged` updates the model list but does not retry the connection.
- **Repro:** Choose a local agent, start the download, continue, then wait for it to finish.
- **Expected:** Resume connecting or offer Check Again. **Actual:** The row still says it needs a model.
- **Impact:** Setup looks broken at its slowest point. Going Back and forward recovers it, but nothing says so.
- **Root cause:** Connection state does not observe model installation.
- **Smallest complete correction:** Show download progress on Connect and retry `needsModel` rows when a model installs. Keep Check Again available.
- **Regression test:** Move a row to `needsModel`, install a synthetic model and expect a connection attempt without leaving setup.

### CPO-C6 · No path from the app to a fix or to support
- **Files:** `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift:206-211`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:98`; `README.md:136-137`.
- **Trace:** Help contains only local Help. No Mac source contains the project address or a problem-report action. README states that the app does not check for updates.
- **Impact:** README says older builds omit early messages from very large exports. Someone on public build 885 cannot learn that from the app or reach the release that will fix it. Settings shows only 3.0.1, which every build since shares.
- **Expected:** A customer can see their build, open releases and report a problem. **Actual:** They must remember the repository. This limit is documented.
- **Root cause:** The 2.x update check was dropped without a replacement.
- **Smallest complete correction:** Add Release Notes, Download Updates and Report a Problem links to Help, and show version and build in Settings. No background network call is required.
- **Regression test:** Check the menu items, destinations and build label.

### CPO-C7 · Customer documentation mixes two products
- **Files:** `docs/USER_GUIDE.md:74` onward; `README.md:1-60,311-597`; `docs/MAC_PARITY.md` row 38.
- **Evidence:** The Mac guide occupies 73 of 1,370 lines. The rest describes 2.x with different shortcuts and features, and one later section returns to Mac instructions. README opens with round-by-round build notes before saying what the product is. It says 2.3.1 packages exist for Linux and Windows, then says no 2.x release is published here.
- **Expected:** A Mac customer reads one product's instructions. **Actual:** They can follow features the Mac app lacks, such as Compare, Rewind and OpenRouter.
- **Root cause:** New material was added in front of the old manual.
- **Smallest complete correction:** Split the guides, lead README with purpose, download, setup and limits, and state one 2.x availability position.
- **Regression test:** A documentation check that the Mac guide contains no Ctrl shortcuts or 2.x-only features.

### CPO-C8 · Setup tile claims do not match
- **Files:** `README.md:145-147`; `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:140-190`.
- **Trace:** README promises each agent's licence and a Supported status. The tile shows rank or publisher and "Installed" or "Not installed". Licence appears on the later Agents page.
- **Expected:** Matching description. **Actual:** Two promised facts are absent. **Impact:** Minor.
- **Root cause:** The tile was simplified after the text was written.
- **Smallest complete correction:** Correct the sentence. **Regression test:** Include it in the documentation label check.

## 6. Concerns needing verification

- The baseline suite had one failure, `activityShowsSandboxedCommandsAndBlanketAccessDeclines`. README reports 538 passes. The cause may be the isolated test path; I did not diagnose it.
- The in-app agent download has not been exercised against its real source, as README discloses.
- Onboarding downloads the model without the licence checkbox used on Models. This may be intentional.

## 7. Preferences and P4 enhancements

These change the product and are not defects.

1. **Add Claude Code and Codex through a general agent connection.** The intended audience already uses them. This is the largest commercial gap.
2. Accept any compatible GGUF with a clear "not tested" label.
3. Offer one recommended first agent, with a single action that installs it and the model.
4. Add an optional, privacy-preserving update check.
5. Hide or group agents that cannot be selected during setup. AutoGPT and OpenHands take space without offering an action.
6. Add checkpoints or rewind for approved changes.
7. Keep Mission Control secondary until T3 Code users show demand.

## 8. Required tests

- Consent copy for every agent and command setting.
- Recommendations at 8, 16, 18, 24 and 32 GB, including the memory slider's maximum.
- Setup when a model finishes downloading after the customer continues.
- Help links, build label and documentation labels.
- A clean full suite run.

## 9. Unverified areas

- Onboarding was reviewed from source. The supplied renders do not include its steps.
- The project's remote release and issue pages were not opened.
- Actual elapsed time to a first reply was not measured.
- Out of scope: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review by a person, and first-time human users.

## 10. Initial release recommendation

**Reject for release at 66/100.** Correct C1 and C2 first, then C3 to C6. These are small, contained changes. Broader provider support should be decided separately and does not block this review.

## Round 2 (final)

Version 9ab34eae, compared with 92eb5ffc (Round 1) and 111b4ca0. Same criteria and weights. There was no product score between Round 1 and this one.

**Score: 92/100. If the owner's two open decisions were settled: 95/100.** The P1 and P2 defects assigned to me are corrected. Three new P3 defects remain. None blocks a release.

| Criterion | Weight | Round 1 | Final | Reason |
|---|---:|---:|---:|---|
| Value and differentiation | 20 | 15 | 19 | Narrow provider choice is a P4 matter and no longer costs points. The one local model on offer is weak for real edits |
| Truthful claims and trust | 20 | 11 | 19 | Hermes, model and shortcut wording is now true. One new sentence in the room inspector is not |
| Time to first successful outcome | 20 | 13 | 16 | Setup no longer offers a model that can't load, and it connects after a download. Installing is still long |
| Completeness of the core job | 15 | 11 | 15 | Review, conflicts, recovery and one open copy per library hold. More models and rewind are P4 |
| Discoverability and simplicity | 10 | 8 | 9.5 | The guide says where the Mac part ends. README still puts pages of build notes before the install steps |
| Updates, support and retention | 15 | 8 | 13.5 | Help leads to updates, release notes and support. The notes and the release itself are behind |
| **Total** | **100** | **66** | **92** | |

### Remaining deductions

| Points | Criterion | Reason | Restored by |
|---:|---|---|---|
| 1 | Value | README says Qwen3 4B can't write Open Interpreter's patches unaided and may answer from history instead of acting. It is the only model the app downloads | Evidence of a local model completing an edit unaided with each supported agent |
| 1 | Truthful claims | New defect A | Correct the sentence |
| 2 | Time to outcome | The public build is not notarized. It needs System Settings and Open Anyway. **Owner's decision** | Publish a notarized build |
| 1 | Time to outcome | README says no agent has been downloaded from GitHub inside the app | One live run of Install |
| 1 | Time to outcome | New defect B | Keep the promise after setup closes, or change the sentence |
| 0.5 | Discoverability | README places its build notes and recovery details before the install section | Move them below Install |
| 1 | Updates | This version is not on GitHub, so its checks have not run there and no customer can get it. **Owner's decision** | Push it and see the checks pass |
| 0.5 | Updates | New defect C | Add the notes |

### Results

| ID | Result | Evidence |
|---|---|---|
| SC-008 | VERIFIED | `noScreenPromisesARequestBeforeEveryHermesCommand` and `everyAgentsConsentTextMatchesHowItBehaves` pass. I read every use of the shared rule. Add Agent saves "off" as a real refusal, so an "on" default can't override it. New defect A is a neighbouring sentence about other agents |
| SC-009 | VERIFIED | `recommendedModelFitsTheMac`, `setupOnASmallMacOffersNoDownloadAndSaysWhatToDo` and `aLowMemoryLimitPointsToTheLimitNotTheMac` pass. An 8 GB Mac gets no download and is offered Grok. A 16 GB Mac keeps its model |
| SC-025 | VERIFIED | `setupDoesNotPromiseOtherModelsAndModelsStatesTheLimit` passes. README says other model files are refused |
| SC-026 | VERIFIED | The three tests for a finished, late and failed download pass. Setup stays open and keeps the chosen agents. New defect B is the case after setup closes |
| SC-064 | VERIFIED BY TRACE | The guide's second line says where the Mac part ends. That part has no Ctrl shortcut, Compare or Rewind. README opens with purpose, install and help, and says no 2.x packages are published. The link test passes |
| SC-065 | VERIFIED BY TRACE | README now describes a logo and one status, as the tile code and the rendered setup picture show. No test covers the sentence |
| SC-092 | VERIFIED | All five `TwoCopiesTests` and the startup tests pass. The second copy names the cause, says where to look, offers Quit and offers no repair. It takes no shortcut and adds no menu bar item. A killed copy leaves no lock |
| SC-093 | VERIFIED | `theShortcutTextPromisesNoWarningAboutOtherApps` passes. Settings says that there is no warning, what a customer may notice and what to do |

I ran 68 tests in seven suites for these areas, then a second set with the Open Interpreter, goose, startup and shortcut-registration tests. All passed. The coordinator's complete run of the same version passed 619 engine and 212 app tests, and 214 app tests in the control style customers get. The shortcut wording result comes from that run.

### New defects

**A. P3 · The room inspector says commands are off when two local agents can run them.** `InspectorView.swift:498` tells every room "Commands are off unless you allow them." Open Interpreter runs read-only commands with the setting off and without a card. goose can run commands after a request, whatever the setting. `SECURITY.md` and README say so. Trace: put Open Interpreter in a room, leave the setting off and ask it to read a file. It runs `cat` with no card, as `aReadOnlyCommandThatRunsWithoutACardIsStillListed` shows. The SC-008 correction added this sentence. The sandbox prevents changes and network use, and Activity lists the command, so it is not P2. Correction: show the command rule of each agent in the room, or say "Most agents can't run commands unless you allow them."

**B. P3 · "Connects when the model is ready" stops being true when setup closes.** `OnboardingView.swift` shows that sentence while Continue is enabled. Trace: choose only Hermes, start the download, continue twice and open the first room. `createRoom` adds only connected agents, so the room is empty. `finish()` closes setup and `AppModel.swift:244` discards it. When the model arrives, `onboarding?.modelsChanged()` has nothing to call. Hermes is never connected and no message says so. The customer can add it by hand. The loss is older than this review; the sentence is new. Correction: add "Keep setup open", or "If you continue, add it later in Agents."

**C. P3 · Release notes leave out this round's customer changes.** Help › Release Notes opens `CHANGELOG.md`, which was last changed before the review began. Its Unreleased section does not mention the rule of one open copy, Restore Copy, the command wording or the new Help links. Correction: add these before release.

README's First run section also still names an Open Models action on Connect that is gone. It costs no points.

### Not checked

- Two real copies of the app side by side, or real key presses with two apps.
- Network drives, or one library used from two Macs.
- Real agents, real downloads, real sign-ins, elapsed time to a first reply, and the live GitHub pages.
- Defects A and B in a running app. A rests on the screen's source and passing agent tests, and B on a complete trace.

### Recommendation

**Conditionally ready.** Nothing in my area blocks release. Correct A, B and C first; each is a few words. Then push this version, see its checks pass and publish a notarized build.

## After Round 2

Version e18b7b44 on the setup branch, same criteria and weights.

**Score: 94/100. With the owner's two decisions settled: 97/100.** All three defects I reported in Round 2 are corrected. One new P3 defect remains. Nothing in my area blocks a release.

| Criterion | Weight | Round 1 | Round 2 | Now | Why it changed |
|---|---:|---:|---:|---:|---|
| Value and differentiation | 20 | 15 | 19 | 19 | Unchanged |
| Truthful claims and trust | 20 | 11 | 19 | 20 | The inspector sentence is true (SC-110) |
| Time to first successful outcome | 20 | 13 | 16 | 17 | Setup says to stay open during a download (SC-111) |
| Completeness of the core job | 15 | 11 | 15 | 14.5 | A known folder can still get a second project (CPO-C9) |
| Discoverability and simplicity | 10 | 8 | 9.5 | 9.5 | Unchanged |
| Updates, support and retention | 15 | 8 | 13.5 | 14 | The release notes cover this review (SC-112) |
| **Total** | **100** | **66** | **92** | **94** | |

### Results

| ID | Result | Evidence |
|---|---|---|
| SC-103 | Verified as reported | A folder whose rooms were deleted or archived keeps its project and memories, also in first setup. A trailing slash or dots in the path make no difference. Links and capital letters do: see CPO-C9 |
| SC-110 | Verified | The sentence agrees with the table in `SECURITY.md`, and the screen test passes |
| SC-111 | Verified | The row says to keep setup open or add the agent later. The code does the same |
| SC-112 | Verified, on two conditions | I compared every sentence with the code. The core and data branches must be merged, or their sentences removed. The sentence about known folders needs CPO-C9 |

The whole app suite passed (230 tests).

### Every remaining deduction

| Points | Criterion | Reason | Can work in this code remove it? |
|---:|---|---|---|
| 0.5 | Completeness | CPO-C9: a second project for a known folder | **Yes.** Compare the folder itself, not its written path, and look up and add in one step |
| 0.5 | Discoverability | README has about 15 paragraphs of notes before the install steps. First run still names an Open Models action that is gone | **Yes.** Move the notes below Install and correct that step |
| 1 | Value | README says the only model the app downloads can't write Open Interpreter's patches unaided and may answer from history instead of acting | **Not by a text change.** It needs a live run in which a local model completes an edit unaided with each supported agent. If it fails, offer a stronger model on Macs with enough memory |
| 1 | Time to outcome | README says Install has not yet downloaded an agent from GitHub in testing | **No code is known to be needed.** One live Install run settles it. It needs a download, but no account |
| 2 | Time to outcome | The public build is not notarized, so people must use System Settings and Open Anyway | **No. Owner's decision.** Publish a notarized build |
| 1 | Updates | This version is not on GitHub's main, so its checks have not run there and nobody can get it | **No. Owner's decision.** Push it and see the checks pass |

| | Owner's decisions open | Settled |
|---|---:|---:|
| Now | 94 | 97 |
| After the two code and text corrections | 95 | 98 |
| After the two live runs as well, if they succeed | 97 | 100 |

### New defect

**CPO-C9 · P3 · A known folder still gets a second project when its path is written another way.** `AppModel.swift:1164-1168, 1200` and `Coordinator.swift:265` compare paths as text. I ran the real model on throwaway libraries. Opening a known folder through a link, with different capital letters, or after renaming only its capital letters made a second, empty project. So did two opens of a new folder at the same moment. The new room does not use the first project's memories, and nothing says so. No data is lost. The gap is older than SC-103. **Correction:** compare the canonical path or file identity, and look up and add in one step. **Test:** each of these cases expects one project.

Projects that an earlier version already doubled are not merged. If neither has an active room, the older one opens, even when the memories are in the newer. The engineer lists the lack of merging as a limit. I took no separate points.

### Not checked

A running app, what the Open panel or Finder passes for a link, real agents and downloads, and the three branches merged together. The core branch was being changed again during this review.

### Recommendation

**Conditionally ready.** Correct CPO-C9 and the README, merge the branches and read the release notes once more against the merged code. Then the owner can decide on the push and the notarized build.

### Last batch

Version be3790e4 on the setup branch, and the merged code. Same criteria and weights.

**Score: 94/100. With the owner's two decisions settled: 97/100.** CPO-C9 and the README are corrected, which gives back one point. Two new P3 defects take one point. The table under "After Round 2" is replaced by this one.

| Criterion | Weight | Before | Now | Why |
|---|---:|---:|---:|---|
| Value and differentiation | 20 | 19 | 19 | Unchanged |
| Truthful claims and trust | 20 | 20 | 19.5 | The removal steps don't remove all settings (CPO-C11) |
| Time to first successful outcome | 20 | 17 | 17 | Unchanged |
| Completeness of the core job | 15 | 14.5 | 14.5 | CPO-C9 is corrected, but a link that is pointed elsewhere mixes two projects (CPO-C10) |
| Discoverability and simplicity | 10 | 9.5 | 10 | The README starts with installing, and First run names real actions |
| Updates, support and retention | 15 | 14 | 14 | Unchanged |
| **Total** | **100** | **94** | **94** | |

| Item | Result | Evidence |
|---|---|---|
| CPO-C9 | **Verified as reported, with one new defect (CPO-C10)** | Every case I reported now gives one project. See below |
| README and First run | Verified | No build or test notes before Install. The removed action is gone. The named buttons exist |
| Mac guide | Verified, except the removal steps (CPO-C11) | The Memory and Models sections agree with the code |
| Refusals | Verified | Each says what to do next, and the arrows, pages and file types they name exist |
| Release notes | Verified against the merged code | The sentences on file paths and approvals were left out, because they are still being changed |

**CPO-C9, what I tried.** Real model and store, throwaway folders. Each of the first two rows was tried with an active room and with only archived rooms.

| Case | Result |
|---|---|
| A link, a link to a link, a link in a parent folder, other capitals, renamed capitals | One project, with its memories |
| Deleted and created again at the same path | One project, with its memories |
| Two opens at once, once by path and once through a link, 20 times | One project each time, but two rooms |
| 100 adds at once | One project |
| Missing folder with an active room | Opens its room |
| Missing folder with no active room, or on a volume that isn't there | "Choose an existing folder." No project is added, and none is matched by mistake |
| Same name elsewhere, nested, or reached by `..` through a link | Separate projects |
| Folder renamed, and a new folder made at the old path | The new folder gets the old project and its memories. The renamed one gets a new project. A project belongs to its path, as before, so I took no points |
| **A link pointed at another folder that has its own project** | **The wrong project opens (CPO-C10)** |

**CPO-C10 · P3 · A link that is pointed elsewhere can open another folder's project.** `Models.swift` (`isAt`), `Store.swift` (`workspace(for:name:)`) and `AppModel.swift` (`openProject`). A project opened through a link keeps the link as its path. Example: the link Current leads to X and has a project with a note about X. Y has its own project. Point Current at Y, then open Y by its own path. X's project opens, with the note about X, in two cases: when Current was added first, or when neither project has an active room. Agents working on Y would then receive X's approved memories. Opening X makes a new, empty project. No data is lost. This is new with 75626722: Y's exact path used to win. **Correction:** store the folder's real path when a project is added, and let an exact path win over a match by identity. Older doubled projects with the same path can still prefer the one with memories. **Test:** the example above, in both orders, expects Y's own project.

**CPO-C11 · P3 · Removing ShadowCode as described leaves some settings behind.** The README and the Mac guide say that deleting the library folder removes rooms, settings and models. Appearance, notifications, the Quick Chat shortcut and room, the menu bar choice and the last room's identifier are in the Mac's preferences, not in that folder. They hold no conversation text. The README said this before; I missed it. **Correction:** say that a few display settings stay in the Mac's preferences, or name that file.

**Concern, no points.** Adding a project now asks the Mac about every project's folder inside the store's own queue. If one is on a network drive that has stopped answering, every save would wait for it. The app moved the same check off its main thread for this reason. I read this in the code and did not test it. Ask about the folders before entering the store.

**Every remaining deduction**

| Points | Reason | Who can remove it |
|---:|---|---|
| 0.5 | CPO-C10 | Code |
| 0.5 | CPO-C11 | Text |
| 1 | The only downloadable model can't write Open Interpreter's patches unaided | A live run with a local model, or a stronger model offered |
| 1 | Install has not yet downloaded an agent from GitHub in testing | One live run |
| 2 | The public build is not notarized | Owner |
| 1 | This version is not on GitHub's main | Owner |

After the two corrections: 95, or 98 with the owner's decisions settled. After both live runs as well, if they succeed: 97, or 100.

**Tests.** My run of the whole package at be3790e4 passed: 636 core tests and 241 app tests. The check on the owner's settings and library was clean.

**Not checked.** What the Open panel or the Finder passes for a link, a real network drive, real agents or downloads, and tests on the merged code.

**Recommendation: conditionally ready.** Correct CPO-C10 and CPO-C11, and read the sentences on paths and approvals once they are final.

### Project folder corrections

Merged version dc3909e3. Same criteria and weights.

**Score: 95/100. With the owner's two decisions settled: 98/100.** CPO-C10 and CPO-C11 are corrected, and I found no new defect. This score replaces the one under "Last batch". Truthful claims is 20 of 20 again, and completeness is 15 of 15. The other criteria are unchanged.

| ID | Result | Evidence |
|---|---|---|
| CPO-C10 | **Verified** | My failing cases now pass: after the link moves, Y opens its own project and X opens its own, with its note. That holds with and without active rooms, whichever was added first. A project added through a link now keeps the folder's own path |
| CPO-C11 | **Verified** | The README and the Mac guide name the preferences file, and its name matches the app's identifier. I did not delete the file to try it |

I repeated all earlier cases, and none got worse. Folders are now compared before the store is asked, which answers my concern about a slow drive. The engineer's test for it passes. I did not try a real network drive.

**Projects that an older version stored with a link as their path.** X holds the first notes, and the link was later pointed at Y.

| Case | Result |
|---|---|
| The link still leads to X; open X or the link | The same project, with its memories |
| The link moved to Y, which has its own project; open Y | Y's own project |
| The same; open the old link itself | The old project, with the notes about X |
| The same; open Y with other capitals or through another link | The old project, if it has an active room. Without one, Y's own |
| The link moved to Y, which has no project; open Y | The old project, with the notes about X |
| X has two old projects, one by its path and one by the link | Each path opens its own project. The memories stay in the one that has them, even if the other is empty |

So an older project can still show notes about X while its link leads to Y. I count this as a limit and took no points: it needs a library from an older version and a link that was pointed elsewhere since, the stored link does lead to Y, and nothing is lost. The app cannot know where the link led before. The fourth row can be improved: when the opened path has no exact match, look for a project with the folder's real path before comparing identities.

**Every remaining deduction**

| Points | Reason | Who can remove it |
|---:|---|---|
| 1 | The only downloadable model can't write Open Interpreter's patches unaided | A live run with a local model, or a stronger model offered |
| 1 | Install has not yet downloaded an agent from GitHub in testing | One live run |
| 2 | The public build is not notarized | Owner |
| 1 | This version is not on GitHub's main | Owner |

If both live runs succeed: 97, or 100 with the owner's decisions settled.

**Tests.** 51 tests on projects, setup, help and storage passed on the merged version, and the check on the owner's settings and library was clean. I did not run the whole package at this version.

**Recommendation: ready in my area**, once the sentences on paths and approvals in the release notes have been read against the final code. I did not reread them here. The push and the notarized build are the owner's decisions.

### Final texts, checked at dd54dc81

*Where this comes from: the reviewer reported this result to the coordinator directly. There is no separate record file. The records officer wrote it down from the coordinator's message.*

**The customer texts changed in `a6832dfc`: VERIFIED.** The reviewer read all eight after they were applied. All are true of the code at `dd54dc81`.

**Final score: 95/100.** The remaining deductions are those listed above.

## Final check of the customer texts at dcbed274

Added from the reviewer's own record on 23 December 2026. It replaces the section above. `9ccffd78` and `c7cdc2a2` changed the texts again afterwards. The next section covers that.

**By:** reviewer 10 (Product, Charlotte Bennett). **Compared with:** `dd54dc81`. **Method:** reading the text, code and test changes. I built and ran nothing. The complete check (`final8.txt`) was run by the coordinator.

**Verdict: no wrong or misleading text above P4. Score 95/100, or 98/100 with the owner's two decisions settled.**

`README.md` and `SECURITY.md` did not change. Their approval sentences are still true. There is no separate release notes file: `CHANGELOG.md` holds them.

| Text | Result |
| --- | --- |
| "The room then says so, except with nanobot, where only the agent is told why." | True. ACP agents, OpenClaw, Pi and Open Interpreter send the refusal to the room. nanobot's own gate refuses before ShadowCode is asked. The room says it once a turn; Activity lists each one. |
| "A task that ends because of a declined request no longer says that you denied it." | True. It says "stopped after a request was denied". |
| "When a file would be moved to a name that is already used, the request says that it may be replaced." | True for Open Interpreter, OpenClaw and ACP requests that attach a diff. One exception: CPO-C12. |
| Guide: "some agents, such as Hermes, OpenClaw and Pi, don't say which folder; the card then tells you so." | The card does say so. That these three leave the folder out comes from the code's own comment and Pi's fixed text; I ran no real agent. |
| Notices in the room for a declined request | Clear. They name the agent and the reason, and say that you weren't asked. |
| Command card: "In ...", "The agent didn't say which folder this runs in.", "Outside the project folder." | Clear and true. One exception: CPO-C14. |
| Card reasons: too long, two folders, unreadable folder, too many large files, target in use | Clear, and they match what the code does. |

### Small points, all P4, no points taken

- **CPO-C12: one kind of move shows the replacement but doesn't say it.** If an ACP agent asks for a plain move without attaching a diff, the card shows the target's current text being replaced. It lacks the sentence "This move may replace it." (`ChangePreview.swift:120-136, 156`). Nothing is hidden. Fix: add the same note there, or write in the release notes "the request says or shows that it may be replaced".
- **CPO-C13: the command folder is hard to find in the documents.** The Guide's sentence is in the part about the earlier desktop app. The Mac section "Check an agent's file edit on Mac" doesn't cover commands, and the release notes don't mention this improvement. Suggested release note: "A command's card shows the folder it runs in, or tells you that the agent didn't say." Suggested Mac section text: the same sentence, after step 3.
- **CPO-C14: the folder can be a guess.** If an ACP agent gives no folder but lists exactly one folder among the request's locations, the card says "In that folder". ACP locations are the places a call touches, not always where it runs (`ChangePreview.swift:194-198`). I know of no supported agent that does this. Fix: use a location only for the "Outside the project folder." warning.

### Score

| Criterion | Points |
| --- | ---: |
| Value | 19/20 |
| Truthful | 20/20 |
| Time | 17/20 |
| Completeness | 15/15 |
| Discoverability | 10/10 |
| Updates | 14/15 |
| **Total** | **95/100** |

Deductions, unchanged:

- 1: the only downloadable model can't write Open Interpreter's patches unaided.
- 1: Install never downloaded an agent from GitHub in testing.
- 2: the public build isn't notarized (owner's decision).
- 1: the source isn't on GitHub's main branch (owner's decision).

With the owner's two decisions settled: **98/100**. The other two points need live runs.

## Texts for 52cb8547

Added from the reviewer's own record on 23 December 2026. The reviewer read the texts before they were committed in `c7cdc2a2`.

**By:** reviewer 10. **Method:** reading only. I ran no build, test or agent.

**Verdict: score confirmed, 95/100 (98/100 with the owner's decisions settled). One sentence needs a better wording (CPO-C15, P4). The rest are true.**

| Sentence | Result |
| --- | --- |
| "...the request says that it may be replaced, or shows the text it would replace." | True. **CPO-C12 closed.** A plain ACP move shows the target's current text; the other forms carry the warning. |
| "A command's card shows the folder it runs in, or tells you that the agent didn't say." (release notes and Mac guide) | True for every agent's command card. **CPO-C13 closed.** |
| Folder taken from a location | The code no longer does this; an outside location still adds "Outside the project folder." **CPO-C14 closed.** |
| "A request that is neither a command nor a file change shows its details, not only its title." | True. If the agent sent none, the card says so. It doesn't promise everything, which fits the CISO's remaining P3 and P4 cases. |
| Guide: "On Mac, any other request shows its details below the title. If a card doesn't make clear what would happen, choose **Deny**." | True, and useful advice. |
| "goose and Open Interpreter get settings that keep their own web requests on this Mac." | The settings are there (`GooseAdapter.swift:71-98`, `OpenInterpreterAdapter.swift:220-221`). The wording needs a change: CPO-C15. |

### CPO-C15, P4: the web sentence is unclear and promises a little too much

- "Keep web requests on this Mac" can be read as if the requests still work. In fact they fail, except to this Mac itself.
- It states a result that nobody has seen live, and leaves out that an approved command can still use the web.
- **Exact replacement:** "goose and Open Interpreter get settings meant to stop their own web requests from leaving this Mac. A command you approve can still use the web."

`SECURITY.md` says of local agents "Their tools and commands can still use the network." That is the careful statement and can stay.

The score doesn't depend on CPO-C15. The deductions are the same as at `dcbed274`.

### After this check

*Written by the records officer.*

- `c7cdc2a2` has the exact replacement for CPO-C15 in the release notes. The Chief read the texts after that and closed CPO-C12, CPO-C13 and CPO-C15. CPO-C14 is closed too.
- The Chief's verdict on `52cb8547` was CONDITIONALLY APPROVED, for the owner's own use only, with 96.0 points. She gave full points for documents that match behaviour.
- **Later, SC-117:** ShadowCode crashed on macOS 15, although the README says "macOS 15 or later". 3.0.0 and 3.0.1 are affected. The Chief has since closed SC-117 in the source. Her verdict covers `7ad464d2` on macOS 27 only. The corrected version passed its tests on GitHub's macOS 15.8.3, last at `7ad464d2`.
- **Product has scored again, by reading:** 93.5 for `1690a8c8`, and 95 for `7ad464d2`. CPO-C16 to CPO-C21 are closed. The records are in the section below.
- README now names the date of the source that passed on macOS 15.8.3, and CHANGELOG has the sentence that Product and Support wanted.
- Before a release she also wants README's table of live runs renewed, or a note that it describes 3.0.1. The note is there since `5deeb98b`. The three P3s that she marked first, second and third must be corrected or listed as known issues in the Mac part of the guide. See `20-FINAL-RELEASE-DECISION.md`.
- **The release pages.** Since 23 December both public release pages, v3.0.0 and v3.0.1, start with Support's macOS 15 warning, on the owner's instruction, as reported by the coordinator. The Chief read both. Product had recommended it. Text below that calls this open is older.
- **Later on 23 December:** 3.0.2 was published on the owner's decision, from `main`, with README's warning and "Get help" section. The pages of 3.0.0 and 3.0.1 now point to it. It is not notarized. Product has not scored again since. Text below that says there is no release, or that the source is not on `main`, is older.

## Checks from `1690a8c8` to `7ad464d2`

Added from the reviewer's own record on 23 December 2026. Each part was written at its own time, so a later part can replace an earlier one. Records officer's note: `final29` was complete, and all ten jobs passed in both attempts of run 51479829152, so the conditions for `7ad464d2` are met.

### Product score for `1690a8c8`

**By:** reviewer 10. **Method:** reading only. No build, test or app was run by me.

**Score: 93.5/100, or 96.5 with the owner's two decisions settled. With the texts below applied: 94.5, or 97.5.**

SC-117 costs no points now: the correction is in the code, and both app-test logs show the test passing on macOS 15.8.3. My 95 for `52cb8547` was given without knowing of this crash. The macOS 15 promise was untrue then, and I missed it.

#### CPO-C16, P2: README sends people with macOS 15 to a version that can crash there

- Line 7 offers 3.0.1 for "macOS 15 or later". Lines 75-76 say so again and add that older versions of macOS were not tested. Nothing warns of SC-117, which 3.0.1 contains.
- That the released app crashes in normal use is likely from the code. Nobody has run it on macOS 15.
- The public page for 3.0.1 makes the same promise. Changing it is the owner's decision; I recommend a warning now.

**Line 7, replace** "(Apple silicon, macOS 15 or later)" **with:** "(Apple silicon, macOS 15 or later; [known problem on macOS 15](#requirements))"

**Lines 75-76, replace the whole point with:**

> - macOS 15 Sequoia or later. **Don't use 3.0.0 or 3.0.1 on macOS 15.** They contain a fault that can make the app quit when it shows agents' pictures. The next version corrects it: its automated tests pass on macOS 15.8.3, on a virtual Mac, and on macOS 27.3. macOS 26 wasn't tested.

When the new version is released, line 7 loses the warning, and the point becomes:

> - macOS 15 Sequoia or later. The automated tests pass on macOS 15.8.3, on a virtual Mac, and on macOS 27.3. macOS 26 wasn't tested. Versions 3.0.0 and 3.0.1 can quit unexpectedly on macOS 15; update if you use one of them there.

#### CPO-C17, P4: the release note is accurate but incomplete

- **The crash note is true.** It lacks the advice to update.
- **Following a reply needs no note as a corrected fault.** 3.0.1 followed replies in another way; the fault came with this branch and was never released. The visible difference from 3.0.1 is that a growing reply no longer pulls the page down when you have scrolled up.
- **Opening at a message should be named.** By reading, 3.0.1 has this fault when a request is waiting.

**Replace the macOS 15 paragraph with:**

> On macOS 15, ShadowCode no longer crashes when it shows agents' pictures side by side, as it does for a room in the sidebar. Versions 3.0.0 and 3.0.1 contain this fault, so update if you use macOS 15. We did not see it on macOS 27.
>
> On Mac, a search result opens its room at that message, also when a request is waiting there. If you scroll up while a reply grows, the page stays where you are.

The new sentence doesn't cover a result from another version of a conversation (known P4).

#### CPO-C18, P3: the Inbox link can lead to the wrong request

This is the fault the brief lists; I confirm it by reading. The link's request is known before the room's messages, so the room scrolls to it and forgets it. When the messages arrive, the room goes to its end (`RoomView.swift:344-360`). With several requests waiting, that is the last one. Each card names its own request, so I agree with P3. Fix: keep the target until the messages are loaded.

#### CPO-C19, P4: README's live runs

"Run live again on 2026-12-16 for this release" describes 3.0.1. Before the next release, renew the runs or write "for 3.0.1".

#### Guide

No wrong sentence found about macOS versions, following or opening at a message: it makes no such claims, and it links to README. The Chief's two known P3s still have to be corrected or listed there before a release.

#### Score

| Criterion | Points | Change from 95 |
| --- | ---: | --- |
| Value | 19/20 | |
| Truthful | 19/20 | -1, CPO-C16 |
| Time | 17/20 | |
| Completeness | 15/15 | |
| Discoverability | 9.5/10 | -0.5, CPO-C18 |
| Updates | 14/15 | |
| **Total** | **93.5/100** | |

The earlier deductions stay: the small model and Open Interpreter 1, Install from GitHub not run live 1, no notarized build 2, not on main 1.

**Objection:** no release and no use of README as it stands until CPO-C16 is corrected.

#### Checked, and taken from the brief

- **Checked:** the texts, the product code since `52cb8547`, the scrolling code and picture code of 3.0.0 and 3.0.1, the three GitHub logs (macOS 15.8.3; 252, 252 and 684 tests passed) and the test counts of the local check.
- **From the brief:** the ten green jobs as a whole, the clean owner check, the contrast values, the speed figures and what was not tried.


### Product score for `5deeb98b`

**By:** reviewer 10. **Method:** reading only. I built and ran nothing.

**Score: 95/100, or 98 with the owner's two decisions settled. Provisional until two runs on this commit pass:** the complete local check, which was still running when I looked, and GitHub's macOS 15 jobs, for which I found no result. The scrolling code changed a lot, and README makes a claim that rests on the second run.

| ID | Result, by reading |
| --- | --- |
| CPO-C16, P2 | **Corrected.** README line 7, Requirements and Install warn clearly and tell people with macOS 15 to wait. The advice to keep the data folder is useful. "Can quit" and "may happen" fit what is known. |
| CPO-C17, P4 | **Corrected.** The two paragraphs are accurate for what the code does. |
| CPO-C18, P3 | **Corrected.** The room keeps the chosen request until its messages are read (`loadedRoomID`). The new test shows that the room doesn't end at the last request; it doesn't check that the chosen one is at the top. That it failed before is the coordinator's statement. |
| CPO-C19, P4 | **Corrected.** |
| New message or request while reading back | Right. What the person sends themselves is still shown. Tests cover both ways of scrolling. |
| Search result from another version | Right. The message is clear and the arrows it names exist. |
| Key names only on the first request | Right, and the release note says so. |
| Guide, "Known problems on Mac" | True and useful. The Chief's two marked P3s are not listed there; her release condition stays open unless they are corrected. |

#### Condition on one README sentence

"The current source also passes its automated tests on macOS 15.8.3, on GitHub's virtual Mac." This was shown for `1690a8c8`, not yet for `5deeb98b`. If the run passes, it stays. If it fails or isn't run before this text is published, replace it with:

> An earlier state of the current source passed its automated tests on macOS 15.8.3, on GitHub's virtual Mac.

#### CPO-C20, P4, new, no points: the new notice can be wrong for a request

If a request is answered or expires just as its Inbox link opens the room, the notice says "This message isn't in the version of the conversation shown here." and advises using the arrows (`AppModel.swift`, `dropMissingTarget`). It is rare and nothing is lost. Replacement:

- Message: "What you chose isn't in the conversation shown here."
- Next step: "A request may already be answered. To see other versions of an edited message, use its arrows."

#### Score

Truthful returns to 20/20 and Discoverability to 10/10. Value 19, Time 17, Completeness 15 and Updates 14 are unchanged. The 5 points of earlier deductions stay: small model and Open Interpreter 1, Install from GitHub not run live 1, no notarized build 2, not on main 1.


### Final check of `3c30d5f8`

**By:** reviewer 10. Reading only.

1. **Defects:** none new. The changed texts in CHANGELOG and the guide match the code: 100-line pieces while a block arrives, no colours over 8 KB before macOS 27, no animated jumps. Losing colours there is a fair exchange for a window that doesn't wait, and it is stated openly.
2. **Earlier items:** CPO-C16 to CPO-C20 are closed. CPO-C20 has the replacement text, with "or regenerated" added correctly. The test for CPO-C18 now checks where the chosen request is on the page.
3. **Score:** 95/100 if all ten GitHub jobs pass, 98 with the owner's two decisions settled. If an app-test job fails: 94 (97), because README's sentence "The current source also passes its automated tests on macOS 15.8.3" would be untrue. A failed flatpak job doesn't change the Product score.
4. **Approve,** on condition that both app-test jobs pass on this commit. Otherwise I object until the fault is corrected or judged harmless, and README has the replacement sentence from my check of `5deeb98b`.

The 5 points of earlier deductions are unchanged. The Chief's own release conditions, a notarized build among them, are not part of this approval.


### Final confirmation of `56372a6c`

**By:** reviewer 10. Reading only: the source diff since `3c30d5f8`, part of the test diff, the two GitHub app-test logs of the first run, and the local record.

1. **My area:** the change is in `RoomView.swift` only; no customer text changed. It affects one sentence, CHANGELOG line 10, "no longer moves the page". That is now too strong, because known P4 cases can still move the page a little (P4, CPO-C21).
2. **Approve.** No P0 to P3 from Product. Both macOS 15 app-test jobs passed on this commit (266 tests each), and the local check passed (684, 264, 266), so my condition for `3c30d5f8` is met.
3. **Score:** 95/100, or 98 with the owner's two decisions settled, if the second run passes. If it fails: 94 (97), because README line 77 would then need a change, and my approval waits until the failure is explained or judged harmless.
4. **SC-117:** I support closing it. The correction is in the code and its test passed on macOS 15.8.3. The warning about 3.0.0 and 3.0.1 must stay in the texts.

#### Wordings

- **README line 77 stays.** True after the first run. If the second run fails, replace "The current source also passes its automated tests on macOS 15.8.3, on GitHub's virtual Mac." with: "The current source passed its automated tests on macOS 15.8.3, on GitHub's virtual Mac, in one of two runs."
- **CHANGELOG line 10: the new sentence is right.** "If you scroll up, a new reply or request no longer takes you away from what you are reading." It is true despite the small movements that remain. It closes CPO-C21 once committed.

The unexplained opening 311 points from the top (once, on `e8b44c0a`) should stay in the records as an open P4. I take no points for it. The 5 points of earlier deductions are unchanged.


### Reconfirmation for `7ad464d2`

**By:** reviewer 10. Reading only. It replaces my approval of `56372a6c`. The scrolling code of that version failed on GitHub in its next run (`cad1c172`), so "passes" on line 77 had rested on too little.

- **Score:** 95/100, or 98 with the owner's two decisions settled. Unchanged.
- **Verdict:** pass, on condition that the complete local check (final29) ends with both app-test summaries. It was still running when I looked.
- **README line 77: true as written.** I read GitHub's own logs. Both app-test jobs ran twice in full on this commit on macOS 15.8.3: four times "266 tests passed". The test that failed before passed in each, five times per job. The engine tests passed there too.
- **CHANGELOG line 10: fair as written.** It is about someone who scrolled up. The remaining small movements don't take them away from their place. The last line that can stay about 31 points short concerns someone at the end, about whom the notes promise nothing. A first slow step of 1.5 points or less that is taken back once is not yet reading further up.
- **New findings:** none from Product. CPO-C21 is closed.
- **SC-117:** can close. The warnings about 3.0.0 and 3.0.1 stay.
- **For the records:** the app-test program that twice ended early without a failure (final24, final28) has no known cause. Keep it open, and don't count such a run as passed. If the app itself is ever seen to quit like this, my score and approval must be given again.
