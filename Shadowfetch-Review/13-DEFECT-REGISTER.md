## Build 1307 · V2

The [recovery check](23-1306-VERIFICATION.md) covers the signed 1306 app and offline Git history. The [V2 comparison](24-EVOLUTION-V2.md) describes the two follow-up corrections. Keep the older GitHub recovery draft intact. It is not a public release.

| ID | Severity | Where and how to reproduce | Outcome and correction | Verification |
|---|---|---|---|---|
| EVO-12 | P1, recipient selection | In Coordinator.editRoutingText, edit a prompt addressed to Sam and rename an attached file containing another agent’s name. | The name could add a recipient. Parse file rows separately and keep the complete objective. | EditAttachmentRoutingTests checks stored mentions, actual tasks and ambiguous refusal. |
| EVO-13 | P1 risk, persistence | Hold or fail the initial room draft read in ComposerView. | Typing could supersede unseen saved data. Wait for a successful read and offer retry. No observed customer loss. | ComposerDraftRestoreTests checks held and failed reads, retry, persistence and attachments. |
| EVO-14 | P2, keyboard | Open Find during a held read after requesting the message field, or reopen Find after Done. | Restoration moved focus off the query. Remember the last Find request in AppModel and coordinate delivery with the native field’s window. | Four shortcut sequences plus the inspector and reattachment tests. |

The independent review of the initial implementation identified combined edits and focus ordering gaps. See the [reruns](16-REGRESSION-REPORT.md). All three items await full qualification.

## EVO-11 · Runtime license packaging · P2 distribution

CTO follow-up on the existing YaRN and ggllm.cpp attribution finding. The pinned runtime credits both projects but its license directory omits their texts. Inspect Resources/Licenses in the prior test package. Only 17 third-party texts shipped, leaving recipients without the two upstream notices. Build 1306 supplies the verified MIT texts through macos/Resources/RuntimeLicenses and macos/scripts/build-app.sh. The notices table requires both. The fixture and extracted test package now have both files. Verify again on the signed archive before release. See [regression evidence](16-REGRESSION-REPORT.md).

## [Build 1301 · Evolution 20×20](22-EVOLUTION.md)

EVO-01 (P1, reliability) tracks next-launch WAL failure. EVO-02 (P1, recipient privacy) covers the changed audience after a plain edit. EVO-03 (P2, installation) covers loss of rollback on launch during installation. EVO-04 (P1, QA) covers detached mention rendering in the test host. EVO-05 (P2, documentation) tracks stale distribution and permission guidance. EVO-06 (P2, distribution) covers the missing project NOTICE. EVO-07 (P2, usability) covers an incorrect participant error on overlong input. EVO-08 (P3, accessibility) covers inaccurate retry status. These supplement the historical register. EVO-09 (P2, navigation) covers the repeated failure to open the clicked memory result. Both styles passed after changing the result button. EVO-10 (P2, performance) covers the repeated long-reply budget failure. Both final suites and three isolated checks passed after URL handling moved to the group boundary. No formal release closure is implied. Their evidence and correction limits are in the verification record.

---

## Supplemental verification · No release closures

Independent checker check1300_detail verified the second-root regression at ConversationWindowTests.swift 59–73 passed. The public groups can retain the first adjacent window per visible root beyond the 50,000-slot body budget. Further windows may require internal labels. SQL still ranks all relevant versions. Measure memory for many roots before claiming a performance improvement.

check1300_visual verified all 359 Mac file hashes and 104 PNG hashes, plus 12 started and completed methods. SC26-128 now has geometry evidence for the pictured states. The failed first run stopped before the default light room capture. The second copy made all four room images. The footer helper checks for a recognized label with a nonempty frame inside the window. It cannot prove role, activation or all eleven possible labels at runtime. These limitations remain open.

---

## Evidence review for the local 1300 proposal

These dispositions record a functional check, not a release vote. No production data was used. No change to the 53-entry unresolved count until independent verification on the frozen candidate.

| IDs | Proposed correction and method | Independent evidence reader | What remains |
| --- | --- | --- | --- |
| SC26-104, 145 | Store now saves complete draft state atomically and uses a savepoint inside an existing writer. Fail a write and compare the old and committed views. i-kit-a passed both nested tests. | verify1300_transfer and verify1300_results | Frozen-build replay and wider restoration matrix |
| SC26-106, 152 | Select eligible earlier rows before limiting. Keep revision ordinals and neighbors, and interrupted state independent of a recent task page. A public API test now includes a second root after 50,000 versions. | verify1300_pages examined the first three changes. Its public API objection required a follow-up. | Check public API follow-up independently and press both arrows on an older anchored row |
| SC26-135 | Render a standalone Markdown link as a native control while retaining destination policy. j-quick-a passed repeated presses and clicks after i-quick-a raised an exception in the test helper. | verify1300_access | Mixed paragraphs, physical VoiceOver, focus before activation, rapid repeat and braille |
| SC26-143, 144 | Preserve picked IDs across spelling collisions, confirm additions, and exclude referenced attachment paths from edited recipients. Compare confirmed recipients with actual dispatch. | verify_f_recipients identified prefix and bullet issues. verify1300_results checked the repeat of the previously failed cases. | New multi-agent journey and realistic file edits on the signed test app |
| SC26-148, 156 | Isolate cached local and remote previews, filter common displayed paths, state residual risk. Test two-way isolation and saved payloads. | verify1300_scopes and verify1300_results | Full saved-file desktop check and review of additional path delimiters |
| SC26-149, 150 | Commit starter text with the room, freeze the form during the write, separate saved credentials from reload failure. Four parameter cases passed in i-views-a. | verify1300_transfer | A real interrupted write before and after commit and an independent visual check |
| SC26-151, 154 | Bound transient setup credentials, require a durable key before reporting success, serialize overlapping attempts. Keep live event intake while retrying old grant cleanup. i-kit-a exercised failed persistence and two ordered events. | verify1300_postfix checked the sources, logs and hashes. | Real Keychain refusal, live provider handover and delivery. Power loss between stores is still possible. |
| SC26-157 | Reject a stale update to a removed sender. Use distinct live IDs and check both folder choices. History and the two UI choices passed. | verify1300_access | Independent final candidate rerun. The UI test removes agents sequentially. |

The 269-method Swift summary includes one disabled method. The audited count is 268 passes plus a skip, with the long export checked separately. Never count that summary as 269 executed passes.

---

## SC26-157 and related retest findings

SC26-157 · P2 · integration QA · history integrity. Store.swift 665–680 and Coordinator.swift 979–997 on the h2 snapshot. SetupScreensTests.swift 364–367 and 522–536 reused one Pi ID. After deleting one agent, attempt another save with its ID. The old upsert can update the historical name and report success, even though the row stays removed. A different agent should get its own ID. Preserve the historical sender and reject stale updates, then keep the user's choice to retain or delete each distinct folder. Failure in g-ui-a.log at 533–534. The former test's second “removed” check can pass without any active agent. Exercise the old ID directly in HistoryTests, verify a new connection exists before each removal, and preserve both disk assertions. Open pending separate verification. Count the test and upsert together.

Additional evidence for SC26-135. The synthetic click found one static-text row and one AXLink. Neither attempt produced feedback. The first direct accessibility press through the internal test helper on the SwiftUI text link raised NSInvalidArgumentException. This was an isolated runner failure. A customer VoiceOver crash has **not** been demonstrated. Recheck native activation both ways, retain the exact exception and require a real screen-reader check. Do not transfer results to mixed paragraphs.

Other retest concerns belong with their original issues. Keep SC26-149 open for changes typed during the last write. SC26-151 needs denied storage and simultaneous test coverage before a successful save can be shown. SC26-154 includes the dropped-event risk during cleanup and an expiry shown as “today” for any grant under 24 hours. SC26-106 needs its second revision root in the public API after another group uses the budget. The three additional pending tests do not change these counts.

---

# Additional findings from the pre-commit retest

52 total on the current review scope. P0 0, P1 3, P2 30, P3 19. These nine additions are source findings on the 5c6acf11 proposal. They describe observable implementation decisions. No live data disclosure, real credential change, lost work or real account failure was demonstrated. Prior evidence and dissent below stand. All nine fixes are proposed and open. Independent diagnostic assignments below do not replace the second-round board.

| ID · severity · reviewer | Category, source, reproduction | Expected / observed and customer impact | Cause and correction | Verification, verifier and final result |
| --- | --- | --- | --- | --- |
| SC26-148 · P2 · check1300_portable | Privacy. native/core/src/service.rs 208,230, remote/http.rs 128, service/settings.rs 22 and service/diagnostic_export.rs 256. Prepare a desktop Doctor preview then switch surfaces in a disposable fixture. | A remote view should only read its own preview. Sharing the desktop cache leaves local log contents in scope for a known snapshot ID. No ID disclosure observed. | A selection fork clones the cache. Allocate a cache for the remote view and retain it for subsequent requests in that view. | Verify both directions and normal save in remote_access.rs. verify1300_scopes assigned. Open. |
| SC26-149 · P2 · check1300_bridge | Setup. OnboardingModel.swift 465–475 and Coordinator.swift 460–467. Refuse starter draft persistence or the following list refresh and retry. | Setup should create one usable room with its text. A room can persist before the error, allowing a duplicate on retry. | Room, text and refresh have different completion points. Commit the room with its draft, use the committed room immediately. | Refuse each write, retry and reopen. verify1300_transfer assigned. Open. |
| SC26-150 · P2 · check1300_bridge | Credentials. GrokBotSetupModel.swift 91–110 and Coordinator.swift 699–709,965. Cancel or refuse reload after a successful save, then repeat setup. | An existing connection should remain protected. A failed setup state retained a committed agent ID that could take the setup key again. | Save outcome was conflated with reloading. Disallow setup on an existing record and distinguish the reload warning. | Stop on both sides of commit and try replacing a saved ID. verify1300_transfer assigned. Open. |
| SC26-151 · P2 · check1300_bridge | Retention. OnboardingModel.swift 380–406, Coordinator.swift 676, Gateway.swift 352–358. Cancel a local check on a new agent. | An unconnected model check should leave no permanent grant. The configuration creates an unused token with no saved agent to remove it. | A probe followed the durable token path. Limit transient credentials to the overlapping checks, preserving existing agents. | Check failure, cancellation, concurrent use, successful connection and subsequent use. verify1300_transfer assigned. Existing orphaned entries have no automatic cleanup. Open. |
| SC26-152 · P2 · check1300_context | Recovery. Store.swift 1708–1722,2134, AppModel.swift 140–147, RoomView.swift 415–417. Find an interrupted partial after 200 newer completions elsewhere. | The reply needs its interruption warning. Recovery marks the row complete. The only warning depends on a global recent-task page, so the reply can look final. | Resolve interruption state for visible rows independently. | Check the warning after reopening, paging, search and switching rooms. verify1300_pages assigned. Open. |
| SC26-153 · P2 · check1300_bridge | Agent profile. AgentsView.swift 459–471. Accept an agent update then refuse a budget or membership update. | People should know what persisted before retry. A generic failure does not distinguish partial success. | The stores commit sequentially. Identify the completed profile save and guide the user to recheck the remaining choices. | Simulate each failure and retry. Independent app QA required. Open. |
| SC26-154 · P2 · check1300_bridge | Account recovery. ShadowBridge.swift 331–334,475–478 and MissionControlView.swift 37–44. Refuse access to an existing key or deletion of a superseded one. | A temporary read failure can appear to end sign-in. An old grant removal failure can disappear into a log without a retry. | Distinguish unreadable from absent, persist pending selectors, expose cleanup retry and report issuer expiry accurately. | Reconnect, reload and disconnect with a failing in-memory key store. verify1300_scopes assigned. Open. |
| SC26-155 · P3 · check1300_portable | Support. docs/USER_GUIDE.md 1356–1361 and native/core/src/retry.rs 14,220–224. Compare a delay over 120 seconds with the guide. | The text promises the requested wait, but a longer delay returns an error. Users can wait for a retry that will not happen. | Document the existing limit and manual recovery. | Match guide and boundary behavior. Portable QA required. Open. |
| SC26-156 · P2 · check1300_portable | Privacy. service/diagnostic_export.rs 20–26,211. Use synthetic spaced macOS paths and Windows paths in a diagnostic line. | The JSON labels paths excluded while parts of the displayed paths can remain. A customer could share identifying text. | The pattern relies on slashes and whitespace. Handle common displayed forms and qualify the filtering claim. | Test synthetic paths and retained public model IDs. verify1300_scopes assigned. Open. |

SC26-106 also covers the queue boundary with 49,998 later sends, a prompt and its reply placeholder, and missing arrows with repeated visible roots in a group exceeding 50,000 revisions. These share the existing selection bounds. The first correction for SC26-104 broke an existing nested transaction test. SC26-132 also covers the welcome screen and per-agent instructions. SC26-135 still has a failed hosted activation test. Avoid counting these as additional defects.

---

# Follow-up review · Before the build 1300 retest

**43 entries under review.** P0 0, P1 3, P2 22, P3 18. The five additional findings below are traceable to code paths. Runtime reachability, incidence and correction credit are separate. Lines refer to the combined proposal ae8f9fad. All five remain open pending implementation and a second independent check. The review names here identify specialist checks, separate from the eleven domain scores.

| ID · severity · reviewer | Files · category · reproduction | Expected, observed and customer impact | Cause and correction | Verification and final disposition |
| --- | --- | --- | --- | --- |
| SC26-143 · P1 · review1300_workflows | Composer.swift 153–159, 452–456, 481–483. Coordinator.swift 1201–1243, 1269–1283. Recipient selection. Add an online Alex first, then a local Alex. Pick the local agent in a room with both. | Only the selected agent should get a task. A name match can include the online agent. No actual remote message sent in review. | One span went to the first matching name. The picker separately resolved IDs against an unordered directory. Retain the picked ID, show providers and decline an ambiguous typed name. | Exercise keyboard selection, replacement, reload, refusal and exact target IDs in a paused room. Open. |
| SC26-144 · P1 · review1300_workflows | RoomView.swift 678–697, AppModel.swift 1288–1297, Coordinator.swift 1249–1283 and 1327–1336. Editing and sharing. Send to Sam with a filename containing a space followed by @Alex and a space, then fix a typo. | The unchanged file list should not recruit Alex. The edit hands the entire stored body back to mention parsing, which can assign an additional task. | Editing lost the generated attachment boundary. Separate editable payload from routing text. | Check send, two edits, handwritten names, filenames with line breaks and the exact stored payload. Open. |
| SC26-145 · P2 · review1300_atomic | LibraryBackup.swift 328–387 and Store.swift 264–297, 968–982. Recovery integrity. Check a schema 8 copy with an incorrect draft_attachments table or unreadable list. | A damaged copy should leave current work intact. Validation omits an optional table and list decoding can substitute empty arrays. Draft loading or subsequent sends may fail. | Validate the optional schema and rows when present. Keep older schema 8 copies readable and detached stale paths inactive. | Exercise real copy selection, replacement refusal and reopen with file-only, mixed and legacy text. Open. |
| SC26-146 · P2 · review1300_atomic and review1300_workflows | Coordinator.swift 565–593 and 2047–2060, AppModel.swift 1005–1015 and 1523–1531. Undo and task visibility. Delete with a delayed cached session and paused work. | A usable Undo interval and current task list should follow deletion. The proposed fix starts the deadline before teardown, which can consume it. The pre-existing event stream also omits task invalidation after cancellation and purge. | Complete idle teardown before the atomic write. Include activity in the commit. Refresh tasks and report purge failure. | Pause and release a scripted close, compare monotonic instants, then check Undo, failed deletion, Activity and purge. Open. No claim a real session took 30 seconds. |
| SC26-147 · P2 · review1300_workflows | Coordinator.swift 1775–1778, 1813–1817 and Models.swift 348–362. Error recovery. Fail an edited turn on a child branch and switch versions. | The error and gateway notice belong beside the failed turn. Default main-branch IDs can hide them on the active path and mislead the user on another version. | Persist the owning task branch on both message paths. | Check both messages after version changes and reopen. Open. |

SC26-106 also includes an active-branch search result just beyond the 50,000-row limit. Check the result in the open room, during initial loading and after refresh. A search must not silently switch to a different branch. The first proposed correction retained a selected revision while omitting the off-page search target. This is a coverage extension under the existing navigation finding.

---

# SC26-122 · Additional evidence from step 26

The third failed condition is TwoCopiesTests.swift line 268, quitStopsASilentHandshakeBeforeReopening with probe enabled. Start a silent handshake, quit and reopen as in that test. Shutdown must take less than six seconds. Swift reported a missed deadline. Both arguments together took 17.634 seconds. This does not prove a specific duration for one invocation or data loss. Keep this case, the scheduler readiness failure and the coordinator lifetime timeout individually visible under the timed-test investigation. The cause of each remains open pending controlled retests.

---

# Correction intake · 27 December

**SC26-142 · P2 · Room deletion consistency.** Independent persistence pre-integration review, supporting CX03 and CX04. On 1299 see Coordinator.swift 561–572 and Store.swift 833–843 and 1633–1668. Active work is checked before separately committed transitions. A later refusal of the room update leaves the visible room with cancelled tasks. A failed second transition can cancel only part of the queue. Source-level finding. A customer incident has not been observed. Expect either all cancellations and the deletion, or neither. Reproduce on a synthetic room with paused and queued tasks by rejecting the second cancellation and then, separately, rejecting the room update. Check the visible room, transition history and Undo before retrying. Candidate correction moves both decisions into the same write transaction. Assign Nathan Brooks to check independently and Rebecca Lawson to challenge. Open pending execution and retest.

**Additional failed check under SC26-122.** At SchedulerTests.swift 135 on 1299 the simulated model readiness expectation for overlappingAgentsAreQueuedOnOneLoadedModel failed at 14.678 seconds for the method. No model failure is attributed to a drive without a controlled comparison. The lifetime limit failure is distinct. Keep both results and compare the same prebuilt binary on both external volumes.

---

# Phase 4 · Consolidated register · 27 December 2026

**37 open items** on the 1299 review scope. P0 0, P1 1, P2 18, P3 18. These severities include verification defects. Count an observed code path separately from any unobserved harm. The earlier register and its unmet gates remain in force. The number does not describe every historical concern.

- SC26-107 is now the navigation test under SC26-106. Both failures start with a history limit applied before locating branch ancestry. Retain both reviewers, both reproduction cases and a separate revision-switch assertion. Exclude the duplicate from open totals. The reply placeholder shifts the passing comparison to 49,998 initial rows. Also test 49,999 and 50,000.
- SC26-141 · P3 · Export disclosure, Evelyn Morgan, [challenge 03](18-CROSS-EXAMINATION.md). Read bundled Help line 28 and docs/USER_GUIDE.md line 55 against a transcript containing a sent file reference. The guidance suggests that attachments stay out. The transcript omits the file contents but can include names and paths within sent text. A person could mistakenly share identifying text. Narrow the statement, explain that message text remains, and compare a saved reference, sent reference and attachment bytes in the actual export. Open, no verification credit.
- SC26-104 remains P1. A separate SQLite reader on Scratch reproduced partial text and invisible file-only state. Both same-time retries wrote zero rows. An explicit transaction in the paired control preserved the prior text, mentions and paths, and both retries wrote one row. See board97/evidence/sc/k13/scq07-core-first/drafts.json. This is a statement-level reproduction. A Swift fault test and independent retest are due.
- SC26-115 remains P2 pending correction. The chair and CISO noted that preview is available and proposed narrower impact. A recipient of the saved file still gets inaccurate scope metadata. No automatic transfer was observed. For SC26-116 track the tested information gap and require a two-agent comparison before claiming missed work. Avoid expanding what is sent to another provider.
- SC26-122 is a failed timed test, with no finding of a leaked store. SC26-123 covers pulse measurements only. Preserve all SC26-124 outliers and distinguish trial order from termination mode. SC26-128 concerns cropped evidence. The actual sheet at minimum size remains unverified.

See [cross-examination](18-CROSS-EXAMINATION.md) for dissent and evidence limits. The original issue descriptions and historical review remain below.

---

# 1299 initial defect register · 27 December 2026

The initial round returned 44 observations, grouped into 37 entries by shared failure and correction. Each linked finding is part of this register by reference. It supplies the technical category, affected files and line numbers, evidence, reproduction, expected and actual result, impact, cause or uncertainty, recommendation and reviewer name. Search its identifier within the report. Where two symptoms share a file but require different acceptance tests, both remain visible. The three late sends also belong to the existing SC-048 investigation.

**Intake status for every row** · Open for challenge. No candidate correction or independent verifier has been credited. The [correction log](15-CORRECTION-LOG.md) records later changes, verifier, status and final disposition by ID. The totals are initial severities. Code traces, diagnostic failures and observed application defects carry different proof. Product proposals and untested concerns remain in their reports.

| ID | Severity | Issue | Original evidence and reviewer | Required verification |
| --- | --- | --- | --- | --- |
| SC26-104 | P1 | A partial draft save can detach the file list | [CB-01 · Catherine Blackwood](12-CHIEF-ADVERSARIAL-REVIEW.md) | Fail the second statement, reopen on a fresh reader, retry unchanged text and file-only updates. |
| SC26-105 | P2 | Unexpected lock errors allow startup to continue | [VS-02 · Victoria Sterling](02-CTO-REVIEW.md) | Distinguish unsupported storage from I/O failures. Verify contention and ownership during restart and repair. |
| SC26-106 | P2 | A branch fork can lose earlier prompt context at the 50,000-row limit | [AH-01 · Alexander Hayes](03-PRINCIPAL-ENGINEER-REVIEW.md) | Compare visible and sent history either side of the cutoff, including tied times. |
| SC26-107 | P2 | Truncated history hides stored revisions | [CB-02 · Catherine Blackwood](12-CHIEF-ADVERSARIAL-REVIEW.md) | Check revision arrows, switch back and nested edits across the limit. |
| SC26-108 | P2 | An upgrade can proceed without the promised recovery copy | [R07-01 · Nathan Brooks](08-RELIABILITY-REVIEW.md) / [VS-03 · Victoria Sterling](02-CTO-REVIEW.md) / [EM-07 · Evelyn Morgan](04-CISO-REVIEW.md) | Deny a backup, reopen, inspect the warning and verify retained pre-migration bytes. |
| SC26-109 | P2 | A local disconnect can imply remote sign-out succeeded | [EM-01 · Evelyn Morgan](04-CISO-REVIEW.md) | Use a synthetic issuer to test refusal, timeout, success and missing configuration. |
| SC26-110 | P2 | Partial cleanup can be silent after agent removal | [CX05 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) / [EM-03 · Evelyn Morgan](04-CISO-REVIEW.md) | Use an injected cleanup failure, repeat safely and inspect remaining state. |
| SC26-111 | P2 | Setup can use a cloud plan without an explicit test decision | [09-B · Charlotte Bennett](10-PRODUCT-REVIEW.md) / [CX01 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Count fake prompts on Back, Skip, Retry, denial and explicit consent. |
| SC26-112 | P2 | External routine controls overstate permission limits | [CX02 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Compare both modes and restrictions displayed for local and external agents. |
| SC26-113 | P2 | Room Undo can end earlier at restart | [CX03 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Delete, quit after five seconds and verify restart and the displayed time limit. |
| SC26-114 | P2 | Portable support advice recommends sending a private log | [CX07 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Verify reporting instructions require reviewed minimal details and no raw log. |
| SC26-115 | P2 | Portable diagnostics understate the included information | [CX08 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Compare the preview text and every field in local and remote exports. |
| SC26-116 | P2 | Reused agent sessions can miss another participant’s reply | [09-A · Charlotte Bennett](10-PRODUCT-REVIEW.md) | Compare two scripted agents across restarts and branches. Preserve consent and webhook isolation. |
| SC26-117 | P2 | A pending model download can leave a selected agent out of setup | [UX05-01 · Isabella Laurent](06-UX-UI-REVIEW.md) / [09-C · Charlotte Bennett](10-PRODUCT-REVIEW.md) | Complete the download on later pages, then exercise retry, cancellation and the first room. |
| SC26-118 | P2 | Two same-name files have identical removal labels | [SC1299-08-A · Amelia Foster](09-ACCESSIBILITY-REVIEW.md) | Use different parent paths, restored and missing attachments, and check the exact survivor. |
| SC26-119 | P2 | The current mention relies on a faint tint | [SC1299-08-B · Amelia Foster](09-ACCESSIBILITY-REVIEW.md) | Check a distinct marker and keyboard selection across both appearances. |
| SC26-120 | P2 | An excessive provider delay can interrupt retry handling | [AH-03 · Alexander Hayes](03-PRINCIPAL-ENGINEER-REVIEW.md) | Exercise numeric extremes, milliseconds precedence, policy ceiling and absence. |
| SC26-121 | P2 | Build scripts can miss failure to read source status | [VS-01 · Victoria Sterling](02-CTO-REVIEW.md) | Simulate partial output, failing Git and revision drift with disposable sources. |
| SC26-122 | P2 | The started coordinator lifetime check exceeded its deadline | [QA04-03 · Rebecca Lawson](05-QA-REVIEW.md) | Keep 16 iterations and 60 seconds. Compare the same binary and check retained objects on both devices. |
| SC26-123 | P2 | A recorded scheduling gap can exceed the measured interval | [MC06-01 · Marcus Chen](07-PERFORMANCE-REVIEW.md) | Verify immutable measurement at readiness. Reject impossible spans and test fractional milliseconds. |
| SC26-124 | P3 | Three diagnostic first sends exceeded 50 ms | [QA04-01 · Rebecca Lawson](05-QA-REVIEW.md) | Keep all misses. Compare storage and warm-up order separately from original acceptance. |
| SC26-125 | P3 | The portable preview test misses outbound delivery | [QA04-02 · Rebecca Lawson](05-QA-REVIEW.md) | Require targeted handshake and pick while retaining inbound filtering. |
| SC26-126 | P3 | The command palette can submit a stale result | [AH-02 · Alexander Hayes](03-PRINCIPAL-ENGINEER-REVIEW.md) | Replace or clear a query during a delayed lookup. Verify the active result and spoken feedback. |
| SC26-127 | P3 | Model installation can move setup progress backwards | [UX05-02 · Isabella Laurent](06-UX-UI-REVIEW.md) | Compare step numbers through installation, Back and a fresh setup. |
| SC26-128 | P3 | Compact setup images omit primary controls | [UX05-03 · Isabella Laurent](06-UX-UI-REVIEW.md) | Capture the actual compact geometry and verify all footer actions. |
| SC26-129 | P3 | Disconnect guidance omits retained recovery copies | [EM-02 · Evelyn Morgan](04-CISO-REVIEW.md) | Inspect active and backup data separately using disposable records. |
| SC26-130 | P3 | Diagnostic disclosure promises more filtering than verified | [EM-04 · Evelyn Morgan](04-CISO-REVIEW.md) | Check preview text and review guidance against actual redaction coverage. |
| SC26-131 | P3 | Build labels disagree with the tested archive | [EM-05 · Evelyn Morgan](04-CISO-REVIEW.md) / [09-E · Charlotte Bennett](10-PRODUCT-REVIEW.md) / [CB-03 · Catherine Blackwood](12-CHIEF-ADVERSARIAL-REVIEW.md) | Compare public and local version labels with the build receipt and bundle metadata. |
| SC26-132 | P3 | File approval guidance overstates what the app controls | [EM-06 · Evelyn Morgan](04-CISO-REVIEW.md) | Check command and external-tool boundaries against the actual permission text. |
| SC26-133 | P3 | Recovery claims an unverified file was created by the app | [R07-02 · Nathan Brooks](08-RELIABILITY-REVIEW.md) | Compare owned, legacy, unmarked and invalid backup labels and restoration checks. |
| SC26-134 | P3 | Secondary text falls short of the contrast target | [SC1299-08-C · Amelia Foster](09-ACCESSIBILITY-REVIEW.md) | Recheck real glyphs on both backgrounds, larger text and increased contrast. |
| SC26-135 | P3 | Refused transcript links give no visible reason | [SC1299-08-D · Amelia Foster](09-ACCESSIBILITY-REVIEW.md) | Check muted feedback, keyboard focus and safe announcements without exposing the link. |
| SC26-136 | P3 | Bundled Help asks people to reattach restored files | [SC1299-08-E · Amelia Foster](09-ACCESSIBILITY-REVIEW.md) | Compare saved draft behavior with Help for missing references and Quick Chat. |
| SC26-137 | P3 | Memory search can lose the chosen result | [09-D · Charlotte Bennett](10-PRODUCT-REVIEW.md) | Check a nonfirst memory selection, navigation and search reset. |
| SC26-138 | P3 | Cancellation warning omits paused work | [CX04 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Check mixed, paused and queued counts and post-Undo behavior. |
| SC26-139 | P3 | Offline removal instructions omit preferences | [CX06 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Check which settings remain after each documented removal path. |
| SC26-140 | P3 | A refused routine key lacks a replacement path in the profile | [CX09 · Sophia Mitchell](11-CUSTOMER-SUPPORT-REVIEW.md) | Check safe instructions for reconnecting without unnecessary data removal. |

---

## ShadowCode · 25 December 2026 · consolidated register

These IDs cover this review. Earlier IDs and dispositions remain below. Reporter and verifier numbers refer to files 02–12 via the reviewer key. Baseline line numbers are relative to the source at intake. The numbered reports retain supporting traces. Test names refer to the evidence index in 16. A documentation fix certifies only its stated scope.

01 Victoria Sterling · 02 Alexander Hayes · 03 Evelyn Morgan · 04 Rebecca Lawson · 05 Isabella Laurent · 06 Marcus Chen · 07 Nathan Brooks · 08 Amelia Foster · 09 Charlotte Bennett · 10 Sophia Mitchell · 11 Catherine Blackwood

### SC25-01 · P0 · Persistence

- Nathan Brooks reviewed `LibraryBackup.swift:38`.
- **Observed behavior, cause and impact** — Prefix sweep recursively removes unrelated partial siblings.
- **Reproduction** — Add db.partial-notes with a sentinel and request a backup on a full disk.
- **Expected** — Keep unrelated data intact.
- **Correction** — Remove only owned temporary files. Implemented in `3f848d15`.
- **Independent verification** — Nathan Brooks. sc-sre-final · db.partial-notes, unmarked UUID, file and directory sentinels survive, marked orphan removed.
- **Disposition** — Locally verified.

### SC25-02 · P1 · Recovery

- Nathan Brooks reviewed `LibraryBackup.swift:53, Store.swift:206`.
- **Observed behavior, cause and impact** — Rotation before migration discards the oldest recovery point after failure.
- **Reproduction** — Fail first migration with three existing backups.
- **Expected** — Keep all three prior copies.
- **Correction** — Defer rotation until success. Implemented in `3f848d15`.
- **Independent verification** — Nathan Brooks. sc-sre-final · three real copies, four failed migrations and version 7 retained.
- **Disposition** — Locally verified.

### SC25-03 · P1 · Reliability

- Catherine Blackwood, Alexander Hayes, Marcus Chen reviewed `ShadowBridge.swift:365`.
- **Observed behavior, cause and impact** — Empty cyclic or changing project pages can hang refresh.
- **Reproduction** — Serve empty repeated and unique cursor pages.
- **Expected** — Reject a stalled page stream.
- **Correction** — Bound pages and reject cycles. Implemented in `35f17495`.
- **Independent verification** — Alexander Hayes. sc-bridge · cycles, 200 distinct cursors, valid pages and cancellation.
- **Disposition** — Locally verified.

### SC25-04 · P2 · Recovery

- Nathan Brooks reviewed `LibraryBackup.swift:94, ShadowCodeScene.swift:140`.
- **Observed behavior, cause and impact** — Silent rollback errors can leave sidecars separated while UI claims no change.
- **Reproduction** — Fail publication and a rollback move.
- **Expected** — Explain partial recovery.
- **Correction** — Check every return move and show recovery guidance. Implemented in `3f848d15`.
- **Independent verification** — Nathan Brooks. sc-sre-final · injected sidecar failure retained both files and identified the damaged copy. sc-recovery initially lost reassurance on a rejected backup, corrected and rechecked.
- **Disposition** — Locally verified.

### SC25-05 · P2 · Correctness

- Alexander Hayes, Catherine Blackwood reviewed `MCPClient.swift:184`.
- **Observed behavior, cause and impact** — Unchecked JSON IDs let stale results bind to current requests.
- **Reproduction** — Send stale or missing id through test peer.
- **Expected** — Return only matched results.
- **Correction** — Check envelope before session or result. Implemented in `35f17495`.
- **Independent verification** — Alexander Hayes. sc-bridge · stale and absent JSON/SSE IDs, session binding and normal replies.
- **Disposition** — Locally verified.

### SC25-06 · P2 · Reliability

- Catherine Blackwood reviewed `ShadowBridge.swift:350`.
- **Observed behavior, cause and impact** — Partial capability list is saved as live after promising polling.
- **Reproduction** — Return only some event names.
- **Expected** — Use advertised fallback.
- **Correction** — Persist effective event support. Implemented in `35f17495`.
- **Independent verification** — Alexander Hayes. sc-bridge · synthetic capability list and persisted fallback after restart.
- **Disposition** — Locally verified.

### SC25-07 · P2 · Build

- Victoria Sterling reviewed `macos/scripts/build-app.sh:16`.
- **Observed behavior, cause and impact** — Unknown flags select production defaults.
- **Reproduction** — Pass --tset or extra arguments to stub build.
- **Expected** — Fail before signing selection.
- **Correction** — Reject unexpected arguments. Implemented in `96f9366f`.
- **Independent verification** — Victoria Sterling. sc-script1 · argument checks before building. sc-package2 · isolated test identity.
- **Disposition** — Locally verified.

### SC25-08 · P2 · Privacy

- Evelyn Morgan reviewed `Security/Keychain.swift:13,48`.
- **Observed behavior, cause and impact** — File-based login Keychain cannot substantiate first-unlock protection class.
- **Reproduction** — Inspect item dictionaries and Apple TN3137.
- **Expected** — Describe supported controls only.
- **Correction** — Preserve identity and correct assumptions. Implemented in `96f9366f`.
- **Independent verification** — Evelyn Morgan. Source comparison and Apple TN3137. Documentation corrected. No credential migration or protection-class guarantee.
- **Disposition** — Locally verified.

### SC25-09 · P2 · Input

- Rebecca Lawson reviewed `SettingsView.swift:506`.
- **Observed behavior, cause and impact** — Unscoped shortcut monitor may swallow keys outside recording.
- **Reproduction** — Arm then change tabs or windows.
- **Expected** — Release monitor and restore binding.
- **Correction** — Scope capture to window and cancel on disappearance. Implemented in `88d1f88a`.
- **Independent verification** — Rebecca Lawson. sc-ui-check, sc-ui-shipped · synthetic key ownership, loss of key status, cancellation and cleanup.
- **Disposition** — Locally verified.

### SC25-10 · P2 · Models

- Isabella Laurent reviewed `ModelsView.swift:36, Coordinator.swift:2775`.
- **Observed behavior, cause and impact** — Filtered import-only models hide progress and suggest impossible download.
- **Reproduction** — Inspect fresh list and failed import.
- **Expected** — Expose supported local files.
- **Correction** — Separate file-only and downloadable models. Implemented in `88d1f88a`.
- **Independent verification** — Isabella Laurent, Amelia Foster. Model list before and after. sc-model2 and sc-modelstyle2 · retry instructions in both appearances after fixing wording.
- **Disposition** — Locally verified.

### SC25-11 · P3 · Layout

- Isabella Laurent reviewed `WorkspaceViews.swift:213`.
- **Observed behavior, cause and impact** — Horizontal row clips both project actions.
- **Reproduction** — Open Projects at 820x560.
- **Expected** — Read both in compact layout.
- **Correction** — Allow vertical fallback. Implemented in `88d1f88a`.
- **Independent verification** — Isabella Laurent. Compact Projects PNGs at 820×560, BoardWorkflowTests and full-size comparison.
- **Disposition** — Locally verified.

### SC25-12 · P2 · Accessibility

- Amelia Foster reviewed `InspectorView.swift:40`.
- **Observed behavior, cause and impact** — Duplicate edit links hide requesting agent.
- **Reproduction** — Open conflict fixture for two agents.
- **Expected** — Identify requester before activation.
- **Correction** — Name requester without exposing extra content. Implemented in `88d1f88a`.
- **Independent verification** — Amelia Foster. sc-ui-shipped · approval Links, two agents and matching filenames. Work renders show requester.
- **Disposition** — Locally verified.

### SC25-13 · P3 · Onboarding

- Charlotte Bennett reviewed `OnboardingView.swift:143`.
- **Observed behavior, cause and impact** — Unavailable agent looks selectable but toggle is ignored.
- **Reproduction** — Press unsupported agent.
- **Expected** — Convey disabled state.
- **Correction** — Disable unavailable entries and preserve help. Implemented in `88d1f88a`.
- **Independent verification** — Charlotte Bennett, Amelia Foster. sc-tile2 and sc-tilestyle2 · original disabled state dimmed the badge. Custom button style restored contrast without enabling unsupported agents.
- **Disposition** — Locally verified.

### SC25-14 · P2 · Privacy

- Sophia Mitchell reviewed `Help.html:44`.
- **Observed behavior, cause and impact** — Local inference wording obscures external tools.
- **Reproduction** — Compare local-model help and settings.
- **Expected** — State network limits.
- **Correction** — Explain external transfers. Implemented in `88d1f88a`.
- **Independent verification** — Sophia Mitchell. sc-ui-check · help compared with external-tool behavior. No real network traffic needed.
- **Disposition** — Locally verified.

### SC25-15 · P3 · Help

- Sophia Mitchell reviewed `Help.html:31`.
- **Observed behavior, cause and impact** — Fixed timeout wording ignores setting.
- **Reproduction** — Choose five minutes and read help.
- **Expected** — Describe actual configurable interval.
- **Correction** — Describe default and override. Implemented in `88d1f88a`.
- **Independent verification** — Sophia Mitchell, Rebecca Lawson. sc-ui-check · README and Help match 15-minute default, user setting and agent cutoff.
- **Disposition** — Locally verified.

### SC25-16 · P2 · Export

- Sophia Mitchell reviewed `AppModel.swift:1185`.
- **Observed behavior, cause and impact** — No-keys promise ignores secrets in revised message text.
- **Reproduction** — Export edited text with dummy marker.
- **Expected** — Warn about revisions and content.
- **Correction** — State scope on save. Implemented in `88d1f88a`.
- **Independent verification** — Sophia Mitchell. sc-ui-check · revised plaintext and instructions in Markdown and JSON exports, warning verified in source.
- **Disposition** — Locally verified.

### SC25-17 · P2 · Undo

- Sophia Mitchell reviewed `AppModel.swift:1289`.
- **Observed behavior, cause and impact** — Undo removes retry before restoration succeeds.
- **Reproduction** — Inject a transient database failure.
- **Expected** — Keep failed restore retryable.
- **Correction** — Forget only successful restores. Implemented in `88d1f88a`.
- **Independent verification** — Sophia Mitchell. sc-ui-shipped · failed write, retry, draft and deadline identity.
- **Disposition** — Locally verified.


### Triage boundary

A protection class on the macOS login Keychain is a policy-description issue in this review. No disclosure was observed. Optional enhancements, subjective preferences, and unverified live behaviors are tracked outside the count. Commit membership alone does not establish a repair.

The intake register lists zero open P0–P2, fourteen P3 (four numbered and ten unnumbered) and ten numbered P4 plus other proposals. See [the reconciliation](19-REMAINING-IMPROVEMENTS.md) before interpreting the older count of 14. Keep those dispositions until their original acceptance steps are met. SC-142 stays closed by owner direction. SC-138 and SC-048 still lack closure evidence.

---

## Earlier board record

# Defect register · ShadowCode for Mac

This file merges reports 02 to 12, the test matrix (14), the cross-examination and every later check. It adds no new judgment. Baseline 92eb5ffc. Updated on 24 December 2026, for `fc80c2c8`, version 3.0.2.

**No P0, P1 or P2 is open.** The Chief closed SC-117, a P1, in the source. Its test passed on macOS 15.8.3 in all four app-test jobs of `7ad464d2`. 3.0.0 and 3.0.1 have the fault, and 3.0.2, published on 23 December, corrects it. The release pages of 3.0.0 and 3.0.1 start with Support's macOS 15 warning and point to 3.0.2.

**Twenty-one findings are new since `dada19b4`: SC-118 to SC-138.** Five are P2 and corrected. Sixteen are P3: fourteen are corrected, a smaller part of SC-130 is open, and SC-138, whose cause is unknown, is open. Two older P3s with a number are not corrected: SC-099, which waits for the owner, and SRE-C10. The other open items here are P4.

**SC-139 is new since the Chief's ruling on `7ad464d2`:** a test that failed on GitHub at `9568e8fb`. The Chief: P4, a fault of the test, corrected in `fc80c2c8`. It reopens nothing. She read the log and the correction, so it is verified by trace. The exact cause is not proven.

**SC-140 to SC-144 are new since the publication of 3.0.2.** They are about going back to an older version. SC-140 and SC-141 are P3 and closed. SC-143 and SC-144 are P4 and closed. SC-142 is P4 and closed at the owner’s direction.

Every step of the complete local check passed on `7ad464d2`, and all ten GitHub jobs passed there twice. See `16-REGRESSION-REPORT.md`.

**The Chief's decision on `7ad464d2`:** CONDITIONALLY APPROVED, for the owner's own use on the owner's own Mac with macOS 27 only, with 96.5 points. It is in `20-FINAL-RELEASE-DECISION.md`. She confirmed the proposed severities of SC-118 to SC-138 and gave SC-136 P3. **3.0.2 as published is NOT APPROVED FOR RELEASE. It was published by the owner's decision.** She gave it 96.0 points at publication and 96.25 after the check of its first start. The Chief's conditional approval for the owner's own use, on the owner's own Mac with macOS 27 only, continues. Since the check of its first start it covers the published 3.0.2 too, with a new condition 10.

**Five P2s were found in what was meant to be the last round:** PSE-R4-1, PSE-R4-2, SEC-C21, SEC-C22 and SEC-C23. Four were in the product before this review. PSE-R4-2 was a regression from our own correction `fbc0b89f`, which also caused PERF-C15 (P3) and PERF-C16 (P4). The reviewers caught all three. All five P2s are corrected and verified.

**A sixth, SEC-C24, was found after the Chief had decided on `dcbed274`.** It is older too. An approval card for some requests showed only a title, so goose could have sent data that the person didn't see. It is corrected and verified, and the Chief closed it. `dcbed274` still has the fault and should not be used.

| Severity | Verified | Verified by trace | Owner closed | Open | Withdrawn | Total |
|---|---:|---:| ---: |---:|---:|---:|
| P1 | 13 | 0 | 0 | 0 | 0 | 13 |
| P2 | 52 | 5 | 0 | 0 | 0 | 57 |
| P3 | 80 | 16 | 0 | 4 | 0 | 100 |
| P4 | 3 | 6 | 1 | 10 | 0 | 20 |
| None | 0 | 0 | 0 | 0 | 1 | 1 |
| **All** | 148 | 27 | 1 | 14 | 1 | 191 |

Findings that repeat another one are counted once. The Chief settled the severity of SC-077, SC-080, SC-081 to SC-099 and SC-117 to SC-144. Smaller items without a number, ten of them P3, are only in `19-REMAINING-IMPROVEMENTS.md` and are not in this table.

How to read it:

- **Verified** means that a reviewer or an independent checker confirmed the correction and a record names it. **Verified by trace** means that the check was by reading only. **Open** means that something is not corrected, or that nobody has checked the correction yet.
- **Executed** means someone ran the condition. **Measured** means a number was taken from a run, an image or a binary. **Traced** means the code or text was read. A trace is never shown as executed.
- Severity shown is after cross-examination. The Chief's rulings are applied, also those in file 20. Changes are listed in the entry.
- `PSE-X1`, `PSE-X2`, `PSE-X3`, `CTO-X1` and `CARO-X5` are labels made for this register. All but the last were raised without a number. The last is the Chief's cross-examination item CARO-C5, renamed because her Round 1 report uses the same number for something else.
- Line numbers refer to the baseline. The corrections have moved many of them.
- SC-001 to SC-080 were in the product before this review. Section 1b gives the origin of everything later.
- **A limit of the checking.** The plan was that a reviewer who did not raise a defect would verify it. In 52 of the first 80 cases the only verifier is a reviewer who had raised it: SC-008, SC-013, SC-014, SC-015, SC-016, SC-017, SC-018, SC-019, SC-020, SC-021, SC-023, SC-024, SC-025, SC-026, SC-027, SC-028, SC-029, SC-030, SC-031, SC-032, SC-033, SC-034, SC-035, SC-036, SC-037, SC-038, SC-039, SC-042, SC-043, SC-044, SC-046, SC-049, SC-050, SC-051, SC-056, SC-057, SC-058, SC-059, SC-062, SC-063, SC-064, SC-065, SC-066, SC-067, SC-068, SC-069, SC-071, SC-072, SC-073, SC-074, SC-075, SC-076. No engineer verified a correction of their own. At the end, the Chief also ran SC-001, SC-002, SC-003, SC-006, SC-007, SC-011, SC-012, SC-079, SC-080 and UX-C9 herself, and all passed.
- Disagreements are in `18-CROSS-EXAMINATION.md`.

## 1. Summary

| ID | Severity | Title | Source findings | Fix group | Status |
|---|---|---|---|---|---|
| SC-001 | P1 | Duplicating a room with a long name hangs the coordinator | PSE-C1, QA-C1 | G1 | Verified: Principal Engineer (03), Reliability (08) |
| SC-002 | P1 | Stop with an approval card open leaves a dead card or a false failure | PSE-C2 | G1 | Verified: Principal Engineer (03), QA (05) |
| SC-003 | P1 | Retry refuses an approved action that never happened and calls it completed | PSE-C3, CARO-C1 | G1 | Verified: Principal Engineer (03), Reliability (08) |
| SC-004 | P1 | An edited message still goes to the agent that was removed | QA-C2 | G4 | Verified: Principal Engineer (03), QA (05) |
| SC-005 | P1 | The Memory page only shows the oldest project | CX-C1 | G4 | Verified: QA (05), Support (11) |
| SC-006 | P1 | Files after the first 20 are dropped from the card and from the outside-project check | SEC-C1 | G3 | Verified: CISO (04), QA (05) |
| SC-007 | P1 | Holding Command-Y approves several requests | A11Y-C8 (new in cross-examination) | G5 | Verified: UX (06), Accessibility (09) |
| SC-008 | P1 | The app says Supervised agents always ask before commands, but Hermes may not | CPO-C1, SEC-C5, CX-C6 | G6 | Verified: CISO (04), Product (10) |
| SC-009 | P1 | Setup recommends a 2.5 GB model that an 8 GB Mac cannot load | CPO-C2 | G6 | Verified: Performance (07), Product (10) |
| SC-010 | P1 | No event is announced to VoiceOver | A11Y-C1 | G5 | Verified: UX (06), Accessibility (09) |
| SC-011 | P2 | Cut-off and refused replies are recorded as finished | CARO-C2 | G1 | Verified: Reliability (08) |
| SC-012 | P2 | One long reply removes all history from the next session | CARO-C3 | G1 | Verified: Reliability (08) |
| SC-013 | P2 | After a time, turn or token limit, an agent that ignores cancel blocks its queue | PSE-C4 | G1 | Verified: Principal Engineer (03) |
| SC-014 | P2 | A task stays "running" when its failure cannot be saved, and Stop does nothing | SRE-C1 | G1 | Verified: Reliability (08) |
| SC-015 | P2 | Regenerate is treated as an interrupted retry and denies the same edit | PSE-C5 | G1 | Verified: Principal Engineer (03) |
| SC-016 | P2 | An edit built on another agent's applied edit is shown as a conflict | PSE-C6 | G1 | Verified: Principal Engineer (03) |
| SC-017 | P2 | Sleep uses up a task's time limit, and nothing prevents idle sleep during work | SRE-C2 | G1 | Verified: Reliability (08) |
| SC-018 | P2 | The damage screen tells people to restore a copy the app never makes | SRE-C3 | G2 | Verified: Reliability (08) |
| SC-019 | P2 | A path-only delete, edit or move gets no preview and no outside check | SEC-C2 | G3 | Verified: CISO (04) |
| SC-020 | P2 | Redaction hides executable parts of a command on the card | SEC-C3 | G3 | Verified: CISO (04) |
| SC-021 | P2 | Message excerpts survive permanent room deletion | SEC-C4 | G2 | Verified: CISO (04) |
| SC-022 | P2 | OpenClaw's read tool passes without a path check, against the app's claim | SEC-C11 (new in cross-examination; was CISO concern 1) | G3 | Verified: Principal Engineer (03), CISO (04) |
| SC-023 | P2 | An OpenClaw card outlives the agent's wait, so a late approval is recorded but nothing is written | SEC-C13 (new in cross-examination) | G3 | Verified: CISO (04) |
| SC-024 | P2 | The switch labelled Hermes also grants commands to other agents | CPO-C3; scope part of CX-C6 and SEC-C5 | G6 | Verified: CISO (04) |
| SC-025 | P2 | Setup says models you already have are available, but only two exact files are accepted | CPO-C4 | G6 | Verified: Product (10) |
| SC-026 | P2 | Continuing during the model download ends in a dead end | CPO-C5 | G6 | Verified: Product (10) |
| SC-027 | P2 | The app has no route to a release, to support or to uninstall steps | CPO-C6, CX-C7 | G7 | Verified: Support (11) |
| SC-028 | P2 | SECURITY.md describes the Linux engine, not the Mac app | SEC-C6 | G7 | Verified: CISO (04) |
| SC-029 | P2 | Deleting a second room removes the first room's promised Undo | QA-C3, CX-C2 | G4 | Verified: QA (05) |
| SC-030 | P2 | A memory's expiry date is shown but not saved | QA-C4 | G4 | Verified: QA (05) |
| SC-031 | P2 | Attachments disappear when the customer leaves the room | QA-C5 | G5 | Verified: QA (05) |
| SC-032 | P2 | Command-Z reverses a file conflict decision while the person is typing | UX-C1, A11Y-C5 | G5 | Verified: Accessibility (09) |
| SC-033 | P2 | The composer takes 180 points for a 40-point field | UX-C2 | G5 | Verified: UX (06) |
| SC-034 | P2 | The documented Deny shortcut does nothing | UX-C3, A11Y-C4, CX-C3 | G5 | Verified: Accessibility (09) |
| SC-035 | P2 | Status, warning and hint text is too faint in light mode | UX-C4, A11Y-C6 | G5 | Verified: UX (06), Accessibility (09) |
| SC-036 | P2 | Countdown labels hide the time from VoiceOver | A11Y-C2 | G5 | Verified: Accessibility (09) |
| SC-037 | P2 | Mention suggestions and command palette highlights are silent | A11Y-C3 | G5 | Verified: Accessibility (09) |
| SC-038 | P2 | Two errors send people to settings that do not exist | CX-C4 | G6 | Verified: Support (11) |
| SC-039 | P2 | A broken agent stays "connected" and cannot be reconnected | CX-C5 | G6 | Verified: Support (11) |
| SC-040 | P2 | A project cannot be removed | CX-C8; QA and PSE preferences | G4 | Verified: QA (05) |
| SC-041 | P2 | The memory editor closes before the save succeeds | CX-C9 | G4 | Verified: QA (05) |
| SC-042 | P2 | The documented build needs a folder on the owner's drive | CTO-C2 | G8 | Verified: CTO (02) |
| SC-043 | P2 | License texts for two compiled-in libraries are missing | CTO-C3 | G8 | Verified: CTO (02) |
| SC-044 | P2 | Any existing executable is accepted as the pinned model server | CTO-C4 | G8 | Verified: CTO (02) |
| SC-045 | P2 | Tests draw the interface under a different SDK stamp from the shipped app | PSE-X1 (ID given here; raised without a number in cross-examination) | G8 | Verified: CTO (02) |
| SC-046 | P3 | The app is stamped with SDK 15.0 by accident | CTO-C1 | G8 | Verified: CTO (02) |
| SC-047 | P3 | An agent's own "cancelled" is shown as "Stopped by you", and a stream with no finish event as Done | CARO-C5 of cross-examination (called CARO-X5 here, because Round 1 also has a CARO-C5) | G1 | Verified: Principal Engineer (03) |
| SC-048 | P4 (was P3) | One main-thread stall of 50 to 95 ms as a room starts filling | PERF-C1; CARO concern 1 | G4 | Open |
| SC-049 | P3 | Find rescans the whole conversation about four times per keystroke | PERF-C2 | G5 | Verified: Performance (07) |
| SC-050 | P3 | Each streaming update redraws the entire reply | PERF-C3 | G5 | Verified: Performance (07) |
| SC-051 | P3 | Approval lookups read the whole table, including stored diffs | PERF-C4 | G2 | Verified: Performance (07) |
| SC-052 | P4 (was P3) | Any change reloads the entire conversation | PERF-C5 | G4 | Open |
| SC-053 | P3 | "Remember" fails on messages older than the latest 500 | PSE-C7 | G1 | Verified: QA (05) |
| SC-054 | P3 | Messages to Grok Bot are cut at 20,000 characters without notice | PSE-C8 | G3 | Verified: CISO (04) |
| SC-055 | P3 | An unreadable file is recorded as successfully written | SRE-C4 | G1 | Verified: Principal Engineer (03) |
| SC-056 | P3 | A failed model deletion is hidden and its file is forgotten | SRE-C5 | G1 | Verified: Reliability (08) |
| SC-057 | P3 | A model can be deleted while an agent is using it | CTO-X1 (ID given here; raised without a number in cross-examination); PSE concern 2 | G1 | Verified: CTO (02) |
| SC-058 | P3 | A force quit during install can leave partial folders or hide the working runtime | SRE-C6 | G3 | Verified: Reliability (08) |
| SC-059 | P3 | Message search ignores case only for ASCII letters | QA-C6; PSE preference | G2 | Verified: QA (05) |
| SC-060 | P3 | One test fails when the temporary folder has a long path | QA-C7, CARO-C4; PSE and CTO preferences | G8 | Verified: CTO (02) |
| SC-061 | P3 | Project screenshots cover empty states only | CARO-C5 of Round 1 | G8 | Verified: CTO (02) |
| SC-062 | P3 | No CI job compiles Release or assembles the app | CTO-C5; CARO concern 2 | G8 | Verified by trace: CTO (02) |
| SC-063 | P3 | The release page names 2.3.1 as current and omits the Mac process | CTO-C6 | G7 | Verified: CTO (02) |
| SC-064 | P3 | Mac customers get a guide that is mostly about another product | CPO-C7, CX-C10; CARO preference | G7 | Verified: Product (10), Support (11) |
| SC-065 | P3 | README says the setup tile shows license and Supported status | CPO-C8 | G7 | Verified by trace: Product (10) |
| SC-066 | P3 | A standing permission is sent when the agent offers no "once" option | SEC-C7 | G1 | Verified: CISO (04) |
| SC-067 | P3 | Help understates what Grok Bot receives | SEC-C8 | G3 | Verified: CISO (04) |
| SC-068 | P3 | Removing an agent leaves its private folder without saying so | SEC-C9 | G6 | Verified: CISO (04) |
| SC-069 | P3 | The storage "Total" omits several data folders | SEC-C10 | G2 | Verified: CISO (04) |
| SC-070 | P3 | A request withdrawn by Open Interpreter leaves its card open | SEC-C12 (new in cross-examination); PSE concern 1 | G3 | Verified: Principal Engineer (03) |
| SC-071 | P3 | Stored approvals keep the card title and reason unredacted | SEC-C14 (new in cross-examination) | G2 | Verified: CISO (04) |
| SC-072 | P3 | Agent cards in a row differ in height and top edge | UX-C5 | G6 | Verified: UX (06) |
| SC-073 | P3 | Short diffs leave a tall blank box | UX-C6 | G5 | Verified: UX (06) |
| SC-074 | P3 | Tool status symbols read as "Selected" and "Dotted Circle" | A11Y-C7 | G5 | Verified: Accessibility (09) |
| SC-075 | P3 | Several failures are silent or have no next step | CX-C11 | G6 | Verified: Support (11) |
| SC-076 | P3 | The Models page ignores the customer's own limits | CX-C12 | G6 | Verified: Support (11) |
| SC-077 | P2 | A room with a short conversation could open blank | None; interface engineer | G5 | Verified: Principal Engineer (03), UX (06) |
| SC-078 | None | Withdrawn: "Resolve Conflict" on an Inbox card does nothing | None; interface engineer | None | Withdrawn |
| SC-079 | P1 | Stop could lose to an approval that was already on its way | None; Coordinator engineer | G1 | Verified: Principal Engineer (03), QA (05) |
| SC-080 | P1 | Approving an edit could silently replace newer content in the file | None; Coordinator engineer | G5 | Verified: Principal Engineer (03), QA (05), UX (06), Performance (07), Accessibility (09) |

**Verified items with a part that still needs someone:**

- SC-009: Models still lets a person download a model marked "Too large for this Mac".
- SC-018: a person has no library copy until the next format change.
- SC-027: Report a Problem opens a README section on `main`. The section is there since 3.0.2.
- SC-028: the owner has to turn on private reporting on GitHub.
- SC-043: two credited projects, YaRN and ggllm.cpp, have no license text on this Mac. Whether the app may be given out was the owner's decision, and 3.0.2 is published. The licence question is not settled, as far as recorded.
- SC-062: the job has now run on GitHub. It crashed at `46a5b9c9` because of SC-117, and has passed in every finished run since. No reviewer has rated SC-062 again since.
- SC-075: two of its messages have no test.
- SC-078, withdrawn: whether an Inbox card should say that its edit overlaps another one needs a decision.

## 1b. Found after Round 1's merge

SC-081 to SC-099 come from an audit of how a test, a script or a second copy could reach a person's real data. SC-100 to SC-116 come from Round 2. The rest were found while corrections were checked, and keep the reviewer's number.

**Origin.** "Older" means that the fault was in the product before this review. "Our correction" means that a correction in this review caused it.

| ID | Severity | Title | Source | Origin | Commits | Verified by | Status |
|---|---|---|---|---|---|---|---|
| SC-081 | P2 | App tests ran in a control style that customers don't get | Isolation audit | Older | `dc4e1c3e`, `494b139b` | CTO (02), QA (05) | Verified |
| SC-082 | P2 | A copy that is not the released app could open the real library | Isolation audit | Older | `8f45dd06`, `807ecfa8` | Principal Engineer (03), CISO (04) | Verified |
| SC-083 | P2 | The released app accepted a private library or home but used the real settings | Isolation audit | Older | `f91cfac7`, `99c45707`, `ff220418` | CISO (04), Reliability (08); cost by Performance (07) | Verified |
| SC-084 | P3 | Test builds and old notes could use the login Keychain | Isolation audit | Older | `15338bf6`, `c2a36a70`, `f907c75e`, `58b4abfe`, `ff220418` | CISO (04) | Verified |
| SC-085 | P2 | A test build ran the person's real agents with their sign-in | Isolation audit | Older | `020f6507`, `5a3d6b8a`, `b3798476` | CISO (04) | Verified |
| SC-086 | P3 | A test build searched the login Keychain for a signing key | Isolation audit | Older | `4a223f5b` | CTO (02) | Verified |
| SC-087 | P3 | Variables left in a shell started the real Grok during tests | Isolation audit | Older | `76a46f9d` | QA (05) | Verified |
| SC-088 | P3 | The start check accepted a probe build and started it | Isolation audit | Our correction: the script came with SC-062 | `9b11da42` | CTO (02) | Verified |
| SC-089 | P3 | Scripted starts took the global shortcut and added a menu bar item | Isolation audit | Older | `3d0517b4`, `b9bc7139` | Reliability (08) | Verified |
| SC-090 | P3 | Tests depended on installed programs and passed them the whole shell environment | Isolation audit | Older | `7fde4fd8` | QA (05) | Verified |
| SC-091 | P3 | A connection test listened on every network interface | Isolation audit | Older | `f9757029` | QA (05) | Verified |
| SC-092 | P2 | Two open copies could use one library and mark each other's work as failed | Isolation audit | Older | `a7ebc971`, `ce0c3a22` | Principal Engineer (03), QA (05), UX (06), Performance (07), Reliability (08), Product (10), Support (11); Accessibility (09) by trace | Verified |
| SC-093 | P3 | Settings promised a warning about shortcut conflicts that can't be given | Isolation audit | Older | `a9adde69`, `50648f9f` | UX (06), Product (10), Support (11) | Verified |
| SC-094 | P3 | Test runs shared remembered choices in one settings store | Isolation audit | Older | `90e7ebb6` | Principal Engineer (03) | Verified |
| SC-095 | P3 | Five older Rust test files started real agent programs | Isolation audit | Older | `8ca009b5`, `ebb29fd8`, `9f934e2a` | Two independent checkers, by running; CTO (02) by trace | Verified |
| SC-096 | P3 | The Grok sign-in inherited the app's whole environment and home | Isolation audit | Older | `f50eedc6` | CISO (04) | Verified |
| SC-097 | P2 | Nothing stopped a test from reaching the installed app's data | Isolation audit | Older | `5ff21448`, `450d34ab`, `de61a935`, `71f77ecd` | Principal Engineer (03) | Verified |
| SC-098 | P4 | Other Rust tests start the person's shell or code tools | SC-095 checker | Older | None | CISO (04) agreed with the rating. Nothing was changed | Open |
| SC-099 | P3 | Two Rust tests print `OPENAI_API_KEY` when it is set | SC-095 work | Older | None | CISO (04) agreed with the rating. Nothing was changed | Open |
| SC-100 | P2 | Pi could read, and both agents could be allowed to write, outside the project through odd spellings | SEC-C15, SEC-C16 | Older | `7564dd7a`, `f1af426f`, `5a8b5a3c` | Principal Engineer (03), CISO (04) | Verified |
| SC-101 | P3 | Retry said a change was in place after the person had put the file back | PSE-R2-1 | Older | `98f5034e` | Principal Engineer (03), CISO (04) | Verified |
| SC-102 | P3 | A deleted room stays in earlier library copies, and the dialog did not say so | SEC-C17 | Our correction: SC-018 makes the copies | `0f0cfebb` | CISO (04), Support (11) | Verified |
| SC-103 | P3 | Opening a known folder made a second project or opened an archived room | QA-C8 | Older | `8be3ad8c` | QA (05), Product (10) | Verified |
| SC-104 | P3 | Remember failed when a message's first line held only spaces | QA-C9 | Older | `bd4fdb23`, `467218aa` | Principal Engineer (03), CISO (04), QA (05) | Verified |
| SC-105 | P3 | Search was about 130 times slower for other alphabets and held up saving | PERF-C7 | Our correction: SC-059 | `8b0178d3`, `e1c34487` | Performance (07), Reliability (08) | Verified |
| SC-106 | P3 | Checking a file kept the whole file in memory | PERF-C8 | Older | `c58303ab` | Performance (07), Reliability (08) | Verified |
| SC-107 | P3 | A long code block was redrawn whole on every update | PERF-C6 | Older; SC-035's colours added about 20% | `b2a26cc3` | Performance (07) | Verified |
| SC-108 | P3 | A request that couldn't be saved as expired left its agent waiting | SRE-C7 | Older | `cc9f4693`, `5330c0f1`, `c75d5707` | Principal Engineer (03), CISO (04), Reliability (08) | Verified |
| SC-109 | P3 | Results of several setup steps were not announced | A11Y-R2-1 | Older | `6a89f143` | Accessibility (09) | Verified |
| SC-110 | P3 | The inspector said commands are off when two agents can run them | Product, Round 2, A | Our correction: SC-008 | `48804468` | Product (10) | Verified |
| SC-111 | P3 | "Connects when the model is ready" was untrue once setup closed | Product, Round 2, B | Older loss; the sentence came with SC-026 | `13f2bb70` | Product (10) | Verified |
| SC-112 | P3 | The release notes left out this review's customer changes | Product, Round 2, C | Our omission | `e18b7b44` | Product (10) | Verified |
| SC-113 | P3 | A remembered note could be hidden by the saved filter | CX-R2-1 | Older | `ccd62689`, `f1d63f72` | Support (11), Accessibility (09) | Verified |
| SC-114 | P3 | An agent added with Locate couldn't be pointed at its moved program | CX-R2-2 | Older | `58e3b4c0` | Support (11), Accessibility (09) | Verified |
| SC-115 | P3 | No support route when the app can't start | CX-R2-3 | Older | `ce69eb18` | Support (11), Accessibility (09) | Verified |
| SC-116 | P3 | The diagnostics file did not name the build | CX-R2-4 | Older | `78f40e82` | Support (11) | Verified |
| SC-117 | P1 | On macOS 15, ShadowCode can crash when it draws an agent's picture in a list or a stack | GitHub's run on `46a5b9c9` | Older than the review; also in 3.0.0 and 3.0.1 | `dada19b4` | Checked by the Principal Engineer (03), on macOS 27. Its test passed on macOS 15.8.3 | Verified: closed in the source by the Chief (20) |
| SC-118 | P2 | A new message or request took the page away from someone reading back | UX-C10 | Older | `5deeb98b` | UX (06), QA (05), Product (10), by reading | Verified by trace |
| SC-119 | P2 | Every approval card named ⌘Y, ⌘D and ⌘R, but the keys answer the first request only | SEC-C25 | Older | `5deeb98b` | CISO (04), QA (05), Product (10), by reading | Verified by trace |
| SC-120 | P2 | README offered 3.0.1 to people with macOS 15 without a warning about SC-117 | CX6-1, CPO-C16 | Older | `5deeb98b` | Support (11), Product (10), by reading | Verified by trace |
| SC-121 | P2 | A scroll during a layout could make SwiftUI lay out a page forever | Principal Engineer, no number | Our correction: `1e65397a`. Never released | `5deeb98b` | Reliability (08), by reading; Principal Engineer (03), as reported by the coordinator | Verified by trace |
| SC-122 | P3 | With several requests waiting, the Inbox link opened the room at the last one, not the chosen one | UX-C11, CPO-C18; also QA and CISO | Older | `5deeb98b` | UX (06), Product (10), QA (05), CISO (04), by reading | Verified by trace |
| SC-123 | P3 | A search result from another version of a conversation opened the room and said nothing | UX-C12, CX6-3 | Older | `5deeb98b` | UX (06), Support (11), QA (05), Product (10), by reading | Verified by trace |
| SC-124 | P3 | The test of one more word in a long reply had a limit so loose that the old fault could pass | QA-C10 | Our change of the test: `ac091a35` | `5deeb98b` | QA (05), by reading | Verified by trace |
| SC-125 | P3 | On the way used before macOS 27, small steps up with the keyboard were taken back while a reply grew | A11Y-R5-1 | Our correction: the follower for macOS 15 | `5deeb98b` | Accessibility (09), by reading, no real key press | Verified by trace |
| SC-126 | P3 | On a busy Mac a jump to a message could end about 144 points off | The coordinator's repeated runs | The animation is older | `5deeb98b` before macOS 27, `3c30d5f8` everywhere | UX (06), CTO (02), by reading | Verified by trace |
| SC-127 | P3 | The arrows for another version of a conversation sent the page to its end | Principal Engineer, no number | Not recorded | `3c30d5f8` | UX (06), by reading | Verified by trace |
| SC-128 | P3 | The guide did not name the known problems | CX6-2 | Our omission | `5deeb98b` | Support (11), Product (10), by reading | Verified by trace |
| SC-129 | P3 | Long code blocks are slow on macOS 15: about 0.3 s for one more word in 32 KB while it grows, and about 4 s in a finished block | GitHub's runs; Performance (07) and QA (05) | Older | `3c30d5f8` | QA (05), from GitHub's times on macOS 15.8.3; Performance (07), on macOS 27 | Verified |
| SC-130 | P3 | The pause that protects against quick clicks did not know when the page itself moved the cards | SEC-C26 | Older | `5deeb98b`, in part | CISO (04), by reading: the reported cases are corrected | Open: a smaller part is not corrected |
| SC-131 | P3 | On macOS 15 a new request moved the page by 27 points for someone reading back | GitHub's run on `3c30d5f8`; QA-C12 | Not recorded; the test was new | `48d150db`, after two corrections that failed | QA (05), in a program of its own; Principal Engineer (03), as reported. The test passed on macOS 15.8.3 | Verified |
| SC-132 | P2 | Before macOS 27, an automatic scroll in the same update as a new message could make SwiftUI lay out the page forever | Principal Engineer, no number | Our correction: `5deeb98b`. Never released | `986f11f4` | Reliability (08), by reading; Principal Engineer (03), as reported by the coordinator | Verified by trace |
| SC-133 | P3 | The way back from SC-131 undid a jump, or the scroll to a message the person had just sent | QA-C13 | Our correction: `a9fb5169`. Never released | `986f11f4` | QA (05), in a program of its own | Verified |
| SC-134 | P3 | While a reply grew, small steps down were taken back, and a row that left again moved the page by 27 points | QA-C14; Principal Engineer P3-1 and P3-2 | Our correction: `48d150db`, by QA's test. Never released | `80f1a50a` | QA (05), in a program of its own; Principal Engineer (03), as reported | Verified |
| SC-135 | P3 | Before macOS 27, two scrolls to the end could cross, and the room then stopped following a reply | GitHub's runs on `48d150db` and `e180b3fe`; QA-C17 | Our follower for macOS 15. Never released | `e8b44c0a`, `e180b3fe`; the rest in `56372a6c` | QA (05), in a program of its own | Verified |
| SC-136 | P3 | On macOS 15 a person's first small scroll up was taken back | GitHub's run on `e8b44c0a` | Our correction: `e8b44c0a`. Never released | `e180b3fe` | QA (05), in a program of its own. Its test passed on macOS 15.8.3 | Verified |
| SC-137 | P3 | Before macOS 27, the page could land one point higher while a new line was coming, and the room then stopped following. In the failed runs it stayed 390 and 541 points from the end | GitHub's run on `cad1c172` | Our correction: `56372a6c`, by QA's reading. Never released | `7ad464d2` | QA (05), UX (06), CTO (02), Reliability (08), by reading; Principal Engineer, as reported. The test passed 20 times out of 20 on macOS 15.8.3 | Verified by trace |
| SC-138 | P3 | The program that runs the app tests ended early, twice, without a failure and with exit status 0 | The local checks `final24` and `final28` | Unknown | None. The checks now refuse such a run | No correction to check | Open: the cause is unknown |
| SC-139 | P4 | A test failed on GitHub's macOS 15: `anOlderScrollToTheEndDoesNotStopFollowing`, the case 0. It read the page's place too early | GitHub's run 51491961467 on `9568e8fb`, shipped style | Our test, added in `7ad464d2` | `fc80c2c8`, only the test | Chief (20), by reading the log and the correction. The test passed on macOS 15.8.3 | Verified by trace |
| SC-140 | P3 (raised from P4 by the Chief) | 3.0.2 moves a library to format 8 when it first opens it, and the public 3.0.0 (build 879) and 3.0.1 (build 885) then refuse it. The changelog, README's update steps and the guide did not say that going back needs a copy made before the update | The coordinator's check of the first start | Format 8 is older than this review | `9e597594`. The first try, `4e654060`, was wrong | Support (11), by reading. The Chief (20) read the texts against the source | Verified by trace |
| SC-141 | P3 | 3.0.1 calls an intact, newer library damaged, and its main button moves it aside | Support | Older than this review; in the public 3.0.1 | `f1d92550`, of 19 December | Chief (20), by reading. `newerLibraryOffersUpdateWithoutMovingFiles` passed in `final31` | Verified by trace: closed in the source |
| SC-142 | P4 | Missing instructions after moving a newer library aside | Support (11), Chief (20) | Older than this review | README and guide in `d83944eb` | Codex executed [two recovery trials](SC-142/README.md) and wrote the guide | Closed by owner direction |
| SC-143 | P4 | The release page of 3.0.2 doesn't name the button, and its links lead to the texts of the tag `v3.0.2`, which stay uncorrected | Support's check of SC-140; ruled by the Chief (20) | The publication of 3.0.2 | The release page's text, changed twice on 24 December: the warning, then the links. No commit | Support (11) and the Chief (20), by reading the live text | Verified by trace |
| SC-144 | P4 | The release page of 3.0.2 says to drag the new version to Applications, and only then to keep a copy of the library folder | Support's check of SC-143; ruled by the Chief (20) | The publication of 3.0.2 | The release page's text, 24 December. No commit. The first wording, the Chief's, left out "before you update" | Support (11) the first wording, the Chief (20) the final one, by reading the live text | Verified by trace |
| UX-C9 | P3 | When ShadowCode declined a request itself, the room said nothing, and a task that ended because of it said that the person had denied it | UX | Older | `a0c2166a`, `cb4a3862` | UX (06), by reading. QA (05) ran the first part; the Chief ran it with an agent connection | Verified |
| PSE-R3-1 | P2 | Files with unusual spaces in their names, such as screenshots, counted as outside the project | Principal Engineer | Our correction: SC-100 | `f1af426f` | Principal Engineer (03) | Verified |
| PSE-R3-2 | P3 | An approval could be recorded although the agent was told no | Principal Engineer | Left over from SC-108 | `5330c0f1` | Principal Engineer (03), Reliability (08) | Verified |
| PSE-R3-3 | P3 | For up to 5 seconds after the library recovered, a new request could be refused unseen | Principal Engineer | Left over from SC-108 | `c75d5707` | Principal Engineer (03), Reliability (08) | Verified |
| PSE-R3-4 | P3 | Remember failed with a tab or Windows line endings | Principal Engineer | Older | `467218aa` | Principal Engineer (03) | Verified |
| SEC-C15 | P2 | Pi reads outside the project without asking | CISO | Older | See SC-100 | CISO (04) | Counted under SC-100 |
| SEC-C16 | P2 | A write outside the project can be approved | CISO | Older | See SC-100 | CISO (04) | Counted under SC-100 |
| SEC-C17 | P3 | Deleted rooms stay in library copies | CISO | Our correction: SC-018 | See SC-102 | CISO (04) | Counted under SC-102 |
| SEC-C18 | P2 | A card could name the wrong file, or call a file new that would be replaced | CISO | Older | `9ab0bd76`, `53c4e20d`, `e90855c8`, `00c68ba3` | CISO (04) | Verified |
| SEC-C19 | P4 | Pi could read from a neighbouring folder with nearly the same name | CISO | Older | `5a8b5a3c` | CISO (04) | Verified |
| SEC-C20 | P2 | Pi's card could show one change while Pi made another | CISO | Older | `2bbd977f` | CISO (04) | Verified |
| CPO-C9 | P3 | A known folder got a second project when its path was written another way | Product | Older | `75626722` | Product (10), Reliability (08) | Verified |
| CPO-C10 | P3 | A link that was pointed elsewhere could open another folder's project and memories | Product | Our correction: CPO-C9 | `68134c44` | Product (10) | Verified |
| CPO-C11 | P3 | The removal steps left some settings behind without saying so | Product | Older | `68134c44` | Product (10) | Verified |
| SRE-C8, CTO-C7 | P3 | Opening a folder made every save wait for the slowest project drive | Reliability, CTO | Our correction: CPO-C9 | `10449dff` | Reliability (08); CTO (02) by trace | Verified |
| PERF-C9 | P3 | Search missed whole words in Burmese, Kannada and Sinhala | Performance | Our correction: SC-105 | `e1c34487` | Performance (07) | Verified |
| PERF-C10 | P4 | Approval cards and long rooms wait for a running search | Performance | Our correction: SC-105 | None | Not corrected | Open |
| PERF-C11 | P4 | An unfinished code block can lose its colour once | Performance | Our correction: SC-107 | None | Not corrected | Open |
| PERF-C12 | P4 | A few Kannada and Sinhala words are missed when two forms of a letter are mixed | Performance | Our correction: what is left of PERF-C9 | None | Not corrected | Open |
| A11Y-R3-1 | P3 | A result that arrived behind another app was never spoken | Accessibility | Older | `17abb758` | Accessibility (09) | Verified |
| A11Y-R3-2 | P3 | Larger instructions and a request's title were too faint in light mode | Accessibility | Older | `e8439a8c` | Accessibility (09) | Verified |
| A11Y-R3-3 | P3 | With Increase Contrast, some words got harder to read | Accessibility | Our correction: SC-035's inks had no value for that setting | `9999bd38` | Accessibility (09), with simulated settings | Verified |
| A11Y-R4-1 | P3 | Explanations on empty pages were too faint in light mode | Accessibility | Older | `f1d63f72`, `c81962b8` | Accessibility (09) | Verified |
| A11Y-R4-2 | P4 | Numbers in a Quick Chat code block are 4.26:1 in dark mode with Increase Contrast | Accessibility | Not caused by the new inks | None | Not corrected | Open |
| A11Y-R4-3 | P3 | Five more sentences were too faint in light mode | Accessibility | Older | `dd54dc81` | Accessibility (09) | Verified |
| CX-R3-1 | P3 | Locate was offered for OpenClaw and nanobot, where it couldn't work | Support | Our correction: SC-114 | `7f7d0390` | Support (11) | Verified |
| CX-R3-2 | P3 | Another agent's program could pass as this agent | Support | Older in Add Agent; Locate added a second way | `4274fb13` | Support (11), CISO (04) | Verified |
| PERF-C13, SRE-C9 | P3 | A small request could load any amount of file text into one card | Performance, Reliability | Older for deleted files. SEC-C18's correction added it for replaced files | `fbc0b89f` | Performance (07), Reliability (08) | Verified |
| PERF-C14 | P4 | Reading the list of approvals takes 5 to 8 times as long | Performance | Our correction: SC-071, `7b065800` | None | Not corrected | Open |
| PERF-C15 | P3 | A request that named hundreds of files took seconds to check | Performance | Our correction: `fbc0b89f` | `0e2ca9aa` | Performance (07) | Verified |
| PERF-C16 | P4 | A preview of "replace all" became slower | Performance | Our correction: `fbc0b89f` | `0e2ca9aa`, `2690ef3f` | Performance (07) | Verified |
| SRE-C10 | P3 | Any number of cards can wait in memory, each with up to 8 MB of text | Reliability | Older | None | The CISO and CTO agree that it can wait | Open |
| PSE-R4-1 | P2 | A card for a move didn't say that it may replace an existing file | Principal Engineer | Older | `fbc0b89f`, `2690ef3f` | Principal Engineer (03) | Verified |
| PSE-R4-2 | P2 | A card for "replace all" could show fewer changes than were requested | Principal Engineer | Our correction: `fbc0b89f` | `2690ef3f` | Principal Engineer (03) | Verified |
| PSE-X2 | P3 | An edit that named only where the file goes gave no warning about replacing | Principal Engineer | Our correction: `2690ef3f` | `8a129e64` | Principal Engineer (03), CISO (04) | Verified |
| PSE-X3 | P4 | A move of a file to its own name gave a needless warning | Principal Engineer | Our correction: `2690ef3f` | `8a129e64` | Principal Engineer (03), CISO (04) | Verified |
| SEC-C21 | P2 | A very long path was cut, so the card could name another file | CISO | Older | `95a7fdc8` | CISO (04), Principal Engineer (03) | Verified |
| SEC-C22 | P2 | ShadowCode's notes about files, such as moves, could be cut from a card that could still be approved | CISO | Older | `95a7fdc8` | CISO (04), Principal Engineer (03) | Verified |
| SEC-C23 | P2 | A command's card didn't show the folder the command runs in | CISO | Older | `94074667`, `8a129e64` | CISO (04), Principal Engineer (03) | Verified |
| CTO-C8 | P3 | Command cards from Pi and Open Interpreter could leave out the folder, although the guide said that every card names it or says it is unknown | CTO; UX noted it as P4 | Older | `dcbed274` | Principal Engineer (03), by running; CTO (02) by trace | Verified |
| CX-R4-1 | P3 | The release notes said that the room reports every refusal, which was untrue for nanobot | Support | Our correction: UX-C9 | `fbc0b89f` | Support (11), by reading | Verified by trace |
| CX-R4-2 | P3 | An agent file that can't be run was reported as gone | Support, Chief | Our correction: SC-039 | `fbc0b89f` | Support (11), by reading | Verified by trace |
| CX-R4-3 | P3 | nanobot was told that the person declined when nobody did | Support | Older | `fbc0b89f` | Support (11), by reading | Verified by trace |
| CX-R4-4 | P4 | The notice about a refusal gives no next step | Support | Our correction: UX-C9 | None | Not corrected | Open |
| CX-R4-5 | P4 | Some rare refusals by ShadowCode are still not shown in the room | Support | Older | None | Not corrected | Open |
| SEC-C24 | P2 | A request that was neither a command nor a change showed only its title, and plain http was open for goose and Open Interpreter | Coordinator; confirmed and widened by the CISO | Older | `9ccffd78`, `52cb8547` | CISO (04), by running the cards and reading the web settings; tests read by QA (05) | Verified |
| CPO-C12 | P4 | The release notes said that a card for a move always says that a file may be replaced. One kind of move only shows the text | Product | Our correction: PSE-R4-1 | `9ccffd78` | Product (10) and the Chief, by reading | Verified by trace |
| CPO-C13 | P4 | The documents hardly say that a card shows a command's folder | Product | Our omission | `9ccffd78`, `c7cdc2a2` | Product (10) and the Chief, by reading | Verified by trace |
| CPO-C14 | P3 (raised from P4 by the Chief) | A card could name a guessed folder as the one a command runs in | Product | Our correction: SEC-C23, `94074667` | `9ccffd78` | QA (05), Product (10) and the Chief, by reading | Verified by trace |
| CPO-C15 | P4 | The sentence on the web settings of goose and Open Interpreter was unclear and promised a little too much | Product | Our correction: SEC-C24 | `c7cdc2a2` | The Chief, by reading. The text is exactly what Product (10) asked for | Verified by trace |

**Notes**

- **SC-117.** The crash was seen in the test program on macOS 15.8.3. The released 3.0.0 and 3.0.1 contain the same loop. That they crash in normal use is likely from the code, but nobody has run them on macOS 15. SC-117 becomes P0 if the released app is shown unable to open a library there.
- **SC-118.** A test failed on the old code for a reply and for a request, on both ways of scrolling. The records officer has this from UX, who cites the coordinator's logs. `3c30d5f8` changed this code again for SC-127, so the check at `5deeb98b` does not cover its last form.
- **SC-119.** With two short cards on the page, a person at the second could press ⌘Y and approve the first. The CISO read this and did not run it. That the new test failed on the old code is the coordinator's statement. `3c30d5f8` does the same for "Resolve Conflict…" and ⇧⌘C.
- **SC-120.** Nobody has run 3.0.1 on macOS 15. Since 23 December the two release pages and README on `main` have the warning. README now offers 3.0.2.
- **SC-121.** It was reproduced on a small page on macOS 27 and never seen in the real room.
- **SC-126.** By the coordinator's count 25 of 60 runs failed on the way used for macOS 15. The macOS 27 way had the same cause. `aRoomOpenedAtAnOlderMessageStaysThere` also failed once in an app run before the commit of `5deeb98b`. On a very busy Mac a jump can still end about 100 points off, with the message in view (P4).
- **SC-129.** A growing block is now drawn in pieces of 100 lines. Before macOS 27, a finished block over 8 KB has no colours. The tests require less than 60 ms for one more word, and less than 600 ms when a block ends or its room opens. On macOS 15.8.3 the twelve app-test logs from `3c30d5f8` to `e8b44c0a` that were read show 6 to 11 ms, and 300 to 403 ms. At `7ad464d2` it was 8 to 11 ms, and 352 to 456 ms.
- **SC-130, what is left.** Cards can still move without a new pause: in a conversation shorter than the window, when the task strip, a banner or the message field changes height, when a card itself changes height, and for a moment on macOS 15 and 26. One click aimed at a card can then reach its neighbour. A second quick click is still refused, and the keys are not affected. The CISO's reasons for P3 and his suggested correction are in file 19. The Chief: P3, correct this one first. It becomes P2 if anyone shows a click that reaches the wrong card.
- **SC-131.** The first two corrections, `68715032` and `a9fb5169`, expected the window and the page to change by the same number. The output that `a9fb5169` added to the test showed 22 points for the window and then 27 for the page. The checks in the reviewers' programs used scrolls made by hand on macOS 27.
- **SC-121 and SC-132, severity.** The Chief: P2, because both were never released and were shown only in test programs. In a released version, or seen in a real room, each would be a P1.
- **SC-132.** Shown on macOS 27 only, with the way of scrolling used before it. Whether a real macOS 15 freezes is not known. By the coordinator's report the old code hung in the new test in both control styles, and the Principal Engineer could not make the corrected code hang. Reliability closed SC-121 at `3c30d5f8` before this was known.
- **SC-135.** `e8b44c0a` and `e180b3fe` remembered only the last end. At `e180b3fe` GitHub's page fell back to the one before it. `56372a6c` remembers every end of the last half second.
- **SC-136.** macOS 15 says only after the page has moved that a person moved it. The test now sends that notice late too.
- **SC-137.** The app itself aims half a point lower at every other try, and macOS 15 landed a point higher. A move up now has to be more than 1.5 points, unless a scroll or a scroll key was just reported. `56372a6c` had this fault although its GitHub run was green. A first draft of the correction took back a person's steps of 1 point. The tests caught it, and it was never committed.
- **SC-138.** In both cases the main thread ended the program. A normal end comes from another thread. No crash and no kill was found. It did not come back in 18 targeted repeats, two whole repeats, `final29`, `final30` and `final31`. The app's own code has no direct call of `exit` that fits. It was never seen in the app, and it is not excluded. Reliability says that it would be P2 or worse there. **The Chief: P3, open. It may stay for the owner's use, not simply for a release.** If the app itself is ever seen to end like this, it is a P1 and her approval is suspended. File 20 has what a release needs.
- **SC-139.** 50 ms after new rows the page was still at 900, and the test expected 1050. Later it was 31 points from the end, and 181 after five more rows, so in that run the room had stopped following. The Chief's reading: the test read the page at 900, too early, and then moved it to one point above that place. If the app's own scroll had arrived in between, that was a move up of about 150 points, which the app must take for a person's. The coordinator's explanation, that the first scroll was lost, is not proven: it could also have been late. The test keeps no record of what the system reported, so the order of the events is her reading. **Another reviewer should still read the log.** The test now waits up to 0.5 s more, and she calls that correction right. SC-137 opens again if this test, or a room in use, stops following on macOS 15 without such a move.
- **SC-140.** The refusal itself is right: an older version must not write to a format it doesn't know. The move from format 7 to 8 was executed with an empty library. That the older versions refuse format 8 is traced. The Chief first ruled P4. She now says that it was P3 already before the correction, and that her P4 was too low. The correction is on GitHub's `main` since 24 December, and with that SC-140 is closed.
- **SC-141.** 3.0.0 offers only Quit. 3.0.1 also offers **Move Damaged Database Aside…**. Whoever chooses it and opens the app again sees an empty library. Nothing is deleted: the old library stays in the folder under another name. All of this is traced. Nobody ran it. 3.0.1 keeps the fault, so the warnings in the texts stay. The Chief records that she had seen this button on 23 December and did not report it. Support found it.
- **SC-142.** Closed on 24 December after recovery testing. The owner requested closure. The separate count avoids attributing independent verification to the author. Reopen as P3 if a person reports this problem.
- **SC-143.** Since 24 December the page names the button, and its links lead to `main`. They will follow `main` to later versions: see file 20, requirement 7 for the next version.
- **SC-144.** The Chief's first wording told new users too to copy a folder that they don't have. Support found it, and Support's sentence is on the page. It has no number of its own.
- **Known problems in the guide of 3.0.2.** Three are new there: a waiting request can move just before a click (SC-130); a request can leave out part of what an agent sent (the Chief's second and third P3); and on macOS 15 a busy room can jump for a moment and its last line can stay partly out of view (QA-C19 and UX's P4). They stay open.
- **Not explained.** At `e8b44c0a` `aRoomOpensAtTheRequestAskedFor` failed once on macOS 15: the card was 311 points from the top, and the limit is 120. It passed in every later log that was read. At `e180b3fe` `whatArrivesDoesNotMoveSomeoneReadingBack` ended 31 points from the end once, with a limit of 24. Its cause is not proven either. Neither has a number. The Chief: P4 for both. The first becomes P3 if it is seen again. See file 19.
- **Faults on macOS 15 without a number.** GitHub also showed that a room did not stay at its end while a reply grew, that it opened at its end and not at the message asked for, and that quoted text in code had a contrast of 4.48. The first came with this branch, by Product's reading. The second is older and also happened on macOS 27 when a request was waiting. All three are corrected and their tests passed on macOS 15.8.3 at `1690a8c8`. They have no number and no severity, and file 20 does not rule on them one by one.
- **Wrong corrections by the coordinator.** `15-CORRECTION-LOG.md` lists them, up to `56372a6c`. None was released.
- **SC-117, more.** In the same run the tool that draws the app's pictures also crashed, while the Release app was being assembled. A passing run on main on 22 December had the loop too, but drew the pictures one at a time. SC-117 may be closed when both app-test jobs pass on macOS 15 with the product code of `dada19b4`, their logs show that `avatarsAndLogosDoNotContainEachOther` ran and passed there, and the Principal Engineer's verification is in the records. The last of the three is done: it is in file 03. The first two were seen at `d940f244` and `1690a8c8`, but the product had changed since `dada19b4`. They were seen again at `7ad464d2`, and the Chief closed SC-117 on that evidence. It opens again if a crash of this kind is seen again on macOS 15. A failed scrolling test is not a reason to open it.
- **SC-095** was verified by running. Two independent checkers counted stand-in agents: 27, 18, 9, 20 and 9 starts before, none after. The CTO read the change. Commit `9f934e2a` also stops one test file from using a personal OpenRouter key. The owner was asked only about agents and should be told.
- **SC-099** was shown by running with a placeholder key. Two Rust tests in `data_care.rs` fail and print the key when `OPENAI_API_KEY` is set. Nothing is sent and the Mac app is not affected. The correction is one line and needs the owner's permission. Until then, do not run those tests with that variable set.
- **SC-105** made search fast again. The slowness came from SC-059.
- **SEC-C18** is about names that start with "@", patches, and files that a card called new although they would be replaced.
- **SEC-C20** was verified at `2bbd977f`. It is part of `dd54dc81`, whose complete check passed.
- **A11Y-R4-3** was verified at `dd54dc81`. The result is at the end of `09-ACCESSIBILITY-REVIEW.md`.
- **UX-C9** also covered refusals by OpenClaw and Open Interpreter, which the room did not show. Open Interpreter's second refusal, "Change files", has no test.
- The last changes to the customer texts, `a6832dfc`, were verified by Product (10) at `dd54dc81`. The reviewer reported this to the coordinator directly.
- **PSE-R4-1** needed two attempts. After `fbc0b89f` an ACP request could still get past the warning. `2690ef3f` closed both ways.
- **SEC-C23** needed two attempts. After `94074667` a card showed "~" as a folder inside the project. `8a129e64` corrected that.
- **PSE-X2 and PSE-X3** were found by the Principal Engineer. The CISO and the Principal Engineer both checked the correction by running `8a129e64`.
- **CTO-C8** is rated P3 by the CTO and P4 by UX. The CTO found it and closed it by reading. The Principal Engineer ran 18 folder values through the cards of Open Interpreter and ACP agents, and three requests through Pi's. The two gaps left then are corrected in `9ccffd78`: a folder from Open Interpreter that isn't text, and an ACP command that holds only the agent's own text. The Chief had raised the second to P3. A test covers both. QA read the one for the first. The Chief closed the second by reading: the card says that ShadowCode can't read a command in it, and lists the input. It can still be approved, and she accepts that.
- The guide and the release notes changed again after Product's reading. Support read the release notes at `fbc0b89f`, and UX read the guide at `8a129e64`. `dcbed274` then added Pi to one sentence of the guide, and the CTO read that.
- Product then read the texts at `dcbed274` and found CPO-C12 to CPO-C14. `9ccffd78` and `c7cdc2a2` changed the release notes and the guide once more. Product read those texts before `c7cdc2a2` was committed, closed the three and asked for one better sentence, CPO-C15.
- **SEC-C24** was a P3 for the CISO and the Chief at first. The Chief said that it becomes P2 if a supported agent can ask this way to send data. The coordinator found that goose can, through its `read_image` tool. The CISO then ruled P2. He ran 38 requests through the real session code with a scripted agent. No real agent was run, and nobody has seen goose or Open Interpreter start with the new web settings. The Chief calls that missing evidence, not a known defect. It may stay open for the owner's use, but not for a release.
- **CPO-C13:** the suggested sentence is now in the release notes and in the guide's section on Mac file edits.
- **The CISO's check of SEC-C24** left six more P3s without a number. The Chief ruled that all six may stay, two of them to be corrected first. They are in `19-REMAINING-IMPROVEMENTS.md`.

## 2. Fix groups

Each file has one owner. When a defect needs a change in another group's file, that file's owner makes that part. See the hand-off table. Each group adds its own new test files, so that test files do not collide.

| Group | Name | Files it owns | Defects |
|---|---|---|---|
| G1 | Coordinator | `Coordinator/Coordinator.swift`, `Coordinator/DeadlineScheduler.swift`, `Domain/EditConflict.swift` | SC-001, SC-002, SC-003, SC-011, SC-012, SC-013, SC-014, SC-015, SC-016, SC-017, SC-047, SC-053, SC-055, SC-056, SC-057, SC-066 |
| G2 | Library storage | `Persistence/*`, `Coordinator/Storage.swift` | SC-018, SC-021, SC-051, SC-059, SC-069, SC-071 |
| G3 | Agent adapters | `Adapters/**`, `Support/Redactor.swift` | SC-006, SC-019, SC-020, SC-022, SC-023, SC-054, SC-058, SC-067, SC-070 |
| G4 | App state, sidebar, memory and projects | `Model/AppModel.swift`, `Views/RootView.swift`, `Views/SidebarView.swift`, `Views/WorkspaceViews.swift`, `Views/ActivityInboxMemory.swift` | SC-004, SC-005, SC-029, SC-030, SC-040, SC-041, SC-048, SC-052 |
| G5 | Room, approval card and accessibility | `Views/InspectorView.swift`, `Views/RoomView.swift`, `Views/Composer.swift`, `Views/MarkdownView.swift`, `Views/Companion.swift`, `Model/Notifications.swift`, and new files for the announcer and the shared inks | SC-007, SC-010, SC-031, SC-032, SC-033, SC-034, SC-035, SC-036, SC-037, SC-049, SC-050, SC-073, SC-074 |
| G6 | Setup, agents, models and Settings | `Views/OnboardingView.swift`, `Views/AddAgentWizard.swift`, `Views/AgentsView.swift`, `Views/ModelsView.swift`, `Views/SettingsView.swift`, `Views/RuntimeInstallPanel.swift`, `Views/GrokBotSetupView.swift`, `Model/OnboardingModel.swift`, `Model/WorkspaceSetupAction.swift`, `Domain/Models.swift`, `Inference/*`, `Process/ManagedProcess.swift`, and tests `OnboardingTests.swift` and `AgentDirectoryTests.swift` | SC-008, SC-009, SC-024, SC-025, SC-026, SC-038, SC-039, SC-068, SC-072, SC-075, SC-076 |
| G7 | Help, menus and documents | `README.md`, `SECURITY.md`, `CONTRIBUTING.md`, `docs/*`, `.ai-learning/KNOWN_ISSUES.md`, `macos/Resources/Help.html`, `ShadowCodeScene.swift` | SC-027, SC-028, SC-063, SC-064, SC-065 |
| G8 | Build, licensing, CI and test evidence | `macos/scripts/*`, `macos/THIRD_PARTY_NOTICES.md`, `.github/workflows/ci.yml`, `SnapshotTests.swift`, `OpenInterpreterTests.swift` | SC-042, SC-043, SC-044, SC-045, SC-046, SC-060, SC-061, SC-062 |

SC-077 to SC-080 were added later. SC-079 was corrected by the G1 engineer. SC-077 and SC-080 were corrected by the engineer for G4 and G5. Later findings are in section 1b and have no group here.

In this table, `Coordinator`, `Persistence`, `Adapters`, `Support`, `Domain`, `Inference` and `Process` are folders in `macos/Sources/ShadowCodeKit/`. `Model`, `Views` and `ShadowCodeScene.swift` are in `macos/Sources/ShadowCodeApp/`.

### Hand-offs between groups

| File owner | Part to make for another group | Defect |
|---|---|---|
| G1 | Withdrawal callback into `withdrawApproval(askID:)` | SC-070, SC-023 |
| G1 | Hold and pass the live command text while a card waits | SC-020 |
| G1 | Agent state and the check behind Check Again | SC-039 |
| G1 | Agent folder removal, project removal, message with a next step | SC-068, SC-040, SC-075 |
| G2 | Completion record, created with `IF NOT EXISTS` | SC-003 |
| G2 | `deleteWorkspace` also removes conflict-resolution records | SC-040 |
| G4 | Countdown value in the delete banner, palette announcements | SC-036, SC-037 |
| G4 | Deletion dialog wording, failed deletion check | SC-021, SC-075 |
| G4 | Model-installed event for setup, app-side approval options | SC-026, SC-066 |
| G5 | Consent text at `InspectorView.swift:435`, live text on the card | SC-008, SC-020 |
| G5 | The room view, if timing marks point there | SC-048 |
| G6 | Attachment field in `Draft` | SC-031 |
| G6 | Shared inks in its own views, Add Agent announcements | SC-035, SC-010 |
| G6 | Build number and the sentence beside Export Diagnostics | SC-027 |
| G7 | README and Help text | SC-008, SC-025, SC-032, SC-034, SC-067, SC-042 |
| G7 | Restore on the damage screen, Edit menu item | SC-018, SC-029 |
| G7 | Known-issues note, guide line on reconnecting | SC-023, SC-039 |

### Order inside G1 (Coordinator)

The Chief ruled this order. The CTO, the Principal Engineer and Performance support its main points.

1. **Group B, what Retry repeats:** SC-003 and SC-015. It lands before or with SC-011.
   - Approval is never proof of completion.
   - Skip a file only on a whole-file match with an approved full-file text, or on a completion record written when the turn settled.
   - Commands always ask again. Joined preview fragments are never proof.
   - Regenerate drops `dependencies` and keeps `revisionOf`.
2. **Group A, how a turn ends, one change:** SC-002, SC-013, SC-011, SC-014. It also covers SC-047.
   - Replace `stopRequested` and the run-local `budgetReason` with one end request per task. Set it before any await. The first cause wins.
   - Stop and all three limits call one `requestEnd` routine. It records the cause, answers any waiting approval with nil, cancels the session, calls `expireApprovals(taskID:)`, and schedules the 10-second fallback once. The fallback closes only that task's session.
   - One settle routine serves the finish, no-finish and catch paths, in this order: already ended; recorded cause; denied, as today; cut short, refused, unknown, or "cancelled" with no request is Failed with a plain explanation; otherwise Done.
   - Every early return in `requestApproval` expires its card.
   - `decide` refuses once an end request exists, checked again immediately before the write.
   - If a save fails, keep the outcome in memory and retry. Stop settles a running task directly only when no live run exists. Shutdown keeps its own path.
3. **SC-017**, because it touches the same deadline.

Performance asks for the indexes in SC-051 (G2) to land with SC-002 and SC-003.

These are independent and may land at any time: SC-012, SC-001, SC-016, SC-053.

No reviewer placed SC-066, SC-055, SC-056, SC-057 or the G1 hand-offs. The records officer suggests making them after Group A, because SC-066 and the withdrawal callback touch the same approval code. SC-056 and SC-057 change the same function and should be made together.

### Order elsewhere

- G3: SC-070 and SC-023 are one change. SC-006 and SC-019 both change the ACP preview code.
- G5: SC-010 supplies the announcer that SC-037 uses. SC-034 and SC-007 change the same shortcuts. SC-035 supplies the inks that G6 uses.
- G6: SC-008 and SC-024 are one change. SC-009 and SC-026 edit the same two screens, so one person should make both. SC-038 points at the action from SC-039.
- G8: SC-045 comes before new images for SC-061. SC-043 is a hard gate on giving the app to anyone else.

## 3. Defects


### P1

#### SC-001 · Duplicating a room with a long name hangs the coordinator

- **Reviewers and original IDs:** Principal Engineer, QA. PSE-C1, QA-C1.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Reliability, hang
- **Description:** The copy name gets a number, and the whole name is then cut to 80 characters. The number is cut off, so the loop tests the same name forever.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Support/PathGuard.swift`
- **Lines:** Coordinator.swift 305-318; PathGuard.swift 80-94
- **Evidence:**
  - Executed (QA): An 80-character title never finished its first copy. A 76-character title never finished its second. Each run was stopped after 15 seconds. A 40-character title copied three times normally.
  - Executed (Principal Engineer): The call was still running after 5 seconds and had used 4 seconds of CPU.
  - Executed (CTO): In a standalone copy of the loop, 80 characters hangs on copy 1, 75 to 78 on copy 2, 73 on copy 11 and 72 on copy 100. 74 and 79 do not hang. They create rooms with identical names, because the trailing space is trimmed on save.
- **Reproduction:** Give a room an 80-character name. Choose Duplicate Setup.
- **Expected:** A copy with a unique name within 80 characters.
- **Actual:** An endless loop inside the coordinator actor. At 74 and 79 characters, later copies share a name.
- **Customer impact:** Sending, approving, stopping and quitting all wait. The customer must force quit.
- **Root cause:** The suffix is added before the cut, and the comparison uses the untrimmed name.
- **Recommended correction:** Reserve room for the actual suffix each time. Shorten the base, trim it, add the suffix, then compare the trimmed name.
- **Limits on the fix:** Must not assume a one-digit number.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5612634b`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Duplicate rooms with names of 72, 73, 74, 75, 78, 79 and 80 characters, including multi-byte characters, with a time limit. Make enough copies to reach each failure. Require unique names within the limit.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. Principal Engineer (03), Reliability (08).

#### SC-002 · Stop with an approval card open leaves a dead card or a false failure

- **Reviewers and original IDs:** Principal Engineer. The CTO added a second path. PSE-C2.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Workflow, task state
- **Description:** Stop answers the waiting request but does not expire the stored card. The finish path also ignores that the person asked to stop.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** Coordinator.swift 1050-1077, 1463-1494, 1570-1655, 1677-1693; Store.swift 1327-1342
- **Evidence:**
  - Executed (Principal Engineer): Agent reports "cancelled": the task is Stopped, but the card stays pending. Approve and Deny both fail with "A task can't go from Stopped to Running." It was still pending 3 seconds after its expiry time.
  - Executed (Principal Engineer): Agent ends its turn normally: the task is Failed, with "A task can't go from Waiting for approval to Done." No file was written in either case.
  - Traced (CTO): If Stop arrives while a card is being opened, the early nil answer returns without expiring the card (lines 1598-1602 and 1614-1618).
  - Traced (Performance): The time limit also sets the stop flag, so a wrong check order would label a time limit as a user stop.
- **Reproduction:** Ask an agent for an edit. Wait for the card. Press Stop.
- **Expected:** The task is Stopped and the card is gone.
- **Actual:** A card nobody can answer, or a false failure message.
- **Customer impact:** The dead card counts in the inbox, sidebar and "waiting for you" status until relaunch.
- **Root cause:** Stop and the time limit have drifted apart. Only the time limit expires cards.
- **Recommended correction:** Follow the Chief's Group A design, listed under G1. Record the cause, answer the waiter with nil, cancel the session, then call `expireApprovals(taskID:)`. Every early return in `requestApproval` expires its card. `decide` refuses once an end request exists, checked again immediately before the write.
- **Limits on the fix:** Must not expire cards before answering the waiter, as first proposed: an approval already saved could reach the agent after Stop. Must not use `expireApproval(_:)`, which moves the task back to Running. Must not show a limit as "Stopped by you".
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5bdd2ee8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** One table test: Stop, time, turn and token limits and quit, each with and without an open card, with cooperative and uncooperative agents, and with failing writes. Check task, cards, queue, process and message. Add Stop while a card opens, and Approve against Stop with no file write after Stop.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Principal Engineer (03), QA (05).

#### SC-003 · Retry refuses an approved action that never happened and calls it completed

- **Reviewers and original IDs:** Principal Engineer, Chief. PSE-C3, CARO-C1.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Recovery, incorrect result
- **Description:** Retry treats every approved request from an earlier attempt as completed work.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawToolPreview.swift`, `macos/Tests/ShadowCodeKitTests/CrucibleR6Tests.swift`
- **Lines:** Coordinator.swift 992-1051, 1613-1635; OpenClawToolPreview.swift 32-33; CrucibleR6Tests.swift 113-142
- **Evidence:**
  - Executed (Principal Engineer): Edit approved, agent died before writing, Retry pressed: no card, edit denied, file missing, task Done.
  - Executed (Chief): Same result. Activity said "Skipped duplicate action already completed before interruption: write_file: out.txt". An approved `npm test` command was refused the same way.
  - Traced (CTO): The existing duplicate test changes the file after completion, then requires Retry to leave it alone. A rule that accepts only a current file match would break that test.
  - Traced (Performance): Some cards hold only a fragment of a file, so "file contains the approved text" can match by chance, or always match for a deletion.
  - Traced (Principal Engineer): Tool calls and approvals share no ID.
- **Reproduction:** Approve an edit. Kill the agent before it writes. Press Retry.
- **Expected:** A new card, or the edit applied.
- **Actual:** No card. The edit is denied, the file is missing and the task can end as Done.
- **Customer impact:** The approved change is lost and the record says it happened. Retry repeats the refusal.
- **Root cause:** `completedPredecessorActions` reads state `approved` as completion. The approval is saved before the agent acts.
- **Recommended correction:** Skip a file only if the whole file equals an approved full-file text, or a completion record written when the turn settled says so. Otherwise show the card and mention the earlier approval. Commands always ask again. Add the record with `IF NOT EXISTS`. Reword the recovery note. Read the file off the coordinator, with a size limit.
- **Limits on the fix:** Must not treat approval as completion. Must not treat joined preview fragments as proof. Must not rely on a current match alone. Must not approve the repeated action automatically. Must not raise `user_version`. Must not weaken the existing duplicate test.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commits `ef1c07b0`, `96c72cfe`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Approve, then kill before the write, for an edit and for a command. Require a card on Retry, and require that approving it writes the file. Add app quit between approval and action. Keep the completed-duplicate test in `CrucibleR6Tests.swift` unchanged.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Principal Engineer (03), Reliability (08).

#### SC-004 · An edited message still goes to the agent that was removed

- **Reviewers and original IDs:** QA. QA-C2.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Wrong recipient
- **Description:** Editing a message always adds the original recipients to the new ones.
- **Files:** `macos/Sources/ShadowCodeApp/Model/AppModel.swift`
- **Lines:** AppModel.swift 921-923
- **Evidence:**
  - Executed (QA): "@Ada review the plan" was edited to "@Bob review the plan". Tasks were created for both. After Ada left, editing to "@Bob only you" failed with "A selected agent left this room. Review the recipients before sending again."
- **Reproduction:** Send a message to one agent. Edit it to name another agent.
- **Expected:** The edited text decides the recipients.
- **Actual:** Both agents get a task. If the first has left, the message can never be edited.
- **Customer impact:** An agent the customer removed does the work and may ask to change files.
- **Root cause:** `editMessage` passes the stored `message.mentions` unchanged. The composer filters its mentions, but the edit path does not.
- **Recommended correction:** Keep only stored mentions whose agent name is still in the new text. Use the same filter as the composer.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Edit A to B, remove the only mention, and edit after A has left. Check the recipients each time.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. Principal Engineer (03), QA (05).

#### SC-005 · The Memory page only shows the oldest project

- **Reviewers and original IDs:** Support. CX-C1.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Wrong result
- **Description:** Without a selected room, the current project falls back to the first project created. Memory is never a room.
- **Files:** `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeApp/Views/ActivityInboxMemory.swift`, `macos/Sources/ShadowCodeApp/Views/WorkspaceViews.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** AppModel.swift 88-89, 278-281, 682-684, 1120-1125; ActivityInboxMemory.swift 380-387, 452-458; WorkspaceViews.swift 95-97; Store.swift 347-348
- **Evidence:**
  - Executed (Support): With projects A and B and a note stored in B: "Memory page project: ProjectA | records shown: 0", then "stored in B: 1 state: needsReview".
  - Traced (Support): New Memory on that page saves to the wrong project. Search results lead to the same dead end.
- **Reproduction:** Open project A, then B. In B's room choose Remember on a message.
- **Expected:** Memory opens on B with the note awaiting review.
- **Actual:** Memory opens on A with "Nothing remembered yet".
- **Customer impact:** With two or more projects, notes for all but the oldest cannot be reviewed, edited, exported or deleted. Unreviewed notes never reach agents.
- **Root cause:** The project shown is derived from the room selection.
- **Recommended correction:** Store a memory project ID. Set it from the last room, from Remember and from search results. Load that project's records on entry. Add a project picker.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Repeat the reproduction, then test search, New Memory, review, export and delete in project B.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. QA (05), Support (11).

#### SC-006 · Files after the first 20 are dropped from the card and from the outside-project check

- **Reviewers and original IDs:** CISO. SEC-C1.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Approval enforcement
- **Description:** A display limit is applied to the data used for enforcement. A dropped file outside the project no longer blocks approval.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawToolPreview.swift`, `macos/Sources/ShadowCodeKit/Adapters/ACPSession.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenInterpreter/AppServerSession.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`
- **Lines:** OpenClawToolPreview.swift 49-52, 107; ACPSession.swift 220; AppServerSession.swift 287; Coordinator.swift 1683; InspectorView.swift 118, 176, 216
- **Evidence:**
  - Executed (CISO): A 21-file patch gave 20 previews. None was marked outside, although file 21 was. A one-file control was marked outside.
  - Traced (CISO): The disabled button and the final check both test only `approval.diffs`. The general ACP path cuts at 20 with no note. Whether OpenClaw itself then refuses the write was not tested. Correction to Round 1: the OpenClaw title does count the extra files, but does not show them.
- **Reproduction:** Build a patch with 20 project files and one file outside. Inspect the card data.
- **Expected:** Every file is shown and the request can only be denied.
- **Actual:** 20 inside files are shown and the request can be approved.
- **Customer impact:** A person can approve changes they were not shown, against an "Always on" promise in Settings.
- **Root cause:** The data is trimmed before the outside check runs.
- **Recommended correction:** Remove `prefix(20)` from the OpenClaw diffs and the ACP content loop. Have the patch parser report whether it consumed everything. Deny if it passed 20,000 lines or met a line it does not recognize. Deny a multi-file request if any change has no path, including in Open Interpreter.
- **Limits on the fix:** Must not compute "outside" only for the interface. Must not add "and N more" while leaving Approve on. Must not refuse legal blank context lines or the end-of-file marker. No database or button change is needed.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commit `65ac0481`. See `15-CORRECTION-LOG.md`.
- **Verification method:** 21 files with only the last outside, through `Coordinator.decide`, for OpenClaw and ACP: approval must be impossible. 21 inside files must all show and be approvable.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. CISO (04), QA (05).

#### SC-007 · Holding Command-Y approves several requests

- **Reviewers and original IDs:** Accessibility. A11Y-C8 (new in cross-examination).
- **Severity:** P1. Accessibility first rated P2 and asked for confirmation. The Chief re-rated to P1 after reproducing it in the product's own view.
- **Category:** Approval safety, keyboard
- **Description:** The shortcut has no repeat check. When the first card is answered, the next card becomes first and takes the shortcut.
- **Files:** `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`, `macos/Sources/ShadowCodeApp/Views/RoomView.swift`, `macos/Sources/ShadowCodeApp/Views/ActivityInboxMemory.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** InspectorView.swift 171-176; RoomView.swift 239-240; ActivityInboxMemory.swift 315-323; Coordinator.swift 1677-1693
- **Evidence:**
  - Executed (Accessibility): A fixture with the same structure and three waiting cards approved all three from one held press.
  - Executed (Chief): Real `RootView`, `AppModel` and `Coordinator`, scripted agents, three waiting commands. One press approved 1. One press plus 7 repeats approved 3 of 3 in the Inbox and 2 of 3 in a room. Limits: one run per case, synthetic events. Why the third room card escaped is not known, and it is not protection.
- **Reproduction:** With three requests waiting, hold Command-Y in the Inbox.
- **Expected:** One decision.
- **Actual:** All three are approved.
- **Customer impact:** One held key approves commands nobody was asked about individually, in the Inbox across rooms. Commands cannot be undone.
- **Root cause:** Repeated key events are accepted, and a newly promoted card is live at once.
- **Recommended correction:** Ignore repeats for Approve and Deny. Require a fresh press for a newly promoted card. The guard should also stop a quick double press landing on a card that has only just appeared.
- **Limits on the fix:** Must not remove the shortcut. Must not add a confirmation.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `c4d59fa7`, `a8187f53`, `f765bb91`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Three cards, one press plus seven repeats, exactly one decision, in the Inbox and in a room.
- **Independent verifier:** CISO (04)
- **Final result:** VERIFIED. UX (06), Accessibility (09).

#### SC-008 · The app says Supervised agents always ask before commands, but Hermes may not

- **Reviewers and original IDs:** Product, CISO, Support. CPO-C1, SEC-C5, CX-C6.
- **Severity:** P1. CPO-C1 was P1. SEC-C5 and CX-C6 were P2. The CISO and Support re-rated theirs to P1, and UX upheld P1. Product re-rated its own to P2. The Chief ruled P1, one item.
- **Category:** Trust, consent wording
- **Description:** Consent text promises a request before every command and file change. Settings says Hermes runs commands it does not consider dangerous without asking, unsandboxed.
- **Files:** `macos/Sources/ShadowCodeKit/Domain/Models.swift`, `macos/Sources/ShadowCodeApp/Views/AgentsView.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`, `macos/Sources/ShadowCodeApp/Views/AddAgentWizard.swift`, `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`, `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift`, `macos/Sources/ShadowCodeKit/Adapters/HermesAdapter.swift`, `README.md`, `macos/Resources/Help.html`
- **Lines:** Models.swift 127; AgentsView.swift 217, 223; SettingsView.swift 203, 211; AddAgentWizard.swift 321, 326-329; InspectorView.swift 435; OnboardingView.swift 95; HermesAdapter.swift 101; README.md 85-90; Help.html 31, 43
- **Evidence:**
  - Traced (Product): The Supervised text says "Asks you before it changes a file, runs a command or uses the network. You decide each request." Allowing commands adds the `terminal` toolset. Hermes was not run.
  - Traced (CISO): The false text sits beside the control that grants access. The "Always on" line and Help's web sentence are false too when Hermes commands are on.
  - Traced (UX): `InspectorView.swift:435` and the wizard's generic text are also wrong with commands allowed. The profile caption does say Hermes asks before commands it considers dangerous. Hermes is preselected only when it is already installed.
  - Traced (Support): Onboarding promises "every change waits for your approval".
  - Traced (Product): Mitigation: commands are off by default, and Add Agent and Settings both state the exception.
  - Traced (Chief): Someone who turns commands on in an existing profile never sees the accurate text.
- **Reproduction:** Open a Hermes profile, keep Supervised and allow commands. Compare the captions with Settings, Permissions.
- **Expected:** One accurate statement wherever consent is given.
- **Actual:** Contradictory statements, with the reassuring one beside the per-agent control.
- **Customer impact:** A person can grant unsandboxed command access while believing every command and change will be shown.
- **Root cause:** Generic autonomy text ignores how each adapter behaves.
- **Recommended correction:** Use one accurate sentence per agent kind and command setting in the profile, Settings, wizard, inspector, onboarding, README and Help. Say that a Hermes command can change files and use the network without a card. Text alone closes this defect. Make it in the same change as SC-024.
- **Limits on the fix:** Must not weaken the wording for agents that do ask. Must not claim Hermes now asks for everything. Must not turn commands on by default. Must not add a dialog.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `8af52193`, `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** For Hermes with commands allowed, assert on each screen that no text promises approval for every command or file change. Compare each agent kind's text with a shared table of real behavior. Check README and Help for the Hermes exception.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. CISO (04), Product (10).

#### SC-009 · Setup recommends a 2.5 GB model that an 8 GB Mac cannot load

- **Reviewers and original IDs:** Product. CPO-C2.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Onboarding
- **Description:** The recommendation falls back to the smallest model even when nothing fits.
- **Files:** `macos/Sources/ShadowCodeKit/Inference/ModelCatalog.swift`, `macos/Sources/ShadowCodeKit/Inference/InferenceProvider.swift`, `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift`, `macos/Sources/ShadowCodeApp/Model/OnboardingModel.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`, `macos/Tests/ShadowCodeKitTests/AgentDirectoryTests.swift`, `macos/Tests/ShadowCodeAppTests/OnboardingTests.swift`
- **Lines:** ModelCatalog.swift 80-84, 92-98; InferenceProvider.swift 140-143; OnboardingView.swift 229, 235, 251, 261, 342; OnboardingModel.swift 137; SettingsView.swift 116; AgentDirectoryTests.swift 95; OnboardingTests.swift 134
- **Evidence:**
  - Executed (Product): At 8 GB the budget is 0 GiB, the model needs 7.68 GiB and the fit is `tooLarge`. It is still recommended. 16 GB is `tight`. 18, 24 and 32 GB fit.
  - Traced (Product): The slider stops at 4 GB, so the error's advice to raise the limit cannot work.
- **Reproduction:** On 8 GB, choose any local agent in setup.
- **Expected:** Setup says before the download that local agents need more memory.
- **Actual:** "Recommended for this Mac" and a download that is then refused.
- **Customer impact:** The local workflow is unavailable on a supported Mac after the customer has done the most work. README documents the memory need, but setup contradicts it.
- **Root cause:** The fallback ignores fit, and setup omits the fit label.
- **Recommended correction:** Return no recommendation when the only result is `tooLarge`. Replace the card with one plain message: local agents need more memory, go Back to choose Grok, or continue without a model. Change the Connect row, which would still say "Download one". Correct the model summary and the error advice.
- **Limits on the fix:** Must not require `fits`: a 16 GB Mac is `tight` and would lose its only model. Must not raise the memory budget. Must not leave a blank step or add a new one.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `8af52193`, `fcc31148`. See `15-CORRECTION-LOG.md`.
- **Verification method:** At 8 GB, require no recommendation and no Download button. Check 16, 18, 24 and 32 GB. Pass the memory budget in, because `OnboardingTests.swift:134` depends on the test Mac. Replace the test at `AgentDirectoryTests.swift:95`, which expects Qwen at 1 GiB.
- **Independent verifier:** Performance (07)
- **Final result:** VERIFIED. Performance (07), Product (10).

#### SC-010 · No event is announced to VoiceOver

- **Reviewers and original IDs:** Accessibility. A11Y-C1.
- **Severity:** P1. Unchanged from the original rating.
- **Category:** Accessibility, announcements
- **Description:** The app never announces a new approval, an expiry, a finished or failed reply, find results or check results.
- **Files:** `macos/Sources/ShadowCodeApp/Model/Notifications.swift`
- **Lines:** Notifications.swift 75, 104
- **Evidence:**
  - Traced (Accessibility): No `AccessibilityNotification` or `NSAccessibility.post` call exists in the app sources. Notifications return early when the app is active and are off by default. An unanswered request is denied after 15 minutes.
  - Traced (Records officer): A search of the Mac sources also found no such call.
- **Reproduction:** Default settings, app in front, VoiceOver focus in the message box. An agent asks to edit a file.
- **Expected:** A short announcement.
- **Actual:** Silence. The user has to go looking.
- **Customer impact:** The core loop of ask, approve and read cannot be followed without repeated manual checking.
- **Root cause:** Foreground feedback was designed for sight only.
- **Recommended correction:** Add one announcer fed by the same planned events as notifications, active when the app is in front. Give approvals high priority and coalesce the rest. Include find results and Add Agent check results.
- **Limits on the fix:** Must not announce streaming text.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `936d4852`, `c4d59fa7`, `c7a29bab`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Inject a recording announcer. Require exactly one message for a new approval, a finished reply, a failed reply and an expiry, and none for streamed chunks.
- **Independent verifier:** UX (06)
- **Final result:** VERIFIED. UX (06), Accessibility (09).


### P2

#### SC-011 · Cut-off and refused replies are recorded as finished

- **Reviewers and original IDs:** Chief. CARO-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Correctness
- **Description:** Every stop reason except "denied" and "cancelled" becomes success.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Adapters/ACPSession.swift`
- **Lines:** Coordinator.swift 1463-1484; ACPSession.swift 334-339
- **Evidence:**
  - Executed (Chief): `max_tokens` after half a sentence and `refusal` with no text both gave `succeeded`, with no attention flag and no failure text.
  - Traced (Principal Engineer): Confirmed on reading the branch.
- **Reproduction:** Have the agent stop with `max_tokens`, then with `refusal`.
- **Expected:** The task says the reply was cut short or declined.
- **Actual:** The task shows as finished.
- **Customer impact:** A user who trusts the finished notice may act on half an answer.
- **Root cause:** Unknown stop reasons fall through to success.
- **Recommended correction:** In the shared settle routine, make `max_tokens`, `max_turn_requests`, `refusal` and unknown reasons Failed with a plain explanation. Offer Continue or Retry.
- **Limits on the fix:** Must keep "denied" as it is today. Must not land before SC-003: it sends more people to Retry.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commits `5bdd2ee8`, `f0f8ed1a`. See `15-CORRECTION-LOG.md`.
- **Verification method:** One case per stop reason, through the coordinator and the notification planner. Check state, attention, text and notification.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Reliability (08).

#### SC-012 · One long reply removes all history from the next session

- **Reviewers and original IDs:** Chief. CARO-C3.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Data continuity
- **Description:** The history loop runs from newest to oldest and stops at the first message that does not fit.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** Coordinator.swift 1296-1324
- **Evidence:**
  - Executed (Chief): After a 13,000-character reply and a restart, the new prompt was 468 characters, with no history.
  - Traced (Principal Engineer): Both `break` statements have the fault, at 48,000 bytes and at 12,000 characters.
- **Reproduction:** State a fact. Get a 13,000-character reply. Restart and ask a follow-up.
- **Expected:** The most recent 12,000 characters are sent.
- **Actual:** Nothing earlier is sent.
- **Customer impact:** The agent seems to forget everything after a restart, idle close or permission change. No notice appears.
- **Root cause:** An oversized message ends the loop instead of being trimmed.
- **Recommended correction:** Trim an oversized message to its remaining allowance with an omission mark, then continue. Change both `break` statements. Measure after quoting. Tell the user when context was shortened.
- **Limits on the fix:** Must not break the rule that each message is quoted on one line.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5612634b`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Newest message at 11,999, 12,001 and 48,001 bytes, each with older messages behind it. Check the prompt the agent receives.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. Reliability (08).

#### SC-013 · After a time, turn or token limit, an agent that ignores cancel blocks its queue

- **Reviewers and original IDs:** Principal Engineer. PSE-C4.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Reliability
- **Description:** Stop has a 10-second fallback. The three limits do not.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** Coordinator.swift 1065-1077, 1436-1455, 1488-1494, 1522-1536
- **Evidence:**
  - Executed (Principal Engineer): With a 2-second limit, the first task failed on time. The next message was still queued 25 seconds later. Stop on the failed task did not help. After a normal Stop on a running task, the next message succeeded.
  - Traced (Principal Engineer): The turn and token limits share the fault.
  - Executed (CTO): In a standalone program, a cancelled event stream ends normally.
  - Traced (CTO): The code then records "Stopped by you" and ignores the limit reason.
- **Reproduction:** Give a task a 2-second limit and an agent that ignores cancel. Send that agent another message.
- **Expected:** The second message runs.
- **Actual:** It stays queued.
- **Customer impact:** The queue is blocked and the process runs until relaunch.
- **Root cause:** The limits never schedule `abandon`.
- **Recommended correction:** Send Stop and all three limits through one `requestEnd` routine, which schedules the fallback once per task. The recorded cause decides the result.
- **Limits on the fix:** Must not record a limit as a user stop. The fallback must close only the session that belonged to that task.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5bdd2ee8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Repeat the reproduction for all three limits. The second message must finish, and the first task must keep its limit reason.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. Principal Engineer (03).

#### SC-014 · A task stays "running" when its failure cannot be saved, and Stop does nothing

- **Reviewers and original IDs:** Reliability. SRE-C1.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Failure handling
- **Description:** Every write in the error handler uses `try?`. The run is then removed, so Stop finds nothing to end.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** Coordinator.swift 1072-1073, 1184, 1498-1518, 1522-1535
- **Evidence:**
  - Executed (Reliability): With all writes refused mid-turn: `running` after 8 seconds, `running` 2 seconds after writes returned, `running` 13 seconds after Stop, `failed` after relaunch.
  - Executed (Reliability): At the library's page limit instead, the task failed correctly with "The ShadowCode library or its disk is full." A truly full disk was not tested.
  - Traced (QA): `budgetExceeded` swallows its write the same way.
- **Reproduction:** Start a turn, make all library writes fail, let the agent send text, restore writes, choose Stop.
- **Expected:** The task ends with a visible reason.
- **Actual:** It stays "running" until relaunch.
- **Customer impact:** A false status and a dead Stop button. Room actions that need idle agents stay blocked. A new message in the same room did work.
- **Root cause:** Unsaved outcomes are dropped.
- **Recommended correction:** Keep the unsaved outcome in memory, show an error and retry the save. Cover `budgetExceeded`. Let Stop settle a running task that has no live run. Shutdown keeps its own path.
- **Limits on the fix:** Must not let Stop settle a task directly while a run exists, or two paths will end one task.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5bdd2ee8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** QA's test: make writes fail mid-turn with the `query_only` method, restore them, call `stop`, and require a terminal state without relaunching. The page limit does not trigger the defect.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. Reliability (08).

#### SC-015 · Regenerate is treated as an interrupted retry and denies the same edit

- **Reviewers and original IDs:** Principal Engineer. PSE-C5.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Incorrect result
- **Description:** Regenerate records the old reply as a dependency, which marks the new task as a retry.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`, `macos/Sources/ShadowCodeApp/Views/RoomView.swift`
- **Lines:** Coordinator.swift 820-842; Store.swift 988-999; RoomView.swift 549-552
- **Evidence:**
  - Executed (Principal Engineer): Edit approved, file removed, reply regenerated: no card, the agent was told no, and Activity claimed the action was completed "before interruption".
  - Traced (CTO, Performance): The other users of `dependencies` compare tasks on the same version, so removing the link is safe.
- **Reproduction:** Approve an edit, remove the file, then regenerate the reply.
- **Expected:** A normal card.
- **Actual:** No card, and a false Activity entry.
- **Customer impact:** The regenerated work is refused and the record is false.
- **Root cause:** `dependencies: [old.id]` in `regenerate`.
- **Recommended correction:** Drop the dependency and keep `revisionOf`, which already links them.
- **Limits on the fix:** Must leave `dependencies` in place for Retry. Does not replace SC-003.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `ef1c07b0`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Regenerate a reply with an approved edit and require a normal card.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Principal Engineer (03).

#### SC-016 · An edit built on another agent's applied edit is shown as a conflict

- **Reviewers and original IDs:** Principal Engineer. PSE-C6.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Workflow
- **Description:** The detector compares each agent's latest proposal. It does not check whether one started from the other's result.
- **Files:** `macos/Sources/ShadowCodeKit/Domain/EditConflict.swift`
- **Lines:** EditConflict.swift 222-245
- **Evidence:**
  - Executed (Principal Engineer): Ada changed 1 to 2 and it was applied. Bob proposed 2 to 3. A conflict appeared while Bob's edit was pending and again after approval, with the outdated base.
  - Executed (Performance): Two agents: 1 false conflict, 0 after the first proposed rule. Three agents: 3 false conflicts, 1 after that rule.
  - Traced (CTO): Same three-agent gap found by reading.
- **Reproduction:** Have two agents edit the same line in sequence, each approved.
- **Expected:** An ordinary card.
- **Actual:** A conflict with an outdated base.
- **Customer impact:** False warnings in the main multi-agent feature teach people to ignore them.
- **Root cause:** No chain between edits is considered.
- **Recommended correction:** Follow the chain of approved edits. Skip the earlier approved edits when the new edit starts from the latest approved text for that file.
- **Limits on the fix:** Must not skip every approved edit. Two edits from the same original must still conflict. Must not cover only two agents.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5612634b`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Two and three agents in sequence give no conflict. Two edits from the same original still do.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Principal Engineer (03).

#### SC-017 · Sleep uses up a task's time limit, and nothing prevents idle sleep during work

- **Reviewers and original IDs:** Reliability. SRE-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Lifecycle, sleep
- **Description:** The work limit uses a clock that keeps counting during sleep.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Coordinator/DeadlineScheduler.swift`
- **Lines:** Coordinator.swift 1270-1271, 1378-1382, 1577-1597; DeadlineScheduler.swift whole file
- **Evidence:**
  - Traced (Reliability): The deadline uses `ContinuousClock`. No sleep activity and no sleep or wake observer exists in the Mac sources.
  - Traced (QA, Principal Engineer): The same scheduler also closes idle sessions.
- **Reproduction:** With the 15-minute limit, start a task, let the Mac sleep for 20 minutes, then wake it.
- **Expected:** The limit measures working time.
- **Actual:** The task fails with "Stopped at the time limit of 15 minutes."
- **Customer impact:** Unattended work stops and gives a misleading reason.
- **Root cause:** One elapsed-time deadline covers work and sleep.
- **Recommended correction:** Hold an idle-sleep activity while a task runs. Use a clock that pauses during sleep for the work limit only. Make this change after Group A.
- **Limits on the fix:** Must not change approval expiry, which stays on elapsed time. Must not change idle-session closing. Must release the activity on failure and Stop.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commits `f6b3b224`, `2b8de843`. See `15-CORRECTION-LOG.md`.
- **Verification method:** QA's test: with an injected clock, advance elapsed time by 20 minutes and working time by none. The 15-minute task must still be running. A second test counts activity begin and end calls.
- **Independent verifier:** Performance (07)
- **Final result:** VERIFIED. Reliability (08).

#### SC-018 · The damage screen tells people to restore a copy the app never makes

- **Reviewers and original IDs:** Reliability. SRE-C3.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Backup and recovery
- **Description:** The Mac app has no library backup or restore, and makes no copy before a migration.
- **Files:** `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** ShadowCodeScene.swift 83; Store.swift 249-260
- **Evidence:**
  - Traced (Reliability): The startup text says "Restore a known good copy." No library backup exists in the Mac sources. The backup guide covers 2.x.
  - Traced (QA): No SQLite backup call exists. Each migration step is already transactional.
- **Reproduction:** Open a library that fails its integrity check.
- **Expected:** A recent copy to restore, or instructions for making one.
- **Actual:** The only offer is to move the library aside and start empty.
- **Customer impact:** Without an outside backup, rooms, messages and memory are lost to the app. Low likelihood, large consequence.
- **Root cause:** Recovery was designed around keeping the damaged file.
- **Recommended correction:** Use SQLite's backup function to keep a small rotation of verified copies. Make one before each migration. Offer restore on the damage screen.
- **Limits on the fix:** Must not copy the file alone, which can miss the write-ahead log. Must verify a copy before it replaces an older one. Must not restore silently.
- **Fix group:** G2, Library storage
- **Correction status:** Corrected. Commits `310d0872`, `f89cb632`. See `15-CORRECTION-LOG.md`.
- **Verification method:** QA's test: open a library, add a room, make a backup, damage the original, restore, and require the room.
- **Independent verifier:** CTO (02)
- **Final result:** VERIFIED. Reliability (08).

#### SC-019 · A path-only delete, edit or move gets no preview and no outside check

- **Reviewers and original IDs:** CISO. SEC-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Approval enforcement
- **Description:** Missing information is treated as safe.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/ACPSession.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawToolPreview.swift`, `macos/Sources/ShadowCodeKit/Adapters/Pi/PiRPCSession.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** ACPSession.swift 231-251; OpenClawToolPreview.swift 147-160; PiRPCSession.swift 203-215; Coordinator.swift 1683
- **Evidence:**
  - Executed (CISO): A delete with only an outside path produced no preview and no note.
  - Traced (CISO): Approval is then available. No shipping agent was shown to send this form.
- **Reproduction:** Send an ACP request of kind `delete` whose input holds only an outside path.
- **Expected:** The card names the target and allows only Deny.
- **Actual:** A title chosen by the agent, with Approve available.
- **Customer impact:** Consent is given without seeing the change.
- **Root cause:** Only attached diffs are checked.
- **Recommended correction:** For `edit`, `delete` and `move`, collect every path from the input, the tool locations and any destination. Show an inside delete as removed text. Add an outside diff for any outside path. Decline a file change that still has no diff. Apply this to Pi `edit` and `write`.
- **Limits on the fix:** Must not apply the rule to `read`, `search`, `fetch`, `execute` or an unclear `other`. Must not follow a symlink to read an outside file for the preview.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commit `65ac0481`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Path-only delete, edit and move requests, inside and outside the project, through `Coordinator.decide`.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. CISO (04).

#### SC-020 · Redaction hides executable parts of a command on the card

- **Reviewers and original IDs:** CISO. SEC-C3.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Informed approval
- **Description:** A storage rule is reused for the live decision. Long commands are also cut without a mark in the ACP path.
- **Files:** `macos/Sources/ShadowCodeKit/Support/Redactor.swift`, `macos/Sources/ShadowCodeKit/Adapters/ACPSession.swift`, `macos/Sources/ShadowCodeKit/Adapters/Pi/PiRPCSession.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenInterpreter/AppServerSession.swift`, `macos/Sources/ShadowCodeKit/Adapters/AgentAdapter.swift`
- **Lines:** Redactor.swift 23; ACPSession.swift 252-254; PiRPCSession.swift 217; AppServerSession.swift 316, 328-330; AgentAdapter.swift 253
- **Evidence:**
  - Executed (CISO): `$ BUILD_TOKEN=$(./scripts/anything.sh) make` became `$ BUILD_TOKEN=[redacted] make`.
  - Traced (CISO): Mitigation: Open Interpreter's title shows the first 80 characters unredacted.
- **Reproduction:** Ask to run a command that assigns a command substitution to a name containing TOKEN.
- **Expected:** The person sees everything that will run, or can only deny.
- **Actual:** Only `[redacted]` appears.
- **Customer impact:** Consent is not informed.
- **Root cause:** One text serves both storage and the live card.
- **Recommended correction:** Carry a memory-only `liveDetail` on `PermissionAsk` beside the redacted `detail`. Keep it only while the card waits, and show it on the card. Keep replacing exact known secrets in both. If live text is missing or cut, say so and allow only Deny. Smaller safe step: allow only Deny whenever a command was changed, and say why.
- **Limits on the fix:** Must not weaken `Redactor`. Must not write live text to the database, Activity, notifications, diagnostics or `Codable` output. Duplicate comparison must keep using the redacted text.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commits `b4eb972e`, `d8246619`, `c4d59fa7`, `12dfe07e`. See `15-CORRECTION-LOG.md`.
- **Verification method:** The command substitution is visible live and redacted in the database. A cut command cannot be approved.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. CISO (04).

#### SC-021 · Message excerpts survive permanent room deletion

- **Reviewers and original IDs:** CISO. SEC-C4.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Deletion, privacy
- **Description:** Activity stores the first 120 characters of a message. Room deletion does not remove it.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`, `macos/Sources/ShadowCodeApp/Views/SidebarView.swift`
- **Lines:** Coordinator.swift 347-370, 1367; Store.swift 56-58, 612-628, 1651-1658; SidebarView.swift 229-231
- **Evidence:**
  - Executed (CISO): After a purge in a disposable store, the room's Activity text was still in the database.
  - Traced (CISO): The dialog does not mention Activity, or documents agents made for the room.
- **Reproduction:** Send a message with a marker word. Delete the room. Wait for the purge. Search the database.
- **Expected:** The text is gone, or the dialog says what remains.
- **Actual:** The excerpt remains without a time limit.
- **Customer impact:** Private text outlives a deletion the customer was told could not be undone.
- **Root cause:** Activity has no link that deletes it with the room.
- **Recommended correction:** In the same transaction as the room delete, run `DELETE FROM activity WHERE room_id = ? AND kind <> 'recovery'` in `purgeDeletedRooms` and `deleteRoom`. Once, remove existing non-recovery orphans. Say in the dialog that documents stay on disk.
- **Limits on the fix:** Must not delete at the start of the 30-second Undo period. Must not delete `recovery` rows, which lead to kept copies of files. Must not remove rows with no room. No `VACUUM` is needed.
- **Fix group:** G2, Library storage
- **Correction status:** Corrected. Commits `77349b31`, `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Purge a room and search the whole database for a marker message. Require `recovery` rows to stay.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. CISO (04).

#### SC-022 · OpenClaw's read tool passes without a path check, against the app's claim

- **Reviewers and original IDs:** CISO. SEC-C11 (new in cross-examination; was CISO concern 1).
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Read confinement
- **Description:** The app says the agent reads files in the room's project folder. ShadowCode checks nothing and sets no read limit.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawProfile.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawAdapter.swift`, `macos/Sources/ShadowCodeKit/Adapters/HermesAdapter.swift`
- **Lines:** OpenClawProfile.swift 87, 155, 183; OpenClawAdapter.swift 60; HermesAdapter.swift 78
- **Evidence:**
  - Traced (CISO): `read` is in the `PASS` set. Pi asks before outside reads and nanobot refuses them. It is not confirmed that OpenClaw then reads outside the project.
- **Reproduction:** Trace a `read` call with a path outside the project through the generated profile.
- **Expected:** Refused, as the claim implies.
- **Actual:** Passed without a check.
- **Customer impact:** Outside file contents could enter a room where a cloud agent also takes part.
- **Root cause:** A recorded decision lets reading tools pass, without a reason for the difference.
- **Recommended correction:** Move `read` out of `PASS` and send it to the existing approval route. Resolve it with the session's `PathGuard`. Allow inside without a card. Deny outside, or when no path is given. Correct the Hermes wording unless a limit is proven.
- **Limits on the fix:** Must not rely on OpenClaw's workspace-only setting, which points at the private profile folder. Must not add a card for each inside read. Must keep failing closed.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commit `4f26a36e`. See `15-CORRECTION-LOG.md`. It was reopened in Round 2 and corrected again in `7564dd7a`, `f1af426f` and `5a8b5a3c`.
- **Verification method:** Read inside, outside, through a symlink and with no path. Then check the pinned runtime with a harmless file outside a test project.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. Principal Engineer (03) at `cc9f4693`. CISO (04) found the last part closed at `859c04b0`: 180,130 of the 200,000 reads tried on the two agents would have left the project, and none got through.

#### SC-023 · An OpenClaw card outlives the agent's wait, so a late approval is recorded but nothing is written

- **Reviewers and original IDs:** CISO. SEC-C13 (new in cross-examination).
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Approval state
- **Description:** OpenClaw stops waiting after 590 seconds. The card lasts 15 minutes by default. The withdrawal never reaches the coordinator.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawProfile.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawAdapter.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Inference/Gateway.swift`, `.ai-learning/KNOWN_ISSUES.md`
- **Lines:** OpenClawProfile.swift 156; OpenClawAdapter.swift 224-238; Coordinator.swift 1564-1573; Gateway.swift 778-800; KNOWN_ISSUES.md 235-241
- **Evidence:**
  - Traced (CISO): `withdraw` denies the tool call but does not tell the coordinator, and the card sets no `expiresIn`. The known-issues note says this is guarded, which is wrong for OpenClaw.
- **Reproduction:** Leave an OpenClaw edit card for 10 minutes, then approve it.
- **Expected:** The card is gone or says it expired.
- **Actual:** ShadowCode records "Approved" and nothing is written.
- **Customer impact:** A false record, which also feeds SC-003.
- **Root cause:** No withdrawal path from session to coordinator.
- **Recommended correction:** Together with SC-070: give sessions one withdrawal callback into the existing `withdrawApproval(askID:)`. Set `expiresIn` just under 590 seconds for OpenClaw. Match request IDs as whole JSON values. Correct the known-issues note.
- **Limits on the fix:** Must not record a withdrawal over a saved decision or answer the agent twice. `expireApproval` must stay limited to pending rows.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commits `40eade5e`, `d8246619`. See `15-CORRECTION-LOG.md`.
- **Verification method:** With an injected clock, pass 590 seconds and require an expired card, no "Approved" record and one answer to the agent.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. CISO (04).

#### SC-024 · The switch labelled Hermes also grants commands to other agents

- **Reviewers and original IDs:** Product, Support, CISO. CPO-C3; scope part of CX-C6 and SEC-C5.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Trust, settings
- **Description:** The coordinator applies the same setting to any agent without its own override.
- **Files:** `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`, `macos/Sources/ShadowCodeApp/Views/AgentsView.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** SettingsView.swift 208-212; AgentsView.swift 223; Coordinator.swift 445-449
- **Evidence:**
  - Traced (Product): OpenCode, Pi, nanobot, OpenClaw and Open Interpreter all read the setting. An inheriting Pi agent gets `bash`. These agents are configured to ask, which limits the harm.
- **Reproduction:** Turn the switch on. Start a supervised Pi agent that inherits the default.
- **Expected:** The label names its scope.
- **Actual:** Consent for one agent extends to others.
- **Customer impact:** Customers grant more than they intended.
- **Root cause:** The setting outgrew its first agent.
- **Recommended correction:** Rename the section "Commands". Say it is the default for all agents, and describe the Hermes difference. Correct the caption that names Hermes on every profile. Use the same sentence and the same change as SC-008.
- **Limits on the fix:** Must not add another switch per agent: profiles already have one. Must keep the Hermes warning.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commit `8af52193`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Verify the inherited value for each adapter and the visible scope text.
- **Independent verifier:** UX (06)
- **Final result:** VERIFIED. CISO (04).

#### SC-025 · Setup says models you already have are available, but only two exact files are accepted

- **Reviewers and original IDs:** Product. CPO-C4.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Overclaim
- **Description:** Import accepts a file only when its size and SHA-256 match one of two catalog entries.
- **Files:** `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift`, `macos/Sources/ShadowCodeKit/Inference/ModelCatalog.swift`, `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `README.md`
- **Lines:** OnboardingView.swift 249; ModelCatalog.swift 41, 60, 76; AppModel.swift 1208-1214; README.md 9
- **Evidence:**
  - Traced (Product): One entry is downloadable. The other is hidden until imported. The rendered Models page shows one card.
- **Reproduction:** Drop any other valid GGUF file on Models.
- **Expected:** Accurate choice before setup continues.
- **Actual:** The app says it does not know the file.
- **Customer impact:** Ollama and LM Studio users are promised support that does not exist.
- **Root cause:** Copy describes a planned catalog.
- **Recommended correction:** Delete the sentence from setup. State "listed models only" on Models and in README. Qualify the headline for the Mac app.
- **Limits on the fix:** Must not promise arbitrary models. Must not add a list of limits to setup.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `8af52193`, `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Assert setup copy against the number of downloadable entries.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED. Product (10).

#### SC-026 · Continuing during the model download ends in a dead end

- **Reviewers and original IDs:** Product. CPO-C5.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Onboarding
- **Description:** Connect marks each local agent as needing a model and never tries again when the download ends.
- **Files:** `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift`, `macos/Sources/ShadowCodeApp/Model/OnboardingModel.swift`, `macos/Sources/ShadowCodeApp/Model/AppModel.swift`
- **Lines:** OnboardingView.swift 69, 342, 358-359; OnboardingModel.swift 156-164, 220-226, 308-312; AppModel.swift 209, 685-688
- **Evidence:**
  - Traced (Product): The only action, Open Models, finishes setup and discards the choices. Going Back and forward recovers it.
- **Reproduction:** Choose a local agent, start the download, continue, and wait for it to finish.
- **Expected:** Connecting resumes.
- **Actual:** The row still says it needs a model.
- **Customer impact:** Setup looks broken at its slowest point.
- **Root cause:** Connection state does not observe model installation.
- **Recommended correction:** Label the button "Continue While Downloading" during a download. Show the progress row on Connect. Connect automatically when the model is installed. If the download fails, say so and offer Download again there.
- **Limits on the fix:** Must not disable Continue. Must retry only `needsModel` rows, once, inside the existing connection task. Must not call `connectAll()` again. Must not lose the chosen agents.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commit `8af52193`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Move a row to `needsModel`, install a synthetic model and require one connection attempt without leaving setup. Add a failed download.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Product (10).

#### SC-027 · The app has no route to a release, to support or to uninstall steps

- **Reviewers and original IDs:** Product, Support. CPO-C6, CX-C7.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Updates, support
- **Description:** The Help menu has one item. Settings shows a version that every build shares.
- **Files:** `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`, `macos/Resources/Help.html`, `README.md`, `SECURITY.md`
- **Lines:** ShadowCodeScene.swift 205-211; SettingsView.swift 98, 270-279; Help.html whole file; README.md 136-137; SECURITY.md 5-6
- **Evidence:**
  - Traced (Product): No Mac source holds the project address or a problem-report action. README says the app does not check for updates.
  - Traced (Support): Export Diagnostics does not say where to send the file. Correction in cross-examination: Settings does show the data folder.
- **Reproduction:** Open the Help menu and look for a way to report a problem.
- **Expected:** A customer can see the build, open releases, report a problem and remove the app.
- **Actual:** Only local Help.
- **Customer impact:** A customer on an older build cannot learn of a fix or ask anyone. The missing update check is documented.
- **Root cause:** The 2.x update check was dropped without a replacement.
- **Recommended correction:** Add Help links: Release Notes, Download Updates and Report a Problem. Show "Version 3.0.1 (build N)". Add Help sections "Get help" and "Remove ShadowCode" covering the app, data folder, Keychain items and Grok Bot drop folder. Add one sentence beside Export Diagnostics.
- **Limits on the fix:** Must not check for updates automatically, attach diagnostics automatically, add a banner, or send security reports to public issues.
- **Fix group:** G7, Help, menus and documents
- **Correction status:** Corrected. Commits `0a37a6c8`, `8af52193`, `c7a29bab`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Check the menu items, their destinations, the build label and both Help sections.
- **Independent verifier:** UX (06)
- **Final result:** VERIFIED. Support (11).

#### SC-028 · SECURITY.md describes the Linux engine, not the Mac app

- **Reviewers and original IDs:** CISO. SEC-C6.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Security documentation
- **Description:** The policy explains bubblewrap and Landlock and says commands run "as your Linux user".
- **Files:** `SECURITY.md`
- **Lines:** SECURITY.md from "What ShadowCode is not" onward
- **Evidence:**
  - Traced (CISO): There is no section on Keychain use, the gateway, approvals or the lack of a system sandbox on Mac.
- **Reproduction:** Read SECURITY.md as a Mac customer.
- **Expected:** Accurate limits for the Mac app.
- **Actual:** Limits of another product.
- **Customer impact:** Mac customers cannot find accurate security limits in the official policy.
- **Root cause:** The policy was not updated for 3.x.
- **Recommended correction:** Add a Mac 3.x section first and label the existing text as 2.x.
- **Limits on the fix:** Must not delete the 2.x text. Must keep the private reporting route.
- **Fix group:** G7, Help, menus and documents
- **Correction status:** Corrected. Commits `3dbf5444`, `6f1d08bf`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Check that supported versions and the Mac section exist.
- **Independent verifier:** CTO (02)
- **Final result:** VERIFIED. CISO (04).

#### SC-029 · Deleting a second room removes the first room's promised Undo

- **Reviewers and original IDs:** QA, Support. QA-C3, CX-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Broken undo
- **Description:** One slot holds the undo state.
- **Files:** `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeApp/Views/RootView.swift`, `macos/Sources/ShadowCodeApp/Views/SidebarView.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** AppModel.swift 216, 1095-1118; RootView.swift 198-221; SidebarView.swift 231; Coordinator.swift 347-379
- **Evidence:**
  - Executed (QA): Deleting A and then B replaced A's banner. Undo restored only B.
  - Executed (Support): "undo offered for: second room only", then "first room back: false | undo still offered: false".
  - Traced (Support): Dismissing the banner also removes the only undo.
- **Reproduction:** Delete room A, then room B within 30 seconds. Press Undo twice.
- **Expected:** Both rooms return.
- **Actual:** Only B returns. A is purged.
- **Customer impact:** A conversation is lost inside the promised recovery period.
- **Root cause:** A single `pendingDeletion` value.
- **Recommended correction:** Keep a list of pending deletions. Show the newest and return to the previous one after Undo or expiry. Support also asks for an Undo item in the Edit menu.
- **Limits on the fix:** Must not take Command-Z from text fields. See SC-032.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Corrected. Commits `c4d59fa7`, `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Delete two and three rooms, undo each, and require all of them back.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. QA (05).

#### SC-030 · A memory's expiry date is shown but not saved

- **Reviewers and original IDs:** QA. QA-C4.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Setting not saved
- **Description:** The date picker shows a suggested date but writes nothing until it is moved.
- **Files:** `macos/Sources/ShadowCodeApp/Views/WorkspaceViews.swift`
- **Lines:** WorkspaceViews.swift 23-43
- **Evidence:**
  - Traced (QA): The getter supplies "30 days from now". Save clears the date when the switch is off and never fills it when on. Not clicked through.
- **Reproduction:** Edit a memory, turn on Expires, leave the date and save.
- **Expected:** The visible date is stored.
- **Actual:** Nothing is stored. The memory never expires.
- **Customer impact:** Information meant to expire is still shared with agents.
- **Root cause:** A display default is never assigned.
- **Recommended correction:** Assign the default date when the switch turns on.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Turn the switch on, save without touching the date, reopen and compare.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED. QA (05).

#### SC-031 · Attachments disappear when the customer leaves the room

- **Reviewers and original IDs:** QA. QA-C5.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Lost input
- **Description:** Attachments live only in the composer's view state. The saved draft holds text and mentions.
- **Files:** `macos/Sources/ShadowCodeApp/Views/Composer.swift`, `macos/Sources/ShadowCodeApp/Views/RoomView.swift`, `macos/Sources/ShadowCodeKit/Domain/Models.swift`
- **Lines:** Composer.swift 171; RoomView.swift 17; Models.swift 234
- **Evidence:**
  - Traced (QA): The view state is discarded with the view. No note was found in the guide or known issues. Not clicked through.
- **Reproduction:** Attach a file, type a message, open Inbox, then return.
- **Expected:** Text and attachment remain.
- **Actual:** Only the text returns.
- **Customer impact:** A message can be sent without the file it refers to.
- **Root cause:** The draft has no attachment field.
- **Recommended correction:** Store attachment references in the draft and mark any that have gone missing.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `96147a2f`, `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Save and reload a draft with two files, one deleted in between.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. QA (05).

#### SC-032 · Command-Z reverses a file conflict decision while the person is typing

- **Reviewers and original IDs:** UX, Accessibility. UX-C1, A11Y-C5.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Interaction safety, keyboard
- **Description:** A window-wide shortcut on the banner's Undo button takes the key before the text editor.
- **Files:** `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`, `macos/Sources/ShadowCodeApp/Views/RootView.swift`, `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `README.md`
- **Lines:** InspectorView.swift 469-471; RootView.swift 208; AppModel.swift 501, 1245; Coordinator.swift 1901; README.md 39
- **Evidence:**
  - Executed (UX): In the real room view, the event was consumed, the draft was unchanged and the app attempted the conflict undo. The fixture was not in the database, so no file was rewritten.
  - Executed (Accessibility): In a fixture with the same button, the button took Command-Z before a focused editor.
  - Traced (UX, Accessibility): The undo rewrites a file on disk. The offer is reloaded at launch and has no dismiss button. The app rejects this same shortcut for the delete banner.
- **Reproduction:** Resolve an edit conflict, type in the composer, press Command-Z.
- **Expected:** The typing is undone.
- **Actual:** The app tries to reverse the conflict decision.
- **Customer impact:** An everyday key can change a file the person was not looking at. The undo does preserve unrelated edits.
- **Root cause:** A text-editing shortcut is bound to the whole window.
- **Recommended correction:** Remove the shortcut. Keep the visible Undo with its label and hint. Correct README line 39. To add a Dismiss button, first put the Undo row in the inspector, as README describes. If that is too large, leave Dismiss out for now.
- **Limits on the fix:** Must not add a focus rule or give Undo another shortcut. Must not add Dismiss alone: the banner is the only route to Undo.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `c4d59fa7`, `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** With the composer focused and the banner visible, send Command-Z and require that no undo reaches the coordinator and the text changes.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Accessibility (09).

#### SC-033 · The composer takes 180 points for a 40-point field

- **Reviewers and original IDs:** UX. UX-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Composition
- **Description:** The container always takes its maximum height and centres the field.
- **Files:** `macos/Sources/ShadowCodeApp/Views/Composer.swift`
- **Lines:** Composer.swift 23, 248-249
- **Evidence:**
  - Measured (UX): From rendered images: the text sits about 79 points above the bottom edge, with about 70 empty points above and below. That is a quarter of a 560-point window.
  - Measured (Product): The renders show about 70 blank points on each side.
- **Reproduction:** Open any room.
- **Expected:** A short field near the bottom that grows with the text.
- **Actual:** About 140 wasted points.
- **Customer impact:** Less conversation is visible. With an approval waiting, the space comes out of the conversation.
- **Root cause:** A flexible maximum height with no limit to content.
- **Recommended correction:** Size the container to its content within 84 to 180 points, aligned to the bottom.
- **Limits on the fix:** Must keep room for a 130-point draft, attachments and mention suggestions. Must keep the overall cap. Must not clip Send.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `c4d59fa7`, `12dfe07e`. See `15-CORRECTION-LOG.md`.
- **Verification method:** An empty draft gives a composer of at most 100 points. A long draft stops at 180. Test a room with many agents and an open mention list.
- **Independent verifier:** Product (10)
- **Final result:** VERIFIED. UX (06).

#### SC-034 · The documented Deny shortcut does nothing

- **Reviewers and original IDs:** UX, Accessibility, Support. UX-C3, A11Y-C4, CX-C3.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Keyboard shortcut
- **Description:** SwiftUI's `.delete` is character 08. A Mac Delete key sends 7F.
- **Files:** `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`, `README.md`, `macos/Resources/Help.html`, `docs/MAC_PARITY.md`
- **Lines:** InspectorView.swift 109, 166-168; README.md 160; Help.html 31; MAC_PARITY.md 30
- **Evidence:**
  - Executed (UX): In the real room view, a real Command-Delete event denied nothing. Command-Y, sent the same way, worked.
  - Executed (Accessibility): A fixture with the same declaration ignored 7F and took a synthetic 08.
  - Executed (Support): An isolated button ignored 7F. A 7F variant responded. Not tested in the running app.
  - Executed (Accessibility): Command-D fires with the text field focused and unfocused. It has no standard text binding and no use in the app.
- **Reproduction:** With an approval waiting, press Command-Delete.
- **Expected:** The request is denied, as the tooltip, Help and README say.
- **Actual:** Nothing happens.
- **Customer impact:** Keyboard users can approve by shortcut but not refuse.
- **Root cause:** Key character mismatch.
- **Recommended correction:** Use Command-D for Deny, on the first waiting card only. Ignore key repeats, with SC-007. Update the tooltip, README, Help and parity page.
- **Limits on the fix:** Must not make Command-Delete work: it deletes to the start of a line while typing. Must not use Shift-Command-Y or Escape.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `c4d59fa7`, `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Send the real key event to a hosted card, with the composer focused and unfocused, for each documented approval shortcut.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Accessibility (09).

#### SC-035 · Status, warning and hint text is too faint in light mode

- **Reviewers and original IDs:** UX, Accessibility. UX-C4, A11Y-C6.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Contrast
- **Description:** Vivid system colors are used as text ink. The composer placeholder and mention hint use tertiary text.
- **Files:** `macos/Sources/ShadowCodeApp/Views/ModelsView.swift`, `macos/Sources/ShadowCodeApp/Views/RoomView.swift`, `macos/Sources/ShadowCodeApp/Views/AgentsView.swift`, `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`, `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift`, `macos/Sources/ShadowCodeApp/Views/AddAgentWizard.swift`, `macos/Sources/ShadowCodeApp/Views/Companion.swift`, `macos/Sources/ShadowCodeApp/Views/RuntimeInstallPanel.swift`, `macos/Sources/ShadowCodeApp/Views/GrokBotSetupView.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`, `macos/Sources/ShadowCodeApp/Views/Composer.swift`, `docs/ui-kit/design-tokens.json`
- **Lines:** ModelsView.swift 66, 106, 153, 169-173; RoomView.swift 370, 474, 516, 644; AgentsView.swift 70, 249; InspectorView.swift 151, 157, 179, 351; OnboardingView.swift 182-183, 214-215, 257, 278-279, 342-345, 404; AddAgentWizard.swift 215, 274, 395, 622; Companion.swift 316, 344; RuntimeInstallPanel.swift 70; GrokBotSetupView.swift 27; SettingsView.swift 407; Composer.swift 214, 291; design-tokens.json 10-11
- **Evidence:**
  - Measured (UX): From image pixels: Preview 2.17:1, Runs well 2.19:1, Stopped 2.47:1, Waiting for approval 2.72:1.
  - Measured (Accessibility): On white: orange 2.31, green 2.22, tertiary 1.88, red 3.57. The placeholder samples at 1.88:1 light and 2.25:1 dark. The Stopped and Waiting samples reproduce exactly.
  - Measured (Accessibility): The kit inks fail inside `Badge` on its 14% wash: warning 4.42 and success 4.48 on white.
- **Reproduction:** Open a room with a waiting approval in light mode.
- **Expected:** At least 4.5:1 for small text.
- **Actual:** About half that.
- **Customer impact:** The labels that carry warnings are the hardest to read.
- **Root cause:** Symbol colors are used for words.
- **Recommended correction:** Add shared inks, light and dark: warning `#946013`/`#FFC579`, success `#23784C`/`#72D69D`, danger `#C5323B`/`#FF797F`, small secondary and hints `#586575`/`#ABB2BF`. Use them for words. Cut the `Badge` wash to 8% or use a neutral wash.
- **Limits on the fix:** Must not recolor borders, or symbols that sit beside readable text. Must not replace every secondary label. Must keep the text view's accessibility placeholder.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `936d4852`, `8af52193`, `c4d59fa7`, `252c7e51`. See `15-CORRECTION-LOG.md`. It was reopened because it failed in the control style customers get, and corrected again in `42e285d0`, `f76977e2`, `bd9ceec7`, `9ab34eae` and `26c05658`.
- **Verification method:** Compute each ink's ratio on its real background, including the badge wash, in both appearances. Scan only `Text` and `Label` styles for raw colors.
- **Independent verifier:** Product (10)
- **Final result:** VERIFIED. UX (06) and Accessibility (09) in Round 2, in the shipped control style. Accessibility (09) verified the captions at `e18b7b44`.

#### SC-036 · Countdown labels hide the time from VoiceOver

- **Reviewers and original IDs:** Accessibility. A11Y-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Accessibility, values
- **Description:** `accessibilityLabel` on the text replaces its content.
- **Files:** `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`, `macos/Sources/ShadowCodeApp/Views/RootView.swift`, `macos/Sources/ShadowCodeApp/Views/Companion.swift`
- **Lines:** InspectorView.swift 131; RootView.swift 205; Companion.swift 367
- **Evidence:**
  - Executed (Accessibility): In a fixture, the tree reads "Time left before it is denied automatically" and no time. Without the label it reads "9:59".
- **Reproduction:** Read the approval, delete-undo and model-queue timers in the accessibility tree.
- **Expected:** Label plus remaining time.
- **Actual:** Label only.
- **Customer impact:** A timed decision without knowing the time left.
- **Root cause:** The label replaces the value.
- **Recommended correction:** Keep the label and add an `accessibilityValue` with the remaining or end time.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Walk the tree of an approval card with a known expiry and require the time.
- **Independent verifier:** UX (06)
- **Final result:** VERIFIED. Accessibility (09).

#### SC-037 · Mention suggestions and command palette highlights are silent

- **Reviewers and original IDs:** Accessibility. A11Y-C3.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Accessibility, announcements
- **Description:** The highlight moves without a focus change or an announcement.
- **Files:** `macos/Sources/ShadowCodeApp/Views/Composer.swift`, `macos/Sources/ShadowCodeApp/Views/WorkspaceViews.swift`
- **Lines:** Composer.swift 274, 324-343; WorkspaceViews.swift 108
- **Evidence:**
  - Traced (Accessibility): Focus stays in the text view while the arrow keys change only `highlighted`. Return then inserts a suggestion instead of sending.
- **Reproduction:** Type `@`, press Down, press Return.
- **Expected:** Count and highlighted item spoken.
- **Actual:** Nothing reports the list or the choice.
- **Customer impact:** A VoiceOver user cannot tell that a list opened or which agent was chosen.
- **Root cause:** Selection changes on an unfocused element.
- **Recommended correction:** Announce "3 agents, Name" on open and the name on each move, with the announcer from SC-010. Do the same for the palette and its result count.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Drive `handle(.down)` with a recording announcer and compare messages.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Accessibility (09).

#### SC-038 · Two errors send people to settings that do not exist

- **Reviewers and original IDs:** Support. CX-C4.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Error text
- **Description:** One names a port setting and the other a path setting. Neither exists.
- **Files:** `macos/Sources/ShadowCodeKit/Inference/Gateway.swift`, `macos/Sources/ShadowCodeKit/Process/ManagedProcess.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`
- **Lines:** Gateway.swift 166-167; ManagedProcess.swift 109-110; SettingsView.swift 104-137
- **Evidence:**
  - Traced (Support): Settings, Local Models has only a memory limit and an unload time.
- **Reproduction:** Block the gateway's port, or move an agent program, then use it.
- **Expected:** An instruction that can be followed.
- **Actual:** "Choose another port in Settings › Local Models" or "Check the path in Settings".
- **Customer impact:** A support request for each occurrence.
- **Root cause:** Error text was never checked against real controls.
- **Recommended correction:** For the port, say to quit and reopen ShadowCode, then restart the Mac. For the path, send people to the reconnect action in SC-039.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `3d4ecf84`, tests in `8af52193`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Check every "Settings ›" reference in error text against real page and control names.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Support (11).

#### SC-039 · A broken agent stays "connected" and cannot be reconnected

- **Reviewers and original IDs:** Support. CX-C5.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Recovery
- **Description:** A failed task never changes the agent's state. The profile offers only Remove Agent.
- **Files:** `macos/Sources/ShadowCodeApp/Views/AgentsView.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeApp/Model/WorkspaceSetupAction.swift`, `docs/USER_GUIDE.md`
- **Lines:** AgentsView.swift 235-244; Coordinator.swift 552, 596-627, 1498-1520; WorkspaceSetupAction.swift 25; USER_GUIDE.md 9
- **Evidence:**
  - Traced (Support): The welcome text says to "reconnect one" and the guide says to "check the disconnected agent". Neither is possible.
- **Reproduction:** Connect an agent, move its program, send a message.
- **Expected:** A warning and a way to reconnect.
- **Actual:** The agent still shows as connected.
- **Customer impact:** The customer must remove the agent and lose its name, role and instructions.
- **Root cause:** No state change on failure and no check action.
- **Recommended correction:** Add Check Again to the profile. It finds the program, tests it, and updates the path and state. Mark the agent as needing attention when its program is missing.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `d8246619`, `c7a29bab`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Connect a fixture agent, move its program, send a message, then require a warning and a working Check Again.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. Support (11).

#### SC-040 · A project cannot be removed

- **Reviewers and original IDs:** Support. QA and the Principal Engineer noted it as a preference. CX-C8; QA and PSE preferences.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Data control
- **Description:** The removal function has no caller. Saved room templates have the same gap.
- **Files:** `macos/Sources/ShadowCodeApp/Views/WorkspaceViews.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** WorkspaceViews.swift 168-194; Coordinator.swift 237
- **Evidence:**
  - Traced (Support): Projects offers New Conversation and Show in Finder only. The rendered page confirms it.
  - Traced (Principal Engineer): If the function is used, `Store.deleteWorkspace` should also remove conflict-resolution records.
- **Reproduction:** Open the wrong folder, then look for a way to remove it.
- **Expected:** A Remove Project action.
- **Actual:** None.
- **Customer impact:** A mistake stays forever.
- **Root cause:** The control was never built.
- **Recommended correction:** Add "Remove Project…" with a confirmation that counts rooms and memories and says the folder is not touched. Remove conflict-resolution records too. Add template deletion.
- **Limits on the fix:** Must not touch the project folder.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Corrected. Commits `d8246619`, `77349b31`, `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Remove a project. Its rooms, memories and conflict records go, and its folder stays.
- **Independent verifier:** Product (10)
- **Final result:** VERIFIED. QA (05).

#### SC-041 · The memory editor closes before the save succeeds

- **Reviewers and original IDs:** Support. CX-C9.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Lost input
- **Description:** Save starts the write and closes the sheet in the same step.
- **Files:** `macos/Sources/ShadowCodeApp/Views/WorkspaceViews.swift`, `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeKit/Support/PathGuard.swift`
- **Lines:** WorkspaceViews.swift 36-38; AppModel.swift 1127; PathGuard.swift 84
- **Evidence:**
  - Traced (Support): A body over 8,000 characters is rejected after the sheet closes. An alert appears, but the text is gone.
- **Reproduction:** Save a memory of 8,001 characters.
- **Expected:** The sheet and text stay.
- **Actual:** The text is lost.
- **Customer impact:** Typed notes are lost.
- **Root cause:** The result of the save is not awaited.
- **Recommended correction:** Wait for the save and close only on success. Show the limit in the sheet.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Save 8,001 characters and require the sheet and text to stay.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. QA (05).

#### SC-042 · The documented build needs a folder on the owner's drive

- **Reviewers and original IDs:** CTO. CTO-C2.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Build
- **Description:** The scripts default to an absolute path on an external volume.
- **Files:** `macos/scripts/build-app.sh`, `macos/scripts/build-llama.sh`, `macos/scripts/install.sh`, `README.md`
- **Lines:** build-app.sh 11; build-llama.sh 8; install.sh 13; README.md 286-300
- **Evidence:**
  - Executed (CTO): With an unmounted volume name, the llama.cpp step stopped with "Permission denied", exit 128. SwiftPM refused such a path for a small package. The whole app build was not run this way.
  - Traced (Principal Engineer): Correction: README line 296 does mention the variable, but only as the output location.
- **Reproduction:** Leave `SHADOWCODE_BUILD_ROOT` unset where that volume is absent.
- **Expected:** README commands produce an app.
- **Actual:** They stop with a permission error.
- **Customer impact:** Contributors cannot build an open-source product as documented.
- **Root cause:** A personal default was committed.
- **Recommended correction:** Default to a per-user cache folder.
- **Limits on the fix:** Must keep the variable: the owner's disk layout depends on it.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `b3118feb`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Search the scripts for hard-coded external volume paths, and run the build with the variable unset.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. CTO (02).

#### SC-043 · License texts for two compiled-in libraries are missing

- **Reviewers and original IDs:** CTO. CTO-C3.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Licensing
- **Description:** nlohmann/json and cpp-httplib are MIT and are inside the packaged model server. The Chief rules this a hard gate on giving the app to anyone else.
- **Files:** `macos/scripts/build-app.sh`, `macos/THIRD_PARTY_NOTICES.md`, `scripts/build-llama.cpp.sh`
- **Lines:** build-app.sh 61-65; THIRD_PARTY_NOTICES.md whole file; build-llama.cpp.sh 170-172
- **Evidence:**
  - Measured (CTO): The helper holds 259 nlohmann/json symbols and 2,872 cpp-httplib symbols. No file in the Licenses folder names either.
  - Measured (Principal Engineer): Confirmed the 259 symbols and the missing files.
- **Reproduction:** Search the helper's symbols and the Licenses folder for both names.
- **Expected:** Every compiled-in component has its text.
- **Actual:** Two do not.
- **Customer impact:** Distribution does not meet the license terms.
- **Root cause:** The Mac script copies only the top-level llama.cpp license.
- **Recommended correction:** Copy both texts from the pinned checkout, extend the notices table and check the other vendored code.
- **Limits on the fix:** No product code change is needed.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `b3118feb`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Fail assembly when an expected license file is missing or empty.
- **Independent verifier:** CISO (04)
- **Final result:** VERIFIED. CTO (02).

#### SC-044 · Any existing executable is accepted as the pinned model server

- **Reviewers and original IDs:** CTO. CTO-C4.
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Supply chain
- **Description:** The build is skipped if `llama-server` is already executable.
- **Files:** `macos/scripts/build-llama.sh`
- **Lines:** build-llama.sh 16
- **Evidence:**
  - Executed (CTO): A substitute program that only returns 42 was accepted. The script exited 0.
  - Measured (CTO): The code in build 985 is identical to the cached binary. No wrong binary was found.
- **Reproduction:** Place any arm64 executable that links only system libraries at `build-rel/bin/llama-server`.
- **Expected:** The helper is built from the pinned source.
- **Actual:** The substitute is accepted.
- **Customer impact:** An earlier or altered binary would be signed and notarized. Changed flags have no effect until the cache is deleted.
- **Root cause:** The cache check tests existence only.
- **Recommended correction:** Release builds start clean. Development caches are keyed by commit, flags and compiler, and a modified checkout is refused. Record the helper digest and toolchain in the receipt.
- **Limits on the fix:** Must not force every development build to recompile llama.cpp.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `b3118feb`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Repeat the substitute case and require a rebuild or a failure.
- **Independent verifier:** CISO (04)
- **Final result:** VERIFIED. CTO (02).

#### SC-045 · Tests draw the interface under a different SDK stamp from the shipped app

- **Reviewers and original IDs:** Principal Engineer. PSE-X1 (ID given here; raised without a number in cross-examination).
- **Severity:** P2. Unchanged from the original rating.
- **Category:** Test evidence
- **Description:** The test runners are stamped 27.0 and the app 15.0. The host decides which style is drawn. The Chief upheld this as a test-validity fault, not a customer defect.
- **Files:** `macos/Tests/ShadowCodeAppTests/SnapshotTests.swift`
- **Lines:** SnapshotTests.swift 7-14, 87-125
- **Evidence:**
  - Measured (Principal Engineer): `swiftpm-testing-helper` and `xctest` are stamped 27.0.
  - Executed (Principal Engineer): Control code stamped 15.0, loaded into a host stamped 27.0, drew at the 27.0 sizes.
- **Reproduction:** Compare the stamps of the test runner and the packaged app.
- **Expected:** Images come from a host with the shipped stamp.
- **Actual:** Tests draw the newer style. Customers get the older one.
- **Customer impact:** A layout can pass in tests and differ in the app. ShadowCode's snapshot images show the wrong control style.
- **Root cause:** The runner's stamp was never considered.
- **Recommended correction:** Stamp the runner like the app and assert it. Then remake the release images, layout checks and accessibility checks.
- **Limits on the fix:** Must not treat existing images as proof of the shipped look.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `028bf4f6`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Assert that the image host's stamp equals the packaged app's stamp before images are written.
- **Independent verifier:** UX (06)
- **Final result:** VERIFIED. CTO (02).


### P3

#### SC-046 · The app is stamped with SDK 15.0 by accident

- **Reviewers and original IDs:** CTO. CTO-C1.
- **Severity:** P3. CTO rated P2. The Principal Engineer re-rated to P3, and the Chief ruled P3.
- **Category:** Platform
- **Description:** The stamp equals the deployment target, not the SDK used. macOS then applies older appearance rules.
- **Files:** `macos/scripts/build-app.sh`
- **Lines:** build-app.sh 32-35
- **Evidence:**
  - Measured (CTO): App and watchdog report `minos 15.0, sdk 15.0`. `llama-server` reports `sdk 27.2`. A test package gives 15.0 with the default build system and 27.0 with `--build-system native`. Title bar and toolbar: 66 points with 27.0, 52 with 15.0.
  - Measured (Principal Engineer): The same program shows most controls smaller under 15.0. Every control tried still laid out. Nothing shows a broken feature.
- **Reproduction:** Run `vtool -show-build` on the app's executable.
- **Expected:** The SDK used, or a recorded choice.
- **Actual:** The deployment target. Nothing checks it.
- **Customer impact:** Customers see the older control style. A toolchain change could alter the interface with no source change.
- **Root cause:** The default build system in Swift 6.4 stamps the deployment target.
- **Recommended correction:** Record the choice and assert 15.0 in the package check.
- **Limits on the fix:** Must not move to 27.0 in this cycle. That is a design change needing its own visual pass.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `b3118feb`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Assert `minos` and `sdk` on the app and both helpers after assembly.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. CTO (02).

#### SC-047 · An agent's own "cancelled" is shown as "Stopped by you", and a stream with no finish event as Done

- **Reviewers and original IDs:** Chief. CARO-C5 of cross-examination (called CARO-X5 here, because Round 1 also has a CARO-C5).
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Correctness
- **Description:** Both outcomes are recorded without a matching request or finish.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** Coordinator.swift 1479-1480, 1488-1494
- **Evidence:**
  - Traced (Chief): Trace only. Whether a real agent does either is not shown.
- **Reproduction:** Have a scripted agent report "cancelled" with no Stop. Then end its stream with no finish event.
- **Expected:** Failed with a plain explanation.
- **Actual:** By trace, "Stopped by you" and Done.
- **Customer impact:** The record credits the user, or claims success, wrongly.
- **Root cause:** The code assumes the cause.
- **Recommended correction:** Covered by the settle routine in Group A: "cancelled" with no request is Failed with a plain explanation, and the no-finish path uses the same routine.
- **Limits on the fix:** Must not change a real user stop.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5bdd2ee8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Both scripted cases, in the shared table test of SC-002.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Principal Engineer (03).

#### SC-048 · One main-thread stall of 50 to 95 ms as a room starts filling

- **Reviewers and original IDs:** Performance. The Chief raised the stall as a concern. PERF-C1; CARO concern 1.
- **Severity:** P4. Performance lowered it from P3 after Round 2.
- **Category:** Performance, main thread
- **Description:** The wait is in returning to the main thread, not in the database.
- **Files:** `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeApp/Views/RoomView.swift`
- **Lines:** AppModel.swift 512-530; RoomView.swift 200-268
- **Evidence:**
  - Measured (Performance): 10 of 18 fills passed 50 ms: 1 of 6 with no history, 5 of 6 at 1,000 messages and 4 of 6 at 10,000. Worst 95 ms. Database time stayed under 0.5 ms.
  - Traced (Reliability): "At any history size" is thin for size 0: one fill, 51.8 ms.
- **Reproduction:** Run the room probe with 230 sends and `--history 1000`.
- **Expected:** No send waits more than 50 ms.
- **Actual:** Usually one or two do.
- **Customer impact:** A brief hitch. Nothing is lost.
- **Root cause:** Partly known. It fits the first full layout. The view responsible is not proven.
- **Recommended correction:** Add timing marks around the first publish and first layout, then fix the view they identify.
- **Limits on the fix:** Must not shorten history on this evidence. Must not delay or drop row updates.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Open. The product was not changed. Commit `5d88d77b` gave the room probe messages of real length, and the stall was measured again.
- **Verification method:** Six fills each at 0, 1,000 and 10,000 messages, with 1,000-character messages added, on a quiet Mac. A strict 50 ms gate would be flaky on a busy one.
- **Independent verifier:** Reliability (08)
- **Final result:** NOT FIXED. Performance (07) lowered it to P4 after measuring messages of real length: 1 of 6 fills passed 50 ms with 1,000 earlier messages and 2 of 6 with 10,000. The worst was 56 ms. It says that no customer would notice. **Measured again at `dcbed274`:** 5 of 18 fills passed 50 ms with 1,000 earlier messages and 9 of 18 with 10,000. The worst was 65 ms. It stays P4.

#### SC-049 · Find rescans the whole conversation about four times per keystroke

- **Reviewers and original IDs:** Performance. PERF-C2.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Performance, main thread
- **Description:** `matches` is a computed property read several times per redraw.
- **Files:** `macos/Sources/ShadowCodeApp/Views/RoomView.swift`
- **Lines:** RoomView.swift 121-125, 136-142, 151
- **Evidence:**
  - Measured (Performance): One scan of 10,000 messages took 15 ms at 400 characters each and 45 ms at 1,500. Totals of about 60 and 180 ms per keystroke are calculated, not measured.
  - Traced (Reliability): The repeated reads are confirmed.
- **Reproduction:** Search a long room for text that is not there.
- **Expected:** One scan per change of query.
- **Actual:** About four.
- **Customer impact:** Slow typing in Find in long rooms.
- **Root cause:** Results are not stored.
- **Recommended correction:** Compute matching IDs once when the query or messages change, keep them in state, and wait briefly between keystrokes.
- **Limits on the fix:** Must not show stale matches while a reply streams.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Count scans per query change and require one.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Performance (07).

#### SC-050 · Each streaming update redraws the entire reply

- **Reviewers and original IDs:** Performance. PERF-C3.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Performance, main thread
- **Description:** Every Markdown block is rebuilt from the full text and identified only by position.
- **Files:** `macos/Sources/ShadowCodeApp/Views/MarkdownView.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** MarkdownView.swift 13; Coordinator.swift 1405-1420
- **Evidence:**
  - Measured (Performance): One added token: 14 ms at 32 KB, 20 to 24 ms at 64 KB and 42 to 47 ms at 128 KB. Updates arrive up to every 33 ms. Parsing is at most 1.6 ms.
- **Reproduction:** Stream a reply longer than 64 KB.
- **Expected:** Finished paragraphs are not laid out again.
- **Actual:** All blocks are.
- **Customer impact:** Typing and scrolling slow down in very long replies. Replies under 8 KB are fine.
- **Root cause:** Blocks cannot be compared.
- **Recommended correction:** Make each block an equatable view so unchanged blocks are skipped. Slow the updates for very long replies if that is not enough.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `b815fbd5`, test in `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** One token added to a 128 KB reply takes under 16 ms at the median.
- **Independent verifier:** UX (06)
- **Final result:** VERIFIED. Performance (07).

#### SC-051 · Approval lookups read the whole table, including stored diffs

- **Reviewers and original IDs:** Performance. PERF-C4.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Performance, database
- **Description:** Only the ID is indexed.
- **Files:** `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** Store.swift 46, 162-200, 249-260, 1340-1353
- **Evidence:**
  - Measured (Performance): Pending query: 12 ms with 1,000 approvals and 51 ms with 5,000. With two indexes, 1.6 to 1.9 ms.
  - Measured (Reliability): At 5,000 approvals: 41.9 ms by scan, 0.00 ms with indexes. Both built in 47 ms.
  - Executed (Reliability): Building the indexes in a full library failed with "database or disk is full".
  - Traced (Reliability): A numbered migration raises the version to 9, and every existing build then refuses the library.
- **Reproduction:** Ask SQLite for the query plan. It reports a scan of `approvals`.
- **Expected:** Lookups do not grow with history.
- **Actual:** They do.
- **Customer impact:** A slowly growing cost off the main thread. SC-002 adds a lookup to every Stop.
- **Root cause:** Missing indexes.
- **Recommended correction:** Create indexes on `task_id` and `(state, created_at)` outside the numbered migrations, with `IF NOT EXISTS`, in one transaction. On failure, log and carry on, as lines 193-196 do. Land it with SC-002 and SC-003.
- **Limits on the fix:** Must not raise `user_version`. Must not stop the library opening. Must not copy line 177, which uses a plain `try`. Must not claim the room-scoped query is fixed (6.7 ms). No third index is needed.
- **Fix group:** G2, Library storage
- **Correction status:** Corrected. Commit `96c72cfe`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Both query plans use an index. The version stays 8. A failed index build still opens the library.
- **Independent verifier:** CTO (02)
- **Final result:** VERIFIED. Performance (07).

#### SC-052 · Any change reloads the entire conversation

- **Reviewers and original IDs:** Performance. PERF-C5.
- **Severity:** P4. Performance lowered it from P3 after Round 2.
- **Category:** Performance, large rooms
- **Description:** Messages, tasks, tools, conflicts and memories are all read again. Quick Chat reads a full transcript to keep six messages.
- **Files:** `macos/Sources/ShadowCodeApp/Model/AppModel.swift`
- **Lines:** AppModel.swift 512-530, 620-643, 785
- **Evidence:**
  - Measured (Performance): Median settle time: 44 ms with no history and 87 ms at 10,000 messages. Peak memory rose by about 27 MiB, with messages of about 10 characters.
- **Reproduction:** Compare settle times at 0 and 10,000 messages.
- **Expected:** Adding one message costs about the same in any room.
- **Actual:** It doubles.
- **Customer impact:** Extra work in long rooms.
- **Root cause:** No "changed since" read exists.
- **Recommended correction:** Load only the changed rows, or limit Quick Chat's query first as the low-risk step.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G4, App state, sidebar, memory and projects
- **Correction status:** Open. Commit `c4d59fa7`. Quick Chat and Memory read less. The room still reads every message on any change.
- **Verification method:** One new message in a 10,000-message room reads a bounded number of rows.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** NOT DONE beyond the first step. Performance (07) lowered it to P4: a full read of 10,000 messages takes 13 ms, off the main thread.

#### SC-053 · "Remember" fails on messages older than the latest 500

- **Reviewers and original IDs:** Principal Engineer. PSE-C7.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Incorrect result
- **Description:** `remember` searches one page of 500 messages.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** Coordinator.swift 2039-2041
- **Evidence:**
  - Executed (Principal Engineer): In a room of 512 messages, all visible, remembering the first answered "That message is gone."
- **Reproduction:** Remember the first message in a room with more than 500 later ones.
- **Expected:** The note is saved.
- **Actual:** "That message is gone."
- **Customer impact:** Older messages cannot be remembered.
- **Root cause:** A page limit.
- **Recommended correction:** Load the message by ID, as line 843 does, and check its room.
- **Limits on the fix:** Must not skip the room check.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `5612634b`. See `15-CORRECTION-LOG.md`.
- **Verification method:** The reproduction above.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED. QA (05).

#### SC-054 · Messages to Grok Bot are cut at 20,000 characters without notice

- **Reviewers and original IDs:** Principal Engineer. PSE-C8.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Silent truncation
- **Description:** A message may have 32,000 characters.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/GrokBot/GrokBotSession.swift`, `macos/Sources/ShadowCodeKit/Support/PathGuard.swift`
- **Lines:** GrokBotSession.swift 72; PathGuard.swift 80
- **Evidence:**
  - Traced (Principal Engineer): The request body sends the first 20,000. Nothing tells the user or the agent.
- **Reproduction:** Send a 25,000-character message to Grok Bot.
- **Expected:** Sent whole or refused.
- **Actual:** Cut.
- **Customer impact:** The agent answers a partial message.
- **Root cause:** A silent limit.
- **Recommended correction:** Refuse a longer message with a clear explanation. The CTO calls this the safer fix, because the service's limit is unknown.
- **Limits on the fix:** Must not cut silently.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commit `c866e2cb`. See `15-CORRECTION-LOG.md`.
- **Verification method:** A 25,000-character message is complete or refused.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. CISO (04).

#### SC-055 · An unreadable file is recorded as successfully written

- **Reviewers and original IDs:** Reliability. SRE-C4.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Recovery accuracy
- **Description:** A failed read gives no data. That does not equal the original text, so the code takes the "was written" branch.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** Coordinator.swift 1967-1975; Store.swift 1454-1462
- **Evidence:**
  - Traced (Reliability): Complete trace.
  - Traced (QA): Leaving the record `applying` makes the store refuse its approvals with "An edit from this request is being saved."
- **Reproduction:** Stop during a conflict resolution. Reopen with the project folder unavailable.
- **Expected:** "Could not be checked".
- **Actual:** "Was written before ShadowCode stopped. Undo is available."
- **Customer impact:** A false recovery record in a rare case.
- **Root cause:** Read failure and changed text are not told apart.
- **Recommended correction:** Use a separate "could not be checked" state, or retry while the app runs.
- **Limits on the fix:** Must not leave the record `applying` for the whole session, as first proposed. Must keep today's behavior for a readable file with other text.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `bd28687d`. See `15-CORRECTION-LOG.md`.
- **Verification method:** QA's test: seed an `applying` record whose file is missing, reconcile, and require no "was written" entry. Then require that its approvals are not blocked.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. Principal Engineer (03).

#### SC-056 · A failed model deletion is hidden and its file is forgotten

- **Reviewers and original IDs:** Reliability. SRE-C5.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Storage
- **Description:** The file removal uses `try?`, then the record is deleted regardless.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** Coordinator.swift 2174-2181
- **Evidence:**
  - Traced (Reliability): Complete trace.
- **Reproduction:** Delete a model whose file cannot be removed.
- **Expected:** An error, with the model still listed.
- **Actual:** The model disappears and its file remains.
- **Customer impact:** Gigabytes stay on disk unseen.
- **Root cause:** A swallowed error.
- **Recommended correction:** Stop on any removal error except "file not found".
- **Limits on the fix:** Must still delete the record when the file is already gone. For an imported model, must remove only the link, never its target.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `bd28687d`. See `15-CORRECTION-LOG.md`.
- **Verification method:** QA's test: make the models folder read-only, call `deleteModel`, and require an error and a kept record. Restore permissions in cleanup.
- **Independent verifier:** CTO (02)
- **Final result:** VERIFIED. Reliability (08).

#### SC-057 · A model can be deleted while an agent is using it

- **Reviewers and original IDs:** CTO, Principal Engineer. CTO-X1 (ID given here; raised without a number in cross-examination); PSE concern 2.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Reliability
- **Description:** `unloadModel` refuses while a request is active. `deleteModel` stops the server without checking.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeApp/Views/ModelsView.swift`
- **Lines:** Coordinator.swift 2174-2188; ModelsView.swift 128-133
- **Evidence:**
  - Traced (CTO): The confirmation dialog does not check either.
- **Reproduction:** Delete the model during a local agent's reply.
- **Expected:** A refusal, as for Unload.
- **Actual:** By trace, the server stops mid-request.
- **Customer impact:** Running work fails.
- **Root cause:** The guard was added to one of two paths.
- **Recommended correction:** Apply the same refusal before stopping or deleting anything.
- **Limits on the fix:** Must not stop the server first.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `bd28687d`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Delete during an active request and require a refusal and a live server.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. CTO (02).

#### SC-058 · A force quit during install can leave partial folders or hide the working runtime

- **Reviewers and original IDs:** Reliability. SRE-C6.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Interrupted install
- **Description:** Replacement uses two moves. Nothing cleans up at launch or at the next install.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/RuntimeInstall.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawInstall.swift`
- **Lines:** RuntimeInstall.swift 151, 236, 276-296; OpenClawInstall.swift 162
- **Evidence:**
  - Traced (Reliability): Stopping between the moves leaves only the `.old-` folder.
  - Traced (QA): OpenClaw creates the same kind of partial folder.
- **Reproduction:** Force quit during installation, or between the two moves.
- **Expected:** Leftovers removed and the old runtime restored.
- **Actual:** Leftovers stay, or the agent looks uninstalled.
- **Customer impact:** Wasted space or a reinstall.
- **Root cause:** No reconciliation step.
- **Recommended correction:** At launch and at the next install, restore an `.old-` folder when the destination is missing and remove stale partial folders. Cover OpenClaw.
- **Limits on the fix:** Must not run only at the next install. Must not delete a partial folder another install is using. Must not restore over a present runtime.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commit `501930ca`. See `15-CORRECTION-LOG.md`.
- **Verification method:** QA's test: seed only an `.old-` folder, reconcile, and require the runtime back. Then seed both and require the current one untouched.
- **Independent verifier:** CTO (02)
- **Final result:** VERIFIED. Reliability (08).

#### SC-059 · Message search ignores case only for ASCII letters

- **Reviewers and original IDs:** QA, Principal Engineer. QA-C6; PSE preference.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Localization
- **Description:** SQLite's built-in `LIKE` folds only ASCII case.
- **Files:** `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** Store.swift 836-843
- **Evidence:**
  - Executed (QA): For "ÜBERSICHT der Änderungen", "ÜBERSICHT" matched. "übersicht" and "änderungen" did not. Room search found "Ärger" from "ärger".
- **Reproduction:** Search for an accented word in the other case.
- **Expected:** A match.
- **Actual:** Nothing.
- **Customer impact:** Customers writing in German, French, Spanish, Greek or Russian are told nothing matches.
- **Root cause:** ASCII-only folding.
- **Recommended correction:** Register a Unicode-aware comparison function, or search a stored folded copy.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G2, Library storage
- **Correction status:** Corrected. Commit `88fd4060`. See `15-CORRECTION-LOG.md`.
- **Verification method:** The four queries above.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED. QA (05).

#### SC-060 · One test fails when the temporary folder has a long path

- **Reviewers and original IDs:** QA, Chief, Principal Engineer, CTO. QA-C7, CARO-C4; PSE and CTO preferences.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Test reliability
- **Description:** The app shows the first 300 characters of the folder. The test expects the whole path. This is a test fault.
- **Files:** `macos/Tests/ShadowCodeKitTests/OpenInterpreterTests.swift`, `macos/Sources/ShadowCodeKit/Adapters/OpenInterpreter/AppServerSession.swift`
- **Lines:** OpenInterpreterTests.swift 257; AppServerSession.swift 252
- **Evidence:**
  - Executed (QA, Principal Engineer, Chief): The baseline failed because of this test alone. It passed from a shorter folder, three runs of three for QA and for the Principal Engineer.
- **Reproduction:** Run the suite with a temporary folder path over 300 characters.
- **Expected:** Pass.
- **Actual:** Fail.
- **Customer impact:** The suite is red when the product is correct.
- **Root cause:** The test ignores the display limit.
- **Recommended correction:** Compare with the same 300-character prefix, and add a deliberate long-path case.
- **Limits on the fix:** Must not change the product.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `d3c94636`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Run the full suite from short and long temporary folders with no failure.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. CTO (02).

#### SC-061 · Project screenshots cover empty states only

- **Reviewers and original IDs:** Chief. CARO-C5 of Round 1.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Evidence
- **Description:** The image test uses a project with no agents.
- **Files:** `macos/Tests/ShadowCodeAppTests/SnapshotTests.swift`
- **Lines:** SnapshotTests.swift 7-14, 87-125
- **Evidence:**
  - Traced (Chief): Source read and images viewed. None shows a conversation, running task or approval card. The comment on dark sidebars does not match them.
  - Traced (UX): Extra states had to be rendered separately.
- **Reproduction:** Look through the 40 snapshot images.
- **Expected:** The product at work.
- **Actual:** First-run and empty states.
- **Customer impact:** The main screen's look cannot be approved from this evidence. UX says it is why SC-033 and SC-073 survived.
- **Root cause:** The fixture has no activity.
- **Recommended correction:** Add a fixture with a long transcript, a running task, a pending edit card, open and resolved conflicts, a failure and each setup page. Capture selection and dark labels correctly. Correct the comment. Do it with SC-045.
- **Limits on the fix:** Must not count today's black sidebar text as a product defect.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `028bf4f6`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Render those states in light and dark, normal and compact.
- **Independent verifier:** Accessibility (09)
- **Final result:** VERIFIED. CTO (02).

#### SC-062 · No CI job compiles Release or assembles the app

- **Reviewers and original IDs:** CTO, Chief. CTO-C5; CARO concern 2.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** CI
- **Description:** The Mac job runs debug tests only. README documents this.
- **Files:** `.github/workflows/ci.yml`
- **Lines:** ci.yml 36
- **Evidence:**
  - Traced (CTO): SC-046, SC-042, SC-043 and SC-044 all sit in this gap.
  - Traced (Chief): CI also uses an older compiler and never launches the bundle.
- **Reproduction:** Read the workflow.
- **Expected:** Assembly and signing run per change.
- **Actual:** They first run by hand.
- **Customer impact:** A packaging fault reaches the release step first.
- **Root cause:** Packaging was left manual.
- **Recommended correction:** Add a job that runs `build-app.sh --test` with ad hoc signing and verifies the bundle. The Chief also asks for the bundle to be started.
- **Limits on the fix:** Must not need signing secrets in CI.
- **Fix group:** G8, Build, licensing, CI and test evidence
- **Correction status:** Corrected. Commit `8fdafcab`. The same commands passed on one Mac. **Later:** the job ran on GitHub, crashed at `46a5b9c9` because of SC-117, and passed at `dada19b4` and `c27ac60d`.
- **Verification method:** The job itself, which also checks the SDK stamp and licenses.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED BY TRACE. CTO (02). The same commands passed on this Mac. That was before the job ran on GitHub in pull request 2.

#### SC-063 · The release page names 2.3.1 as current and omits the Mac process

- **Reviewers and original IDs:** CTO. CTO-C6.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Documentation
- **Description:** CONTRIBUTING sends everyone to the older page.
- **Files:** `docs/RELEASING.md`, `CONTRIBUTING.md`
- **Lines:** RELEASING.md 1-3; CONTRIBUTING.md last line
- **Evidence:**
  - Traced (CTO): README says 3.0.1. No product document searched describes Mac signing and notarization. The release tool's repository has no remote.
- **Reproduction:** Follow CONTRIBUTING to the release page.
- **Expected:** The current process.
- **Actual:** The previous generation's.
- **Customer impact:** Losing one disk would lose the Mac release process.
- **Root cause:** The page was not updated.
- **Recommended correction:** Label the page as 2.x and add a short Mac page. The CTO also asks for a remote backup of the release tool, which is outside this repository.
- **Limits on the fix:** A label and a short page are enough.
- **Fix group:** G7, Help, menus and documents
- **Correction status:** Corrected. Commit `f4126465`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Check that the documented Mac version matches Info.plist.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED. CTO (02).

#### SC-064 · Mac customers get a guide that is mostly about another product

- **Reviewers and original IDs:** Product, Support, Chief. CPO-C7, CX-C10; CARO preference.
- **Severity:** P3. CPO-C7 was P3. CX-C10 was P2, re-rated to P3 by Support.
- **Category:** Documentation
- **Description:** The Mac part fills the first 73 of 1,370 lines. README opens with build notes.
- **Files:** `docs/USER_GUIDE.md`, `README.md`, `docs/MAC_PARITY.md`
- **Lines:** USER_GUIDE.md 1-76, 425, 1311; README.md 1-60, 311-597; MAC_PARITY.md row 38
- **Evidence:**
  - Traced (Product): The rest describes 2.x shortcuts and features the Mac app lacks. README gives two positions on 2.x packages.
  - Traced (Support): Line 76 labels the change. README lines 361-363 disclose that no 2.x packages are published. Lines 386 and 408 still read as if they are.
  - Traced (Records officer): Product's claim that a later part returns to Mac instructions is correct: lines 425 and 1311.
- **Reproduction:** Read the guide as a Mac customer.
- **Expected:** One product's instructions.
- **Actual:** Two, mixed.
- **Customer impact:** People follow features the Mac app lacks. The app opens its own Help page, which limits the harm.
- **Root cause:** New text was added in front of the old manual.
- **Recommended correction:** Add a line at the top of the guide saying where the Mac part ends. Start README with what the app is, how to install it and where to get help. Say at lines 386 and 408 that the 2.3.1 packages are not currently published.
- **Limits on the fix:** Must not move or rename USER_GUIDE.md: many documents, `native/core/src/updates.rs:853` and two UI tests use its path. If it is split, move the Mac part out.
- **Fix group:** G7, Help, menus and documents
- **Correction status:** Corrected. Commit `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Check that the Mac part has no Ctrl shortcuts or 2.x-only features, and that every control it names exists.
- **Independent verifier:** CTO (02)
- **Final result:** VERIFIED. Product (10) by trace, Support (11).

#### SC-065 · README says the setup tile shows license and Supported status

- **Reviewers and original IDs:** Product. CPO-C8.
- **Severity:** P3. P3 from Product. The Chief lists it under "taste, or not worth fixing now", without a new rating.
- **Category:** Overclaim
- **Description:** It shows neither.
- **Files:** `README.md`, `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift`
- **Lines:** README.md 145-147; OnboardingView.swift 140-190
- **Evidence:**
  - Traced (Product): The tile shows rank or publisher, and Installed or Not installed. Support did not verify this independently.
- **Reproduction:** Compare README with the setup tile.
- **Expected:** Matching description.
- **Actual:** Two promised facts are absent.
- **Customer impact:** Minor.
- **Root cause:** The tile was simplified later.
- **Recommended correction:** Correct the sentence.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G7, Help, menus and documents
- **Correction status:** Corrected. Commit `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Include it in the documentation label check.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED BY TRACE. Product (10) by trace.

#### SC-066 · A standing permission is sent when the agent offers no "once" option

- **Reviewers and original IDs:** CISO. SEC-C7.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Approval enforcement
- **Description:** Settings says such choices are treated as "allow once".
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`
- **Lines:** Coordinator.swift 1686-1688; AppModel.swift 982-984; SettingsView.swift 205
- **Evidence:**
  - Traced (CISO): No shipping agent was observed doing this.
- **Reproduction:** Send options containing only `allow_always` and `reject_once`, then approve.
- **Expected:** Refused with a reason.
- **Actual:** The standing option is sent.
- **Customer impact:** It breaks an "Always on" statement.
- **Root cause:** No check for a missing "once" option.
- **Recommended correction:** Refuse the request and explain why.
- **Limits on the fix:** Must not invent an option ID.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commits `d8246619`, `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Options containing only `allow_always` and `reject_once`.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. CISO (04).

#### SC-067 · Help understates what Grok Bot receives

- **Reviewers and original IDs:** CISO. SEC-C8.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Disclosure
- **Description:** The request also holds the room title and a folder path that normally contains the Mac account name.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/GrokBot/GrokBotSession.swift`, `macos/Resources/Help.html`, `README.md`
- **Lines:** GrokBotSession.swift 67-75; Help.html 43; README.md Grok Bot note
- **Evidence:**
  - Traced (CISO): Help says it receives "only the message you send it".
- **Reproduction:** Compare the request fields with Help.
- **Expected:** They match.
- **Actual:** Two fields are undisclosed.
- **Customer impact:** A wrong privacy statement.
- **Root cause:** Help was not checked against the request.
- **Recommended correction:** Disclose both, and leave out the room title.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commits `c866e2cb`, `0a37a6c8`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Compare the request fields with the documented list.
- **Independent verifier:** Support (11)
- **Final result:** VERIFIED. CISO (04).

#### SC-068 · Removing an agent leaves its private folder without saying so

- **Reviewers and original IDs:** CISO. SEC-C9.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Retention
- **Description:** Removal closes sessions and revokes credentials, but never removes the folder.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeApp/Views/AgentsView.swift`
- **Lines:** Coordinator.swift 558-572; AgentsView.swift 267-270
- **Evidence:**
  - Traced (CISO): The dialog does not mention the folder.
- **Reproduction:** Remove an agent and look for its folder.
- **Expected:** Deleted by choice, or disclosed.
- **Actual:** It stays silently.
- **Customer impact:** Private data outlives the agent.
- **Root cause:** Missing step and wording.
- **Recommended correction:** Offer to delete the folder, or state its location and retention.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `d8246619`, `c7a29bab`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Remove an agent and check the chosen result.
- **Independent verifier:** Reliability (08)
- **Final result:** VERIFIED. CISO (04).

#### SC-069 · The storage "Total" omits several data folders

- **Reviewers and original IDs:** CISO. SEC-C10.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Data inventory
- **Description:** Agent runtimes, documents, damaged-library backups and the Grok Bot drop folder are not counted.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Storage.swift`
- **Lines:** Storage.swift 43-49
- **Evidence:**
  - Traced (CISO): The screen still says "Total".
- **Reproduction:** Place a file in each folder and read the total.
- **Expected:** All are counted.
- **Actual:** Some are not.
- **Customer impact:** A wrong figure.
- **Root cause:** Categories were not added with new folders.
- **Recommended correction:** Add the categories or rename the total.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G2, Library storage
- **Correction status:** Corrected. Commit `4bfee114`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Place a file in each folder and compare totals.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. CISO (04).

#### SC-070 · A request withdrawn by Open Interpreter leaves its card open

- **Reviewers and original IDs:** CISO, Principal Engineer. SEC-C12 (new in cross-examination); PSE concern 1.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Approval state
- **Description:** A comment says the card is answered as withdrawn. The code only forgets the request.
- **Files:** `macos/Sources/ShadowCodeKit/Adapters/OpenInterpreter/AppServerSession.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** AppServerSession.swift 181-185; Coordinator.swift 1456-1462, 1677-1693
- **Evidence:**
  - Traced (CISO): The coordinator stays suspended on the card. A later approval is recorded and nothing is sent. No ordinary trigger was found.
- **Reproduction:** Send `serverRequest/resolved` while its card is open, then approve.
- **Expected:** The card is withdrawn.
- **Actual:** A false "Approved" record.
- **Customer impact:** It fails safe for files, but the record is false.
- **Root cause:** No withdrawal path to the coordinator.
- **Recommended correction:** Fix with SC-023, using the same callback. Match IDs as whole JSON values, not integers only.
- **Limits on the fix:** Must do nothing when a `resolved` notice follows a normal answer.
- **Fix group:** G3, Agent adapters
- **Correction status:** Corrected. Commits `40eade5e`, `d8246619`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Withdraw before and after an answer, with integer and string IDs.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Principal Engineer (03).

#### SC-071 · Stored approvals keep the card title and reason unredacted

- **Reviewers and original IDs:** CISO. SEC-C14 (new in cross-examination).
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Data at rest
- **Description:** `detail` is redacted. The title and the "Asked to:" reason are not.
- **Files:** `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** Store.swift 1288-1296
- **Evidence:**
  - Traced (CISO): A command's first 80 characters can hold a credential.
- **Reproduction:** Store an approval whose title holds a token-like value and read the row.
- **Expected:** Redacted.
- **Actual:** Stored as is.
- **Customer impact:** A credential could stay in the library.
- **Root cause:** Redaction covers one of three fields.
- **Recommended correction:** Redact both on write.
- **Limits on the fix:** Must not redact the live card.
- **Fix group:** G2, Library storage
- **Correction status:** Corrected. Commits `c0127eaf`, `0f8ddca7`. See `15-CORRECTION-LOG.md`. Titles stored by older versions are redacted when they are read, since `7b065800`.
- **Verification method:** Store a marker credential in the title and reason, then search the database.
- **Independent verifier:** Principal Engineer (03)
- **Final result:** VERIFIED. CISO (04). The part about older titles was verified by reading.

#### SC-072 · Agent cards in a row differ in height and top edge

- **Reviewers and original IDs:** UX. UX-C5.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Alignment
- **Description:** Grid items are centred with natural heights.
- **Files:** `macos/Sources/ShadowCodeApp/Views/AgentsView.swift`
- **Lines:** AgentsView.swift 338-340
- **Evidence:**
  - Measured (UX): From rendered images: Grok starts at y 85 and Grok Bot at 78. AutoGPT starts at 330 and its neighbors at 337.
- **Reproduction:** Open Agents.
- **Expected:** Equal cards on one line.
- **Actual:** Ragged tops.
- **Customer impact:** A visible lack of finish. Nothing is hidden or blocked.
- **Root cause:** Centre alignment.
- **Recommended correction:** Align to the top and let each card fill its row. Apply the height inside the card, before its background.
- **Limits on the fix:** Must not shorten the "not yet verified" wording to make cards match.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `9e0dbeb8`, test in `8af52193`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Render cards with short and long text and require equal frames per row.
- **Independent verifier:** Product (10)
- **Final result:** VERIFIED. UX (06).

#### SC-073 · Short diffs leave a tall blank box

- **Reviewers and original IDs:** UX. UX-C6.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Spacing
- **Description:** The height assumes 18 points a line. Lines render at about 13.
- **Files:** `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`
- **Lines:** InspectorView.swift 304
- **Evidence:**
  - Measured (UX): About 60 blank points below an eight-line diff in the rendered images.
  - Measured (Product): The render has seven rows and about 50 blank points.
- **Reproduction:** Request approval for a short edit.
- **Expected:** The box ends with the diff.
- **Actual:** A blank block pushes the buttons down.
- **Customer impact:** On a compact window the decision buttons move away from the change.
- **Root cause:** A fixed line height.
- **Recommended correction:** Size to the rows up to the existing maximum.
- **Limits on the fix:** Must keep horizontal scrolling. Must not hide the last line behind a scroll bar.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `c4d59fa7`, `12dfe07e`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Blank space below the last line is under 20 points.
- **Independent verifier:** Accessibility (09)
- **Final result:** VERIFIED. UX (06).

#### SC-074 · Tool status symbols read as "Selected" and "Dotted Circle"

- **Reviewers and original IDs:** Accessibility. A11Y-C7.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Accessibility, names
- **Description:** The symbols' default names are exposed.
- **Files:** `macos/Sources/ShadowCodeApp/Views/RoomView.swift`, `macos/Sources/ShadowCodeApp/Views/InspectorView.swift`
- **Lines:** RoomView.swift 470; InspectorView.swift 101
- **Evidence:**
  - Executed (Accessibility): A fixture's tree exposes `checkmark.circle` as "Selected" and `circle.dotted` as "Dotted Circle".
- **Reproduction:** Read a tool row in the accessibility tree.
- **Expected:** "Completed", "In progress" or "Failed".
- **Actual:** Symbol names.
- **Customer impact:** Misleading history in the tool log.
- **Root cause:** No explicit value.
- **Recommended correction:** Hide the symbol and add the status as the row's value, as the plan list does.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commit `c4d59fa7`. See `15-CORRECTION-LOG.md`. It was reopened because it failed in the control style customers get, and corrected again in `2db17901`, `e99ecbc4` and `9ab34eae`.
- **Verification method:** Assert the row value for each status.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Accessibility (09).

#### SC-075 · Several failures are silent or have no next step

- **Reviewers and original IDs:** Support. CX-C11.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Feedback
- **Description:** A setting that fails to save still looks changed, including the command switch.
- **Files:** `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`, `macos/Sources/ShadowCodeApp/Views/SidebarView.swift`, `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`
- **Lines:** SettingsView.swift 29, 165; SidebarView.swift 138; Coordinator.swift 2041
- **Evidence:**
  - Traced (Support): "Issue New Key" has no confirmation or result, and it ends that agent's running work. A failed deletion check returns without a word. "That message is gone." and "Invalid waiting task." offer no next step.
- **Reproduction:** Change a setting while the store refuses writes.
- **Expected:** A visible error and the old value.
- **Actual:** The control looks changed.
- **Customer impact:** People believe a change was saved.
- **Root cause:** Errors are dropped.
- **Recommended correction:** Report save errors and revert the control. Confirm key replacement and show the result. Give every error a next step.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commits `5612634b`, `bd28687d`, `8af52193`, `c4d59fa7`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Use a failing store and require a visible error and the old value.
- **Independent verifier:** QA (05)
- **Final result:** VERIFIED. Support (11).

#### SC-076 · The Models page ignores the customer's own limits

- **Reviewers and original IDs:** Support. CX-C12.
- **Severity:** P3. Unchanged from the original rating.
- **Category:** Accuracy
- **Description:** The fit label uses the default budget. The unload text is fixed at 15 minutes.
- **Files:** `macos/Sources/ShadowCodeApp/Views/ModelsView.swift`, `macos/Sources/ShadowCodeApp/Views/SettingsView.swift`
- **Lines:** ModelsView.swift 69, 167; SettingsView.swift 104-137
- **Evidence:**
  - Traced (Support): With a 4 GB limit, the 7.68 GB model still says it runs well and is then refused. The setting may be 5 to 240 minutes.
- **Reproduction:** Set 4 GB and 60 minutes, then open Models.
- **Expected:** Both saved values are used.
- **Actual:** Neither is.
- **Customer impact:** Wrong guidance.
- **Root cause:** Defaults are read instead of settings.
- **Recommended correction:** Read both saved values.
- **Limits on the fix:** No limit was recorded in cross-examination.
- **Fix group:** G6, Setup, agents, models and Settings
- **Correction status:** Corrected. Commit `8af52193`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Set 4 GB and 60 minutes and check both texts.
- **Independent verifier:** Product (10)
- **Final result:** VERIFIED. Support (11).

### Added during corrections

The correction engineers found these after the baseline. They sit outside the severity order above.

#### SC-077 · A room with a short conversation could open blank

- **Reviewers and original IDs:** None. Found by the interface engineer while correcting SC-033.
- **Severity:** P2, by the Chief's ruling. The Principal Engineer had proposed P3 and UX P2. A waiting approval could be out of sight, but nothing was lost.
- **Category:** Room display
- **Description:** A short conversation could stay blank after the composer or the task strip changed height while the room opened.
- **Files:** `macos/Sources/ShadowCodeApp/Views/RoomView.swift`
- **Lines:** Not recorded.
- **Evidence:**
  - Executed (interface engineer): In a hosted test window of 760 by 560, a room with one request opened blank now and then. This was after a first, incomplete correction.
  - Reported (interface engineer): The original layout had the same fault. No separate run on it is recorded.
- **Reproduction:** Open a room with one waiting request in a small window. It does not happen every time.
- **Expected:** The conversation is shown.
- **Actual:** The conversation area is empty.
- **Customer impact:** The person may think the conversation is lost. The record names no data loss.
- **Root cause:** The view set no scroll position for its first draw, for size changes or for short content.
- **Recommended correction:** Set all three positions.
- **Limits on the fix:** A person who has scrolled up must keep their place.
- **Fix group:** G5, Room, approval card and accessibility
- **Correction status:** Corrected. Commits `12dfe07e`, `ac332c9f`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Open rooms with one request and with short conversations, many times, at several window sizes.
- **Independent verifier:** Principal Engineer (03), UX (06)
- **Final result:** VERIFIED. Principal Engineer (03) and UX (06). In 48 rooms at three sizes, none was blank.

#### SC-078 · Withdrawn: "Resolve Conflict" on an Inbox card does nothing

- **Reviewers and original IDs:** None. Reported by the interface engineer, who later withdrew it.
- **Severity:** None. This is not a defect.
- **Category:** Withdrawn report
- **Description:** The report said that the Inbox's conflict button does nothing. It came from reading the code, which was misread. The button never appears in the Inbox.
- **Files:** None changed.
- **Lines:** None.
- **Evidence:**
  - Executed (interface engineer): With two overlapping edits waiting, the Inbox showed no conflict and no button in three ways of opening it. The room showed both.
- **What remains true:** An Inbox card does not say that its edit overlaps another agent's edit. The room does. Adding this would be new behavior and needs a decision.
- **Correction status:** Withdrawn
- **Final result:** Withdrawn. Nothing was changed.

#### SC-079 · Stop could lose to an approval that was already on its way

- **Reviewers and original IDs:** None. Found by the Coordinator engineer while looking into an intermittent test failure.
- **Severity:** P1
- **Category:** Approval safety, records
- **Description:** If a session was busy, a Stop could be recorded while an approval was on its way to it. The agent was still told yes. Separately, approvals that the agent never heard were stored as approved.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Adapters/AgentAdapter.swift` and the session files, `macos/Sources/ShadowCodeKit/Actions/ActionSession.swift`, `macos/Sources/ShadowCodeKit/Persistence/Store.swift`
- **Lines:** Not recorded.
- **Evidence:**
  - Executed (Coordinator engineer): On the old code, a blocked session was told yes after Stop and wrote the file.
  - Measured (Coordinator engineer): 211 of 600 raced approvals were stored as approved although the agent never heard them.
  - Measured (Coordinator engineer): The intermittent failure itself was a test fault. In 4,980 rounds, 207 approvals were delivered and none came after a Stop in the same turn. The test counted Stops from earlier rounds.
- **Reproduction:** Approve a request while its session is busy, and press Stop before the session takes the answer.
- **Expected:** After Stop, the agent is not told yes, and the record says what the agent was told.
- **Actual:** The agent acted, or the record said approved for an answer that never arrived.
- **Customer impact:** A file could change after the person pressed Stop. The history could say that something was approved when it was not passed on.
- **Root cause:** The Coordinator checked for Stop and then called the session, with a gap between the two.
- **Recommended correction:** One gate per turn that every session writes its answer through. Stop closes it in the same step.
- **Limits on the fix:** An answer that was sent before Stop must stay approved.
- **Fix group:** G1, Coordinator
- **Correction status:** Corrected. Commit `314ca9bf`. See `15-CORRECTION-LOG.md`.
- **Verification method:** Block a session, approve, press Stop, and require no write and an expired record. Repeat the race under load.
- **Independent verifier:** Principal Engineer (03), QA (05)
- **Final result:** VERIFIED. Principal Engineer (03), QA (05).

#### SC-080 · Approving an edit could silently replace newer content in the file

- **Reviewers and original IDs:** None. Found by the Coordinator engineer in answer to a question about overlapping edits.
- **Severity:** P1, made final by the Chief. It could silently replace a person's newer work.
- **Category:** Data loss, approval safety
- **Description:** Approve never compared the card with the file on disk. If the file had changed since the edit was proposed, the edit replaced the newer content without a word.
- **Files:** `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift`, `macos/Sources/ShadowCodeKit/Coordinator/NewerChanges.swift` (new), `macos/Sources/ShadowCodeApp/Model/AppModel.swift`, `macos/Sources/ShadowCodeApp/Views/ApprovalKeys.swift`, `macos/Sources/ShadowCodeApp/Views/RootView.swift`, and the adapters that name files
- **Lines:** Not recorded.
- **Evidence:**
  - Executed (Coordinator engineer): Two scripted agents proposed edits of the same line. The first was approved, the file was changed by hand, and the second was approved. The second edit replaced both changes, its task ended Done and nothing was reported.
  - Limit: the scripted agent writes without checking. Whether a real agent would notice depends on that agent.
- **Reproduction:** Let an agent propose an edit. Change the file yourself. Approve the edit.
- **Expected:** The person is told that the file has newer changes before anything is replaced.
- **Actual:** The newer content is replaced silently.
- **Customer impact:** The person can lose their own work or another agent's approved work.
- **Root cause:** The Coordinator recorded the answer and told the agent yes. It never looked at the files.
- **Recommended correction:** Note the state of each named file when the card is made. Compare again on approval, and ask if anything differs.
- **Limits on the fix:** An unchanged file must need no extra step. Deny must never be checked.
- **Fix group:** Made by the interface engineer (G5), who was given the Coordinator and storage files for this item.
- **Correction status:** Corrected. Commit `adff15ec`. See `15-CORRECTION-LOG.md`.
- **Verification method:** A second agent's edit, a manual change, a deleted file, a created file, and another change after the warning. In the room and in the Inbox.
- **Independent verifier:** QA (05), Principal Engineer (03), UX (06), Performance (07), Accessibility (09)
- **Final result:** VERIFIED. Principal Engineer (03), QA (05), UX (06), Performance (07), Accessibility (09).

## 4. Enhancements (P4)

These are not defects.

| Item | Raised by | Note |
|---|---|---|
| Name the winning agent in the conflict banner ("Kept Hermes's edit") | UX (UX-C7, first P3) | Product re-rated to P4, because `InspectorView.swift:466` already prints both names in order. The Chief lists it as taste or not worth fixing now. If done, change display text only, keep the stored `keep_first` values, and match Activity (`Coordinator.swift:1882`) and the spoken summary. Test: the banner contains the chosen agent's name |
| Make Hermes ask before every command | Product | Better than wording alone, but a larger change. Not needed to close SC-008 |
| Give each distributed build its own version number | CTO | The Chief asks for the build number wherever a customer reports a problem. See SC-027 |
| Read the version in the agent handshake from the bundle | Principal Engineer | "3.0.1" is written by hand |
| Say whether Time Machine and other backups include conversations and agent folders | CISO | |
| Activity retention setting | CISO | |
| Report purge failures instead of ignoring them | CISO | |
| Allow a message that contains only an attachment | QA | |
| Strip local symbols and keep a separate symbol file | Performance | Cut the test program from 17.6 to 8.1 MB, or about 1.3 MB compressed |
| Resume interrupted model downloads | Reliability | |
| Say in README that time waiting for approval counts toward the task limit | Reliability | |
| In-app text size control for conversations | Accessibility | |
| Larger hit areas for small borderless chevrons and remove buttons | Accessibility | |
| Header traits on the remaining sheet titles | Accessibility | |
| Add Claude Code and Codex through a general agent connection | Product | Product calls this the largest commercial gap |
| Accept any compatible GGUF with a clear "not tested" label | Product | Separate from SC-025 |
| One recommended first agent, with one action that installs it and the model | Product | |
| Optional, privacy-preserving update check | Product | Separate from SC-027 |
| Hide or group agents that cannot be selected during setup | Product | |
| Checkpoints or rewind for approved changes | Product | |
| Mention Presentation Mode and the Quick Chat shortcut in Help | Support | |

These suggestions are already inside a defect: a copy before the first migration (CTO, SC-018), one shared routine that ends a turn (Principal Engineer, SC-002), removing a project (QA and Principal Engineer, SC-040), separating the older guide (Chief, SC-064) and the path-length test (CTO and Principal Engineer, SC-060).

## 5. Preferences

| Item | Raised by | Note |
|---|---|---|
| Split `Coordinator.swift` along its sections when they next change | CTO | The Principal Engineer sees no proven benefit in splitting for size. The Chief agrees |
| Move the 2.x trees to their own branch or repository | CTO | |
| Put the composer, task strip and transcript on one shared column | UX | |
| Use one maximum width for Agents (900) and Models (860) | UX | |
| Show the star-ranking date as a localized date, and more quietly | UX, Support | |
| One quiet brand moment in the empty main window | UX | |
| Replace "gateway" and "127.0.0.1" on Models with "stays on this Mac" | Support | |
| Keep Mission Control secondary until T3 Code users show demand | Product | |

Performance considered changing the start-up integrity check and rejected it. The check protects data and costs about 27 ms at 68 MB.

## 6. Unverified concerns

None of these was counted as a defect in Round 1. The list is kept as it was. Later work settled some of them:

- Number 1, in part: the read and write path rules were checked against the two agents' own path code (SC-022, SC-100). No live agent was run.
- Number 6: redirects from HTTPS to HTTP are refused since `e8a46458`. Number 7 stays, as a documented limit.
- Number 11 became SC-108, number 12 became SC-092, and numbers 16 and 17 became SC-103.
- Number 14: the CTO's own check of versions 1 to 6 passed. The project's tests still cover version 7 only.
- Number 20: explanations now use the darker ink (SC-035, A11Y-R3-2, A11Y-R4-1, A11Y-R4-3).
- Number 24 became SC-113.
- Number 28: the room probe now uses messages of real length. See SC-048.

### Security and agents

1. Whether OpenClaw itself reads outside the project, or refuses an outside write after approval. SC-022 and SC-006 cover ShadowCode's side only. (CISO)
2. Whether Hermes stays inside the project when it reads. Its wording makes the same claim and ShadowCode has no gate. (CISO)
3. No reviewer ran Hermes, so no unasked command was observed. SC-008 rests on the app's own text and configuration. (Product, UX)
4. Which shipping agents send the request forms in SC-019 and SC-066, or the endings in SC-047. (CISO, Chief)
5. Keychain items ask for "after first unlock" protection but use the login keychain, where that may not apply. A code comment may overstate protection. (CISO)
6. The web fetcher's private-address list omits some IPv6 transition ranges. It accepts a redirect from HTTPS to HTTP. (CISO)
7. Web page reads have a DNS rebinding gap. README documents it. (CISO)
8. Agent versions are fixed in source and the app has no update check, so a security fix needs a new ShadowCode release that users must find. (CTO)

### Data and reliability

9. A truly full disk during a turn may behave like either case in SC-014. (Reliability)
10. When a turn fails because the library is full, unsaved reply text is lost. The amount depends on the save interval. (Reliability)
11. If expiring an approval fails in the database, the waiting agent gets no answer until the task deadline (`Coordinator.swift:1667-1668`). (Reliability)
12. Two copies of the app on one library may mark each other's tasks as interrupted. No single-instance check was found. (Reliability)
13. One of five damaged test libraries opened without an error. Nobody checked whether its content had changed. (Reliability)
14. No populated library was upgraded from each older schema version. (CTO)
15. Some stored JSON columns fall back to defaults when they cannot be read. It is not known whether a user would notice. (CTO)
16. Opening a project may select an archived room. (QA)
17. Opening an existing project with no rooms may try to add the same folder twice. (QA)
18. A room title containing "/" may give an unexpected file name in the save panel. (QA)

### Interface and accessibility

19. The sidebar in a real window. Offscreen images show black selected rows and black dark-mode text. Accessibility reproduced this with a plain system sidebar, so it is treated as a capture artifact. A real-window picture is still missing. (QA, UX, Support, Chief, Accessibility)
20. Secondary grey text measures about 3.95:1 in light mode. It is Apple's own color. Only caption-size instructions move to the darker ink in SC-035. (UX, Accessibility, Product)
21. Command-Z reaching the conflict undo was shown, but no run with a stored conflict confirmed that the file is rewritten. (UX)
22. Shift-Command-C is declared on both the conflict banner and the approval card (`InspectorView.swift:161, 456`). The result with two conflicts was not tested. (Accessibility)
23. Messages have no heading or rotor structure, so moving between replies may be slow. (Accessibility)
24. Memory shows an empty search result when a saved filter has no matches (`ActivityInboxMemory.swift:388-389`). It may read as a fault. (Support)
25. "Add an Agent" and "Open a Project Folder" inside the room editor close it without mentioning typed changes (`RoomEditorSheet.swift:34, 69`). (Support)
26. Onboarding downloads the model without the license checkbox used on Models. This may be intentional. (Product)
27. In SC-007, nobody knows why the third room card was not approved. (Chief)

### Performance, release and tests

28. Performance figures use messages of about 10 characters. Real replies are far longer. This is Performance's top concern.
29. A new agent session loads every earlier message to build at most 12,000 characters (`Coordinator.swift:1296`). It was not timed. (Performance)
30. The view responsible for SC-048. (Performance, Chief)
31. The in-app agent download has not been run against its real source. README says so. (Product)
32. `release.yml` starts on any `v*` tag, including Mac tags. Nobody checked whether it is disabled on GitHub. (CTO)
33. The published 3.0.1 download is documented as not notarized. Support expects "can't be opened" requests. (Support)
34. About 46 skip records appear in a normal test run. They need an owner and a last-run date. (Chief)

### Conditions with no test evidence

- App update over an existing library, and uninstall. (QA)
- Non-English region formats. (QA)
- The gated login-Keychain test, the timed room session, the endurance tests, the benchmarks and four real-release install tests. (QA)
- Bridge reconnection, agent-session timeouts, Keychain failures, document creation and diagnostics export. (Reliability)
- Energy use over a day, memory over hours, the model helper's speed, and start-up in a normal release build. (Performance)
- Rendered Increase Contrast and Reduce Transparency states, a keyboard run in the packaged app, and an accessibility-tree walk of every screen. (Accessibility)
- Motion, hover states and real toolbars. (UX)
- The conflict resolution sheet and the last steps of the agent wizard. (Support)
- Parts of the source that reviewers said they did not read in full. Each report's section 9 lists them.
- Notarization of this commit, hosted CI state and a full license audit. (CTO, CISO)

### Raised and then refuted or withdrawn

- A project folder opened from Finder during a cold launch being lost. The Chief tested a replica and withdrew it.
- Black sidebar rows as a product defect. Accessibility refuted it as a capture artifact.
- The baseline test failure as a product fault. It is a test fault, SC-060.
- SC-078, the Inbox conflict button. The interface engineer had misread the code and withdrew it.
- The Chief's Round 1 proposal to match approvals to tool calls. She withdrew it, because they share no ID.

## 26 December 2026 UTC · Open findings through `194ddf2e`

**SC-048 remains open.** Five of 2,300 immediate returns exceeded 50 ms. The longest was 56.834708 ms. The return to the main actor accounted for most of each delay. Attribution is unresolved. All three required 2,300-send trials on one final build remain outstanding.

**SC-138 remains open.** The plain `final24-code` and shipped `final28-code` suites stopped with status zero before their final summaries. `f4703e50` checks discovery, terminal results and command status. The original caller and process histories remain unknown. **SC-142 remains closed by owner direction.** The new recovery failures have separate IDs.

| Findings | Local changes and remaining exposure |
| --- | --- |
| SC26-02–09, 22–24 | `043b41ce` and `1d8d4351` bind listings, details and cursors to the grant and project. Recheck changing pages and late events. A server can omit totals. |
| SC26-10–14, 17–21, 33, 41 | `2b8698dd` and `fa5d9d87` protect recovery sets and check the schema. Later tests exposed unwanted cleanup of late files, unwritable schemas and lost commits with damaged or mixed journals. `194ddf2e` adds private SQLite checks. Reopen and compare each retained generation independently. |
| SC26-25–31, 34, 36, 42 | `02be3255`, `b8ea00d7` and `43f856fe` address import, diagnostic privacy, setup, Undo and approval targeting. Model replacement after confirmation and premature purge in another room still require independent proof. |
| SC26-01, 15–16, 32, 35, 37–40 | Local tool and package checks changed. Worktree attachment ownership remains under investigation. Five Rust failures still need resolution. |

The campaign package records severity, reproductions and remaining checks in `registers/FINDINGS.md`. QA26-02, 10–16, 18–20 and 23–24 cover test isolation, verification and completeness. Local fixes carry no independent closure.

### Follow-up on 26 December UTC

- SC26-43 (P1). A model path could change between hashing and registration. Commit `bf7e2eeb` checks the opened file and the selection again inside the writer transaction.
- SC26-44 (P1). A download could replace an unrelated document. The same commit checks ownership and destination identity during publication.
- SC26-20, SC26-36 and SC26-41. Commit `eba765a0` covers settings constraints, elapsed Undo time and the risk of deleting a room after damage to its Undo log frame. Independent qualification remains open.

Build 1275 extends SC26-41 to damage in either salt word of the log header and SC26-44 to changes made before a fresh deletion or update. Only downloaded files bind their ownership receipt to the filesystem change time. Imported links may be renamed during publication. See the regression report for the original failures.

### 26 December · Local review after build 1275

* SC26-45, P1. A cancelled turn retained write access across a library handoff. The local correction serializes quit, drains pending closes, saves displayed replies and retires the writer. Late writes, repeated shutdown, a pinned reader, refused writes and reader startup failure now have controls. Complete a broader regression and a manual retry check.
* SC26-46, P1 investigation. A local gateway still starting at quit may outlive profile cleanup. Exercise a delayed open and check termination of the child.
* SC26-47, P2 investigation. A pinned reader test missed its five-second drain deadline during shared disk activity. An isolated pass does not clear it.
* SC-138 remains open. Replayed Swift case completions are now rejected. The original early exit still lacks a demonstrated caller. SC-048 still requires controlled measurements.

### 26 December · Build 1279 diagnostic follow-up

* SC26-46, SC26-52 and SC26-53, P1. Synthetic starts survived Stop, an opening session saw premature cleanup, a cancelled check could send a prompt and a late release invalidated a replacement. Register openings and checks, cancel and join helpers, and release by endpoint. The adverse cases passed locally. Additional adapter and overlapping-room cases remain open.
* SC26-47, P2. An idle retry missed the five-second drain bound under load. Count worker time and allow an early bounded retry. The original test and an explicit pinned snapshot passed. Recheck under sustained load.
* SC26-48 through SC26-51, P2. Two simulated crashes kept writes alive, a deadline could precede its intended approval state, an undo measurement straddled a writable reopen and the writer race did too little work. The new controls use actual child termination, a card readiness barrier, short read-only measurements and bounded extra contention. Retain the independent production-clock tests and log the original race window.

### 26 December · Local build 1280

* SC26-54 and SC26-57, P1. A room close could clean another room's opening profile or leave cleanup pending after the last check. Track profile use per agent and hand cleanup to the last user. Test a second room and a failed check.
* SC26-55, P1. Cancelled checks could reach the routine transport. Reject pre-cancelled work and keep the worker owned until close. Verify against a paused synthetic transport.
* SC26-56 and SC26-59, P2. A stale reply could announce success after dismissal, while a cancelled recheck could mark a healthy agent disconnected. Cancel the active task, suppress obsolete results and preserve saved status.
* SC26-58, P1. Profile deletion removed an in-use synthetic file. Quit could also overtake removal and lose the record required for cleanup. Refuse deletion while in use and preserve the registered agent if quit takes over. The tests also check that explicit deletion succeeds after the check ends.

### SC26-60 · Local build 1281

P1 test blocker. A session permission test awaited shutdown while holding the only continuation that could complete an agent opening. The parallel attempt was interrupted. Verify that shutdown is waiting, then release the synthetic adapter and require a closed session at return with no prompt. No production timeout or test exclusion was introduced.

### 26 December · Local build 1282

* SC26-61, P2. A helper line crossing the byte limit with its final newline reached the protocol. Reject the whole record and keep the next line.
* SC26-62, P1. Removing an agent while keeping its folder could revoke the connection while a second room waited to open it. Reserve the profile during either removal choice and refuse during active use.
* SC26-63, P1. Quit waited for two version helpers when Check Again could not find a moved program. Track discovery, cancel the running helper and prevent a second launch after cancellation.
* QA26-31, P1. Matching event and text totals could omit an approval route. Require all six room and inbox input combinations for both the unchanged and changed file tests. SC-138 remains open.

### 26 December · Mac build 1283

* SC26-64, P1. A turn waiting for profile cleanup could open a second session after membership or access changed. The old prompt check stopped a departed or read-only participant, but missed a changed program and a newly inherited command setting. Validate the launch target and permissions at each boundary. No command execution was demonstrated.
* SC26-65, P2. A delayed launch or connection check could update the replacement program’s status. Reject stale results and preserve profile edits when updating connection fields.

### 26 December · Mac build 1284

* SC26-66. The test harness retained its temporary event handler after three presses in each of two windows. The target is no longer captured in the event builder. Restore the original method and release the installed block on return. Both window cases passed in both control styles.
* SC26-67. A queued task invalidated observers of the room's enabled actions even when the room stayed active. The derived flag now changes only on a transition. State, selection and existing task-order tests remain separate.
* SC-048 and SC-138 stay open. A successful focused selection cannot replace full original trials or identify the caller of an earlier exit.

### 26 December 2026 · ShadowCode 3.0.2 build 1285

* SC26-68, P1. Slow listeners lost a waiting approval and could miss room state or display an older plan. Per-observer bounded delivery now coalesces snapshots, reports forced losses and recovers room state. A full queue of independent warnings and a newer equal plan during refresh need separate challenges.
* SC26-69, P1. The compact inspector covered requests but left decisions reachable. Covered actions now require reveal and a fresh command. Escape, mouse and accessibility can close the overlay. The review sheet identifies the agent and room. Exercise another focus switch before dismissal.
* SC26-70, P2. Eight navigation symbols missed 3:1. Measure against the sidebar and cover both dark appearances. Test appearance changes are restored only when the last participating window closes.
* SC26-71, P1 test blocker. In a matched experiment two native click paths ended the worker with status zero after one of four checks. The enabled command and the SwiftUI control both completed. This is a reproduction of the symptom in a new scenario. SC-138 remains open.
* SC26-72, P1 test blocker. The native accessibility cell reported failure after actual delivery. SwiftUI could re-enable a manually disabled fixture. Use separate controls and check the role on the exposed element. Both the ordinary push button and the changed-file alert now dispatch once. The Expires switch also changed while reporting failure. Check its enabled state and value after one press and verify the saved date. Test a sheet disappearing during command lookup separately.
* SC26-73, P2 performance. Reopening a saved profile in the same process with two local fixture agents took 106.75–952.92 ms across four matched runs. The previous checkpoint took 2.10–5.77 ms. Investigate the cost of a fully closed library, without weakening recovery or file protection.

### 26 December 2026 · ShadowCode 3.0.2 build 1286

* SC26-74, P1. A queue filled with save warnings could lose a workspace, agent, model or memory update. Defer one per global kind and recover the current project. Repeat the stress case even as every read brings another warning.
* SC26-75, P1. An earlier plan snapshot could overwrite a newer identical event or clear. Track actual receipt by key and recover missing room plans on opening. The global limit of 200 completed tasks does not define the entire task history of an individual room.
* SC26-76, P2. Dismissing the inspector could steal focus and revert the draft selection. Retain a new selection and respect the current control even if the range did not change.
* SC26-77, P1 test blocker. During an asynchronous lookup the original sheet disappeared and its command reached a same-named button on the parent. Check the original sheet before dispatch.
* SC26-78, P2, UX-C7. The banner used a prospective, generic command after a decision. An agent named Both could produce the same button title as the combined choice. Identify the actual result and the author. Disambiguate the two choices by position and preserve the last direct result in a crowded announcement.
* SC26-79, P2 follow-up. Submission and dispatch order can disagree after a pause. Test a late plan and a clear before assigning causality.
* SC26-80, P2 follow-up. Contributor text in the conflict inspector looked faint in both appearances. Measure the rendered text against its own surface.

### 26 December 2026 · ShadowCode 3.0.2 build 1287

* SC26-79, P2. Confirmed after pausing a prompt, completing a newer one, then dispatching and completing the original. Rebuilding from submission order showed the wrong plan after both an update and a clear. Prefer the latest actual dispatch among equally active candidates. Equal times retain the store order.
* SC26-80, P2. Only the standard light contributor sample fell below the 4.5 threshold. The original ratio was 3.41 to 1. Reuse the inspector's stronger caption ink and retain the dark and increased-contrast cases as controls.
* SC26-73, still open. The running marker accounted for most of two traced reopen times. A controlled alternate journal handoff did not reduce the median first write. No application storage change.
* SC26-81, P2 follow-up. A resumed task may fall outside the 200-task history while a newer submission with an earlier dispatch remains in it. Reproduce this across rooms and within the room itself before relying on a matching agent alone.
* SC26-82, P2 follow-up. Independent image inspection flagged the nearby Resolved overlap section heading in compact and light views. Measure the section headings separately from the outcome and contributor text.

### 26 December 2026 · ShadowCode 3.0.2 build 1288

* SC26-81, P2. With the earlier dispatch at position 200 and a later dispatch outside the page, the old plan reappeared in all four hidden-room cases. Both same-room cases also failed during a second overflow in view. Use complete per-room dispatch ordering on the display reader only during a repair when ordinary history is full. Preserve live events.
* SC26-82, P2. Resolved overlap, Tasks, Changed files and Permissions each measured 3.41 to 1 in standard light in the ordinary runner. Switching their common heading style to hint ink preserved the hierarchy and header traits.
* SC-048, open. A traced local Release trial of the preceding build reached 76.36 ms. The four sends above 50 ms had coordinator intervals below 0.25 ms each. Compare first transcript drawing and layout on a fresh diagnostic.

### 26 December 2026 · ShadowCode 3.0.2 build 1289

SC26-83. In six cold fills with a hidden inspector the baseline produced 29 inspector body evaluations, 138 task card evaluations and 18 file section evaluations. Waiting until the first request reduced each to zero and retained 90 visible task strip row evaluations. On the five busy first draws in each group, median observer CPU fell from 31.781 to 26.771 ms. Different host loads and instrumentation limit the comparison. The optimization concerns windows where the panel has never opened.

SC26-84. The rejected shared editor hit the 90-second process timeout during a quit test. The log recorded Cancel and Quit. The synthetic copy passed database integrity and relationship checks, 10,231 user messages with all 230 waiting prompts linked in order, 230 paused tasks, one failed interruption, an expired approval and no project writes. The same binary reopened a verified copy. No normal exit is credited to the original process. Three late sends in the repeat occurred in different fills from the open background checkpoint. Root cause of the timeout remains unknown.

### 26 December 2026 · ShadowCode 3.0.2 build 1290

SC26-84. The interrupted editor experiment and the rejected repeat remain in the record. New probe recordings identify checkpoints at both boundaries of the time window. A worker present on entry may finish later. A worker present at exit has no measured finish. These observations distinguish a partial span from a missing event. Neither demonstrates a root cause for the earlier 90-second timeout.

### 26 December 2026 · ShadowCode 3.0.2 build 1291

SC26-85. In a busy first draw the lazy task strip could build row controls eight times for four visible tasks. Protect that work with full task equality, keeping live model information inside the row. The earlier untraced benchmark had misses of 52.220 and 70.489 ms. After isolation, the largest untraced call was 46.275 ms. The median of the six fill maxima was 48.737 ms before and 43.621 ms after. The changed load and narrow margin leave the broader latency issue open. Do not assume a lower row count alone proves a speed gain.

### 26 December 2026 · ShadowCode 3.0.2 build 1292

SC26-86. Changing a test HOME did not guarantee an isolated Unix control socket. The legacy engine derives its directory from the operating-system user. Choose an existing, private, canonical root at debug compile time. Refuse mismatches without creating or falling back to a user directory. Check the path length in bytes with room for the terminator.

SC26-87. Some real-engine assertions read Linux process files on macOS. A missing path could be interpreted as a dead process, no memory or no open descriptors. Query the appropriate OS, use positive controls, verify the old process was reaped before restart and propagate measurement errors. No formal performance credit until replayed.

### 27 December 2026 · ShadowCode 3.0.2 build 1293

SC26-88 requires interrupted-engine recovery without replay. SC26-89 and SC26-90 track the temporary worktree and concurrent configuration timeouts. SC26-91 covers duplicate spoken queue actions. SC26-92 blocks release on incomplete restore protection. SC26-93 covers silent success when the Unix relay failed to compile. Keep each open until new candidate evidence is reconciled. Earlier SC-048 and SC-138 requirements still apply.

### 27 December 2026 · ShadowCode 3.0.2 build 1294

SC26-94 and SC26-95 cover a lagging task list and long-reply update cost. SC26-96 and SC26-97 cover direct quit and attached confirmation alerts. SC26-98 covers both abandoned setup and unsafe deletion when a database lookup fails. SC26-99 covers a service that can start after shutdown. Preserve the failures and repeat the full suite on a clean revision.

SC26-92 remains release-blocking. Include a failed directory flush after an earlier replacement and a newly created file. Confirm that old bytes return, new files disappear and database sidecars remain intact. A failed rollback must identify every remaining path.

### 27 December 2026 · ShadowCode 3.0.2 build 1295

SC26-100 covers quit during a bind that never returns a terminal state. Cancel it during shutdown and allow a later listener to start after timeout. Verify the lock and gateway together. SC26-92 now covers a failed sync of the directory containing the default backups folder on both creation and retry. Keep both issues open for the full verification cycle.

### 27 December 2026 · ShadowCode 3.0.2 build 1296

SC26-95 · Open. Build 1295 took 21.322 ms for a median word addition in the full app run. All three small controls passed. The first layout of a long reply accounted for most update time. The new splitter avoids a repeated general-purpose Unicode separator search. It preserves all line boundaries in the focused fixtures. Retain both timing requirements and verify fresh customer-style and standard runs, including scrolling and reading back the whole reply.

### 27 December 2026 · ShadowCode 3.0.2 build 1297

SC26-101 · Open. The isolated local server test could expire while waiting for the operating system to open a connection. Its error named the remote service even though the URL was local. The test now verifies the request and the persisted prefix before advancing time. Require fresh results from the full sequence and keep the 60-second production deadline.

SC-048 · Preserve all delayed sends. Four idle sends exceeded 50 ms in 7,360 matrix attempts. A separate 4,140-send diagnostic missed once at 58.625 ms. Additional tracing in another run measured a 2,016.419 ms commit. All 1,840 external SSD comparison sends met the limit. The sequential comparisons cannot establish a single cause.

### 27 December 2026 · ShadowCode 3.0.2 build 1298

SC26-102 · Open. The running state did not guarantee the foreground request had arrived. Introducing a one-second delay before accepting the connection reproduced the failing assertion. The corrected tests require the foreground prompt, both queued states, both cancellations and zero model requests for each cancelled job. Recheck on a clean frozen build.

SC-048 · The three original trials on 1297 had zero late sends. The wider matrix had three in 7,360. Two followed idle periods. One coincided with initial transcript rendering. A separate 500-send queue test recorded a 55.659 ms send. Keep all samples.

### 27 December 2026 · ShadowCode 3.0.2 build 1299

SC26-103 · Open. The first room stayed empty on return after 514 sends to it and one to the second room. Both lists had caught up on the outward switch. Reproduced in the 24-method group on Scratch. The original slow phase remains unknown. Verify order, task identities and the selected room without a manual refresh. Hold a prior display snapshot during the return and verify the saved pin after a separate task edit forces another reader change. The original deadline remains in force.

SC26-102 · Both ownership tests passed during both 1298 Rust workspace runs. The full regressions stopped later. Retain the delayed local peer test and the checks that neither queued job reached the model.
