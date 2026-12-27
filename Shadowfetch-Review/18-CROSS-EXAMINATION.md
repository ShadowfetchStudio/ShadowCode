# Build 1299 · Eleven challenges after preliminary scores were sealed

## Reviewer 01 · Challenge record

# ShadowCode 1299 · Phase 3 cross-examination

**Victoria Sterling, CTO (01) examining Alexander Hayes, Principal Engineer (02)**
Private · 27 December 2026 · candidate `6f5e79574318a3016e974d0062c5f4f386e1cabd`

I support the three implementation findings. I would amend **AH-01** before assigning its regression tests. A reply placeholder pushes an additional row out of the window before the agent history is built. The proposed 49,999-row comparison therefore fails as a passing control for the agent. I also found a containment boundary for **AH-03** and a limit on what the lifetime test proves.

## Proposed register decisions

| Entry | Disposition | Evidence boundary |
|---|---|---|
| AH-01 | Keep P2. Combine the missing shared history, silent prompt omission and loss of the affected message's revision arrows under one branch projection defect. | Source and independent in-memory SQL replay. No Swift or UI reproduction. Stored originals survive. |
| AH-02 | Keep P3. Combine action during debounce and late publication under one palette query ownership defect. | Source interleaving. No observed keyboard or speech failure. |
| AH-03 | Keep P2 for the portable model client. Track the two header units together. | Source range and control-flow analysis. No demonstrated application exit or cleanup leak. |
| AH-04 | Merge with 01's first-send observation. Retain as a P3 performance investigation pending controlled reproduction. | Three measured exceptions in diagnostic runs. Keep the separate 500-item benchmark as related evidence only. |
| Started coordinator timeout | Keep one separate provisional P2 regression blocker under native suite completion. | A recorded deadline failure. The failing phase and cause remain open. Do not merge with VS-02, which concerns failure to acquire library ownership. |
| Export memory | Merge with 01's capacity concern as a measurement task. | Payload-proportional allocation is visible in source. No measured exhaustion. |

These are proposals against the two preserved submissions. No score, register edit or tribunal decision is made.

## AH-01 · Amend the boundary and the expected UI result

I agree with the edit-only arithmetic in 02's review lines 65–69. `Coordinator.swift:1176–1189,1260–1268` locates the second prompt and forks after row 1. `Store.swift:968–973,1011–1014,1024–1038,1068–1074` limits the room across branches before projection. `Domain/Models.swift:370–405` maps both a missing fork and an intentional start to −1. A short branch can lose all inherited text even if it fits comfortably inside the 12,000-character budget.

**The reply consumes a second slot.** The edit commits a new user message, closes existing sessions and starts the new turn (`Coordinator.swift:1122–1138,1152–1165`). On the single-agent path a blank reply is inserted at lines 2085–2089 **before** the new non-REST session requests history at 2103–2107. Both new rows consume window capacity even though the subsequent correlation, time and body filters exclude them from prior context. If nothing remains, lines 1945–1953 return empty text and a false shortening flag. The preamble and current objective are still sent. The missing information is the earlier conversational instruction.

**Independent replay performed.** With Python and SQLite in memory, I read the window query and default limit from `Store.swift:971,1012`. I seeded a main branch with sequential IDs, edited row 2 on a child forked after row 1, then added one blank reply with the edit's correlation. I reversed the newest-first query results and modeled the parent cutoff, eligible history and group cardinality. Strictly increasing and fully tied timestamps gave identical results, with row ID breaking ties.

| Original rows | Row 1 after edit | First retained ID after reply insertion | Row 1 eligible for agent | Original row 2 and edit both in window |
|---:|---|---:|---|---|
| 49,998 | Present | 1 | Yes | Yes |
| 49,999 | Present | 2 | No | Yes |
| 50,000 | Absent | 3 | No | No |

Both original rows remained in the simulated database in all six cases. In the last case, `Store.swift:1117–1132` builds revision groups from the same limited rows and discards singletons. `AppModel.swift:677–701` publishes those groups. `RoomView.swift:500,534–553` needs a group to show the arrows. This predicts the edited prompt's switcher can disappear after refresh. The direct lookup at `Store.swift:1172–1174` can still find both versions. I would reject any broader claim of permanent deletion or loss of every navigation route.

**Correction and verification.** Resolve ancestry before limiting eligible rows, distinguish an omitted fork from a deliberate empty parent and obtain versions for visible revision roots independently of the global suffix. Preserve bounded reads. Share branch membership semantics while retaining distinct display, Quick Chat and prompt limits. Keep all-branch export separate. Run all three sizes with a single scripted non-REST agent, then a nested branch and tied timestamps. Check committed, placeholder and completed states, precise captured prompt, lack of sibling text, revision arrows and switch-back. The short contract at `ConversationTests.swift:227–254` and the 100,001-row export fixture at `RoomLifecycleTests.swift:303–328` cannot establish this boundary. The export fixture seeds no competing branch.

## AH-02 · Distinguish obsolete rows from obsolete speech

`WorkspaceViews.swift:107–128,133–151,174–185,201–205` keeps prior search rows ahead of commands while another qualifying query waits 150 ms. Return and click can still run one. After the await, assignment precedes the cancellation check. When the query shortens, rooms change to recent rooms, but stale agent, memory and message results can reappear. `Coordinator.swift:1283–1300` has several suspension points. The announcement check guards the cancelled completion's speech. It does not guard result assignment. Incorrect spoken feedback is possible through later selection, and remains unobserved.

Use a normalized query and generation for asynchronous results. Invalidate stale actions immediately, including clicks, and check ownership after suspension. Keep valid local commands available. Test Atlas → Birch → Atlas, clearing while a delayed scan returns, and Return during debounce. Assert target, focus, highlight and announcement. `InterfaceDetailTests.swift:566–579` settles for 0.9 seconds on one query and checks the spoken prefix only. The stamped pass at `opt-scq07-sc-shots/stdout.log:541–542` leaves these races untested.

## AH-03 · Preserve the provider error and qualify the impact

`native/core/src/models.rs:659–695` reads the delay for a non-success response before creating the HTTP error. `retry.rs:155–166` accepts finite nonnegative floating-point values and converts them before the 120-second decision at lines 206–218. Finite does not imply representable as a duration. Parsing precedes the retry-count check, so disabling retries does not avoid this path. I retain P2 because an ordinary error can lose its diagnostic and skip normal cleanup.

For ordinary queued model jobs, `engine.rs:1536–1558,2001–2016,2916–2918,3031–3067` shows a worker unwind handler around the model call. With unwinding, this path can return a generic worker error and reach job finalization. The ordinary provider diagnostic and explicit integration cleanup following the awaited call can be bypassed. A process crash, persistent resource leak or equivalent handling in every other caller is unproven.

Preserve the distinction between absent, valid and excessive waits. Do not silently translate an excessive wait to absent or clamp it to 120 seconds, since both could authorize another request. Check both units, precedence, fractions, exact and over-limit delays, representability, nonfinite values and zero retries. Assert preserved diagnostic, no retry event for a refusal, normal cleanup and progress of a subsequent job. The three recorded retry tests at `001-legacy/stdout.log:408–410` cover ordinary headers and an already constructed large duration separately (`retry.rs:280–312`).

## Operational evidence and unresolved disagreements

- **Timing.** Replaying the 22 subtrials reconciled 176 supporting hashes, 18,400 sends and 80 reopen markers split evenly between Quit and Kill. All 18,320 subsequent sends stayed within 50 ms. The 11,450 subsequent sends in 01 refer only to the two diagnostic groups. The difference is the 6,870 later qualification sends. The 6,900-send qualification had zero misses. The diagnostic misses were 426.372042, 208.731542 and 81.151417 ms, each at ordinal 1. Events 1222, 1389 and 1390 in `room/scq07-m-lwit/room-bxzi_09h-trace.json` confirm 208.027042 ms elapsed, 1.293834 ms thread CPU and 14 WAL pages in one commit interval. The probe terminates after timing and the runner always orders Quit first (`RoomProbe.swift:189–233`, `macos/scripts/room-quit.py:343–351`). Reverse and interleave order under matched loads. No shared cause is established. The zero-write marker checks the absence of the probe’s target file (`RoomProbe.swift:80–94`). Other filesystem writes are outside that assertion.
- **Lifetime.** I independently matched the first 607 raw lines of `001-core/stdout.log` to SHA-256 `49a90af7bc9f75b44c8116c2ec276c66551ecc5e5b5a470a822933e2038243a0`. Lines 603 and 606–607 record the started case exceeding 60 seconds and one issue. The 179.612 seconds spans the parameterized method. Lines 601 and 605 cover other paths. `CoordinatorLifetimeTests.swift:69–114` attempts 16 coordinator constructions and then one collective weak-release poll. It prints descriptor counts without asserting their equality. The started case has no final probe line. There is no evidence all 16 iterations completed or that any service leaked. Time construction, bootstrap, shutdown and release separately. Retain the original deadline and rerun both isolated and serially. At my 1,087-line snapshot the job still lacked a terminal result. I grant no completion credit for partial output.
- **Coverage.** Four inventories match on 1,165 identities. The 318 stamped executions and 38 focused runs across 34 identities overlap. Their union is 338, including 18 Kit identities. The two stamped skips were executed only in the separate optimized group among these runs. A 514-row return cannot prove the pinned-reader, external-change and size cases in `DisplaySnapshotTests.swift:348–466`. Preserve them as pending. Unknown task states are filtered by the query or decoder (`Store.swift:1252–1254,1297–1301,1316–1339,1393–1395`). A supported writer producing such a state has not been shown. Keep a fault fixture, without registering a production data-loss incident.
- **Portable evidence.** I recomputed 1,522 Rust passes and 20 ignored across 95 summaries. Three separate successes match distinct ignored identities. The other 17 remain outside this proof. `001-ui/stdout.log:66–81,202–203` shows two simulated frame-origin errors alongside 870 passing tests. `PreviewPanel.test.tsx:69–78,106–149` injects incoming messages. Require an outbound assertion on a correctly bound frame and preserve origin checks. Neither this warning nor the 616.72 kB web chunk establishes a live failure or warrants a redesign. Measure before changing bundling or observer policy.

## Evidence custody

I rechecked the candidate, archive and rubric against the frozen identifiers, all 120 evidence references in 02 and 135 in 01, and 24 relevant product files against the candidate input manifest. The preserved 02 Markdown and JSON SHA-256 values are `beeda79d30b42befad54a1b803a83be0d613327c238fce9b3f20c42f096057d1` and `9e9cce40e701d5d44ee7717fa154ed64670b1d8fe22d16abae6e57291db2df4e`. The first 1,087 core log lines including terminators hash to `c2ca1fa5052ab8a2c73b44cda96ba7dd0c5ceb5718d660d9f3a8cc4281eadf29`.

Product names resolve under `projects/shadowcode-board97`, with Swift sources in `macos/Sources` and tests in `macos/Tests`. Evidence is under `projects/board97/evidence/sc`. Run folders are under `runs`, with `001-` standing for `sc_6f5e7957_f433_001-`. Only offline analysis and the isolated in-memory projection were performed. No software under review, build, benchmark or provider was launched. Original reports remain unchanged.

---

## Reviewer 02 · Challenge record

# ShadowCode 1299 · Phase 3 cross-examination of reviewer 01

**Alexander Hayes · 02 · Principal Engineer**
Victoria Sterling’s initial CTO review · 27 December 2026 · Private

## Disposition

Retain VS-01 and VS-02 as separate P2 findings, and VS-03 as a P3 documentation correction. The evidence supports the failure paths. It establishes neither a compromised build nor damage to an active library. I question the scope of the proposed repair restriction and the need for a distribution layout change. The two warm timing traces also differ in checkpoint state. I also carry forward a concrete failure in the unfinished core run. This document leaves both initial reviews intact and assigns no new score.

I checked `review/board97-sc` at `6f5e79574318a3016e974d0062c5f4f386e1cabd`, build 1299. The ZIP matched `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec` and the rubric matched `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`. I verified all 135 distinct references in 01’s JSON, including its Markdown. The original digests are recorded below.

| Initial submission | SHA-256 |
|---|---|
| 01/review.md | `e990a45fdf99f48d5de1f2550d4e7707e2cd1febd3ff43d91a7dca4bf08260ac` |
| 01/report.json | `fb1c7e12965590a365ac1ceac23d9474df8b98bd53def2f13ede35b6661b97dc` |

Product paths below start in `projects/shadowcode-board97`. Swift filenames refer to `macos/Sources` or `macos/Tests`. Board paths start in `projects/board97`. I used source inspection, in-memory comparisons, isolated shell predicates and saved evidence. No product, test runner, build, benchmark, account or live service was started.

## VS-01 · P2 · Capture inspection failures before promotion

**Reproduced at the predicate level.** In Bash 5.3.20 with `set -euo pipefail`, I substituted a function that emitted chosen stdout and returned a chosen status for the status command in `macos/scripts/build-llama.sh:35–41` and `build-app.sh:100–101`. I did not invoke either script.

| Status | Output | Helper | App uncommitted_changes |
|---:|---|---|---|
| 0 | Empty | Continues | no |
| 0 | Tracked modification | Refuses | yes |
| 0 | Ignored build folder | Continues | Outside the app’s normal status options |
| 128 | Empty | Continues | no |
| 128 | Only the ignored build folder | Continues | Outside the app’s normal status options |
| 128 | Tracked modification | Refuses | yes |

The helper’s `|| true` masks both a failed producer and a failed filter. The app decides from output length. Partial output can therefore give different results. A failed inspection does not always appear clean. Keep both paths under VS-01 with distinct assertions. Include the adjacent shallow-history check, fallback build number 1 and substitutions inside receipt output at `build-app.sh:29,77,100–105`. These are source observations only.

**Counterevidence for this archive.** The preserved `evidence/sc/room/scq07-b/room-tool.py` matches `tools/room/room.py` and the tool hash in the build start record. Lines 60–71, 138–152, 313–318 and 367–374 independently check source identity, the helper checkout, fixture, signed program digests and ending revision. The ending comparison checks HEAD. It does not prove the tree stayed unchanged throughout compilation. The helper preflight also lacks the script’s ignored-file inspection. I matched all three signed program hashes to the ZIP and all 38 application files to both manifests. No mismatch was present.

**Correction and test.** Capture and check each required command separately before filtering or formatting. Distinguish grep’s empty selection from an error. Compare revision and input state before and after compilation. Preserve accurate dirty-state reporting for development builds. Inject empty and partial failures, filter failure and a revision change in a disposable fixture. Check nonzero exit, no helper reuse following failed helper inspection, and unchanged prior app and receipt. The existing dirty-file fixture at `test_build.sh:87–95` cannot prove this.

**Receipt interruption.** Keep a separate test under build integrity. `promote.swift:36–43` exchanges the app alone and `build-app.sh:108–109` moves the receipt afterward. A mismatched pair is possible. The 1,000-swap fixture exercises only the app. The board already compares all three binaries, and `install.sh:32–47` checks the bundle directly. No cited consumer was shown accepting a mismatched receipt as authorization. First test interruption and rejection, including a stale commit with identical executable bytes and changed resources. Require a matching revision and manifest where receipts authorize use. I would defer a directory-layout redesign pending evidence of a consumer that needs it.

## VS-02 · P2 · Distinguish lock failure from unsupported storage

**Source confirmed, fault injection pending.** `ShadowCodeScene.swift:256–261` requests a lock. In `LibraryLock.swift:22–38`, directory creation can throw, directory open failure returns nil, interrupted flock retries, and contention throws. Other terminal lock errors return nil. `Coordinator.swift:148–162,186–197` proceeds if subsequent setup succeeds. Recovery precedes checking the running marker. `Store.swift:1693–1736` can pause queued work, fail dispatched work, expire pending approvals and complete partial replies. This is a credible ownership failure even if the first writer is idle between commits.

**Limits and dissent.** `LibraryBackup.swift:152–180,193–212,221–246` checks sidecars, file identity and continuing damage. `Store.swift:420–442` repeats checks before moves. A healthy readable library should fail the damage test. These checks narrow repair exposure but cannot establish exclusive ownership. No observed repair displaced a healthy writer. README lines 299–302 and `TwoCopiesTests.swift:99–114` expressly allow an unsupported-drive fallback. Treating every absent lock as a permanent ban on repair would change that policy. Preserve the documented fallback separately, and define a supported offline recovery route before restricting repair on such drives.

**Correction and test.** Represent acquired, explicitly unsupported and unexpected failure separately. Refuse unexpected open or lock errors before writer setup or repair. Review the current fallback list, including whether resource exhaustion really establishes unsupported locking. Extend the existing contention and interrupted-call controls at `TwoCopiesTests.swift:10–49,99–114`. Inject a transient directory-open failure and a lock I/O failure separately with a pending approval and a running turn. Assert no second writer, unchanged rows, marker, sidecars and file identities, then successful retry once ownership is available. Exercise repair against a deliberately damaged disposable copy as a distinct case.

## VS-03 · P3 · Clarify what the upgrade preserves

**Documentation mismatch confirmed.** README lines 116–123 qualify automatic copying and recommend a separate backup. Lines 289–294 make a stronger promise. `LibraryBackup.swift:72–113` targets three managed copies, verifies a SQLite copy beside the database and can reject creation for insufficient space. `Store.swift:223–239` logs backup failure and still attempts migration. The automatic copy covers the database, whereas rollback guidance asks for the entire folder. Clarify both scope and best-effort retention. An operator notification would be useful but is a separate design choice.

`LibraryStorageTests.swift:333–338,408–414` substitutes a free-space value. This does not establish physical disk exhaustion. The named run at `evidence/sc/runs/scq07-named/stdout.log:24–29` covers a different failure at 7→8. Retain 01’s 6→7→8 test as an open migration check. Each step commits independently (`Store.swift:401–411`). After step 8 fails, expect version 7 and preserved records, then successful retry to 8. Check both a retained version 6 backup and a deliberately skipped backup. A retry can only back up the intermediate version at that point. The portable transaction at `native/core/src/store.rs:333–367` has different semantics. A successful portable migration cannot close this Mac case.

## Operational evidence and register merges

**Merge the first-send analysis with AH-04 as one timing investigation.** Replaying the 22 subtrials under `evidence/sc/room/scq07-{q,m,r}`, I verified 176 supporting hashes, all 80 timing arrays, p99 values, zero observer-drop markers and 80 reopen results. The 6,900 qualifying sends had no misses. All three diagnostic misses occurred on send 1 in three of the 50 diagnostic fills. All 11,450 diagnostic sends after ordinal 1 stayed within 50 ms. The separate 500-item benchmark’s miss at index 273 remains distinct. `room-quit.py:68–112,276–281,343–351` checks stored objectives, links and transitions and always runs Quit before Kill. `RoomProbe.swift:80–95,226–233` checks for the absence of the named edit and terminates after timing. I replayed logs, without reopening databases. “Zero writes” applies only to the fixture target.

The paired warm comparison is numerically correct but has another confound. In `scq07-m-lwit/room-bxzi_09h-trace.json`, zero-based event 1155 ends an idle checkpoint with 4,400 copied pages **141.410042 ms before** event 1193 starts send 1. Events 1222–1390 span 208.027042 ms of commit time, 1.293834 ms of thread CPU and a WAL count of 14. In `room-ddu71ifp-trace.json`, the checkpoint starts at 848 and is still registered at capture stop, event 10469. The commit at 1258–1260 takes 0.294042 ms with 4,657 WAL pages. See `RoomTrace.swift:28–44,75–90` and `SQLite.swift:450–460`.

Across the 16 traced matrix fills, the slow fill alone had a recorded idle checkpoint end before the first send. Three others had a begin without an end by that send and twelve had no earlier begin. One observation cannot identify the cause. In a separate diagnostic series, counterbalance exit order and stratify by checkpoint completion relative to send 1. Keep the acceptance sequence, durability and all first samples unchanged. Neither untraced miss can be attributed to a checkpoint from these data.

**Carry a distinct lifetime failure under the incomplete suite evidence.** I agree with excluding progress from pass counts. At 16:33 UTC the current `evidence/sc/runs/sc_6f5e7957_f433_001-core` still lacked a result. Its `stdout.log:599–607` already records a 60-second timeout on the started case. The first 607 lines retain SHA-256 `49a90af7bc9f75b44c8116c2ec276c66551ecc5e5b5a470a822933e2038243a0`. `CoordinatorLifetimeTests.swift:85–113` opens 16 sessions with locking off by default. The timeout neither reproduces VS-02 nor establishes a leak. Preserve the failure and time startup, shutdown and weak-reference release separately under the original deadline.

**Other conclusions.** I reconciled the 338 distinct Swift identities across the two specified groups, including 14 overlapping methods. The 1,522 Rust successes and 20 ignored entries reconcile, with three separately exercised. I matched ten frozen dependency files, 30 selected source and documentation files, and the local 121-file GLib inventory with its one declared change. These checks establish local consistency. Platform, hosted, sustained use and distributable evidence remain open. `docs/RELEASING.md:9–22` describes conditional notarization, while `macos/TESTING.md:251` calls for ticket and Gatekeeper verification. Keep the board’s release checks separate from the scope of this ad hoc probe.

Merge the export-memory concern with 02’s existing measurement request. Keep AH-01 separate because the export bypasses the branch window. Preserve AH-02 and AH-03 independently. Record the paused-reader omission in `macos/ARCHITECTURE.md:25` as a documentation follow-up. The address read in `SettingsView.swift:486–489` contradicts the exclusive access description in `Coordinator.swift:33–38,68`, but establishes no unauthorized mutation. File length, staffing assignments and a five-year maintenance plan remain design judgments. They supply no additional defect or basis for a broad rewrite.

---

## Reviewer 03 · Challenge record

# ShadowCode 1299 · Phase 3 cross-examination

**Evelyn Morgan · 03 · Privacy, consent and security · Private · 27 December 2026**

I propose four register merges for privacy, consent and security. Keep distinct failure outcomes within each record. I record the original judgments alongside my recommendations. No rescore, correction credit or tribunal decision.

| Proposed record | Initial entries | Recommendation |
| --- | --- | --- |
| Use of a subscription during first setup | 09-B and CX01, both P2 | P2. One decision before a test prompt, including retries. |
| Incomplete agent removal | EM-03 P3 and CX05 P2 | P2. I revise my recommendation because the agent disappears before cleanup, leaving no ordinary way to retry. |
| Missing pre-upgrade copy | EM-07 and VS-03 P3, R07-01 P2 | P2 for the operational failure to warn in time. The wording defect alone remains P3. |
| Review version in documentation | EM-05, 09-E and CB-03, all P3 | P3. One mismatch across three documents. |

**Basis.** I checked all eleven initial report pairs against the candidate identities and their Markdown digests. I rechecked the clean product revision `6f5e79574318a3016e974d0062c5f4f386e1cabd`, frozen rubric and test ZIP `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`. The archived Help matches source byte for byte, SHA-256 `6a29bd943e8a39c9a74da1fc54c8977dced33f597fa12e90f762e0603e305b06`. Paths refer to `projects/shadowcode-board97`. Under `macos/Sources`, A means `ShadowCodeApp` and K means `ShadowCodeKit`. C is K/Coordinator/Coordinator.swift, S is K/Persistence/Store.swift. Help is macos/Resources/Help.html.

I distinguish source traces from my own comparisons, in-memory SQL replays and the coordinator’s preserved runs. I launched no product, suite or benchmark and used no account, live credential store or private profile. All proposed tests remain prospective.

## What a person authorizes

**09-B + CX01.** Grok Build requires selection. Only Hermes and OpenClaw are preselected. The chooser identifies subscription use. The ambiguity begins when Continue, including Return or continuation after model selection, initiates a real reply check for a ready, unconnected Grok. Check Again can repeat it. The Connect explanation comes during that process. Existing connections are skipped and Grok Bot takes its own setup path. Compare K/Domain/AgentDirectory.swift:76–86,149–150, A/Views/OnboardingView.swift:67–76,114–116,334,389–407 and A/Model/OnboardingModel.swift:142–151,205–212,245–247,280–324. C:781–799 and K/Adapters/{OtherAdapters.swift:3–12,31–37,71–73, HermesAdapter.swift:215–243} lead to a fixed test prompt after successful startup. The evidence establishes neither a charge nor a project upload.

Match the explicit usage choice in A/Views/{AddAgentWizard.swift:344–360, AgentsView.swift:302–306,336–340}. An adequately labeled action with a decline path suffices. Count fake prompts for ready, missing, connected and mixed selections. Require zero on navigation alone, decline, Back or Skip, and one per accepted attempt even with repeated Return. **UX05-01 + 09-C** concern a different P2. When reconciling a late model, resume only waiting local entries. Repeating the entire connection loop could also retry failed account checks (OnboardingModel.swift:157–168,205–243).

**CX02 P2 stands separately from EM-06 P3.** In a Grok Bot profile, switching to Read only removes both contextual explanations of external control. The replacement promises automatic denial and Activity records. A/Views/AgentsView.swift:237–250,387–396 and K/Domain/Models.swift:148–159 conflict with the scope of C:663–687,927–936,2425–2431. These controls govern commands and requests ShadowCode receives. K/Adapters/GrokBot/{GrokBotAdapter.swift:17–21,56–71,119–133, GrokBotSession.swift:77–104} starts an external routine and waits for a result. No external write or permission bypass was demonstrated.

Keep the external permission owner visible and spoken in both modes. Remove or qualify ineffective controls. Preserve Ask every time and Stop Waiting guidance (A/Views/GrokBotSetupView.swift:51–55,66–71, Help:22,44). Test Connection is an explicit action here. A short plan-use notice would improve it, without claiming a provider price. For EM-06, qualify Settings’ always-on file guarantees as mediated edits. Retain the existing command caveat (A/Views/SettingsView.swift:317–328, SECURITY.md:20–48). Test saved overrides, both global defaults and routine profiles with a simulated adapter.

## What remains after disconnection

**EM-01 P2 requires two independent results.** README.md:265–267 and A/Views/MissionControlView.swift:646,657–661 promise issuer sign-out and deletion. K/Bridge/ShadowBridge.swift:572–601 stops readers and publishes an empty snapshot before cleanup. K/Bridge/T3OAuth.swift:105–113,193–201 allows no endpoint and discards transport and HTTP outcomes. Under [RFC 7009 §§2.2–2.2.1](https://www.rfc-editor.org/rfc/rfc7009.html#section-2.2), 200 also covers an invalid token and 503 requires assuming it still exists. Neither proves the state of every issuer session. Also qualify “sign-in was ended” when rejecting broader grants at ShadowBridge.swift:357–363. Preserve exact read-only scope checks.

I understated the local failure in EM-01. The bridge sets `lastError`, but A/Model/BridgeModel.swift:75–94,197–199 only applies the snapshot and returns no cleanup result and the disconnected view offers Connect alone (MissionControlView.swift:649–653). If item deletion fails while clearing the saved connection succeeds, another disconnect lacks the grant-specific account selector (ShadowBridge.swift:43–56,580–596). A generic retry instruction is insufficient. Preserve a nonsecret cleanup reference, show local item/cache outcomes separately from issuer status, and give a manual issuer route. Avoid retaining a token for retry. Extend the simulated success in macos/Tests/ShadowCodeKitTests/BridgeTests.swift:401–414 with missing endpoint, unreadable item, 503, timeout, refused deletion, failed database clear, restart and late reply. Check that cleanup cannot reactivate a session.

**EM-03 + CX05.** C:839–865 commits removal before suppressing errors clearing the routine key, webhook setting and gateway credential. Folder errors are visible. A/Views/AgentsView.swift:296–301,359–362 promises revocation. K/Inference/Gateway.swift:361–370 clears memory first and C:200–202 plus S:595–607,649–654 exclude removed agents on ordinary restart. This bounds the impact to possible silent persistent residue. I see no basis for P1 or a claim of continued access. Keep the agent disconnected. Fail each fake store independently, verify a value-free warning and retry across restart with either folder choice, and cover abandoned setup separately (C:709–715).

**CX09 P3 is a repair issue.** Refusal advice asks for a replacement, but the profile retests saved details and setup creates a new identity (GrokBotAdapter.swift:124–132,183–186, A/Views/AgentsView.swift:313–355, A/Model/GrokBotSetupModel.swift:19–23,68–98). Simply passing an existing ID to setup would write before validation of the connection and could delete the prior key on setting failure (C:693–706). Give accurate reconnection directions or stage a replacement and commit after success. Check simulated refusal, cancel, failed persistence and retained memberships.

## What travels with a message

**Qualify 10’s transcript summary. Add a P3 disclosure case linked to SC1299-08-E.** Help:28 and docs/USER_GUIDE.md:55 say attachments stay out of exports. The export omits the attachment objects and their file bytes. Sent paths survive as message text. A/Views/Composer.swift:405–422,444–453 builds a full path list, even for outside or missing files. C:1035–1043,1103–1104,1116–1138 resolves recipients from the original prompt but appends paths to both the objective and saved message. S:977–996 excludes attachment columns yet selects the body. K/Domain/RoomExporter.swift:42–54,61–82 preserves it in JSON and Markdown.

Likewise the REST exception at C:2098–2120 omits the added workspace preamble, history and memory. Its “no project path” comment cannot guarantee path-free objectives. GrokBotSession.swift:83–91 sends the objective plus a separate delivery path. Help:44 already describes delivery and provider exposure. The picker and A/Model/AppModel.swift:1403–1410 give useful warnings. Clarify that names and paths included in sent text can reach recipients and transcript readers. This warrants disclosure, and the evidence gives no reason to assume file bytes were uploaded or to silently rewrite conversation history. Compare a synthetic inside and outside path in unsent and sent states, both export formats and a recording fake routine. macos/Tests/ShadowCodeKitTests/ConversationTests.swift:156–173 asserts an objective suffix. The preserved transcript test lacks this combined case.

**SC1299-08-E P3 and 08-A P2.** Correct README.md:333,343 along with Help:23. Ordinary drafts reload saved references when stamps match (Composer.swift:430–438, S:901–910). Quick Chat is temporary. Exact duplicates are filtered on subsequent picker visits. Distinguish same-name chips with the shortest useful parent context, including spoken removal labels, and check missing files. For **08-D P3**, announce the existing safe refusal reason without reading the URL or relaxing the policy (A/Views/MarkdownView.swift:26–36, K/Security/LinkPolicy.swift:15–39).

**09-A P2.** “Can see” in README.md:333 and docs/USER_GUIDE.md:45 describes possible history exposure. It does not guarantee delivery of every intervening reply. C:1774–1786,1945–1979,2098–2120 distinguishes reused sessions from fresh, bounded non-REST context. Retain a handoff issue, separate from AH-01 branch truncation and CB-02 revision navigation. Prefer an explicit selection of the reply to share. Check recipients, branch, reuse, restart and webhook exclusion before expanding any automatic sharing.

## Data integrity, deletion and recovery

**CB-01 P1 corroborated at SQL level.** I used Python sqlite3 3.54.1 in memory with autocommit, S:128–130,244–245 schemas, a minimal rooms table and S:930–933,939,904–905 statements. After a paired save at stamp 1 I wrote stamp 2 and denied only the attachment insert through the SQLite authorizer. With changed text the join returned that text and NULL paths. With an attachment-only draft it returned no row. In both cases the old path row remained at stamp 1 and the same-stamp nonclear retry updated zero rows. S:935–952 then compares an incomplete draft or finds none. This verifies a durability fault. The replay used no actual files. Pending text and blocked Quit afford some recovery (A/Model/AppModel.swift:1165–1190).

Make standalone saves atomic, sharing an inner operation with the existing send transaction (C:623–626, S:1458–1495). Test failed insert, failed removal of the last reference, unavailable optional table, clear ordering, unchanged retry, reopen and rejected send. Check stale path retention independently of what the joined read displays.

**CX03 P2 and CX04 P3 remain separate.** A/Views/SidebarView.swift:256–269 promises 30 seconds. C:203,555–595 explicitly purges on launch. Replaying S:857 against a synthetic deletion at 100 returned due=0 with cutoff 75 and due=1 with cutoff 10000. S:860 bypasses the live deadline for the launch sentinel. The restart outcome follows from source. I did not relaunch the app. Preserve the remaining interval across restart or explicitly explain the earlier expiry before deletion. Verify immediate reopen and both deadline boundaries.

I also replayed S:812 with one paused task. It returned a paused group of one. S:813–823 counts it in total only. C:561–585 blocks active work, cancels paused and queued tasks and restores only the room marker on Undo (S:833–847). Explain both counts and that cancellation persists. Test mixed rooms and require no automatic dispatch. The preserved 40 quits and 40 kills in scq07-q/m/r each recovered 230 paused, one interrupted, zero approvals and zero writes. They exercised interruption recovery, leaving these deletion scenarios open.

**EM-07 + VS-03 + R07-01.** README.md:116–122 advises a manual copy and explains that older releases cannot open the new format. Lines 289–296 imply automatic copying. K/Persistence/LibraryBackup.swift:93–96 can refuse it and S:223–239 logs failure then migrates. The injected 1,000-byte estimate in macos/Tests/ShadowCodeKitTests/LibraryStorageTests.swift:408–414 expects schema 8, the room intact and no copy. This is deliberate availability behavior. The lost opportunity to obtain an old-format fallback before conversion justifies P2 despite the manual advice. Offer a visible decision and retry before conversion, with independent backup directions. A later retry cannot recreate the old version. Avoid permanently blocking access. Verify ordinary, denied-copy and subsequent migration failure paths, including constrained storage and preservation of older copies.

**Separate the remaining claims.** EM-02 P3 covers an existing snapshot retaining bridge metadata after active deletion (S:182–198, K/Persistence/{SQLite.swift:488–510, Store+Bridge.swift:190–196}). Test a marked v7 library through upgrade and disconnect. Reuse the copy warning at SidebarView.swift:248–252 and preserve recovery copies. No token retention in the database is inferred. CX06 P3 covers omitted preference reset instructions in Help:49–54 versus README.md:141–150 and docs/USER_GUIDE.md:124–129. Preserve other editions and external results.

R07-02 P3 concerns attribution before validation. LibraryBackup.swift:25–35,60–78,221–242 distinguishes listing, management and staging. A/ShadowCodeScene.swift:94–101 and A/Views/RootView.swift:94–106 should label unverified origin. Test valid legacy and invalid matching names without presuming an invalid restore. VS-02 P2 concerns ownership. K/Coordinator/LibraryLock.swift:22–38 treats unexpected errors like unavailable locking while C:148–162,186–203 accepts an optional lock. Limit the README.md:299–302 fallback to documented conditions. Test contention, interruption, unexpected local errors and repair before allowing mutation. No overlapping writers were observed.

## Diagnostics, release statements and limits of the evidence

**CX07 P2.** Portable About sends a person to public issues and, where file picking is available, suggests attaching the local log. The guide repeats that advice (ui/src/components/settings/AboutPage.tsx:180–203, native/core/src/updates.rs:852, docs/USER_GUIDE.md:1421–1427). In native/core/src, applog.rs:107–118,192–231 filters content but retains model identifiers that service/diagnostic_export.rs:29–89 can hide. There is no automatic upload here. Direct routine reports to reviewed Health output, label the audience and route sensitive reports privately. Check both entry points using a fictitious model name.

**CX08 dissent.** I recommend P3 while retaining 10’s P2 objection that recipients can rely on inaccurate saved metadata. The literal “statuses only” appears in service/diagnostic_export.rs:170. The UI omits the extra categories but correctly distinguishes raw logs. AdvancedPanels.tsx:485,512–545 puts Save inside the complete preview. This mitigates the risk. Run fields include provider, times and configuration hashes. The local export can also contain a processed log excerpt (diagnostic_export.rs:162–185,275–312, fixture with three runs and nine lines). Remote requests still supply runs (service/inspection.rs:371–386). Generate matching descriptions and counts from included sections. Compare the preview, saved bytes and metadata with empty and populated local and remote fixtures. A separate checks-only option is an enhancement.

**EM-04 P3 stays separate.** Mac Settings already asks for review. Qualify automatic removal as covering recognized patterns and compare both labels, preview and saved output with harmless fixtures (A/Views/SettingsView.swift:385–398,421–454, K/Support/Redactor.swift:3–28,45–58, SECURITY.md:65–71). The evidence does not demonstrate an escaped private value.

**Version merge and VS-01.** Git count and archive plist independently give 1299, identifier `com.shadowfetch.shadowcode.test`. README.md:9, CHANGELOG.md:3 and docs/USER_GUIDE.md:5 say 1275. Label earlier work historically and check all three against the receipt. Keep VS-01 P2 distinct. macos/scripts/build-llama.sh:35–41 and build-app.sh:96–109 can treat failed inspection with empty output as clean. Require successful status collection before filtering or writing a clean declaration. Exercise failed, clean and changed inputs. This source finding does not invalidate the independently matched freeze.

**Evidence limits.** In `projects/board97/evidence/sc/runs`, the references below are to preserved `stdout.log` lines.

- `opt-scq07-sc-shots`:719,741,751–757,917,925–927,1016 records live-session Undo, transcript, simulated sign-in and routine scenarios, folder choices and diagnostics among 318 executed and two skipped. None resolves the additional failure combinations above. A/ShadowCodeScene.swift:246–254 can select memory for a test profile.
- `sc_6f5e7957_f433_001-legacy`:257–258,511 records two ignored credential-store checks and a passing export fixture with runs and filtered lines. Require evidence for keyring loss and return, including any earlier copy (native/core/src/config.rs:800–846, keyring.rs:675–710). Keep the login Keychain qualification in SECURITY.md:476–478. The in-memory test setting cannot prove production credential behavior. Require dated maintenance evidence for the exact locked inputs behind SECURITY.md:466–474. A test bundle and successful builds cannot establish current maintenance or production signing.
- Under `sc_6f5e7957_f433_001`, `-ui`:18,66–82,93,147,203 records 870 passes including About and Health. QA04-02 P3 is compatible with those counts. Two simulated origin errors leave outbound delivery unproved. Test the matching frame and observe the command before replying. Preserve the target origin (ui/src/components/PreviewPanel.tsx:151–155,215–219).
- `-core`:599–607 records a 60-second timeout for the started coordinator case, excerpt SHA-256 `c54dccdd91089de8ed6cebcc7f67f787b815a7f5d6b85a0f1a2496b3705add38`. No completed core receipt was present at the 16:37 UTC evidence cutoff. Keep QA04-03 P2 as a failed lifecycle check. A timeout alone establishes neither retained data nor a resource leak.

The initial submissions remain unchanged. These recommendations are for reconciliation against the preserved candidate only.

---

## Reviewer 04 · Challenge record

# ShadowCode 3.0.2 (1299) · Phase 3 cross-examination

Rebecca Lawson, QA Director (04) reviewing Nathan Brooks, Reliability (07) · 27 December 2026

## Proposed register disposition

| Record | Disposition | Reason |
| --- | --- | --- |
| R07-01 · P2 medium | Retain once for migration protection. Link QA matrix M17 and D2. | A live conversion can proceed after failure to create a pre-change copy, with only a log entry. Fold the inconsistent help text into the same correction. |
| R07-02 · P3 low | Retain separately under recovery communication. Link M17. | The prompt asserts who made a candidate before establishing its origin. The same assumption occurs in deletion notices. A general copy picker is an optional P4 enhancement. |
| QA04-03 · P2 medium | Attach 07's lifecycle concerns to the existing failed regression. | A path exceeded the test deadline. The reason and customer impact remain unresolved. |
| QA04-01 · P3 low | Merge 07's three room observations here. | These are the same admissions. Keep the separate Debug queue measurement as related evidence. |
| Bridge, reader limits, physical faults, endurance | Retain as verification work. | The evidence supports targeted tests. It does not establish additional product failures. |

No new score or release decision. I compared 07's narrative and JSON, rechecked the clean product revision `6f5e79574318a3016e974d0062c5f4f386e1cabd`, the frozen test archive and rubric, and matched all 98 evidence digests for 07 and 181 for 04. The two reported defects agree across 07's files. The preserved inputs under `reviews/sc1299-v1/07` have SHA-256 values `b90562f08152862dc905238fe47fcec34d3f0a2e45dff22d7e11d8d32d212555` (review.md) and `0769e4117a2a385fb6eb9c32d245bffd2f205cf9840ec2b8104aef97b1261e1d` (report.json).

This examination used static inspection, an existing screenshot and independent calculations on saved outputs. I ran no candidate or tests and opened no live library. Source paths below use `projects/shadowcode-board97`, with Kit and App under `macos/Sources/ShadowCodeKit` and `macos/Sources/ShadowCodeApp`, and their test targets under `macos/Tests`. Run names use `projects/board97/evidence/sc/runs`. A denotes `opt-scq07-sc-shots/stdout.log`, N denotes `scq07-named/stdout.log`, and L denotes the prefix `sc_6f5e7957_f433_001-`.

## R07-01 · What protection can the user rely on?

**Material qualification to 07 lines 95–103.** README.md:116–128 already tells the reader to quit, save the whole folder independently and use that copy to downgrade. It says the app *normally* keeps a copy and offers it only for an unreadable library. This corroborates docs/USER_GUIDE.md:107. README.md:289–294 makes the stronger creation promise, then qualifies availability and recommends independent backups. Correct the inconsistent promise. I would classify wording alone at P3. The P2 rationale is the silent loss of the opportunity to take an automatic copy of the old format once conversion advances. No deleted record, failed customer downgrade or physical disk exhaustion was demonstrated.

**Source.** Kit Persistence/Store.swift:207–239 catches backup errors on upgrade, logs `library_backup_failed` and continues. Support/Log.swift:20–23 routes the error to logging. Persistence/LibraryBackup.swift:83–113,380–382 requires integer free bytes divided by two to exceed the database size. Unknown capacity also fails this guard. Store.swift:182–205,401–411 commits each schema step separately. The cleanup path distinguishes failure before any schema advance and defers rotation until success. A successful step 7 followed by failed step 8 can therefore leave an intermediate version. LibraryBackup.swift:221–267,290–296 stages and upgrades a recovery image for the current app. That path serves a different purpose from restoring the saved folder under an earlier version.

**Execution boundary.** Kit tests LibraryStorageTests.swift:332–338,408–414 simulate 1,000 free bytes through a callback on a constructed v7 library. They expect v8, the room retained and no copy. I found no completed execution receipt for this case in the reviewed selections. N:24–29 includes a failed migration with three prior copies, sibling protection and a direct rollback helper exercise. A:962 tests presentation. RecoveryInterruptionTests.swift:84–119 starts its interruption scenario with a successful backup. None establishes behavior after denied backup followed by a partial multi-step upgrade.

**Correction and test.** Give users the opportunity to retry before the first live schema commit. A later warning cannot recover the previous format. Explain any decision to proceed without protection and retain its outcome. I would avoid a blanket launch block or prompting during private image validation. On disposable v6 data, check reported free bytes at 2B+1 and 2B+2 for database size B, unknown capacity, denied creation and separately real exhaustion. Seed identifiable rooms and older managed and unmarked copies. Allow step 7, interrupt step 8 and reopen twice. Verify schema, records, sidecars, unrelated file hashes and truthful recovery instructions. Repeat after freeing space, verify an old reader can open the saved pre-change copy and test the complete folder downgrade separately.

## R07-02 · Which file is being offered?

**Sustained with narrower wording.** Kit Persistence/LibraryBackup.swift:25–35,38–79,110–112 and LibraryRepair.swift:21–30 require a canonical schema/date name and a single-link regular file. The managed marker and fingerprint govern removal. Absence of a marker proves neither ownership nor foreign origin. App ShadowCodeScene.swift:94–101,140–167 offers the newest candidate and advances after rejection. Views/RootView.swift:64–73,93–106 also asserts authorship in confirmation. Validation of the selected image, sidecars, schema and damaged primary in LibraryBackup.swift:116–126,221–268,316–378 and retention in Store.swift:433–483 address integrity and preservation. They do not establish the originating library.

**Evidence and missing control.** I inspected the saved compact light recovery PNG and matched 07's SHA-256 `8add3b9203efe848591ecfcdb17341d6336a627f7b0c884f0f10bf5cb5b7f03c`. It shows the initial attribution only. App tests SnapshotTests.swift:150–159 use an empty, unmarked sibling. A:934–936 and the plan identify the rendering batch, with no individual frozen image digest found. The stronger regression evidence is StartupFailureTests.swift:72–125 and A:968–970. A synthetic unmarked VACUUM copy explicitly passes an assertion for “copy that ShadowCode made” at line 94. Another case changes the file *after* discovery. These tests cover preservation and fallback. Neither shows clicking the already-empty candidate or restoring a valid second library.

**Additional source scope.** App Views/SidebarView.swift:158,248–252,269 uses the same listing to infer authorship for room deletion. ActivityInboxMemory.swift:460,495 and WorkspaceViews.swift:269,281 share this notice. Include them in the P3 wording review. Keep the retention warning and legacy recovery. Identify a candidate by filename, explain the date source and when contents are checked, and revise the assertion at line 94. Test a managed copy, valid unmarked legacy copy, empty file, changed selection and a newer valid second library with distinct records. Check cancellation, fallback, confirmation and preserved originals by digest. A picker can remain separate. No destructive foreign restore was observed.

## Counterevidence and remaining boundaries

**Shutdown.** 07 correctly withheld completion credit. Supplement 07 lines 46–56 and 84–90 with L core/stdout.log:599–607, preserved verbatim in QA04-03. The nine lines including final LF hash to `c54dccdd91089de8ed6cebcc7f67f787b815a7f5d6b85a0f1a2496b3705add38`. At the 16:33 UTC process sample on 27 December the enclosing run still lacked a result. I cannot establish when 07 saw the log. The .started case exceeded 60 seconds. The 179.612 seconds cover all three cases. Only .initialized and .observed show zero open stores and unchanged descriptor counts. Kit tests CoordinatorLifetimeTests.swift:69–113 exercise 16 instances per path. This proves a failed deadline, with no demonstrated customer hang or leak. Kit Coordinator/Coordinator.swift:242–317 releases its lock after successful writer retirement and returns early on retirement error. Retest isolated and suite paths with per-stage durations, load, weak references and descriptors. Inject retirement failure and verify lock ownership and clean reopen.

**Rooms.** Across 22 identities and 176 artifact hashes I matched executable, harness, tool, raw timings, exit and verifier records. The 40 Cancel/Quit and 40 signal-9 cycles all reopened with 230 paused, one interrupted and zero observer drops. Eight per exit type recorded stream cancellation. Over 50 ms, q had 0/6,900, m 2/7,360 and r 1/4,140. All three were first sends before the kill. The traced m-lwit commit spans 208.027042 of 208.731542 ms. The other two lack equivalent causal evidence. The Debug queue's 98.202292 ms at 273/500 is a different workload. macos/Sources/ShadowCode/RoomProbe.swift:80–126,201–247 and macos/scripts/room-quit.py:68–112,276–281,362–365 establish settlement before interruption and fixture-specific ownership and transcript checks. Physical loss, multi-agent reassignment and pressing Resume Paused after restart remain open.

**Reader.** A:54–57 validates 514 matching tasks in a global set of 515 (AppTests.swift:414–465). Correct 07 line 80 to distinguish a 1,025-row probe from a 1,024-row acceptance limit. Kit Persistence/Store.swift:1084–1112,1347–1356 bounds three payload columns together at 1,048,576 bytes on this path. Reuse DisplaySnapshotTests.swift:348–466 and require terminal results plus exact byte-boundary neighbors, mixed states and concurrent edits. Discovery provides inventory only.

**Bridge and endurance.** Kit Bridge/MCPClient.swift:106–124,184–197,303–348 and ShadowBridge.swift:282–291,470–536,776–824 support investigating buffered responses and slow consumption. No exhaustion was observed. Narrow 07's “one application per event” expectation. Persistence/Store+Bridge.swift:153–188 allows cursor advancement without republication for duplicates and events older than the retained 2,000-event window. Test unique eligible events, replay suppression, late arrivals and recovery from the last committed cursor while measuring backlog, memory and cancellation. Keep this independent of QA04-03. Short stress rounds cannot satisfy the 28,800-second active endurance requirement in board97 tools/gate.py:75–106.

**Portable reconciliation.** The 95 baseline summaries yield 1,522 passes and 20 ignored. Alongside L loopback, L builtui and L savedpage have successful terminal receipts before 07's cutoff. All three are distinct baseline ignores, leaving 17 unexercised in these records. Built-project cleanup supplies no interactive UI evidence. These host results leave QA04-02 and target-platform checks open.

---

## Reviewer 05 · Challenge record

# Phase 3 · UX/UI challenge to Product

Isabella Laurent · 05 reviewing Charlotte Bennett · 09 · ShadowCode 3.0.2 build 1299

The most consequential overlap is **09-C and UX05-01**. Treat them as one P2. Keep 09-A and 09-B separate because the first concerns what reaches a participant and the second concerns the user's decision to send an account test. I retain two narrower disagreements about the proposed branch test and the meaning of recovery. No new vote, new runtime result or correction credit is offered.

## What I checked independently

- Candidate `6f5e79574318a3016e974d0062c5f4f386e1cabd`. Under `projects/board97/reviews/sc1299-v1/09`, the original `review.md` hashes to `4ca153c1d25fad4c6dac0376942c3c84444b2f00d9fcf7d755e30130e66b89a1` and `report.json` to `e868890434fc5b2a152bed18057e1a05bcd5eaf4fb377b734b442bb69e5c31fb`. Recomputed all 82 evidence digests and the seven image hashes. All matched. The JSON raw marks sum to its stated total.
- I checked the seven rendered images listed at 09/review.md lines 122–128, including two already examined during my initial review. The approval cards, two waiting tasks, mention hints, empty Inbox, download guidance and memory warning are visible. The compact Choose and Room PNGs omit the navigation footer. They cannot demonstrate the ability to advance. My UX05-03 traces the capture error. The full-size setup images and source supply better evidence.
- I re-read the source and the original stamped log, parsed all 80 raw ROOM-CYCLE rows, checked the 80 reopen logs and summed the 95 legacy Rust summaries. Those totals agree with 09. I also inspected the archived Info.plist and Git count. No app launches, provider interactions or competing tests. Below, App and Kit refer to macos/Sources/ShadowCodeApp and macos/Sources/ShadowCodeKit in the frozen product checkout. Test files are under macos/Tests/ShadowCodeAppTests.

## Challenges and proposed resolutions

### 09-A · Retain P2 for the invisible gap in a directed handoff

README.md line 333 and docs/USER_GUIDE.md lines 41–45 describe history visibility. This matters to user expectations. It also warns that a mention does not make a conversation private. It gives no guarantee of complete delivery to every active session on every turn. The strongest supported claim is narrower. For an ordinary follow-up to a reused matching session, Kit Coordinator/Coordinator.swift lines 1774–1786 and 2098–2120 omit the intervening peer text from that prompt. A new non-webhook session can receive recent eligible Markdown under a 12,000-character limit at lines 1945–1986. The saved jobs never capture Beta's second input or show a wrong answer. Keep the missing explanation and inconsistent handoff as the issue. Avoid claims that the participant can never access the information.

**Retained dissent.** The suggested test in 09-A says “never on another branch.” Kit Domain/Models.swift lines 370–405 intentionally includes a parent's messages through the fork. A marker placed before the fork should remain eligible on the child. A marker after the fork must stay out of the child, and sibling-only text must stay out of the target branch. Use short distinct markers, an ordinary follow-up, a fresh session and a reused session. Check effective input by source message ID and preserve the webhook restriction. An attributed, user-selected handoff or a clear cue that a quote is needed would address the UX gap. Sending the entire backlog or widening cloud sharing is unnecessary.

### 09-B · Retain P2 for account-test consent

This concern survives the strongest counterexample. The user selects Grok and presses Continue, and is told it uses their own sign-in. They may reasonably expect setup work. Yet Kit Domain/AgentDirectory.swift lines 77 and 149–150 show the tooltip lacks a cost notice and Grok is outside the normal preselected pair. App Model/OnboardingModel.swift lines 142–151, 205–212 and 280–318 can initiate a check for an installed selected agent without an existing connection. Kit Adapters/OtherAdapters.swift lines 3–12, 31–37 and 71–73 explicitly describe account use. Kit Adapters/HermesAdapter.swift lines 215–239 supplies the fixed test in a check workspace. App Views/AddAgentWizard.swift lines 341–361 and Views/AgentsView.swift lines 302–305 and 336–340 give an explicit choice elsewhere. The initial path lacks that decision. Actual billing, project disclosure and an unprompted check on launch are unsupported.

Limit the correction to a clear account-specific choice before the first test and any deliberate retry, including Check Again after sign-in. Preserve existing connections and local progress. An additional confirmation for every tile or every navigation step would add friction. Use a recording fixture with separate cases for an already connected agent, mixed selections, refusal, retry and interruption. The zero-send expectation applies before authorization and dispatch. Back after a completed authorized send cannot undo it.

### 09-C · Merge with UX05-01 as one P2

The original image `setup-shots/setup-connect-downloading.png` directs the person to keep setup open. App Model/OnboardingModel.swift lines 50–54, 152–174, 230–242 and 263–269 permit moving forward, gate the late event on Connect and leave Back without a recheck. App Views/OnboardingView.swift lines 287–295, 336–339, 398–399 and 422–425 explain the stale row, installed model and potentially empty roster. The empty-room warning and a longer route back mitigate the impact. They do not make the guidance accurate. The scripted passes at opt-scq07-sc-shots/stdout.log lines 893–897 stay on Connect.

**Resolution.** Reconcile waiting local agents once while setup is open, display pending or failed state and preserve an explicit option to continue without them. If the remedy requires a manual connection on the last page, update the automatic-connection promise in both the row and README.md lines 165–170. Use one set of regression cases for completion just before, during and after navigation, Back, removal, Skip, duplicate events, roster and unsent draft. No need to replay an unrelated account check. Keep UX05-02, the backwards step number, and UX05-03, the cropped fixture, separate P3 findings. Neither is resolved merely by restoring the connection.

### 09-D · Retain P3 for a search result that the destination hides

Kit Persistence/Store.swift lines 2128–2132 and Coordinator/Coordinator.swift lines 1293–1297 include every review state. App Views/WorkspaceViews.swift lines 118–126 passes only the project for a memory, while a message gets a scroll target. App Model/AppModel.swift lines 186–189 and 381–396 retain the saved filter. The reset at lines 1529–1535 is specific to Remember. App Views/ActivityInboxMemory.swift lines 363–381 and 400–415 confirm the nonempty filtered list can hide the chosen result. The filter picker at lines 422–435 still permits manual recovery. This is a navigation failure with no evidence of a lost record.

InterfaceDetailTests.swift lines 449–475 call showMemory directly. They do not open a palette result with a conflicting filter. Test a pending and an approved record together, duplicate titles across projects, and keyboard and pointer selection. Open the selected ID or temporarily reveal it. Avoid permanently discarding the user's saved filter.

### 09-E · Retain P3 for documentation scope only

I reproduced the offline difference. The test archive's Info.plist and the Git count give 1299, consistent with macos/scripts/build-app.sh lines 77–79. README.md line 9, CHANGELOG.md line 3 and docs/USER_GUIDE.md line 5 name 1275. They can describe a prior checkpoint. The evidence shows ambiguity in matching a tester's build to notes. It does not establish a broken updater, incorrect binary identity or incorrect public release page. The stamped log lines 924–927 record passing Settings and diagnostics tests. Preserve historical entries. Put the exact revision and build in the candidate handoff and label the scope of the older notes. Hard-coding a new Git count on every commit would recreate the drift.

## Scope limits for the chair

The five-job timings match `evidence/sc/runs/opt-scq07-sc-shots/stdout.log` lines 328–334. CrucibleR6AppTests.swift lines 52–71, 75–123 and 143–206 use different start conditions, programmatic sends and constructed conflicts. They establish separate workflow components. The executive summary's account of a continuous two-agent outcome should be qualified accordingly. The test never has a reviewer consume another agent's new reply. Its conflict timer also includes offscreen renders whose assertion checks for an image, without assessing whether the content is usable.

The repeat-use table says recovery of paused work is demonstrated. All 80 reopens verified 230 paused, one interrupted, zero approvals and zero writes. That shows preservation without silent replay. The duplicate retry at CrucibleR6AppTests.swift lines 95–107 fails again. Successful resumption of the paused queue remains unverified. Likewise the three diagnostic send outliers are measured delays. No first-painted-frame or human perception measurement accompanies them. Avoid treating them as three observed freezes.

Finally, the “8 GB limit” wording is imprecise. README.md lines 82–85 distinguish an estimated 8 GB model footprint from the recommended 16 GB Mac and the insufficient 8 GB Mac fixture. The proposed draft-and-review welcome example is a preference to test after 09-A is addressed. Changing the greeting, adding a new wizard or changing the directory order is unnecessary to resolve the findings.

---

## Reviewer 06 · Challenge record

# Phase 3 · Performance cross-examination of Principal Engineering

**Marcus Chen, reviewer 06, challenging Alexander Hayes, reviewer 02**
ShadowCode 3.0.2 build 1299 · 27 December 2026 · Private

## Decision for the register

I support AH-01 and AH-03 at P2 and AH-02 at P3. **AH-01 needs a different control and a broader correction.** The reply placeholder consumes another row before prompt assembly. At a second boundary the editor can save a wrong fork, and the version picker can lose the original even while it remains on disk. These conclusions come from source and independent row arithmetic. I did not run the product.

| Proposed entry | Disposition |
| --- | --- |
| AH-01 · P2 | Keep one branch-correctness entry with three acceptance checks covering the fork saved during editing, fresh-session history and revision navigation. Keep full export memory separate. |
| AH-02 · P3 | Keep one stale-search entry for the debounce interval and late completion. Link keyboard and announcement tests to it. |
| AH-03 · P2 | Keep one portable error-handling entry covering both delay units. No demonstrated process-wide failure. |
| AH-04 · diagnostic follow-up | Merge with the warm and 1,000-row first-send observations in 06. Attach to SC-048 as a separate diagnostic series. Preserve the original workload pass. No additional confirmed product severity from these samples. |
| MC06-01 · P2 | Keep separate. This defect concerns the measurement of main-actor gaps. It cannot explain the measured COMMIT wait. |
| Started-coordinator timeout · provisional P2 regression | Merge duplicate references to this exact failed case. Hold the regression gate. Retention, root cause and any customer-facing severity remain unresolved. |

## AH-01 · Correct the boundary and the proposed fix

Hayes’s 49,999 versus 50,000 arithmetic in 02 lines 61–71 is valid **immediately after saving the edited user message**. It cannot serve as the fresh-agent comparison. For a single addressed agent, the coordinator closes old branch sessions, starts the admitted task and inserts an empty agent reply before requesting history. Correlation and body filters run after the room-wide limit. Removing the empty reply from the filtered result cannot restore an evicted parent.

I projected four chronological sequences in memory, editing user row 2 with a short, distinct prior message at row 1. Assumptions are one fresh non-REST agent, no concurrent writes, no other revisions and append order by creation time then row ID. After k appends the first retained ordinal is max(1, N + k − 49,999). The table shows source predictions, without a Swift or GUI run.

| Original rows N | Saved parent cutoff | First retained after edit | First retained at prompt assembly | Row 1 available to history | Both prompt versions in the loaded rows |
| ---: | --- | ---: | ---: | --- | --- |
| 49,998 | Row 1 | 1 | 1 | Yes | Yes |
| 49,999 | Row 1 | 1 | 2 | No | Yes |
| 50,000 | Row 1 | 2 | 3 | No | No |
| 50,001 | nil | 3 | 4 | No | No |

Three different effects matter.

1. **Read projection.** At 49,999 the extra reply evicts row 1. An unresolved fork becomes −1. Both child rows share the new correlation and the remaining eligible history is empty, with `shortened == false`. Use **49,998** as the positive control for the complete one-agent path. The preamble and current objective still reach the agent. This concerns prior conversation only.
2. **Write semantics.** At 50,001, row 2 is already first in the bounded view before editing. Its position is zero, so the branch stores nil even though row 1 exists. A reader-only fix cannot recover the intended fork reliably from nil alone. Resolve the true predecessor on the active path before committing, checking the snapshot is still current. Preserve genuine edits of the very first message. Avoid guessing historical intent for existing nil forks.
3. **Version navigation.** At 50,000, row 2 falls outside the loaded rows after the reply. The revision group for this single edit has only one member and is discarded. The editor promises arrows back to the original. A direct query by revision root can still find it, so a coordinator-only switch-back test could miss the UI failure. The Mac guide explicitly permits shorter visible history. My P2 judgment rests on silent loss of eligible agent context, wrong fork semantics and the promised return path. I found no evidence of deleted originals.

**Source chain.** Under `macos/Sources/ShadowCodeKit`, see `Coordinator/Coordinator.swift` 985–1007, 1122–1138, 1152–1165, 1176–1189, 1260–1268, 1945–1953, 2012–2023 and **2085–2106**, `Persistence/Store.swift` 968–973, 1011–1038, 1068–1074, 1117–1142, 1150–1154, 1171–1174 and 1472–1482, and `Domain/Models.swift` 370–405. Under `macos/Sources/ShadowCodeApp`, see `Model/AppModel.swift` 669–701 and `Views/RoomView.swift` 500, 541–553 and 660. See also `docs/USER_GUIDE.md` 53–55.

**Required proof.** Keep the display and prompt budgets. Resolve ancestry before limiting eligible rows and obtain version metadata for visible roots even when originals are outside the loaded slice. Avoid decoding an entire room on the writer. At all four counts verify the persisted fork, active IDs, Quick Chat suffix, actual fresh prompt, previous/next controls and return after reopen. Include equal timestamps, nested edits, a nil-fork control and a superseded sibling containing distinct text. Check bounded reads, peak memory and concurrent-send latency. The small-room contract in `ConversationTests.swift` 227–254 and the dedicated 100,001-row export exercise different paths.

## AH-02 and AH-03 · Source findings upheld with limits

**Palette.** In `ShadowCodeApp/Views/WorkspaceViews.swift` 89–128, 138–151 and 174–205, changing between two eligible queries resets the highlight and leaves old results actionable through the 150 ms wait. A completion can assign before checking cancellation. I agree with the Atlas-to-Birch case. I narrow the clearing case. Under two raw characters the room list comes from the sidebar, while agent, memory and message rows still read the result batch. The late completion’s own announcement is guarded. Wrong speech on a real device remains unverified. Use one normalized query and generation for publication and activation, including retained button actions. Test Return and click during debounce, clear while pending, and A→B→A completion order. Preserve immediate command filtering. The single settled query in `InterfaceDetailTests.swift` 566–579 and shots log 541–542 cannot disprove this race. Adopting the ownership check in `Model/MessageFinder.swift` 24–42 is reasonable. A shared search engine is unnecessary to establish correctness.

**Portable retry.** `native/core/src/models.rs` 659–689 parses delays on non-success before classification. `retry.rs` 155–166 accepts finite nonnegative values and converts to a duration before the 120-second policy at 206–218. The parser can fail even if retries would later be disabled. Keep excessive delays distinct from absent advice, preserve milliseconds precedence and the provider diagnostic, and use checked conversion. Missing advice invokes backoff, so simply converting a range error to absence would change behavior. Test both units at zero, fractional values, the policy edge and above it, conversion refusal, mixed headers, disabled retries and a nonretryable status. Existing tests at 280–312 and legacy stdout 408–410 cover ordinary parsing and a separately constructed long wait. No executable reproduction or process-level consequence was established.

## Timing, lifetime and missing evidence

**Matched evidence.** I independently checked 176 subtrial artifact hashes and replayed 80 vectors with 40 quit and 40 forced-exit verifications. Q had zero misses in 6,900 sends, M two in 7,360, R one in 4,140. All 18,320 later sends met 50 ms. The outliers were the first sends in M-lwiu fill 2 (426.372042 ms), M-lwit fill 2 (208.731542 ms) and R-1000 fill 6 (81.151417 ms). The forced exit came later. M-lwit’s `room-bxzi_09h-trace.json` events 1222/1389/1390 support 208.027042 ms elapsed, 1.293834 ms thread CPU and 14 WAL pages. Only this occurrence has that attribution. Randomize order and warm waits while retaining raw timings. Keep the 98.202292 ms debug send at 273/500 and the 8,247.85 ms multi-operation lifecycle window separate (queue line 7, stress line 23). Neither shares the app timer.

**Omitted measurement caveat.** Zero reported cycle errors do not validate every metric. M-lwat fill 2 and M-swat fill 1 report gaps of 215.151209 and 197.791583 ms inside 103 and 93 ms windows respectively (run.log lines 36–38 and 12–17). I rechecked all 80 windows. Only these two violate the bound allowing integer truncation. Freeze the gap at readiness before awaiting teardown, recheck cancellation on wake and reject inconsistent records. See `RoomProbe.swift` 178–188 and 218–228, `macos/scripts/room-quit.py` 124–130 and 06’s original MC06-01. This affects gap interpretation, leaving the raw send verdict intact.

**Lifetime.** I verified the first 607 lines of `001-core/stdout.log` including endings against Hayes’s digest `49a90af7bc9f75b44c8116c2ec276c66551ecc5e5b5a470a822933e2038243a0`. Lines 599–607 prove a 60-second timeout in the started argument. The 179.612 s covers all three arguments. No started-path RETAIN line establishes the release state. The 16 sequential coordinator constructions, bootstrap and shutdown operations share a case budget with the final three-second polling phase. The observed path also bootstraps and shuts down. The polling sleep can throw on cancellation before printing (`CoordinatorLifetimeTests.swift` 69–114, `Support.swift` 69–77). The log cannot isolate a leaking service or a single 60-second shutdown. Record phase timestamps, iterations reached, four weak references and descriptors on timeout as well as success. Recheck isolated and serial runs at the original deadline. The core receipt was absent at 16:32 UTC. No whole-pass credit.

**Other objections.** Keep missing execution distinct from missing test design. `DisplaySnapshotTests.swift` 348–466 already contains pinned-reader, external-update and 1,024/1,025-row checks. The large-body case adds other rows to a 1 MiB body, so separately compare exact aggregate bytes at the boundary and 512/513 rows under concurrent writes. Unknown states can drop through decoding, but no supported producer of such rows was established. Treat that as a migration fixture request. `Store.swift` 977–997 checks cancellation per row, `Coordinator.swift` 633–639 checks before encoding and `RoomExporter.swift` 58–85 materializes output. Measure both formats and cancellation during encoding before prescribing streaming. The two simulated-frame origin errors and the web chunk warning justify targeted checks only. I see no basis here for weakening origin checks, changing storage durability, increasing deadlines or splitting bundles solely on size.

## Evidence record

I matched all 120 references in 02’s JSON, checked 26 selected source, test and guide files against `001-inputs/inputs.json`, and verified the frozen revision, archive and rubric. The four inventories agree on 1,165 identities. The stamped 318 and two separate release executions, 38 focused executions across 34 identities, and 870 UI passes agree with the records. Rust has 1,522 successes and 20 ignored across 95 result summaries. Two summaries have zero tests (legacy stdout 2081 and 2164), explaining 93 distinct suites in the observations. Three distinct ignored identities have separate successful receipts. The other 17 remain unverified here.

Product paths are relative to `projects/shadowcode-board97`. Q, M and R refer to `projects/board97/evidence/sc/room/scq07-{q,m,r}` and named subtrials. Under `evidence/sc/runs`, 001 means `sc_6f5e7957_f433_001-` and the named opt-ins use `opt-scq07-sc-`. The candidate SHA is `6f5e79574318a3016e974d0062c5f4f386e1cabd`. The preserved 02 Markdown and JSON SHA-256 values are `beeda79d30b42befad54a1b803a83be0d613327c238fce9b3f20c42f096057d1` and `9e9cce40e701d5d44ee7717fa154ed64670b1d8fe22d16abae6e57291db2df4e`. This review adds only read-only source tracing, offline evidence checks and integer projections. Proposed tests remain with the coordinator. No score change or tribunal decision.

---

## Reviewer 07 · Challenge record

# Phase 3 challenge of the performance review

Nathan Brooks · 07 Reliability Director · 27 December 2026 · Private

Reviewed Marcus Chen’s initial 06 submission for ShadowCode 3.0.2 build 1299, source `6f5e79574318a3016e974d0062c5f4f386e1cabd`, test ZIP `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec`.

- `06/review.md` SHA-256 `a9ed9d1c3c3fb9b99b7116b56a05ecf1c321b3796c9e6e85498dfc772ffbd7d3`
- `06/report.json` SHA-256 `82dbc2afbad12c292573ea228a02d5767b9d33fc4cced0d4df0a8efeafe462df`

I checked both reports, verified all 152 performance evidence references and cross-checked the 98 reliability references. I used Python in memory to compare saved timing vectors, trace markers, trial identities and process logs. I did no live testing. No new vote or score is assigned.

## Resolution

**Retain MC06-01 as one P2 instrumentation defect.** Both impossible gaps are reproducible. The defects in measurement and acceptance belong together. Preserve the three successful original timing trials as historical evidence for these bytes. Keep SC-048 open for the separate requirements on retries, exactly-once delivery and qualification after changes. The evidence does not demonstrate a corresponding user-visible stall, failed commit, data loss or replay.

### Check of the strongest performance finding

I extracted `enqueue_ms` and `tick_gap_ms` from each of the 80 raw fills in `evidence/sc/room/scq07-{q,m,r}-*/run.log`. Exactly two gaps exceeded the truncated full window plus one millisecond. I verified the trace digests against the subtrial results and subtracted the first send's `main.begin` from `model.settled`.

| Trial and saved trace | Full window, truncated ms | Trace interval ms | Reported gap ms |
| --- | ---: | ---: | ---: |
| m-lwat fill 2 · room-6akopvf2 | 103 | 103.507333 | 215.151209 |
| m-swat fill 1 · room-epgbvy8v | 93 | 93.082083 | 197.791583 |

The decisive bound comes from the whole window. In `macos/Sources/ShadowCode/RoomProbe.swift:175–195,218–228` the common start precedes the first `main.begin`. The trace interval therefore corroborates the timing, but cannot supply the exact upper bound on its own. The app reports a mutable gap after it saves timings and awaits stream shutdown. A late pulse is plausible. The available trace ends before that wait in `RoomProbeTiming.swift:109–116`. It cannot identify the interleaving. Preserve the reviewer's uncertainty about the cause.

I would **withhold the remaining gap samples for comparative claims** until a repeat with immutable timing. Passing the bound only rules out the two gross contradictions. A late update ending outside the measured interval could still yield a shorter gap than the total window. This is a limitation on the metric, with no evidence that the other 78 records are individually wrong. The send arrays are separate.

Capture the final gap as an immutable value at readiness and reject late updates. Enforce the bound once in `macos/scripts/room-quit.py:124–130`. The board replay in `tools/room/room.py:177–185` already calls that parser. Avoid a second implementation of the same condition. Test the two saved failures and legal fractional boundaries, then replay through the board parser. Preserve the old evidence unchanged. Where scheduling comparisons will be used, repeat the matched controls along with the affected warm stream cases. A changed candidate requires fresh qualification under `briefs/MASTER.md:126–128`.

## Claims requiring narrower wording

- **Original timing versus recovery.** Sorting all Q durations independently reproduced maxima of 42.399500, 43.013834 and 42.128833 ms, each over 2,300 sends with zero over 50 ms. All reported Q percentiles matched. I reproduced three, two and two fills with a sliding three-send sum above 90 ms. Those sums cannot prove a continuous UI stall. The original deadline in `briefs/MASTER.md:68–72` applies to individual sends. The 30 Q reopens check held work and interrupted state. `macos/scripts/room-quit.py:68–110,276–283,362–368` checks stored ownership and order, while `RoomProbe.swift:80–126,218–233` separates verification from explicit resumption and kills only after readiness. These runs cannot establish successful retry, exactly-once completed agent action, or interrupted storage publication. I support the narrower wording in 06's prose over any reading of “ordered recoveries” in the JSON as completed replay.
- **Independence.** The 80 cycles used distinct profiles on one machine. The harness fixes quit before kill. Thus “independent” in the second JSON rationale is justified for isolated profiles only. Exit policy, warm wait or tracing cannot individually explain the pre-exit delay. Both reviews found the same three first-send delays. They are one observation set.
- **Median conventions.** Recomputing all 3,680 conversation publication values gave nearest-rank p50 of 36.958625 ms and conventional midpoint median of 36.9624165 ms. The performance review explicitly declares nearest rank, so its number stands under that definition. Label it p50. The LIFE windows use the upper middle element when the count is even in `macos/Tests/ShadowCodeKitTests/SessionPermissionTests.swift:448–455`. Keep those printed values distinct from recomputed percentiles. A body evaluation is weaker evidence than a displayed frame.
- **Evidence binding.** The 06 report directly hashes 8 of the 22 trial `start.json` files. Trial result hashes bind raw artifacts, while `tools/room/series.py:77–84` forwards selected start fields. I checked all 22 start files against plan options, source and compiled IDs, clean state, harness, tool and executable. All agreed. The remaining 14 starts are individually hash-bound in the original `07/report.json` with SHA-256 `0769e4117a2a385fb6eb9c32d245bffd2f205cf9840ec2b8104aef97b1261e1d`. Cross-reference that evidence in reconciliation. No new benchmark is needed to resolve this omission.

## Dissent, missing evidence and proposed merges

1. **Keep one latency investigation with three distinct observations.** Both 06 and 07 recorded warm m-lwiu at 426.372042 ms, warm m-lwit at 208.731542 ms and r-1000 at 81.151417 ms. For m-lwit, `room-bxzi_09h-trace.json` has commit markers at 2,069,967,791 and 2,277,994,833 ns on thread 4867, a 208.027042 ms span with 1.293834 ms thread CPU. The WAL marker reports 14 pages. That trace supports locating one delay within the commit interval. It cannot establish a storage fault or explain the other two. Preserve the separate 98.202292 ms debug observation at send 273 of 500. I dissent from treating these as additional violations of the original workload or independently confirmed P2 product defects. Keep the timing risks ungraded pending controlled repeats. Preserve commit before acknowledgment, existing synchronization and recovery checks.
2. **Keep the LIFE observation separate.** I counted 59 reporting windows and eight with maxima above one second, peaking at 8,247.85 ms in the window ending at room 40. `SessionPermissionTests.swift:385–456` times a whole room cycle. The record does not identify a particular room, phase or UI freeze. Use the existing optional phase trace before changing cleanup, export or persistence. I support leaving unresolved sustained degradation as a qualification concern. The short run does not establish such degradation. A continuous eight-hour run, external heartbeat and complete regression streak remain common evidence gaps, to be tracked once.
3. **Combine the paused-reader tests.** Merge 06's proposed 1,024/1,025 rows and 1 MiB byte transitions into 07's paused-reader and restart matrix. First establish over 512 all-paused tasks, materialize the global snapshot and record the selected path. Vary rows and stored byte totals independently, then add a second writer and a pinned display reader. `Persistence/Store.swift:1085–1112,1344–1367` under `macos/Sources/ShadowCodeKit` can reject the cached path after another connection writes. Injecting that edit in every trial could hide the size boundary altogether. Compare ordered IDs, content, pin and plan values with an independent reader alongside latency. No stale-read defect is established by these timings.
4. **Keep R07-01 P2 and R07-02 P3 separate.** A missing pre-migration copy and a misleading recovery-origin claim have different causes from the pulse defect. Share storage-pressure telemetry and controlled recovery exercises. Neither a successful timing run nor a smaller package proves safe rollback. The single-host process measurements also cannot support a full process-tree, energy, portable installer or real-model claim. I found no reason to change the embedded server, web chunking or release configuration from this evidence.

No correction or later test has been credited. Preserve the original submissions and all adverse records.

---

## Reviewer 08 · Challenge record

# ShadowCode 3.0.2 (1299) · Phase 3 cross-examination

**08 · Amelia Foster, Accessibility Director · Challenge to 05, Isabella Laurent · Private · 27 December 2026**

I support holding first-run acceptance for UX05-01. A user who keeps setup open as instructed can still reach the first room without the app attempting to connect their selected agent. The evidence narrows the failure to a particular event order. I disagree with treating readable mention names as sufficient evidence of a perceptible selection.

## Proposed register decisions

| Entry | Disposition | Evidence boundary |
| --- | --- | --- |
| UX05-01 · P2 | Merge the missed attempt, omitted participant and stale Back guidance as one onboarding defect. Include the misleading announcement in its verification. | Source trace and rendered promise. Live sequence pending. |
| UX05-02 · P3 | Keep separate. Share the installation fixture with UX05-01. | The ordinal can regress even when the connection succeeds. |
| UX05-03 · P3 | Merge compact setup capture and coverage requests here. Link the accessibility resize checks. | Confirmed test harness defect. Actual sheet clipping remains unverified. |
| SC1299-08-B · P2 and SC1299-08-C · P3 | Retain the original selection and secondary text findings. Cross-reference 05’s responsive layout observations. | No duplicate issues for the same pixels. Progress wording and progress contrast need different corrections. |

## UX05-01 · What fails and what still works

Reproduction by source inspection only. On a capable Mac with no model, select a detected local agent such as Hermes that has no existing connection. Start the recommended download, continue during it, let all checks finish with Hermes in `.needsModel`, then advance to Your First Room. Deliver the first successful model event there, after the earlier connection run has ended. Leave setup open.

- `README.md` 165–170 and the rendered `setup-shots/setup-connect-downloading-dark.png` promise connection while setup stays open. `OnboardingModel.swift` 263–277 also sends that guidance to the announcer when the waiting check finishes during a transfer. Actual speech is unverified.
- `OnboardingModel.swift` 38–54, 142–184 and 280–314 allow this path. `ShadowCodeKit/Coordinator/Coordinator.swift` 3028–3042 and 3098–3119 registers the model and emits the event. `AppModel.swift` 1009–1013 refreshes the list and calls the active setup model. The final sweep in `OnboardingModel.swift` 216–242 can catch an earlier arrival during another check. A later event on Connect also works. On Room, the step guard rejects it. Back merely sets the step to Connect.
- With the recommended model installed, no other transfer and no shortage, the card can say Installed and Ready while the row asks for a download and offers no Check Again (`OnboardingView.swift` 287–317, 336–339, 383–399). Going back to Choose and re-entering Connect starts new checks. Agents remains available.
- The room explicitly identifies its participants or says it starts empty (`OnboardingView.swift` 422–425). Creation accepts the connected subset and saves the starter draft (`OnboardingModel.swift` 377–397, `Coordinator.swift` 448–463). This bounds the impact to a missed attempt, misleading recovery and extra work. I found no evidence of lost draft content or an unintended send.

**Challenge to the correction.** Widening the step guard alone leaves room creation free to race a new check. With no workspace, confirming the folder picker immediately schedules creation. With a workspace, Open First Room checks only `working` (`OnboardingView.swift` 77–84, 451–460). Reconcile selected waiting agents once on arrival or re-entry. Show pending, failed or confirmed status before committing the roster on either path. Preserve an explicit way to proceed without the agent. Require a real reply before claiming success. Preserve the edited prompt and focus, and never silently add a participant after creation. This race is a test requirement for the proposal.

**Missing regression.** The saved passes at S 733, 735, 749 and 893–897 cover cancellation, a scripted room, arrivals during and after checks on Connect, and a simulated download failure. None combines completion on Room with Back and creation. Use the active `app.onboarding` and wait for the previous run to settle. `SetupScreensTests.swift` 19–39, 182–255 imports a 13-byte stand-in. Import alone cannot finish a separately seeded `.downloading` entry. Drive that entry to installed too, as in `AppModel.swift` 1567–1587, or the waiting text can mask the contradiction. Check both orders of transfer completion and event delivery, duplicate events, Back, failure, retry, model removal, deselection, Skip and retirement. Assert attempt count, one result announcement per completed check, current guidance, persisted membership, unchanged draft and zero sends. Verify actual speech and focus separately.

## UX05-02 · The displayed route changes

`OnboardingView.swift` 40–51 and `OnboardingModel.swift` 25–26, 131–136, 157–168 imply that installation changes Connect from 3 of 4 to 2 of 3 and Room from 4 of 4 to 3 of 3. Back from Connect then skips Model. Model itself remains visible while current. The images establish the starting states. No moving transition or actual loss of progress was observed. Keep the chosen route consistent for both the header and Back until a deliberate choice changes it. Test arrival on each of those three pages, changed selection, a fresh start with a model already present and keyboard and reader position through each change.

## UX05-03 · Independent comparison

I viewed all ten compact setup PNGs. Their footers are absent, as are the headers on the four numbered steps in each appearance. Welcome intentionally has no header. Reviewer 05’s manifest includes five full-size setup counterparts, one per step. I compared all ten matched pairs in `shots/setup-{step}-{size}-{appearance}.png`. Every 820 × 560 RGBA buffer matched the 1180 × 760 image at columns 180–999 and rows 100–659 exactly, with zero differing bytes per pair.

`SnapshotTests.swift` 20–43, 127–135, 264–284 directly frames a separate setup instance. The default height of 780 requests 680 points, cutting 60 from each end at 560 (`AppModel.swift` 228–232, `OnboardingView.swift` 10–32). `RootView.swift` 207–211 supplies geometry and presents the app-owned instance. A reported height of 560 would request 512. Updating fixture geometry alone still bypasses that presentation and event routing (`AppModel.swift` 265–275, 1009–1013).

Use the attached sheet at 760 × 560 and 820 × 560, both appearances, enlarged text and increased contrast. Verify bounds, keyboard reachability and activation of Skip Setup, Back where present and the available primary action. Check focus during continuous resizing. These crops give no basis for changing production sheet dimensions.

## Remaining dissent and limits

- **Selection and recovery.** The compact mention names measure 6.47 and 9.70 to one, yet the sole visible selection tint measures 1.22 and 1.23 to one in light and dark. `Composer.swift` 299–335, 363–397 and S 556, 658 support insertion and captured names. Add a distinct shape at 3 to one or better and verify the selected recipient in grayscale and with VoiceOver. The wrapped compact recovery path reaches 6.61 in dark and 3.41 in light. Keep the light path in SC1299-08-C. See the original 08 pixel table for boxes and controls.
- **Queue visibility.** Narrow 05’s “visible pending approval” claim. `scq07-queue-shipped/stdout.log` 7–18 records a pass for `QueueAndInboxTests.swift` 238–253, which checks ordering and membership of 498 rows. Separate hosted checks cover targeting and names. Test actual visibility after scrolling and enlargement in the bounded lazy list (`RoomView.swift` 730–762).
- **Feedback.** The three timing misses stand. `ShadowCode/RoomProbe.swift` 10–22, 190–199 times direct coordinator sends, bypassing the composer submission and 200 ms indicator (`AppModel.swift` 1204–1243). Keep visible and spoken acknowledgment pending. The portable 870-test DOM result likewise leaves native Windows and Linux behavior open.
- **Preferences only, P4 if pursued.** An inline failure reason may help scanning. The fixture stages a failure after conflict resolution (`SnapshotTests.swift` 249–262). Agent and state have an accessibility label, and expanding the task exposes reason and Retry (`RoomView.swift` 558–580, `InspectorView.swift` 538–565). Preserve Undo and avoid duplicate speech. Skipping the empty Connect step would change an explicitly tested route (`OnboardingTests.swift` 67–83, S 745). Neither suggestion warrants a separate release blocker.

## Evidence record

I checked 05’s Markdown and JSON against revision `6f5e79574318a3016e974d0062c5f4f386e1cabd`, the frozen archive and rubric. All 32 evidence references, 52 listed PNG hashes and dimensions, and 22 completed room result and log pairs matched. The room executable matches the archive. PNG hashes establish present file identity only. S denotes `evidence/sc/runs/opt-scq07-sc-shots/stdout.log`. Swift references are under `projects/shadowcode-board97/macos/Sources` in ShadowCodeApp’s Model or Views unless qualified. Tests are in `macos/Tests/ShadowCodeAppTests`.

Only saved evidence and source were examined. No product launch, new test run, benchmark, account access or product change. Both initial submissions remain unchanged. No rescore or tribunal decision.

---

## Reviewer 09 · Challenge record

# ShadowCode 1299 · Phase 3 cross-examination of reviewer 05

Charlotte Bennett · Product Officer 09 · 27 December 2026 · Private

I support the substance of all three numbered findings with one register merge and one restriction to evidence quality. My main dissent concerns the proposed extra failure message. The saved failure scene omits a step that normally supplies that message. No new score, release decision or correction credit is proposed.

## Register proposals

| Reference | Proposed treatment | Reason |
| --- | --- | --- |
| UX05-01 and 09-C | Merge once at P2 medium, onboarding and recovery. Keep open. | One missed model arrival leaves a chosen local agent behind. Back exposes the same stale state. The user can recover, but may reach an empty first room after a successful download. |
| UX05-02 | Retain separately at P3 low, navigation. | Progress can regress even when the connection succeeds. Repairing the missed arrival alone leaves the numbering unstable. |
| UX05-03 | Retain at P3 low in capture and test coverage only. | All ten compact setup images are exact center crops. Whether the attached sheet fits in the packaged app remains open. |
| Task density, previous success prominence, skipping an empty Connect page | Retain as preferences, P4 at most. | The evidence does not measure scanning time or the cost of the extra stop. The failed-turn fixture limits the prominence comparison. |

These proposals refer to Isabella Laurent’s preserved 05/review.md (SHA-256 `590ac0ed9b7f6314329823fc662e280b578e55abe87c8b80f1677794ed1df6c1`) and 05/report.json (`16734d396be7769a421354665b23f363e6ff051b50cc1abeb1198304c16a15f9`). The sources are in projects/shadowcode-board97 at `6f5e79574318a3016e974d0062c5f4f386e1cabd`. App and Kit below refer to macos/Sources/ShadowCodeApp and ShadowCodeKit respectively. Test names refer to macos/Tests/ShadowCodeAppTests unless qualified. Receipts are relative to projects/board97. The shots log is evidence/sc/runs/opt-scq07-sc-shots/stdout.log.

## UX05-01 · The precise ordering matters

**Source finding.** README.md 165–170 and setup-shots/setup-connect-downloading-dark.png invite the user to keep setup open. Choose one installed local agent such as Hermes on a Mac with sufficient memory and no installed model. Start the download and continue to Connect. Let the initial check and its final sweep finish with the agent in `.needsModel`. Continue to Your First Room. Allow registration, model refresh and event processing to finish there before pressing Back.

Kit/Coordinator/Coordinator.swift 3101–3119 and App/Model/AppModel.swift 1009–1013 carry the successful installation to the onboarding observer. App/Model/OnboardingModel.swift 50–54, 142–182, 205–242 and 306–311 allow the transition, restrict idle reconciliation to Connect and change only the step on Back. The timing qualification is important. A run still in progress calls `connectWaitingForModel()` after its initial checks and can catch an earlier arrival. A delayed refresh delivered after Back could also succeed. The failure applies when the run has finished and the event is consumed on the final page.

The result can be an Installed card alongside a request to download a model, with no ordinary retry on that waiting row. Only connected IDs populate the room. See OnboardingModel.swift 263–269, 377–397 and App/Views/OnboardingView.swift 70–83, 287–295, 336–339, 398–399, 422–425. The empty-room warning and recovery through Agents or Choose limit the consequence. Copy alone would leave Back inconsistent.

**Correction and decisive test.** Reconcile only still-selected local agents waiting for a model on arrival and re-entry. Deduplicate attempts across the final sweep, repeated events and Back. Avoid a blanket `connectAll()`, which revisits every unconnected selection, including failed or account-backed entries. Preserve the edited draft, show pending or failed outcomes and allow explicit continuation without agents. Respect Skip, deselection, retirement and an already confirmed roster. Do not send a message or reopen account checks. Keep the separate first-run cost disclosure issue 09-B independent.

Extend SetupScreensTests.swift 191–255 through the actual AppModel onboarding observer. Assert one attempt and the intended roster for arrivals before the final sweep, after it on Connect and after it on Room. Also exercise Back, duplicate events, failed connection, mixed local and scripted account selections, Skip and closing. The saved passes at shots log 733 and 893–897 concern adjacent cases. They do not execute this ordering. I traced it without launching the app.

## UX05-02 · Same download, distinct observable result

**Source finding.** App/Views/OnboardingView.swift 40–51 derives the count and ordinal from the currently visible steps. App/Model/OnboardingModel.swift 23–33, 131–136, 157–167 and AppModel.swift 75–76, 1009–1013 explain why a newly populated installed list removes Model once the user is past it. Connect can move from 3 of 4 to 2 of 3 while the user stays there. Arrival on Room can change 4 of 4 to 3 of 3. Arrival on Model itself keeps that step visible, so Continue can take the user from 2 of 4 to 2 of 3.

The still images show starting ordinals only. SnapshotTests.swift 264–284 advances a separately constructed onboarding instance directly. OnboardingTests.swift 18, 26 uses a scripted adapter whose local-model requirement defaults off. The shipping OpenCode adapter declares the local requirement in Kit/Adapters/OpenCodeAdapter.swift 19. The connected screenshot therefore cannot establish a live bypass or the timing of a visible jump.

**Correction and test.** Stabilize progress for the chosen route or use descriptive stage labels. Retain the short path when a model is already installed and avoid forcing a redundant download page on Back. Check displayed and accessible progress before and after arrival on all three pages, plus Back, deliberate reselection and a fresh preinstalled entry. No observed abandonment or measured delay supports escalating P3.

## UX05-03 · Independent pixel comparison

**Executed on saved images.** In scratch/b97/board97/sc/work/opt-scq07-sc-shots/shots I compared decoded RGBA rows for setup-{welcome,choose,model,connect,room}-{compact,default}-{light,dark}.png. Each 820 × 560 frame matched the rectangle starting at (180, 100) in its 1180 × 760 counterpart. Across ten pairs and 4,592,000 pixels there were zero differing bytes. The missing footer and missing numbered headers are consistent with cropping.

SnapshotTests.swift 20–43, 54–69, 127–135, 264–284 centers the direct view. App/Model/AppModel.swift 228–232 defaults to a 780-point window height. App/Views/OnboardingView.swift 10–32, 56–83 requests a 680-point sheet there, losing 60 points at each end of a 560-point frame. App/Views/RootView.swift 6, 15, 207–211, 251 measures the real host and attaches a sheet. A measured height of 560 yields a request for 512. That arithmetic leaves actual window insets, presentation and control reachability unverified.

**Correction and test.** Capture the attached sheet or supply measured height on every frame. Assert full bounds and operability for Skip, Back where available and each primary action, plus the appropriate heading. Cover 760 × 560, 820 × 560 and default geometry in both appearances, including long text. Confirm with packaged keyboard and pointer interaction before considering a product size change.

## Dissent and limits on the supporting observations

**Failure feedback.** I see the prominent earlier success and Undo in failure-default-light and failure-compact-dark and the actionable reason in inbox-failure-compact-light. I disagree with turning the missing inline reason into a product correction on that evidence. SnapshotTests.swift 193–199, 251–262 transitions a task directly to failed. It bypasses Kit/Coordinator/Coordinator.swift 1616–1635, which normally attempts to append a system error with the reason. App/Views/RoomView.swift 434–451, 695–715 already supplies a warning, selectable text and task-dependent retry or version routing. ShadowCodeKitTests/CoordinatorEndingTests.swift 268–281 checks stored errors for several endings. Insertion is best effort, so universal coverage is also unproven. Capture a coordinator-driven scripted failure after an earlier success on the active branch. Check for one readable reason, correctly targeted Retry, retained Undo and Inbox continuity. Exercise an interrupted turn and failed error insertion separately before proposing a fallback.

**Covered approval and draft.** The fourth adverse case combines evidence from different setups. CompactWindowTests.swift 23–44 checks draft focus, 136–172 checks reveal and protection against an immediate second key or auto-repeat, and 214–239 checks controls after closing the inspector. See shots log 246–271. A fresh later decision is materially different from a repeated key. Keep the combined journey open. Start with a selected range in an unfinished draft, cover the approval, resize across the 1040-point inspector threshold, reveal, confirm no unintended decision, then act deliberately and check focus, text and selection.

**Restore and search.** SnapshotTests.swift 150–159 uses a display fixture. StartupFailureTests.swift 89–125 goes further by restoring fixture data, retaining the unreadable original, reopening the store and checking fallback from a corrupt newest copy. See shots log 967–970 and evidence/sc/runs/scq07-named/stdout.log 61–64. BoardWorkflowTests.swift 9–37 covers a different draft and room undo path. Preserve this automated evidence while leaving packaged upgrade, restore and reopen pending. Likewise, InterfaceDetailTests.swift 449–475 and shots log 532–534 support routing. They do not clear 09-D, where an existing filter can hide a search destination in App/Views/ActivityInboxMemory.swift 363–381. Keep 09-D separate.

**Send acknowledgment.** My replay agrees with 05 on 22 room subtrials. Qualification had zero sends over 50 ms in 6,900. Matrix had two in 7,360 and register one in 4,140. The respective outliers were 426.372042, 208.731542 and 81.151417 ms at evidence/sc/room/scq07-m-lwiu/run.log 33, scq07-m-lwit/run.log 35 and scq07-r-1000/run.log 115. Each was a first send. macos/Sources/ShadowCode/RoomProbe.swift 9–23, 189–218 times coordinator enqueue. App/Views/Composer.swift 236–247, 444–459 and App/Model/AppModel.swift 1210–1239 use a separate submit path with a delayed indicator. ParticipantTests.swift 54–85 and shots log 763 support the delayed state and duplicate rejection. No first painted frame was measured. Retain the uncertainty and measure actual submit to visible disabled, saving and terminal states around the 200 ms threshold, including repeat input and reduced motion. No additional UX defect follows from the probe alone.

**Scope.** Skipping the empty Connect page merits comparison only if explicit continuation without agents and a direct Back route survive. I would first test whether users understand how to add an agent later. Portable navigation and responsive rules in ui/src/App.tsx 618–627, 658–680, 803–811 and ui/src/workspace.css 981–1018, 1084–1093 agree with the limited claims. The sc_6f5e7957_f433_001-ui log 95, 130, 197, 202–207 records component checks and 870 passing tests across 154 files under a simulated DOM, with a PreviewPanel warning. Bundle inspection and worktree cleanup add no native layout evidence. Keep native Linux and Windows interaction, active Mac navigation, real transfers, assistive use and motion pending.

## Evidence boundary

I verified the candidate, frozen archive and rubric identities from the brief, the 32 distinct board evidence references in 05’s JSON and the 52 PNG hashes and dimensions in the Markdown manifest. I checked the two capture collections of 139 and 20 files against the run interval and inspected selected setup, failure, work and inspector images visually. File times and current hashes corroborate the collection without establishing per-image capture-time digests. The shots log 931–936, 1015–1017 records the main generator and 318 passes with two skips. The separate optimized log opt-scq07-sc-bench/stdout.log 73, 101 records the focused runs. These are saved results. I performed file, source, log and pixel checks only. I ran no application, suite, build, benchmark, account or production workflow and changed neither original submission.

---

## Reviewer 10 · Challenge record

# ShadowCode 3.0.2 (1299) · Phase 3 cross-examination

**Sophia Mitchell · Customer Experience and Support (10) challenging Charlotte Bennett · Product (09) · 27 December 2026 · Private**

## Proposed register decisions

Merge **09-B with CX01** and preserve both source IDs. Keep the other four findings separate. I agree with the proposed severities. I dispute the absolute branch exclusion in A. I add two qualifications to the agreed findings. A general setup retry in C can retest another account, and E establishes only a documentation mismatch. These are proposed dispositions only. Both initial submissions stand unchanged.

| Origin | Severity | Register scope and reason |
| --- | --- | --- |
| 09-A | P2 | Missing intervening peer context on a reused session can undermine a central review task. A manual transfer exists. |
| 09-B / CX01 | P2 | One missing account-use decision across setup entry points and retries. A fixed test can use a subscription. |
| 09-C | P2 | Setup can break its explicit download promise and leave a selected agent out of the first room. Recovery is possible. |
| 09-D | P3 | The requested memory may remain hidden. Changing the visible filter recovers access. |
| 09-E | P3 | Review documentation can misidentify the artifact in a support report. The archived build number agrees with source history. |

## What I checked independently

I rechecked clean product commit `6f5e79574318a3016e974d0062c5f4f386e1cabd`, the frozen rubric and test ZIP against the brief. I matched all 82 file references in 09’s JSON, the six freeze references, 13 completed runner receipts and the seven image digests in the narrative. Image times fit the run. These are fixture images without individual capture attestations. This pass checked their integrity and did not independently grade their appearance.

I read the archived plist, executable and Help in memory. The test identifier is `com.shadowfetch.shadowcode.test`. The executable SHA-256 is `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484`. The bundled Help matches source. A–D below are source traces. E includes an executed offline comparison. I ran no application, provider operation, build, benchmark or new runtime case.

Product paths below are relative to `projects/shadowcode-board97`. App and Kit denote `macos/Sources/ShadowCodeApp` and `macos/Sources/ShadowCodeKit`. Tests are under `macos/Tests`. S denotes `projects/board97/evidence/sc/runs/opt-scq07-sc-shots/stdout.log`.

## A · Define what reaches the reviewer

**Sustained with a narrower expectation.** In Kit `Coordinator/Coordinator.swift` lines 1122–38, 1157–65, 1380–83, 1443–45, 1774–86 and 2098–2120, an ordinary directed task without retry dependencies can reuse Beta’s live session on the same branch and settings. Only a new non-REST session receives room history. Kit `Adapters/ACPSession.swift` lines 399–418 forwards the prompt. Put a short unique decision solely in Alpha’s completed Markdown reply between two Beta turns. If the user omits it from the follow-up, that text is missing from Beta’s reused prompt. A fresh eligible session can receive it. The ten-minute idle path at lines 1918–26 and 2213–19 matters when reproducing this.

README line 333 and the guide lines 41–45 warn that others can see history. They establish possible visibility without promising continuous synchronization. No wrong answer or knowledge state was observed. App `Views/RoomView.swift` line 519 provides Copy. I favor an explicit transfer showing the recipient and quoted text, or clear guidance when copying is needed. Automatic replay to more providers goes beyond this evidence. Preserve the webhook restriction.

**Dissent on “never on another branch.”** Kit `Domain/Models.swift` lines 387–405 and `ShadowCodeKitTests/ConversationTests.swift` lines 227–47 deliberately inherit shared ancestry. Coordinator lines 1948–86 also constrain history by submission time, correlation, content type and a 12,000-character allowance. Capture fake adapter inputs on reuse and forced restart. Put distinct markers before the fork and on each child. Permit eligible ancestors, exclude sibling-only text and later parent replies. Require one copy for a single explicitly transferred marker in the controlled case. Exercise truncation, a peer completing after submission, retries, idle expiry and the message-only transport separately. The distinct jobs and constructed approvals in `ShadowCodeAppTests/CrucibleR6AppTests.swift` lines 140–215 never require Beta to review Alpha’s answer.

## B · Count one account-use defect

**Merge with CX01.** Choose an installed, ready, signed-in Grok without an existing connection. This requires a selection. App `ShadowCodeScene.swift` line 308 and `Model/AppModel.swift` lines 260–69 also make setup reachable again. `Model/OnboardingModel.swift` lines 142–51, 205–12, 245–47 and 280–318 take Continue or retry to the check. Existing connections short-circuit. Kit `Coordinator/Coordinator.swift` lines 775–96, `Adapters/OtherAdapters.swift` lines 3–12, 31–37 and 71–73 and `Adapters/HermesAdapter.swift` lines 215–39 establish the fixed check prompt. The adapter comment assumes a cost decision that setup lacks. App `Views/AddAgentWizard.swift` lines 341–60 and `Views/AgentsView.swift` lines 302–05 and 327–49 supply precedents. No charge or project transfer was observed. Grok Bot routine permissions and profile repair remain separate CX02 and CX09.

Require one informed decision per attempted metered check. With a fake ready adapter, count zero prompts for selection, denial, Back or Skip **before dispatch** and one per accepted check. Exercise repeated clicks, retry, reopening setup and a mixed local selection. Cancellation after dispatch cannot retract an already sent prompt. S lines 747–53 cover a sign-in barrier. They do not settle the ready-account case.

## C · Reconcile the waiting local agent only

**Sustained.** My initial credit for Connect recovery and the unsent starter does not cover this transition. The low-memory hypothetical is separate. Give the machine sufficient memory and let the initial run finish its final waiting-agent pass before installation. App `Model/OnboardingModel.swift` lines 38–55, 157–83 and 217–42 allow advancing with `.needsModel`. AppModel lines 1009–13 forward the installation event, but the handler requires Connect. Back from Room changes only the step. With no remaining download, lines 263–69 can direct the user to download again alongside Installed. App `Views/OnboardingView.swift` lines 287–94, 334–39, 398–400 and 422–25 give no ordinary retry there and do warn about an empty room. OnboardingModel lines 375–400 use connected IDs. There is no evidence of a lost model or automatically sent starter.

README lines 165–70 make keeping setup open a reasonable expectation. `ShadowCodeAppTests/SetupScreensTests.swift` lines 182–255 and S lines 892–97 leave the Room timing open. Going back twice and continuing can recover, but `connectAll()` skips only connected entries. A failed subscription choice could be tried again, linking C to B without merging their causes.

Reconcile selected waiting local entries on return and offer a clear choice on Room to connect, wait or continue empty. Inject installation before, during and after navigation, including duplicate events. Check one eligible local attempt, expected membership, an unsent draft, no new attempt after Skip or deselection and no incidental subscription retry. Never silently change an already created room.

## D · Reveal the selected record

**Sustained as navigation friction.** Kit `Persistence/Store.swift` lines 2128–31 and Coordinator lines 1283–97 allow a unique multi-character query across memory states. App `Views/WorkspaceViews.swift` lines 118–19 identify the result by memory ID but pass only its project to the action. AppModel lines 186–89, 361 and 381–96 preserve the filter. With one approved record visible and the selected pending one hidden, `Views/ActivityInboxMemory.swift` lines 363–82, 400–14 and 434–42 leave the picker available even though empty-state Show All is absent.

`ShadowCodeAppTests/InterfaceDetailTests.swift` lines 449–506 and S lines 532–34 exercise project routing and remembering a reply separately. Remember resets a filter through another path. Pass both IDs and temporarily reveal the specific record or its details. Test keyboard and pointer activation, duplicate titles across projects, an unrelated visible item and a deleted target. Preserve the saved filter and approval state.

## E · Distinguish a historical label from a packaging error

**Sustained for review identification only.** The archived plist and Git count agree on 1299. `macos/scripts/build-app.sh` lines 77–79 derive the build from history. README line 9, CHANGELOG line 3 and `docs/USER_GUIDE.md` line 5 last changed at `f6056e1e`, whose count was 1275. Those labels have historical support. The README distinguishes the public release. None of these three files was in the test ZIP. CX06 concerns separate removal guidance in bundled Help.

I qualify my own initial reference to build-labelled diagnostics. S lines 925–27 and `ShadowCodeAppTests/SetupScreensTests.swift` lines 559–81 use injected 3.0.1 build 885 and a short-version-only case. `HelpDocumentsTests.swift` lines 132–39 compare marketing versions. Neither verifies a live 1299 display. Preserve historical notes and generate an archive-side mapping of commit, identifier, version, build and ZIP digest. In a later authorized package check compare it with Settings, exported diagnostics and the applicable notes. No hosted mismatch is established.

## Limits on broader conclusions

I recomputed 22 trials from raw ROOM-CYCLE lines and matched the saved fills and 80 reopen logs. All 18,400 sends were accepted, returned, queued, visible and ordered without duplicates. Each of 40 quit and 40 kill reopens showed 230 paused, one interrupted, zero approvals and zero probe writes. Subsequent successful resume remains untested by those observations.

The 6,900 qualification sends had zero misses above 50 ms. The two diagnostic groups had two in 7,360 and one in 4,140. The first sends at 426.372042, 208.731542 and 81.151417 ms match `evidence/sc/room/scq07-{m-lwiu,m-lwit,r-1000}/run.log` lines 33, 35 and 115 respectively. The 98.202292 ms sample in `evidence/sc/runs/opt-scq07-sc-queue/stdout.log` line 7 belongs to a separate size-500 fixture. Keep these once as shared measurements. A later kill establishes no cause. Perceived delay and lost retention remain unknown.

S lines 328–34 match the five recorded job timings. The fresh and returning starts differ. Portable UI and legacy logs support component and Rust results within their own environments. They cannot substitute for installed-client journeys. Preserve the original evidence cutoffs. A proposed new greeting, comparative speed benefit, recipient comprehension and day-later return all require user observation. None warrants a separate defect or a claim of observed disclosure here.

## Preserved inputs

| File under reviews/sc1299-v1 | SHA-256 |
| --- | --- |
| 09/review.md | `4ca153c1d25fad4c6dac0376942c3c84444b2f00d9fcf7d755e30130e66b89a1` |
| 09/report.json | `e868890434fc5b2a152bed18057e1a05bcd5eaf4fb377b734b442bb69e5c31fb` |
| 10/review.md | `1ec6ea539efa52f5b0eb56501465975be5acc3d22e4a0d15009f6f684a71176b` |
| 10/report.json | `a08529761df8c5d7836bc08a39f363864cad06515e90269bc7571f883d96a2de` |

---

## Reviewer 11 · Challenge record

# Phase 3 · ShadowCode 3.0.2 build 1299 · Chief’s cross-examination

Catherine Blackwood · 27 December 2026 · Private working record

**The veto remains in force. Production stays paused.** This document challenges the eleven initial assessments. It makes no scoring changes, certification decision or final tribunal ruling. Proposed severity and ownership resolutions below are for retest.

## What survived independent verification

I re-read each numbered review and its JSON judgment after the blind round. All eleven identify source `6f5e79574318a3016e974d0062c5f4f386e1cabd`, archive `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec` and rubric `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64`. I recalculated the five-mark sums and all 1,113 evidence references, including each review's own Markdown. They match. Those references resolve to 256 distinct files. Repeated interpretation of the same log adds no test executions.

I used read-only Python calculations, inspection of the source and saved artifacts, and no new product, test or benchmark launches. Paths below refer to the product checkout, or to `projects/board97/evidence/sc` for runs and room data. The abbreviations A, K and T refer to `macos/Sources/ShadowCodeApp`, `macos/Sources/ShadowCodeKit` and `macos/Tests`.

### Findings that change the shared evidence picture

- **The open core run already contains adverse evidence.** I rehashed `runs/sc_6f5e7957_f433_001-core/stdout.log` lines 599–607 including the final line break. The 857 bytes match QA’s `c54dccdd91089de8ed6cebcc7f67f787b815a7f5d6b85a0f1a2496b3705add38`. Lines 1–607 match Engineering’s `49a90af7bc9f75b44c8116c2ec276c66551ecc5e5b5a470a822933e2038243a0`. The .started case exceeded 60 seconds. The 179.612 seconds covers the parameterized method. No terminal run receipt was present when I examined it. No positive credit accrues from this run. Preserve this failure independently of any later result.
- **Two diagnostic gaps are impossible within their stated windows.** I recomputed the interval from first main.begin to model.settled in `room/scq07-m-lwat/room-6akopvf2-trace.json` and `room/scq07-m-swat/room-epgbvy8v-trace.json`. These span 103.507333 and 93.082083 ms. The corresponding gaps of 215.151209 and 197.791583 ms exceed even the reported full windows of 103 and 93 ms plus truncation tolerance. Across all 80 fills exactly two violate that necessary bound. Of QA’s 14 diagnostic fills with a gap above 50 ms and no late send, 12 survive this check. The largest remaining reported gap across all fills is 63.153833 ms. This bound alone cannot validate any sample or tell us what the user saw.
- **Separate timing populations.** All 6,900 admissions in the three original qualification trials met the 50 ms rule. The three diagnostic misses at 426.372042, 208.731542 and 81.151417 ms were all first sends in second-position fills. Kill occurs after measurement. Neither a causal link to termination nor a failed original workload follows. Preserve the debug 500-send miss separately. `briefs/MASTER.md` 68–72 requires more than timing, including visible delivery and retries. An in-memory model, 80 post-settlement reopens and a short stress test do not complete that obligation.

## Challenges to the ten domain reviewers

### 01 · Victoria Sterling · Architecture and ownership

**Challenge.** The helper's status filter and app's receipt expression can discard command failure (`macos/scripts/build-llama.sh` 35–41 and `build-app.sh` 96–109). VS-01 is a P2 reproducibility defect. The separate clean freeze and matching archive strongly oppose any inference that this candidate actually contains changed inputs. Also correct the evidence label in 01/review.md line 41. The 100,001-row export was **Debug** per `runs/opt-scq07-sc-export/plan.json` 15–23, so preserve functional ordering credit only.

**Challenge VS-02 separately.** K/Coordinator/LibraryLock.swift 20–38 expressly permits an unsupported-volume fallback. Unexpected failures follow that same path. The second open may itself fail, so simultaneous writers remain unproved. Retain the P2 ownership concern. Test a known unsupported volume, contention, interrupted and unexpected lock failures separately while a first owner has a pending approval. Require no mutation before authority is established, including repair and restore. For VS-01 require failed status, empty output, partial output and a mid-build revision change to prevent promotion. Module length is a maintenance hypothesis. Demonstrate a concrete cross-module change risk before proposing a large refactor.

### 02 · Alexander Hayes · Engineering

**AH-01 has a missing step.** The reviewer modeled the extra edited prompt. K/Coordinator/Coordinator.swift 2085–2106 also inserts an empty agent reply **before** computing the fresh-session history. K/Persistence/Store.swift 968–973 and 1011–1014 already applied the 50,000-row limit when K/Domain/Models.swift 392–403 resolves the fork. Excluding the new correlation later cannot restore an evicted ancestor. My index calculation for one responding agent gives the following first retained original row.

| Initial rows | After edit | At history construction |
| ---: | ---: | ---: |
| 49,998 | 1 | 1 |
| 49,999 | 1 | 2 |
| 50,000 | 2 | 3 |

The proposed 49,999-row positive control only holds before the reply insert. Use 49,998 as a control at prompt construction. Edit row 2 to test the missing shared instruction and row 1 to test CB-02. Compare the exact outbound context, shortening notice, active IDs and switch-back after relaunch. Keep both acceptance conditions under one history correction.

AH-02 remains a credible stale-selection race at A/Views/WorkspaceViews.swift 107–138, 174–185. Force delayed completions with immediate Return and an intervening clear. Separate this from 09-D, which occurs on settled results. AH-03’s unchecked duration conversion precedes the refusal in `native/core/src/retry.rs` 155–166, 206–218. Retain P2 bounded-error handling pending ordinary unit checks on both header units, the policy boundary and out-of-range handling. No process crash was observed. Unknown persisted task states require an admissible fixture before being classified as a product failure.

### 03 · Evelyn Morgan · Security and disclosure

**EM-01 supports P2 for inaccurate offboarding status.** K/Bridge/ShadowBridge.swift 572–601 surfaces local cleanup failures, while K/Bridge/T3OAuth.swift 193–201 makes the external operation best effort. A/Views/MissionControlView.swift 646 and 661 promises completion. An unknown issuer outcome cannot establish continued access. Test successful, unavailable and unconfirmed issuer outcomes with a controlled stand-in and an independent local storage failure. Require separate statuses and safe recovery instructions. EM-02 concerns stored historical data and needs an actual before/after marker comparison in a retained copy. Keep it separate from remote sign-out.

**Challenge the execution component.** The security rubric reserves five points per check for actual execution. Require attribution of each execution component to specific controls. Store selection and portable simulated transfers cannot certify production deletion. The permission component's 4/5 is particularly dependent on host tests and must leave external routine semantics and real platform interaction open. EM-04 and EM-06 are inaccurate wording findings. They establish no actual disclosure or unapproved operation. Align the rendered settings, adjacent warning and saved report in controlled fixtures. Merge EM-03 with CX05 as described below.

### 04 · Rebecca Lawson · Quality assurance

**Keep QA04-03 as a P2 failed regression.** No .started retention count was emitted. The two neighboring paths passed their checks. T/ShadowCodeKitTests/CoordinatorLifetimeTests.swift 85–113 includes 16 openings, bootstrap, shutdown, weak-release polling and cleanup. The result cannot identify a leak, deadlock or slow phase. Require phase timings for each iteration, descriptors and all four weak references, a timeout sample, isolated and original-order repeats at the existing deadline. Treat this as distinct from SC-138 premature-exit supervision. Replacing event IDs in an independent recount only tests the recount. Require the actual supervisor's controlled early-exit, timeout and truncated-output results.

**Narrow QA04-01 to measured diagnostic latency.** Strike the 215 ms sample from any scheduling argument, retaining its raw record as MC06-01 evidence. QA04-02 is a P3 fixture defect. The two errors at `001-ui/stdout.log` 66–70 and 80–84 appeared alongside passing synthetic preview responses. Require an observed outbound request before each corresponding reply, and a fixture that fails when either outbound command is omitted. Keep the zero customer-journey credit separate from workflow-model evidence.

### 05 · Isabella Laurent · UX and UI

**UX05-01 is narrower than all installations during setup.** A/Model/OnboardingModel.swift 216–242 includes a second waiting-agent pass during an active check. The missed event requires that pass to have finished and the wizard to have advanced to Room. The empty-room warning exists at A/Views/OnboardingView.swift 422–425. It does not explain how to recover the now-installed choice. Merge with 09-C at P2. Deliver the model event before, during and after that pass, then on Room, after Back and after Skip. Verify one eligible attempt, no check after deselection or exit, correct roster and unchanged draft.

UX05-02’s changing ordinal may confuse users but the underlying step persists. Assess it as a clarity issue. UX05-03 is a capture failure. The actual host provides geometry at A/Views/RootView.swift 207–211. The clipped fixture cannot prove inaccessible customer navigation. Require bounds and keyboard checks on the hosted sheet at 760 and 820 by 560 in both appearances. The high responsive-layout mark cannot substitute for this missing journey.

### 06 · Marcus Chen · Performance

**MC06-01 survives, with the exact cause unresolved.** `macos/Sources/ShadowCode/RoomProbe.swift` 175–188, 218–228 leaves the gap mutable across stream teardown. A delayed continuation is plausible. The trace has no final pulse-resumption time. Require an immutable sample at readiness, an explicit delayed-wake fixture, and a parser rejecting both observed impossible samples while accepting a valid fractional millisecond. Recheck all streaming pairs. The independent per-send vectors remain useful.

The traced 208.027042 ms COMMIT with 1.293834 ms thread CPU locates one delay. It cannot identify physical storage as its cause. Randomize order, match load and preserve commit-before-acknowledgment. The 8,247.85 ms session sample spans several operations. Keep it distinct from QA04-03. Challenge 13/15 distribution size as mainly evidence for one scripted Mac archive. Measure ordinary installed, update and transient footprints on each intended platform before claiming packaged efficiency.

### 07 · Nathan Brooks · Reliability

**R07-01 conflicts with VS-03 and EM-07 on severity.** README 116–123 advises a manual copy and says the automatic copy is usual. Lines 289–292 overstate it. Store.swift 223–239 logs failure and can proceed. The source fixture expects successful migration without a copy. Retain one P3 documentation defect and a linked **P2 unresolved recovery decision** concerning proceeding silently. No lost database or mandatory all-or-nothing upgrade has been proved. Resolve the risk with the proposed schema 6 → 7 → failed 8 sequence under denied backup, then two reopens, byte and schema comparisons, visible notice and rollback from a separately verified copy. Keep this as one work item.

**R07-02** distinguishes a name from proven origin. K/Persistence/LibraryBackup.swift 25–35, 60–78 uses stricter criteria for pruning than listing. A zero-byte candidate being displayed does not establish it can be restored. Preserve legacy choices with honest origin labels. Test a valid unmarked copy versus a marked copy and a damaged file. Reconsider high durability credit against VS-02, CB-01 and CX03. Post-settlement kills leave all three paths untouched.

### 08 · Amelia Foster · Accessibility

**08-A and 08-B have credible P2 task impact within a narrower scope.** A/Views/Composer.swift 337–357, 405–422 uses unique URLs but repeats the last component in chips, help and spoken labels. Two present files with the same name are ambiguous. No wrong attachment was observed. Require safe distinct suffixes and verify removal in both orders after reopening. For the picker, lines 321–335 and 388 retain a selection trait and announcement. The missing non-color indicator affects visual keyboard choice. I independently recomputed 1.22187 and 1.22705 from the supplied RGB pairs. These ratios compare fills only. Test actual recipient insertion in grayscale, increased contrast, full keyboard and VoiceOver journeys.

08-C’s reported Rooms ratios of 1.92477 and 2.64581 also reproduce from the supplied pairs. Confirm affected glyphs on the hosted sheet after UX05-03 is corrected. For 08-D test an accessible explanation with sound unavailable and focus retained. For 08-E extend the help correction to README lines 333 and 343. Restoring path references differs from preserving actual file contents. Test missing paths, same-name collisions and CB-01 recovery. “Hosted” here means an AppKit test host, with no implication of hosted CI or physical assistive use.

### 09 · Charlotte Bennett · Product

**Challenge 09-A’s implied guarantee.** README 333 and the guide 41–45 warn that other participants can see history. That warns against assuming private delivery. It does not guarantee prompt-by-prompt synchronization. K/Coordinator/Coordinator.swift 1774–1786 and 2098–2120 do show that a reused ordinary session lacks a fresh history prefix. Keep P2 as a collaboration risk pending a scripted two-agent handoff. Compare actual inputs for warm reuse, fresh start, switched branch and excluded webhook transport. Require explicit user understanding of what the reviewer receives. Do not automatically broaden sharing as a remedy. Separate this from AH-01, which affects newly constructed history.

Merge 09-B with CX01 and 09-C with UX05-01. Under 09-D a settled memory entry passes only its project ID at A/Views/WorkspaceViews.swift 118–120. Verify a pending match under the Approved filter while a different approved note remains visible. Require exact selection while preserving the filter preference. Repeat-use credit covers recovery into a paused state. Explicit resume through completed work and a measured returning-user advantage remain open.

### 10 · Sophia Mitchell · Customer support

**CX03 is a P2 discrepancy with irreversible consequences.** The internal contract at K/Coordinator/Coordinator.swift 550–556 explicitly ends Undo at launch. Line 203 requests full purge, and Store.swift 853–865 ignores monotonic deadlines on that path. A/Views/SidebarView.swift 263–269 promises 30 seconds without qualification. A user confirmed deletion, so distinguish shortened recovery from spontaneous deletion. Prefer preserving the remaining deadline. Verify relaunch at 5, 29 and 31 seconds, a forced exit, multiple rooms and preserved drafts. CX04 shares the deletion UI, yet needs a separate test of paused versus queued cancellations and Undo with no unintended dispatch.

CX01 and 09-B demonstrate inconsistent account-test consent. Selection text mentions account use. The separate possible-cost decision present in AddAgentWizard.swift 344–360 is missing. Verify zero outgoing checks before approval and exactly one afterward using a counting stand-in. No charge was proved. CX02 is a P2 misleading control for externally managed routines under K/Domain/Models.swift 148–159. Distinguish it from EM-06's general wording. Confirm both saved autonomy choices and the persistent external-policy explanation.

**CX05 and EM-03** describe one silent partial cleanup path at K/Coordinator/Coordinator.swift 844–855. Memory invalidation and filtering of removed agents mitigate continued use. Recommend P2 for the unreported residue and lost retry route, with no inference of ongoing authorization. Test each local cleanup failure independently, restart and retry with both folder choices. CX06 and CX09 remain separate Help and reconnection actions. Check profile identity, retained rooms and cancellation.

**CX07 merits P2 as risky public reporting guidance.** No automatic upload occurred. CX08 merits a challenge to its P2 classification. The metadata at `native/core/src/service/diagnostic_export.rs` 170–185 is inaccurate, but `AdvancedPanels.tsx` 485 and 512–541 shows the exact content before saving it. Recommend P3 wording unless preview/save divergence or an undisclosed material exposure is demonstrated. Verify populated, empty and remote variants, compare section counts and saved bytes, and direct support requests to the reviewed preview.

## Challenge to my own initial conclusions

**CB-01.** The strongest counterevidence is that A/Model/AppModel.swift 1165–1190 retains the pending draft, blocks ordinary Quit on failure and allows a later edit. K/Persistence/Store.swift 1458–1495 already makes the send-time clear transactional. My SQL replay injected a statement failure and proved a partial durable state and failed exact retry. It did not demonstrate a crash in the packaged app, deletion of files, or loss after a successful save acknowledgment. I retain provisional P1 because a failed standalone update can supersede the previous committed draft and make a file-only draft disappear from the durable read. Test an independently opened reader, original text and paths, an interruption before retry, unchanged retry after clearing the fault, and stale/newer writers. Demonstrate whether real storage errors preserve the original. A retry with a newly edited timestamp alone cannot close this.

**CB-02.** Existing Activity and inspector task controls can sometimes reopen another branch. The editor specifically promises arrows at A/Views/RoomView.swift 659–660. Missing arrows remain a navigation defect. I make no claim that every way back is lost. Keep the shared history correction at P2 with AH-01. Recheck the selected original is actually visible when reached outside the normal page. **CB-03** is one stale-label issue shared with EM-05 and 09-E. Retain earlier historical notes, generate a clearly separate current identity and verify it against the next archive.

**My initial omission.** My initial run accounting excluded the entire unfinished core job. I should also have reported the terminal adverse method evidence that 02 and 04 isolated. I now corroborate it above. My raw initial marks stand as delivered. My partial workflow credit covers the scripted model and visible recovery choices only. QA’s zero on a different check for customer-operated journeys is consistent with that limit.

## Proposed joint retest order

1. **Safeguard existing work first.** Exercise CB-01, VS-02, CX03/CX04 and the single R07-01 / VS-03 / EM-07 migration item under independent reader and restart checks. Keep R07-02's copy-origin assertion separate.
2. **Make regression evidence trustworthy.** Isolate QA04-03 and SC-138 independently. Correct VS-01, MC06-01, QA04-02 and UX05-03 before relying on their affected claims. Keep the original captures, failure receipt and diagnostic outliers. Consolidate all observations of the three first sends under QA04-01 with the SC-048 evidence.
3. **Protect intent and context.** Pair AH-01 with CB-02, UX05-01 with 09-C, CX01 with 09-B and CX05 with EM-03. Maintain separate tests for warm-session handoff, remote disconnection, permission explanations, keyboard choice, attachment identity and portable support export. Combine CB-03 / EM-05 / 09-E into one source-label correction.
4. **Requalify independently.** Preserve the original record, bind any changed candidate anew, and require focused adverse retests, full consecutive regression evidence, active endurance and actual supported-platform and user journeys. The diagnostic and acceptance timing populations must remain identifiable. All unperformed checks remain pending. There is no authorization here to install, launch, publish or start the tribunal.

---

# Phase 3 · Build 1299, 27 December 2026

Eleven distinct initial assessments were sealed before circulation. The private admission roster has SHA-256 `fbe39a746e7af071b215ca4d74d35cb647c6b31bd973c7f07d61b5ba61edf48d`. Every report passed its individual structure, identity, reference and score check. This review is preliminary. It does not substitute for the final frozen candidate tribunal.

The CTO and engineer challenge one another. QA challenges reliability, reliability challenges performance, and performance challenges engineering. Design and product challenge one another. Accessibility challenges design and support challenges product. The CISO checks privacy and permission decisions. The chair tests all ten reports after completing her own assessment. Outcomes follow on receipt.

---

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
