## Post-review visual evidence · Separate from the initial vote

The integration reviewer inspected the dark in-progress download, light failed download, compact light room and compact dark welcome on the first copy. The failed download offered Download Again and kept the navigation visible. The first copy missed the primary action in its test selector when rendering the last step. No compact-specific failure was established. On the corrected copy the integration reviewer inspected the compact light final room. An independent reviewer examined the compact dark final room and compact light Connect capture. Skip Setup, Back and the primary controls fit, including the complete roster-specific title. These are offscreen SDK 15 captures. Whole-window physical use, text resizing, all action variants and actual keyboard order are pending.

---

# Build 1299 · UX/UI · Initial independent review, 27 December 2026

Isabella Laurent gave **77/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/05/ with SHA-256 `590ac0ed9b7f6314329823fc662e280b578e55abe87c8b80f1677794ed1df6c1`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode 3.0.2 build 1299 · UX/UI review

Isabella Laurent · Role 05 · 27 December 2026 · Private initial review

**77/100 · BLOCKED**

- Source `6f5e79574318a3016e974d0062c5f4f386e1cabd`
- Test archive SHA-256 `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`
- Frozen rubric SHA-256 `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`

## Executive summary

Hold this candidate. The strongest part of the Mac experience is deciding what an agent may change. The card shows the author and file, the difference uses signs as well as color, and the choices state their scope. A new user has a harder path. The instructions say to keep setup open while a model downloads. Moving to the last page can leave a selected agent disconnected even when the user follows that instruction. I confirmed the mismatch in source and identified the exact branch that needs a live regression test.

## Review scope and provenance

I worked independently on the assigned version. References to source below are relative to projects/shadowcode-board97. Swift view and model paths are under macos/Sources/ShadowCodeApp. Test paths are under macos/Tests/ShadowCodeAppTests. Evidence paths are relative to projects/board97.

I checked the candidate checkout and the hashes in evidence/endurance/scq07-freeze/freeze.json. The archived ShadowCode executable hashes to 704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484, matching every q, m and r subtrial. The archive receipt identifies the ad hoc test bundle. Its executable identity does not turn the separate debug screenshots into packaged-app observations.

The opt-scq07-sc-shots plan identifies the two capture directories at lines 56–57. Its result digests matched. The raw stdout.log at lines 1, 705, 931–936, 1002 and 1017 records SDK 15.0, the interface generators, the main generator's 84 shots and the suite result. The stamped JSON gives 318 passed and 2 skipped of 320 and the directory counts. The focused JSON and opt-scq07-sc-bench/stdout.log lines 73 and 101 show the two methods run separately in release. I checked all 139 plus 20 PNG signatures, regular files and modification times against the run interval. I opened the 52 images in the manifest below. Those digests are my present observations. The shot receipt does not bind individual PNG hashes at capture time.

SnapshotTests.swift lines 9–46, 97–125 and 166–169 establish the offscreen host and scripted agents. SetupSnapshotTests.swift lines 8–49 seeds download progress, failure, memory and model limit states. A missing Cancel in the seeded transfer is inconclusive because Model/AppModel.swift lines 1591–1594 requires a live transfer. The compact dark Settings strip is blank in the image. The capture harness documents a tab drawing limitation. The welcome screen's blue folder is the runner's application icon per Views/OnboardingView.swift line 94. All three need packaged inspection.

## Initial raw marks

### Hierarchy and typography · 17/20

The headline and short project explanation in setup-welcome-default-light read in order. In work-default-dark the author, body, code, signed diff and decision form clear levels. Tiny metadata competes with a dense task stack. The test host cannot establish the packaged icon, the active toolbar or actual Settings tabs.

Hierarchy and typography −3. One point for dense small status text in work-default-dark, two for missing packaged appearance and active-window evidence.

### Navigation · 16/20

The sidebar keeps room context, search and Inbox near the writer. Projects puts New Conversation beside its folder. Mention hints explain Return and Escape. The compact inspector requires a reveal before a decision, correctly protecting the user. Step numbers can go backwards during a successful install. An active-window keyboard tour remains pending.

Navigation −4. Two for unstable progress numbering in UX05-02 and two for unverified toolbar, tab and keyboard navigation in an active window.

### Responsive layout · 15/20

Both window-760 and window-1180 retain Deny, Review, Approve Once and a pinned composer. A long draft, mention selection and compact recovery remain intelligible. All ten compact setup views lack the footer in this test capture. Continuous resizing and Linux and Windows rendering remain untested.

Responsive layout −5. Three for missing usable compact setup evidence in UX05-03 and two for unobserved continuous resizing and portable layouts.

### Onboarding and recovery · 13/20

Choose distinguishes installation from selection and preview. Model size, low-memory alternatives, download retry, unsent starter text, retry in Inbox and dated restore are actionable. A late model installation on Your First Room leaves the waiting agent out despite setup staying open. No live clean-account or restore journey was supplied.

Onboarding and recovery −7. Five for the missed connection and stale route back in UX05-01 and two for unverified clean first success and end-to-end recovery.

### Action feedback · 16/20

The warning names the changed file and the replacement risk. Conflict review keeps both authors and alternatives visible, and the result has Undo. The failure view gives a recent success stronger prominence than the failed task. Queue receipts support state updates. Static captures cannot establish motion, timing of visible acknowledgment or progress through a real transfer.

Action feedback −4. One for weak failure prominence, two for unverified motion and real transfer feedback, one for uncertain visible send acknowledgment during the observed timing outliers.

## Findings and corrections

### UX05-01 · P2 medium · onboarding and recovery · successful download can leave a selected agent behind

**Reproduction.** On a supported Mac with no model, choose an installed local agent such as Hermes. Start the suggested model download. Use Continue While Downloading, wait for Connect to settle with Hermes waiting, then use Continue before the download finishes. Keep Your First Room open through installation and verification. Inspect the roster and press Back. This is a source-confirmed state mismatch. I did not execute the live sequence.

**Expected.** The row in setup-shots/setup-connect-downloading-dark.png and README.md lines 165–170 say the agent connects when the model is ready while setup stays open. The wizard should attempt the connection and show the result, or clearly explain the consequence of leaving Connect before the user moves on.

**Actual path.** Model/OnboardingModel.swift lines 50–54, 142–182 and 306–310 allow Continue for needsModel and move to room. Views/OnboardingView.swift lines 71–76 expose the default actions. Model/AppModel.swift lines 1009–1013 refreshes the installed list. Model/OnboardingModel.swift lines 216–243 handles a late arrival only on Connect once prior checks have ended. Back at line 167 only changes the step. The agent stays in needsModel. Lines 263–269 can still direct the user to download a model, while Views/OnboardingView.swift lines 287–296, 336–339 and 398–399 show Installed and no ordinary retry for that row. Lines 422–425 show the connected roster and Model/OnboardingModel.swift lines 377–397 use only connected IDs. A single-agent room may start empty. There is an escape via Agents or going back to Choose and re-entering Connect, adding work after a successful transfer.

**Correction and test.** Reconcile selected waiting agents on arrival while the last page is open and on re-entry to Connect, with exactly one attempt and no change to the draft. Show the pending or failed result before creating the room. Preserve the ability to continue without an agent, explicitly labelled. Keep Skip, deselection, closing and retirement effective. Extend SetupScreensTests.swift lines 182–255 by advancing beyond Connect before installStandIn, waiting for the model event, then checking both the final roster and Back. Verify no duplicate connection, no stale prompt, no implicit send and no attempted connection after Skip. Existing recorded passes in the shots log at 733 and 893–897 cover neighboring states. The installation tests stay on Connect.

### UX05-02 · P3 low · navigation · setup progress can move backwards

**Reproduction.** Choose a local agent without a model, start the download, advance to Connect and stay there until installation finishes. setup-model-default-dark.png and setup-connect-default-light.png show steps 2 and 3 of 4 before installation. I traced the subsequent transition in source only.

**Expected and actual.** A successful background installation should preserve the current ordinal. Views/OnboardingView.swift lines 40–51 filters the model step on each render. Model/OnboardingModel.swift lines 25–26 and 131–136 drop that step as soon as the installed list becomes nonempty. The same Connect view then computes step 2 of 3. This suggests the wizard lost progress. Keep the chosen sequence for the trip past Choose, recalculating on deliberate changes to the selection. Test the ordinal before and after installation, Back, and a fresh entry with a model already present.

### UX05-03 · P3 low · responsive layout test coverage · compact setup actions absent in saved captures

**Reproduction and result.** I inspected both appearances at 820 × 560 for Welcome, Choose, Model, Connect and Room. All ten compact frames omit the footer. The four numbered pages also omit their header. The corresponding full views retain the actions. The expected compact test shows each step's progression and exit controls at a usable height. These PNGs cannot prove that.

**Cause and impact.** SnapshotTests.swift lines 20–43, 127–135 and 264–284 place OnboardingView directly inside the test frame with a new AppModel. Model/AppModel.swift lines 228–232 defaults windowHeight to 780. Views/OnboardingView.swift lines 10–32 therefore requests 680 points in a 560-point capture, clipping 60 at either end. The application uses Views/RootView.swift lines 207–211 to supply the actual height, which would request 512 at 560. A defect in the attached sheet remains unproven. Render through the actual sheet host, or update the model geometry per size. Assert that Skip and the current primary action are fully inside the rendered bounds. Check 760 and 820 by 560 in both appearances and the packaged window.

## Reading the interface

**First impression and navigation.** The short headline and project explanation make a clear promise. Numbered steps, selected checkmarks and Installed, Preview and Coming soon badges are easy to distinguish. The navigation rail keeps Settings and global status separate from room work. The room without an agent has a central Add an Agent action plus a matching composer hint. In the Projects view the three actions fit in a row without clipping. ShadowCodeScene.swift lines 303–346 supplies menu entry points, search and focus shortcuts. The shots log at 59–69, 208–212, 532 and 749 supports project routing, compact actions, search and a scripted first room. The empty selection route still spends a step telling users they chose no agents, as seen in Model/OnboardingModel.swift lines 145–149 and Views/OnboardingView.swift lines 327–331. I would skip that stop when selection is explicitly empty and retain a direct Back route. This is a preference.

**Working and recovering.** The signed red and green rows, separate Deny and Approve Once, and a visible Review action support a consequential decision even at 760. A narrow overlay interrupts it, but safely. The shots log at 251–271 records focus return, first-key reveal and covered-action protection. Views/RootView.swift lines 161–182 deliberately uses this overlay. The conflict sheet places authors and keyboard hints near each variant. The result and inspector both offer Undo. See the shots log at 526–528 and the separate named log at 37–49. The latter also records recovery of an unsent draft and undo, and the compact project action test.

**My visual judgment.** Dense task captions and secondary metadata slow scanning in work-default-dark. In failure-default-light the previous green success remains prominent while the newer failure relies on a small inspector label and a status glyph under the message. A short, selectable failure line beside the failed task would help, preserving the earlier Undo. Inbox already gives a strong alternative with a named agent, a reason, Retry, Open Room and Dismiss. A broken profile puts Locate beside Check Again. The 480 × 360 recovery panel wraps its path, labels the dated restore and separates moving damaged data. The named log at 55–63 covers readable labels and fallback to an older copy. The shots log at 767–771 and 960–966 covers failed sends and startup variants. Seeing these controls and reading these test results does not establish a real restore.

**Motion and timely feedback.** Views/OnboardingView.swift lines 145–152, Views/RootView.swift lines 147–180, Views/Composer.swift lines 183 and 239 and Views/AddAgentWizard.swift lines 79 and 124 condition selection, inspector transition, symbol rotation and result scrolling on Reduce Motion. The queue-shipped log at 7–18 records attribution, targeted stop and a visible pending approval. I verified 22 stored room log and result digest pairs and their zero-exit subtrial markers. Qualification records 6,900 sends with zero over 50 ms. The matrix has two over 50 ms in 7,360 sends and register has one in 4,140. See scq07-m-lwiu/run.log lines 33–42, scq07-m-lwit/run.log lines 35–44 and scq07-r-1000/run.log lines 115–124 for 426.372042, 208.731542 and 81.151417 ms. These measure send paths. The first visible frame and perceived responsiveness remain unknown.

**Portable 2.x.** ui/src/App.tsx lines 618–682 and 804 implement onboarding, navigation and drawer state. ui/src/workspace.css lines 981–1016 and 1084–1093 adapt the sidebar and motion. The sc_6f5e7957_f433_001-ui log records dialog focus, drawer and crash component checks at 95, 130 and 197 and 870 passing tests in 154 files at 202–203. PreviewPanel emitted a target-origin warning under happy-dom. I make no inference about the desktop behavior. webbuild and webcheck logs record a build and bundle inspection. The builtui log concerns worktree cleanup. None establishes native Linux or Windows pixels.

## Remaining manual work and initial recommendation

Keep production paused. Verify the corrected onboarding sequence under slow success, failure, retry and explicit bypass. In a disposable packaged Mac profile inspect the actual mark and active buttons, toolbar and Settings tabs, resize continuously across the inspector breakpoint, follow focus from a draft through approval and back, and complete a first message and a returning user's recovery. Observe download cancellation, a failed task beside an older success, send acknowledgment during long histories, and normal and reduced motion. Use disposable copies for a full restore and reopen. Repeat the corresponding portable journeys on Linux and Windows. No live user timing, VoiceOver, real transfers or platform qualification was performed in this review. No correction credit is included.

## Adverse cases and execution status

- Late completion on Your First Room. Traced in source, no live execution. Continue twice during the model download, wait on the final page until installation finishes, then go Back. The Connect guard drops the event and Back only changes the step. A waiting row can request a download above an Installed card.
- Successful installation while looking at Connect. Traced the displayed ordinals from the rendered 3 of 4 state through the source after model arrival. The same page becomes 2 of 3 as the previous step disappears. No live timing replay.
- Compact route audit. Executed a visual comparison of all five setup states in both 820 × 560 appearances against full-height views. All ten compact PNGs lose the footer. Source isolates a capture sizing error. A real attached sheet is unverified.
- An approval partly hidden by the compact inspector while a draft is active. Reviewed saved images and test results for first-key reveal, second-key decision and draft focus. No independent live keyboard input.

## Independent verification steps

- git -C ../shadowcode-board97 status --short --branch, branch --show-current and rev-parse HEAD. Checked the board checkout before writing.
- shasum -a 256 evidence/sc/bundle/scq07-zip/test-only.zip RUBRIC.md. Read the assignment, product AGENTS.md, tools/k13/REVIEW.md, RUBRIC.md and the freeze.
- Used Python 3 -B with hashlib, zipfile, pathlib and json to verify freeze dependencies, executable identity, selected run receipts, 22 room log and result pairs, PNG counts, signatures, timestamps and the inspected image manifest.
- Read raw stamped, focused, queue, named, room and portable logs with rg, sed and tail. Inspected documentation, Swift sources and tests, React navigation and responsive CSS with rg and nl.
- Used tools.view_image on 52 individual offscreen PNGs listed in review.md. Compared sizes and appearances and traced setup transitions against the candidate source. No product process or test suite launched.

## Inspected screenshots

These paths are relative to `scratch/b97/board97/sc/work/opt-scq07-sc-shots/` under the workspace. Each image was opened individually.

| PNG | Pixels | SHA-256 at review |
| --- | --- | --- |
| `setup-shots/models-4gb-60min.png` | 860 × 760 | `387cf0b937a966c7f04bfa80daeddb0305cd6028103c9669568d649b283d4e81` |
| `setup-shots/profile-needs-attention.png` | 520 × 680 | `1c9fb20b2610e21ac1536f1afe7af93dc96f47552ae5c686dc2e4b7e99b3fa86` |
| `setup-shots/settings-permissions.png` | 600 × 560 | `572c57c5e3cb2626d9daa547ff866bd7d5b77f15b1e0f1b6adb5ed1bf3ceb742` |
| `setup-shots/setup-connect-downloading-dark.png` | 760 × 680 | `930e62f5195bf64b79e9691e5f90f32cf0d0e64a243c93deab41115623d0faea` |
| `setup-shots/setup-connect-failed.png` | 760 × 680 | `161f9cf12adea54fbf81e80ffc4ef8780ba665f9086dcdf4e334ad3b274e167c` |
| `setup-shots/setup-model-8gb.png` | 760 × 680 | `c1014c950c4f775284da50ffd5c379b2a8c82d3a2cfca11e6b47161f4d47fead` |
| `setup-shots/setup-model-downloading.png` | 760 × 680 | `128159d9eb939a1f612289ec9602af0941b85c3f4f8855f2094e3ee5fce783b0` |
| `shots/agents-compact-light.png` | 820 × 560 | `fda13b93dd53d9d5d68f98d584a75f7467792daeeb06999c6858ef7c9c7cc1a9` |
| `shots/card-long-command.png` | 600 × 420 | `2d767a6999ce539ddb4cc242e57c70fbfed7fa5bc2eaa80eaf2ee9d85c1e9b01` |
| `shots/card-long-title.png` | 600 × 300 | `1bf707098804258d9d0cf1f588b3c4120fd08a59b8eff87f00499086a7554a89` |
| `shots/composer-attachments.png` | 1180 × 760 | `0ad21501a0c58f6f9a424d0a395de5913f09fe28c6dc638067de272488c064cf` |
| `shots/composer-many-agents.png` | 700 × 560 | `8eae86e4d293e8245139d7a4fbb8758d49a4398a2697e7483b163e337ee142ce` |
| `shots/conflict-compact-dark.png` | 820 × 560 | `8a5a624585284dcd8c50331ba6c1f1840370df34898df348e72cde6a490c51f1` |
| `shots/conflict-resolved-default-light.png` | 1180 × 760 | `d1756e8bfab7c11435a62c4f67586fdc00a2908174f00c0b768ce2f16c0665fb` |
| `shots/conflict-review-compact-light.png` | 820 × 560 | `5e59ce00595e05a4ef869bc8001570c7ec40244fb7bc517b117fff88e7e8a988` |
| `shots/failure-compact-dark.png` | 820 × 560 | `567723aebcbf5f15f12ef2888b9a4fe44bbc2ad842f3ebe9ba6dc60f6bc361b6` |
| `shots/failure-default-light.png` | 1180 × 760 | `47827ab2536422eb0fd5b0c0dad7744231b1ba5ee823ede36fa646895a9c5fd4` |
| `shots/inbox-failure-compact-light.png` | 820 × 560 | `1a617ac60de0b862d3cbd183b7d0588b52d2dfb1c606443c37b04597a0882fac` |
| `shots/inspector-covered-dark.png` | 760 × 560 | `d63263960c6ce1d9c44835131e2c3bb4b2af5555cbcf0c6e76e2d4f3c17f2cc4` |
| `shots/inspector-revealed-light.png` | 760 × 560 | `009b3c40ce69327cb9d6b2fe41a04fc79deeede3a3d0981dafa3d609895d7457` |
| `shots/models-compact-dark.png` | 820 × 560 | `8f92434cbc2e5fa61f045aa66f781ceec8af2f85e33ec70cf1ee2b0bea068f27` |
| `shots/newer-changes-inbox-light.png` | 1180 × 760 | `3b3e92c124d6f1b25c5767064dface503252630f123fbd683e9272e69b5f8b00` |
| `shots/newer-changes-room-dark.png` | 1180 × 760 | `5dc4e813ff62e962e7032cd28fa60397d9653e366b585310afef9327916bfcc9` |
| `shots/projects-compact-light.png` | 820 × 560 | `440154d6741506bcf1b56c35f9a35d4044aebde66ae26ec8668d71bbec2a88a1` |
| `shots/recovery-compact-dark.png` | 480 × 360 | `72948b338b626d8aa4c8c948e8d06fb8c704d91c18056fede00f7c08589802c0` |
| `shots/recovery-default-light.png` | 1180 × 760 | `942637118f18a89ec36b80a2933709bbdfa5da8be096f64c74b87c38813108b6` |
| `shots/room-compact-dark.png` | 820 × 560 | `c8d2bc90c7ed4c64d18f756088f67884781fe155c7c2001b7c4672cd33d78908` |
| `shots/room-default-light.png` | 1180 × 760 | `5a0a94ecdb57888c9165e7b0c1441667aee1a8ef7bc1a1de60fd54919dcba44f` |
| `shots/room-long-draft-compact-light.png` | 820 × 560 | `0ee7969800802d9018b65c64913c974a4abcef4f97da90c40e5b0e3655789604` |
| `shots/room-mention-list-compact-dark.png` | 820 × 560 | `41955c5c7fcece4aebcf34746082bb7dc21fcad452f475f33b543c9493808e27` |
| `shots/settings-compact-dark.png` | 820 × 560 | `7dfbb223998d645543cf5912c6e1858bcb75b1f43df90aef53a67f64d58bdfd1` |
| `shots/setup-choose-compact-dark.png` | 820 × 560 | `d939426b3b59b64511f93083a1194239e8a464e99109c40521034cd011ee1ec6` |
| `shots/setup-choose-compact-light.png` | 820 × 560 | `53f66f1ceb7025b41a14dcfef5306aa5091c331fcdd0a6e3582f7e4f57b6cf7f` |
| `shots/setup-choose-default-dark.png` | 1180 × 760 | `d3576388f707c4299637efe3b0499bf4eda5c6acf8e0df9c4ad4d4967ec3dbf0` |
| `shots/setup-connect-compact-dark.png` | 820 × 560 | `c89e4cff8ad9772e759042d8f0932183015e642366f03b772853fd8313bf96e9` |
| `shots/setup-connect-compact-light.png` | 820 × 560 | `f570f165e9a31e52c36c457e02b46620994baa0bc336592a8d7818c78fa3a781` |
| `shots/setup-connect-default-light.png` | 1180 × 760 | `254b735cff244900e08714c9d3cb3b389702fb96b52f6a668e3d0827a7c2f53b` |
| `shots/setup-model-compact-dark.png` | 820 × 560 | `4690fcbd7516869b99ca569b7545a59f15f1ad631c0199b4ce8a8e90d1f73e16` |
| `shots/setup-model-compact-light.png` | 820 × 560 | `b6129ed4584c5b49a2f84d423ad68bb7dcccfbb0f638f67d4d3f56163f6ae4ac` |
| `shots/setup-model-default-dark.png` | 1180 × 760 | `14c7dcb031edc8c407690e1c73b39ed0881404b2d4cb41e05e6e25a485952009` |
| `shots/setup-room-compact-dark.png` | 820 × 560 | `5933d46598b6426b9419d04157788bea981e7fe0e49fb667f01fcfa1ddd47a1a` |
| `shots/setup-room-compact-light.png` | 820 × 560 | `69bdf106f3deeff73a66c5d5fde36aa86e9e81f6ef919eb77f8160a6030a949e` |
| `shots/setup-room-default-dark.png` | 1180 × 760 | `09930343d69b6bd55c93c2b8942eefd6a3bcfb1f709548e5eed9d0a951c272c7` |
| `shots/setup-welcome-compact-dark.png` | 820 × 560 | `b84ba87751d3fff8edfa179c24315019c300791c5183aa400e3ce767215617c2` |
| `shots/setup-welcome-compact-light.png` | 820 × 560 | `f2cf728b99fb2e2f8894cd3fb6a460a45549f958ca86520ab9d009987a4b9be1` |
| `shots/setup-welcome-default-light.png` | 1180 × 760 | `48c3df9ed9756739b75813e5d96daee45a7f1b31b9dbd537689c9a76fe36c652` |
| `shots/welcome-compact-light.png` | 820 × 560 | `406cea769310943c7d123677be02bfee17766220445596319e8eaa01fdbc59cb` |
| `shots/welcome-default-dark.png` | 1180 × 760 | `73f45a300baad929b2cc339146c508195b7ba91f24853229e20c3174020ef221` |
| `shots/window-1180.png` | 1180 × 760 | `8914c1441687ef1333e4e33b5d63a7fd02ffe629fb1b35ac5947394887d8fb7d` |
| `shots/window-760.png` | 760 × 560 | `be7584bb1468ca950a5df706a499fdd72f0d41d4366e112030e1dee4bfb9fd0f` |
| `shots/work-compact-light.png` | 820 × 560 | `e581d55d384869a2b8af25e5f3c38bc01b2d20426f6ff7b772d84d8b31282e3d` |
| `shots/work-default-dark.png` | 1180 × 760 | `fb430e08019a51e2e9302de4428c7fe527236d4bb5b967f27dd6835bc4c2427b` |

---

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
