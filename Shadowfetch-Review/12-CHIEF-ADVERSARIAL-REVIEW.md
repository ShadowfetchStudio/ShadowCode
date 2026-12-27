# Build 1299 · Chair · Initial independent review, 27 December 2026

Catherine Blackwood gave **67/100** and withheld approval. The independently delivered Markdown is reproduced below with trailing whitespace removed. The original is preserved under board97/reviews/sc1299-v1/11/ with SHA-256 `d0fdbacfb0e64d14bec09684b3e8475fbc1287f94782c63993ff00c41e220a75`. Each assessment covers the evidence available when the reviewer signed off.

# ShadowCode 3.0.2 (1299) · private initial review

**Catherine Blackwood, Chief Adversarial Review Officer · Role 11 · 27 December 2026**

## Executive decision

**BLOCKED · 67/100 · veto retained.** The recorded app recovered 80 scripted queues after Quit or forced termination. That proof ends before users resume work. A separate failure while saving attachments can replace an earlier saved draft with an incomplete one. The next retry can report a conflict against the app's own partial save. A second issue removes the message control that the editor promises will lead back to the original conversation. Resolve both before reconsideration. Production stays paused.

This is an independent initial assessment. I have seen no peer reports. I made no product changes and awarded no correction or release credit. My severity and point judgments reflect the risk to saved work and repeatable recovery. I made no deductions for personal styling preferences.

| Binding | Verified identity |
| --- | --- |
| Project | sc · review/board97-sc · clean · 1,299 commits |
| Source | `6f5e79574318a3016e974d0062c5f4f386e1cabd` |
| Test archive SHA-256 | `f4335dc09d1c5c49c0e4ac93eb1c157fe46fa42969605ef7d5f54b3631f251ec` |
| Frozen rubric SHA-256 | `17a80d9ec6c8e209dc225c947ebc209cd474c72684c28217f5ed841c8d92ee64` |
| Executable SHA-256 | `704a7bc9b3877398234825e3c44d8656d4a081e3345f64da0aa2f7ead19f9484` |

Private review on 27 December 2026 of clean review/board97-sc, Mac 3.0.2 (1299) and portable source at the same revision. Recorded probe host macOS 27.3.1, Apple M6 arm64, 24 GiB, Swift 6.4. Ad hoc com.shadowfetch.shadowcode.test with SHADOWCODE_ROOM_PROBE=1. I inspected source, artifacts and saved receipts, with in-memory SQL analysis using Python and SQLite 3.54.1. No new product execution, GUI, build, benchmark, install, account or real profile access.

## Frozen scoring

| Check | Raw mark | Evidence and limits |
| --- | --- | --- |
| Implementation correctness | 23/30 | Store.swift 1084–1123 and 1347–1394 guard paused reads by snapshot state, data version and sizing. AppTests.swift 414–465 and stamped stdout lines 54–57 show a 514-message return with matching tasks. Worktree cleanup ran in the portable built UI fixture. CB-02 disproves complete version navigation, and mixed work under reader pressure remains unproved. |
| Recovery and data protection | 16/25 | The packaged harness checked ordered ownership, expiry and no unintended write through 80 reopens. Named tests exercised backup scope and partial rollback. CB-01 demonstrates a failed secondary save leaves inconsistent durable state. The runs stop before explicit resume and do not establish recovery across real disk exhaustion or interrupted migration. |
| Regression protection | 13/20 | Stamped logs and observations support 318 app passes. Release selection covers the two skipped benchmarks. De-duplication yields 320 app and 18 kit identities across closed Swift runs. Portable evidence includes Rust and UI tests. The full core result, required complete streak, adverse boundary regressions and sustained evidence are missing. |
| Release reproducibility | 9/15 | The freeze and 38 archived payloads agree with the original and extracted manifests. The executable and two helpers match the build receipt. Installation, swap and startup fixtures are useful. The ad hoc scripted probe has no verified distribution equivalent or cross-platform delivery proof, and the submitted documentation identifies build 1275. |
| Demonstrated end-user workflows | 6/10 | Scripted room admission, Cancel, Quit, forced termination and recovery were exercised. Static compact recovery and approval screens and a setup failure show actionable choices. Missing live first-use and return journeys, actual resume, assistive interaction and end-to-end provider use limit the claim. |

- Implementation −7 of 30. Lost version switcher at the history boundary costs 4. Mixed room workloads with a busy reader, external edits and oversized data lack complete evidence for 3.
- Recovery −9 of 25. Non-atomic draft persistence and failed exact retry cost 6. End-to-end resume, interrupted migration and genuine volume pressure lack evidence for 3.
- Regression −7 of 20. The complete three-run sequence and full Swift kit are unverified for 4. Adverse regression coverage and sustained qualification lack proof for 3.
- Release −6 of 15. The missing ordinary package and distribution validation cost 4. Missing target-platform evidence costs 1 and stale build identification costs 1.
- Workflows −4 of 10. Missing live first and repeat journeys with a real connection cost 2. Interactive recovery and assistive operation remain unverified for 2.

## Confirmed findings

Source references below are relative to `projects/shadowcode-board97`. The first two cases use the actual SQL extracted from this revision in isolated, in-memory analysis. Their propagation to the window follows the cited source. I did not run the Swift app or simulate a physical drive failure. The scripts below reproduce my analyses from `projects/board97` with `python3 -B`.

### CB-01 · P1 high · Draft durability and recovery

**Where.** `macos/Sources/ShadowCodeKit/Persistence/Store.swift` lines 128–130, 243–246, 265–276, 901–910 and 924–951. `Persistence/SQLite.swift` lines 277–287 and 357–379. `Coordinator/Coordinator.swift` lines 616–627. `macos/Sources/ShadowCodeApp/Model/AppModel.swift` lines 1165–1190.

**Steps.** Save “original” with a.txt at time 1. Fail only the attachment insert while saving “updated” with b.txt at time 2. Allow the insert again, retry the identical draft, and read through the actual joined draft query. Repeat with a file-only update. Both variants ran in memory.

**Expected.** A failed save leaves the previous complete durable draft readable. Retrying the pending version after the fault clears saves both fields.

**Observed.** The first statement changed one draft row with no open transaction. The attachment statement failed. The durable row then contained “updated” at 2 and the path row still contained a.txt at 1. The timestamp join returned text without a path. For the file-only case it returned no draft. With the fault removed, the unchanged retry wrote zero rows in both cases. The source then compares against the incomplete draft and returns false. The model keeps the pending draft in memory and raises the newer-draft warning. An edit producing a later timestamp may recover it. An interruption can discard that pending state. This concerns draft content and file selection. No source file deletion was observed or implied.

**Cause and correction.** Ordinary `saveDraft` executes two independently committed statements. Writer serialization cannot roll back a completed statement. The equal-time condition only permits a clear. The existing send path at Store.swift 1458–1495 already wraps its clear in a transaction. Split out an internal save function for that existing transaction and wrap standalone saves in one transaction. Roll back on required metadata failures. Keep text-only saves available where the optional table is absent, distinguish that condition from an unexpected failure, and preserve stale-writer protection.

**Verification.** Add a Swift regression that faults only the attachment statement, inspects a separate reader, recreates the store, then retries the same timestamp after the fault clears. Check text, mentions, paths and original bytes, including a file-only draft. Cover a bounded SQLite capacity failure, removal of the last file, same-time Send clear, late autosave and a successful Quit after retry. `macos/Tests/ShadowCodeAppTests/ParticipantTests.swift` 253–285 refuses the first draft insert. `InterfaceDetailTests.swift` 94–106 checks ordinary attachment persistence and clearing. Both named cases passed in the stamped stdout at 770–771 and 496–497. Neither injects this second-statement failure.

<details>
<summary>In-memory reproduction of the failed save and retry</summary>

```python
from pathlib import Path
import sqlite3
lines=Path('../shadowcode-board97/macos/Sources/ShadowCodeKit/Persistence/Store.swift').read_text().splitlines()
def src(a,b): return '\n'.join(lines[a-1:b])
print('sqlite',sqlite3.sqlite_version)
for body in ('updated',''):
 c=sqlite3.connect(':memory:',isolation_level=None)
 c.executescript("PRAGMA temp_store=MEMORY; PRAGMA foreign_keys=ON; CREATE TABLE rooms(id TEXT PRIMARY KEY); INSERT INTO rooms VALUES ('r');")
 c.execute(src(128,130));c.execute(src(244,245))
 text=src(930,933); paths=src(939,939).split('"')[1]; read=src(904,905)
 c.execute(text,('r','original','[]',1,0));c.execute(paths,('r','["a.txt"]',1))
 print('initial',c.execute(read,('r',)).fetchall())
 c.execute("CREATE TRIGGER held BEFORE INSERT ON draft_attachments BEGIN SELECT RAISE(ABORT,'held'); END")
 params=('r',body,'[]',2,0)
 print('draft writes',c.execute(text,params).rowcount,'open txn',c.in_transaction)
 try: c.execute(paths,('r','["b.txt"]',2))
 except sqlite3.IntegrityError as exc:print('paths error',exc)
 print('durable rows',c.execute('SELECT * FROM drafts').fetchall(),c.execute('SELECT * FROM draft_attachments').fetchall())
 c.execute('DROP TRIGGER held')
 print('retry writes',c.execute(text,params).rowcount,'visible',c.execute(read,('r',)).fetchall())
 c.close()
```
</details>

### CB-02 · P2 medium · Conversation history and navigation

**Where.** `macos/Sources/ShadowCodeKit/Persistence/Store.swift` 968–973, 1011–1014, 1043–1074, 1117–1133 and 1171–1174. `Coordinator/Coordinator.swift` 997–1008 and 1176–1189. `macos/Sources/ShadowCodeApp/Model/AppModel.swift` 669–701. `Views/RoomView.swift` 500–550 and 659–660.

**Steps.** In an idle room with 49,999 chronologically ordered main-branch messages, edit the earliest user prompt. Then add a reply in the new branch. Compare the room query and the dedicated revision query before and after the reply. The SQL and grouping model ran in memory. A packaged UI reproduction remains pending.

**Expected.** The arrows promised by Edit Message continue to link the visible edited prompt to the stored original, even when the displayed history is shortened.

**Observed.** At 50,000 messages, both members are in the room query. At 50,001 the first row becomes p2, leaving only the edit in its group. The unbounded revision query still returns p1 and the edit. The switcher requires a supplied group, and the implementation discards singletons. The visible edit loses its previous-version control. The original remains stored. Activity can offer Open Version when a suitable earlier task is still listed (`Views/ActivityInboxMemory.swift` 205–211). I do not claim permanent loss of every way back.

**Cause and correction.** The global display limit is applied before grouping by revision root. Fetch the complete revision identifiers for visible roots inside the same committed snapshot, avoiding one full-body query per row. Ensure a version opened from the picker can display the selected original even if it lies outside the normal page. The guide's shorter-window caveat at `docs/USER_GUIDE.md` 55 does not explain disappearance of the promised control.

**Verification.** Check cold read, incremental append and relaunch at 49,999, 50,000 and 50,001 rows. Exercise both edit and regenerate, confirm switch-back and forward in both control styles, check no duplicate dispatch and preserve the complete export. `macos/Tests/ShadowCodeKitTests/ConversationTests.swift` 237–254 covers a smaller revision path. The separate export run at `opt-scq07-sc-export/stdout.log` 5–6 checks more than 100,000 exported messages through Store.swift 977–997, a different query.

<details>
<summary>In-memory reproduction of the revision boundary</summary>

```python
from pathlib import Path
import sqlite3,collections
src=Path('../shadowcode-board97/macos/Sources/ShadowCodeKit/Persistence/Store.swift').read_text().splitlines()
page=src[970].split('"')[1];history=src[1172].split('"')[1]
c=sqlite3.connect(':memory:',isolation_level=None); c.execute('PRAGMA temp_store=MEMORY')
c.execute('CREATE TABLE messages(id TEXT PRIMARY KEY, room_id TEXT, created_at REAL, branch_id TEXT, revision_of TEXT)')
c.execute("""WITH RECURSIVE i(x) AS (VALUES(1) UNION ALL SELECT x+1 FROM i WHERE x<49999) INSERT INTO messages SELECT 'p'||x,'r',x,'main',NULL FROM i""")
c.execute("INSERT INTO messages VALUES ('edit','r',50000,'new','p1')")
def inspect():
 rows=list(c.execute(page,('r',50_000)))[::-1]
 groups=collections.Counter(row[4] or row[0] for row in rows)
 print('page',len(rows),'oldest',rows[0][0],'active revision rows',[row[0] for row in rows if row[3]=='new'],'members',groups['p1'],'switcher eligible',groups['p1']>1,'durable revisions',[row[0] for row in c.execute(history,('p1','p1'))])
inspect()
c.execute("INSERT INTO messages VALUES ('reply','r',50001,'new',NULL)")
inspect()
c.close()
```
</details>

### CB-03 · P3 low · Candidate identification

**Steps and result.** Compare the archive Info.plist, clean source commit count and build receipt with `README.md` 9, `CHANGELOG.md` 3 and `docs/USER_GUIDE.md` 5. All three headings identify review build 1275. The frozen test bundle and receipt identify 1299. This is a source documentation discrepancy. The public download was not checked.

**Expected and impact.** Review instructions should let a tester identify the intended build without conflating it with an older package. Incorrect build labels can misroute support and reproduction attempts. The reason the headings lag is unknown. Identify the scope of the earlier notes explicitly and source the current review identity from one build record. Verify all three headings against the generated receipt on the next candidate.

## Evidence inspected and results

Board evidence paths below start at `projects/board97/evidence/sc`. Job directories are under `runs/` unless a different directory is named. Machine-readable hashes accompany this report.

- **Provenance.** The source SHA, branch, clean status, freeze references and rubric matched. `bundle/scq07-zip/result.json`, the original and extracted manifests, and the 14,328,535-byte ZIP agreed. I recalculated CRCs and matched all 38 regular payload sizes and SHA-256 digests against the original manifest. All three executable hashes matched `room/scq07-b/ShadowCode Test-build-receipt.txt`. The archive includes the scripted ACP helper, the build plan sets the room probe, and `macos/scripts/build-app.sh` 34–36, 74 and `check-start.sh` 14–17 distinguish this build. The signing record is ad hoc. Startup, build and 1,000-swap fixture logs demonstrate checks on their fixtures. They establish no signed production launch, upgrade or notarization.
- **Implementation.** Read the native candidate diff, persistence and UI paths above, plus `macos/Tests/ShadowCodeKitTests/DisplaySnapshotTests.swift` 349–467. The small-room path observes external commits. The larger writer path requires a complete paused task snapshot and tests at most 1,024 messages and 1 MiB of bodies, links and mentions. The stamped app test at `opt-scq07-sc-shots/stdout.log` 54–57 reports 514 messages, 514 room tasks, 514 matching global entries and return in 0.055088833 seconds. The test checks message bodies, identifiers and selected room. The saved run establishes a successful return. It does not isolate why another scheduling order might stall. The three reader tests at release discovery lines 1090–1091 and 1097 were inventory entries only for this review.
- **Recovery.** Store.swift 420–483 takes the library lock, checks original identity, moves sidecars first and keeps an incomplete repair record on ambiguity. The named run 24–29, 36–37 and 62–63 covers unrelated backup files, partial rollback, failed migration, failed restore preserving undo and draft, and unreadable backup fallback. Stamped stdout 801–805 checks a pending record against three actions. These are targeted results.
- **Room replay.** I compared the recorded binary and build receipt with each trial start, checked the harness hash against `macos/scripts/room-quit.py`, checked all 22 subtrial log digests, matched each raw cycle to its fill and verify log and recomputed nearest-rank p99 and maxima. The harness at lines 83–112 and 163–214 checks persisted ownership and replay and interprets app markers. `macos/Sources/ShadowCode/RoomProbeTiming.swift` 78–106 checks the model. Its “visible” count does not measure pixels. `RoomProbe.swift` 80–96 and 203–233 verifies paused state and kills only after settling. I did not re-open the fixture databases.

| Trial family | Quit / kill | Timed sends | Largest fill p99, ms | Max send, ms | Sends over 50 ms |
| --- | --- | --- | --- | --- | --- |
| q, three qualification runs, 10,000 prior messages | 15 / 15 | 6,900 | 26.526792 | 43.013834 | 0 |
| m, diagnostic matrix, 16 streamed fills | 16 / 16 | 7,360 | 23.721625 | 426.372042 | 2 |
| r, diagnostic histories 0 / 1,000 / 10,000 | 9 / 9 | 4,140 | 32.4305 | 81.151417 | 1 |

Every verify log reported 230 paused tasks, one interrupted task, no pending approval and zero writes to the tested target. All 80 cycles reported ordered tasks, no duplicate IDs or observer drops. None of these invocations used explicit resume. The probe limits a queue to 500 at `RoomProbe.swift` 74–75, so those reopens cannot directly demonstrate a packaged return to 514 paused tasks.

- **Regression.** I checked the digests, clean source before and after, and result status for 36 completed runs in the assigned families. `k13/scq07-stamped.json` records 318 passes and two skips out of 320. The release benchmark log at 70–73 and 76–101 covers both skipped methods separately. `k13/scq07-focused.json` contains 38 executions of 34 distinct identities. Across closed Swift observations the union of passed identities is 320 app and 18 kit out of an inventory of 320 app and 845 kit. No inference of failure for the remaining inventory. The worker stack printed after the summary is deliberate instrumentation at `AppTests.swift` 11–20. The active `sc_6f5e7957_f433_001-core` run lacked a terminal result at cutoff and received no credit.
- **Portable 2.x.** Raw legacy summaries add to 1,522 passes, zero failures and 20 ignored. The separate loopback, saved-page and built-UI selections cover three ignored cases. `sc_6f5e7957_f433_001-ui/stdout.log` 203 reports 870 passes in a simulated DOM. `native/core/src/worktrees/cleanup.rs` 1069–1117 rechecks authority and targets the quarantine. The legacy log 687–688 and 1152 tests changed or missing paths. The built-UI log 137–140 records 15,435 entries, 3,521,870 journal bytes and successful cleanup of both paths. This gives no native Linux or Windows field evidence.
- **User experience.** The stamped plan lines 56–57 designate the screenshot folders. I counted 139 interface and 20 setup images and viewed three. The dark compact recovery view offers restore, reveal, report, quit and move. The light compact approval view separates file and command requests with deny, review and one-time approval. A disconnected setup view offers Download Again. Their SHA-256 digests in the same order are `72948b338b626d8aa4c8c948e8d06fb8c704d91c18056fede00f7c08589802c0`, `bde5f6f0c0cd856632a39f131dfcb1c9c0824ef823de172e331a75d6df2ff6f4`, and `161f9cf12adea54fbf81e80ffc4ef8780ba665f9086dcdf4e334ad3b274e167c`. The plan and stamp support attribution by location and count. I found no per-image signature tying those pixels to the ZIP. No live user or accessibility completion was observed.

## Unverified concerns and next checks

1. **Tail latency.** `room/scq07-m-lwiu/run.log` 33–35, `scq07-m-lwit/run.log` 35–37 and `scq07-r-1000/run.log` 115–117 locate all three slow sends at position 1, mostly in the coordinator. In the traced case, `scq07-m-lwit/spans.json` 10826–10846 attributes 208.027042 ms to commit, with 1.293834 ms of commit CPU. That locates elapsed time for one send. The cause and relationship to the 426 ms event remain unknown. The separate debug queue log 6–7 reports 98.202292 ms at position 273 of 500. Repeat matched warm and cold fills with and without tracing, retain commit, scheduling, checkpoint and first-send traces, and test real frame responsiveness separately. No universal latency failure rate follows from this matrix.
2. **Fresh challenge, reasoned only.** Preserve a delayed approval in a different room while returning to 513 paused tasks after a second connection edits a message without changing its row count. Repeat at and above 1 MiB and with an occupied display reader. Require coherent content and controls with zero dispatch, and log reader, queue and commit timing. Use the original five-second return check and capture the chosen reader and generation with a fresh-store comparison. A lone passing switch does not resolve competing-reader behavior.
3. **Release gates.** The short stress log at 77–85 reports 565 rooms, 1,695 turns, 142 undo operations and a separate 150-request storm. This cannot certify eight hours. Require the full three-run streak, independent skip and correction reconciliation, active endurance with watchdog telemetry, privacy, approval, bridge and recovery checks, live provider and accessibility evidence, Linux and Windows delivery verification, hosted checks and ordinary distribution validation. See `tools/gate.py` 9–14, 75–103, 236–262 and 278–293. All remain outstanding for acceptance here.
4. **Clean and returning users.** Exercise setup through a real first response, a reviewed and denied change, edit and revision return, shutdown and explicit recovery with no duplicate sends, and export followed by reopen. Repeat with keyboard and VoiceOver. Record errors, elapsed time, steps and recovery outcomes. No first-use versus repeat-use comparison can be credited from still images.

The veto applies to this exact candidate. Correct the durability failure first, restore reliable version navigation, then submit fresh evidence for the new source and package pair.

---

# ShadowCode · 25 December 2026 · Chair · Catherine Blackwood

The second pass appears first. A reviewer’s checkpoint may predate final reruns. Record 16 contains the final execution results. The central disposition in 13 resolves duplicate reports and supersedes interim statuses.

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

## Independent intake

# Catherine Blackwood · Chief Adversarial Review Officer · ShadowCode

1. **Executive summary.** At 2b883589, a narrow pagination fix leaves project discovery unbounded. Capability fallback and reply validation can disagree with the server. The board needs candidate-specific evidence.
2. **Initial score, 54/100.** Fixed chair rubric for both rounds, separate from the weighted score. Implementation correctness 19/30 (strict layering and bounded gateway, three bridge gaps), recovery and data protection 17/25 (read-only controls and persistence, incomplete fallback), regression protection 12/20 (targeted loopback test, missing sibling cases), release reproducibility 6/15 (two distinct test modes specified), demonstrated end-user workflows 0/10 (pending). Full credit requires correct boundary behavior, safe failure and restart, independent regression execution, reproducible candidate builds and actual user-path evidence respectively. All mandatory gates also apply.
3. **Areas inspected.** Swift package, gateway, JSON edits, bridge RPC, sign-in, monitoring, persistence and adjacent tests. Focused static inspection before seeing peer assessments. Paths below relative to macos/.
4. **Evidence.** Package.swift:4–29 separates UI and Kit under strict Swift 6. Sources/ShadowCodeKit/Inference/Gateway.swift:605–611,686–689,705–732 validates input before byte-preserving edits and bounds nonstreaming output. Under Sources/ShadowCodeKit/Bridge/, MCPClient.swift:243–262 limits tool discovery. Tests/ShadowCodeKitTests/CrucibleR31Tests.swift:103–154 checks a repeated tool cursor only. ShadowBridge.swift:281–288 rejects broader scopes.
5. **Confirmed deficiencies, source evidence.**
   - SC-CB1 P1 reliability. ShadowBridge.swift:343–349,365–375,439–442 loops while a project cursor exists and fewer than 1,000 valid rows were collected. Empty pages with a repeated or ever-changing cursor make no progress and never terminate sign-in or refresh. Each request can succeed individually.
   - SC-CB2 P2 fallback. ShadowBridge.swift:350–362 promises polling for missing event names but returns unchanged discovery info. Lines 299–302,487–496 save the true event flag, report Live and subscribe to all events. A partial server can cause unnecessary reconnects.
   - SC-CB3 P2 correctness. MCPClient.swift:184–205 correlates SSE replies by request ID but accepts any JSON result or error regardless of ID. A stale JSON reply can be mistaken for the current call.
6. **Concerns.** ShadowBridge.swift:404–414 suppresses deletion failures. Verify durable disconnect after storage failure and restart. Check refresh completion racing with scope removal at 386–399,439–454. No observed loss or disclosure claimed.
7. **Corrections.** Reject cyclic or exhausted project pagination with a recoverable error before replacing valid state. Preserve normal pagination. Persist effective event support after checking names. Validate JSON reply ID before acting on a result or error.
8. **Required tests.** Use a disposable MCP peer. Verify cyclic and 200+ distinct empty pages terminate with bounded calls, successful multi-page results survive, cancellation exits. Omit one event, assert polling with no subscription before and after restart. Check matching, missing and mismatched IDs in JSON and SSE. Repeat normal and shipped-style suites, isolated signed test build, five jobs for new and returning users, long-room delays, privacy, keyboard and VoiceOver, compact light/dark states.
9. **Unverified coverage.** No tests executed by chair in this pass. Current build, runtime failure effects, legacy targets, candidate CI, packaged UI, real assistive behavior and complete cross-review evidence pending. Historical counts excluded.
10. **Initial release recommendation.** VERIFICATION INCOMPLETE. Veto release while P1/P2 findings or mandatory checks remain open.

---

## Earlier board record

# Chief Adversarial Review: ShadowCode for Mac

Reviewer 11, Catherine Blackwood. First independent review of base 92eb5ffc. No other reviewer's findings were read.

## 1. Executive summary

**Score: 71/100. Reject for release in this state.**

The parts are well built and heavily tested. The weak place is what happens between them after an interruption. ShadowCode treats "the user approved this" as "this was done". If an agent dies after an approval and before the work, Retry silently refuses the work, tells the agent it is already complete, and can mark the task finished. The file was never written. I reproduced this.

Two more seams report or remember the wrong thing. A reply cut off by a token limit, or refused, is recorded as finished. A single long reply makes the next session forget the whole conversation. Both were reproduced through the real coordinator. No test covers either.

## 2. Scoring criteria and initial score

These criteria are locked for later rounds. None depends on a check the owner removed, so no weight was moved.

| Criterion | Weight | Score | Why |
| --- | ---: | ---: | --- |
| Core workflow tells the truth and recovers | 25 | 16 | Ordinary send, approve and finish work. Retry after interruption (C1) and cut-off replies (C2) give false outcomes. |
| Integrity between modules | 20 | 15 | Store, adapters and interface agree in most states. Approval state is reused as completion state, and history is dropped silently (C3). |
| Tests that would catch real failures | 20 | 15 | 572 tests ran. One failed for a test-only reason (C4). The three failures above had no test, and one test protects the C1 rule. |
| Documentation matches behaviour | 10 | 8 | Limits are stated candidly. The help text on Retry and the 12,000-character history promise do not hold. |
| Shipped configuration is what was tested | 10 | 7 | Packaging and an isolated window probe passed here. Hosted CI never builds or starts the app bundle. |
| Measured performance | 10 | 7 | Startup and memory are good. Repeated main-thread stalls on send remain open. |
| Rendered interface evidence | 5 | 3 | First-run screens only. No image shows a conversation or an approval card. |
| **Total** | **100** | **71** | |

## 3. Areas inspected

- The coordinator almost in full: sending, approvals, retry, history, finishing, stopping and shutdown.
- Agent sessions, redaction, notifications, startup, folder opening and the main scene.
- Existing tests for interruption, notifications and sessions.
- Build scripts, both CI workflows, entitlements, README, User Guide, Help and Known Issues.

## 4. Evidence collected

- **Driver against the built ShadowCodeKit.** A scripted local agent and an isolated library exercised approve, kill, retry, cut-off, refusal, long reply and restart. Results are quoted in section 5.
- **Baseline suite.** 483 kit tests in 105 suites with one failure, and 89 app tests in 24 suites, all passed. About 46 log lines record skips. The failing test passed in later runs from a shorter folder path.
- **Packaging** of the test app: passed.
- **Window probe:** exit 0, 0.509 s, 142.4 MiB peak, 463 ms bootstrap, 230 paused rooms verified.
- **Images viewed:** room (compact dark), Inbox and Activity (light), Settings (dark) and Recovery (light).
- **Replica app** for opening a folder from Finder during a cold launch. The suspected lost open did not occur, so I withdrew it.

## 5. Confirmed deficiencies

| ID | Severity | Category | Location | Defect |
| --- | --- | --- | --- | --- |
| CARO-C1 | P1 | Recovery, correctness | `Coordinator.swift:992-1018, 1030-1051, 1613-1634` | Retry silently refuses an approved action that never happened, calls it completed, and can finish as Done |
| CARO-C2 | P2 | Correctness | `Coordinator.swift:1463-1484`, `ACPSession.swift:334-339` | Cut-off and refused replies are recorded as finished |
| CARO-C3 | P2 | Data continuity | `Coordinator.swift:1296-1324` | One long reply removes all history from the next session |
| CARO-C4 | P3 | Test reliability | `OpenInterpreterTests.swift:257`, `AppServerSession.swift:252` | A test fails when the temporary folder path exceeds 300 characters |
| CARO-C5 | P3 | Evidence | `SnapshotTests.swift:7-14, 87-125` | Visual evidence covers empty states only, and its stated limits are out of date |

Coordinator paths are under `macos/Sources/ShadowCodeKit/Coordinator/`. Session paths are under `macos/Sources/ShadowCodeKit/Adapters/`.

### CARO-C1. Retry refuses work that was approved but never done

- **Reproduction.** Send a request. Approve the edit. Kill the agent before it writes. Press Retry.
- **Expected.** The action runs, or a new approval card appears.
- **Actual.** First attempt failed, file absent. On retry no card was offered, the agent received "deny", the task ended **succeeded**, and the file was still absent. The same happened with an approved `npm test` command.
- **Activity said** "Skipped duplicate action already completed before interruption: write_file: out.txt". That was false.
- **Impact.** The user sees a finished task and no change. Pressing Retry again repeats the refusal. A new message, rather than Retry, avoids it, but nothing says so. Help says to use Retry when you want work to run again.
- **Root cause.** `completedPredecessorActions` treats state `approved` as completed. `decide` stores the approval before the agent has acted, so an approval cannot prove completion.
- **Refutation attempted.** The existing interruption test covers only an edit that really completed. It does not excuse this case.
- **Smallest complete correction.** Count an action as completed only when a completed tool call is matched to its approval. For edits, also check that the file holds the approved text. Otherwise ask again. Do not block repeated commands. Reword the recovery note to separate "completed" from "approved, outcome unknown".
- **Regression tests.** Approve then kill before the write, for an edit and for a command. Expect a new card on retry. Keep the completed-edit case.

### CARO-C2. Incomplete replies are reported as finished

- **Reproduction.** Have the agent stop with `max_tokens` after half a sentence, then with `refusal` and no text.
- **Expected.** The task says the reply was cut short or declined, and asks for attention.
- **Actual.** Both tasks were `succeeded`, with no attention flag and no failure text. The cut reply read "The migration has three steps. First,". The refusal showed an empty message.
- **Impact.** A user who relies on the finished notification may act on half an answer. An approved multi-step change can look complete.
- **Root cause.** Only "denied" and "cancelled" are handled. Every other stop reason falls through to success.
- **Correction.** Map `max_tokens`, `max_turn_requests`, `refusal` and unknown reasons to a visible incomplete state with a plain explanation and Continue or Retry.
- **Regression test.** One case per stop reason, checking state, attention, text and notification.

### CARO-C3. A long reply erases the conversation for the next session

- **Reproduction.** State a fact. Get a 13,000-character reply. Restart, then ask a follow-up.
- **Expected.** The most recent 12,000 characters, as the source comment promises.
- **Actual.** The new prompt was 468 characters, with no history and no trace of the fact.
- **Impact.** The agent appears to forget everything after a restart, the idle close or a permission change. The transcript still shows it all, and no notice appears. Long code replies are normal in this product.
- **Root cause.** The loop runs from newest to oldest and stops at the first message that does not fit. If the newest does not fit, nothing is sent.
- **Correction.** Trim an oversized message to its remaining allowance with an omission mark, then continue. Tell the user when earlier context was shortened.
- **Regression test.** Newest message at 11,999, 12,001 and 48,001 bytes, each with older messages behind it.

### CARO-C4. A test depends on the length of the temporary path

- **Reproduction.** Run the suite from a scratch folder whose path is over 300 characters.
- **Expected and actual.** The product correctly shortens the shown path to 300 characters. The test expects the full path and fails. It passes from a shorter folder.
- **Impact.** The first full run is red for a reason unrelated to the product. This is not a customer defect.
- **Correction.** Compare with the same shortened path, and add a deliberate long-path case.

### CARO-C5. The screenshots do not show the product at work

- **Evidence.** The opt-in image test uses a project with no agents. The files contain no conversation, running task or approval card. Selected sidebar rows are solid bars. In the dark images sidebar labels are black on near-black, although the test comment says the dark sidebar is faithful.
- **Impact.** Nobody can approve the main screen's appearance from this evidence. I did not count the black text as a product defect, because the capture method has known limits.
- **Correction.** Add a fixture with a long transcript, a running task, a pending edit card and a failure. Capture it with a method that draws selection and dark labels correctly. Correct the comment.

## 6. Concerns needing verification

- **Send-time stalls.** Known Issues records main-thread stalls over 50 ms on send across several rounds. The cause is still open. Repeated measurement without a root cause is not a fix.
- **Hosted CI gap.** CI uses an older compiler and never assembles or launches the bundle. A packaging or signing fault would reach the release step first.
- **Skipped tests.** About 46 skip records appear in a normal run. They need a named owner and a last-run date, or they should not be counted as protection.

## 7. Preferences and P4 enhancements

- The visible version has stayed 3.0.1 across many builds. Show the build number wherever a customer would report a problem.
- Separate the older desktop material from the Mac section of the User Guide.

## 8. Required tests

1. The C1 approve-then-interrupt cases for edits and commands, including app quit between approval and action.
2. All stop reasons through the coordinator and the notification planner.
3. The C3 history boundaries, checked in the prompt the agent receives.
4. A bundle built and started in CI with its real identity and entitlements.
5. Rendered conversation, approval and failure states, light and dark, normal and compact.
6. A full suite run with no failure from both short and long scratch paths.

## 9. Unverified areas

- On-screen dark appearance of the main window. The available images cannot settle it.
- The cause of the send-time stalls.
- **Out of scope by owner's decision:** real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review, first-time users.

**Boundary ruling.** The owner's change removes only that list. Interruption, stop reasons, history, packaging, rendered states and accessibility structure can all be tested here with scripted agents. I reject any review that cites "paid agent accounts" to skip them. C1, C2 and C3 needed no account.

## 10. Initial release recommendation

**Blocked.** Correct C1 before release. Correct C2 and C3 in the same change set, because all three make the app misreport what an agent did or knows. The production minimum is 95. I will reassess only against executed tests.

## Final review, provisional

*Replaced by the later decisions at the end of this file. Kept as it was written.*

Commit `ef06da3b`, 23 December 2026. Provisional. Same criteria and weights as Round 1. The text is taken from `20-FINAL-RELEASE-DECISION.md`, which has the verdict, the conditions and the reasons.

**Score: 94.5/100 (Round 1: 71). Verdict: VERIFICATION INCOMPLETE.** The gate asks for 97 from the Chief.

### Score

Round 1 criteria, unchanged. Round 1 total: 71.

| Area | Points | Round 1 | Now | Why points are missing | What returns them |
|---|---:|---:|---:|---|---|
| The core workflow tells the truth, completes and recovers | 25 | 16 | 24.5 | 0.5: a finished reply without text appears as an empty message, and an agent file that can't be run is reported as "no longer at" its place. I saw both | A correction, with tests |
| Modules agree with each other | 20 | 15 | 19.5 | 0.5: upgrades are tested only from library format 7, not from 1 to 6 | Those tests |
| Tests would catch a real failure | 20 | 15 | 19 | 0.5: the Mac jobs have never run on GitHub. 0.5: one test can hang instead of failing, and the refusal of an unclear "Change files" request from Open Interpreter has no test | A passing GitHub run returns the first half |
| Documents match behaviour | 10 | 8 | 9.5 | 0.5: the records describe `dd54dc81`, and the customer texts changed in `a6832dfc` have no reviewer's record | Corrected records and one reviewer's reading |
| What ships is what was tested | 10 | 7 | 8.5 | 0.5: packaging of `ef06da3b` is unfinished. 0.5: the Release assembly has run only on this Mac. 0.5: no notarized build exists, so what a customer would download has not been checked | The local check, a GitHub run and a notarized build, 0.5 each |
| Measured performance | 10 | 7 | 9 | 0.5: the time to a usable window was not measured. 0.5: some sends take up to 56 ms, and a 64 KB code block still causes stalls | A measurement returns the first half |
| Pictures of the real interface | 5 | 3 | 4.5 | 0.5: there is no picture of the new "declined without asking you" notice | One picture I can view |
| **Total** | **100** | **71** | **94.5** | | |

No deduction is for anything the owner removed from scope.

### Round 1 findings

| ID | Register | Result |
| --- | --- | --- |
| CARO-C1 | SC-003 | Corrected. She approved, killed the program and chose Retry. A new card appeared and the file was written |
| CARO-C2 | SC-011 | Corrected. A reply cut at the limit and a refusal are both marked failed |
| CARO-C3 | SC-012 | Corrected, within the documented limit of 12,000 characters |
| CARO-C4 | SC-060 | Corrected. Verified by the CTO |
| CARO-C5 | SC-061 | Corrected. Verified by the CTO |

### New findings

Both are P4, from her own runs: a finished reply without text appears as an empty message, and an agent file that can't be run is reported as "no longer at" its place.

### Note from the records officer, out of date

*Written before `dcbed274` was complete. Since then the complete check of `dcbed274` has passed, the CTO is back at 95, the weighted total is 96.675, and the Chief has read the five P2s and scored again. The rest is kept as history.*

Two of her three corrections to the records were made after she wrote this. File 17 now has the current scores, and Product's reading of the texts in `a6832dfc` is recorded in file 10. The third, the statement about who verified what, stands in file 13. She has not scored again.

**Later the same day.** This review and `20-FINAL-RELEASE-DECISION.md` describe `ef06da3b`, and both stay provisional. What has changed since:

- The complete check of `ef06da3b` passed every step.
- The code then changed, up to `8a129e64`, and is changing once more. By her own condition, the complete check starts again.
- Five more P2s were found, corrected and verified. She has not seen them.
- The weighted total is 96.625, not 96.725. The CTO is at 94.5, so her condition "Every reviewer at least 95" is no longer met.
- Her second new finding is corrected as CX-R4-2. Support checked it by reading.
- The test that could hang has a time limit now.

## Decision on `dcbed274`

*Replaced by "Final decision on `52cb8547`" at the end of this file. Kept as it was written, before SEC-C24 was known as a P2.*

Commit `dcbed274`, 23 December 2026. **Score: 95.0/100. Verdict: CONDITIONALLY APPROVED, for the owner's own use only. The release gate is not met.** The gate, all rulings and the conditions are in `20-FINAL-RELEASE-DECISION.md`.

### What changed since the provisional review

| Area | Provisional | Final | Why |
|---|---:|---:|---|
| The core workflow tells the truth, completes and recovers | 24.5 | 24 | The empty message is still there. A new 0.5 for cards that can be approved although they show only a title or the agent's own words |
| Documents match behaviour | 9.5 | 9.5 | The records were corrected. CPO-C12 and CPO-C13 take the half point instead |
| What ships is what was tested | 8.5 | 9 | The packages of this version were built, checked and started on this Mac |
| Pictures of the real interface | 4.5 | 5 | I looked at the new notice in light and dark |
| Other areas | 47.5 | 47.5 | No change |
| **Total** | **94.5** | **95.0** | |

### What I checked for this decision

| Check | Result |
|---|---|
| The full local check of `dcbed274` | Every step passed. No test failed. The 36 skipped tests are mostly live agents, real installs, long loads and timings |
| GitHub | It has never tested this version. The branch is there, but the checks run only on main or for a pull request |
| The code changed since `ef06da3b` | I read the changes for the five late P2s and CTO-C8. They do what the records say. I did not run them |
| Requests that ShadowCode can't read | By reading: a request of an unknown kind, or a command that holds only the agent's text, can be approved without a word about what is missing |
| The two notice pictures | The notices are readable and clear. The sidebar in them is drawn wrongly by the capture. In a picture made in the app's own style, its names are readable |

### Rulings

- **Raised to P3:** an ACP command that holds only the agent's text, and CPO-C14.
- **P3:** SRE-C10, SC-099, two moves to one new name, and the four other unnumbered items in file 19. CTO-C8 is P3 and closed.
- **P4:** the Open Interpreter folder that isn't text, CPO-C12, CPO-C13 and SC-048.
- **To correct first:** cards that show too little, and the guessed folder.

My two earlier findings: the text for an agent file that can't be run is corrected. The empty message is not.

## Final decision on `52cb8547`

23 December 2026. After this version only the release notes, the guide and the records changed. **Score: 96.0/100. Verdict: CONDITIONALLY APPROVED, for the owner's own use only. The release gate is not met.** The gate, all rulings and the conditions are in `20-FINAL-RELEASE-DECISION.md`.

### Why I decided again

On `dcbed274` I let a P3 stay: a request of an unknown kind that showed only its title. I wrote that it would become P2 if a supported agent could ask this way to send data. The coordinator found that goose can. It became SEC-C24, a P2. My first rating was too low.

### What changed in the score

| Area | `dcbed274` | `52cb8547` | Why |
|---|---:|---:|---|
| The core workflow tells the truth, completes and recovers | 24 | 24.5 | Cards list what the agent sent, or say what can't be read. The empty message is still there |
| Documents match behaviour | 9.5 | 10 | CPO-C12 to C15 are closed |
| Other areas | 61.5 | 61.5 | No change in points. Among the test gaps, the untried web settings of goose and Open Interpreter are new |
| **Total** | **95.0** | **96.0** | |

### What I checked

| Check | Result |
|---|---|
| The full local check of `52cb8547` | Every step passed and no test failed. 36 tests were skipped |
| The correction of SEC-C24 and its tests | Read in full. They do what the records say. I did not run them. The CISO ran 38 requests |
| My three "correct first" items | All closed |
| The changes after `52cb8547` | Texts only. They promise less than before, and what they promise is what the code does |
| GitHub | It has never tested this version |
| The real goose and Open Interpreter with the new web settings | Never started by anyone. This is missing evidence, not a known defect |

### Rulings

- **SEC-C24:** P2, closed.
- **The CISO's six new P3s:** P3, may stay. Two should be corrected first: extra input hidden beside an attached change, and arguments shown as if they were the command.
- **The new P4s of the CISO and QA:** may stay.

## Ruling on SC-117 and `dada19b4`

23 December 2026. It replaces the score and the approval in "Final decision on `52cb8547`".

SC-117 is a confirmed P1. AgentAvatar contained DirectoryLogo, which contained AgentAvatar, and macOS 15 followed that loop until the stack overflowed. The fault is older than this review and is in 3.0.0 and 3.0.1. Every round missed it, including mine, and I approved `52cb8547` with it. An earlier GitHub run on macOS 15 also passed with the loop present, so a passing job proves only what its tests draw.

The correction is small. I read it, the Principal Engineer verified it, and the complete check passed on macOS 27. It is not yet confirmed on macOS 15, so SC-117 stays open.

My score is 95.5. The Release app assembled and started on GitHub returns 0.5. An open P1 on a supported system costs 1.0. If both app-test jobs pass and SC-117 closes, my score is 97.0. If either fails because of the product, I rule again.

My approval for the owner's own use carries over from `52cb8547` to `dada19b4`, on macOS 27 only.

### Note from the records officer, after this ruling

*Not the Chief's words.* Both app-test jobs passed on macOS 15.8.3 at `d940f244`, `1690a8c8`, `80f1a50a` and `56372a6c`, and twice at `7ad464d2`. `avatarsAndLogosDoNotContainEachOther` ran and passed in every one of those logs that was read, among them all four of `7ad464d2`. By then the product had changed since `dada19b4`, and it changed again up to `7ad464d2`. **The Chief has since ruled on `7ad464d2`:** SC-117 is closed in the source, her score is 96.5, and her approval is for the owner's own use on macOS 27 only. `20-FINAL-RELEASE-DECISION.md` has the ruling, and it replaces the one above. 3.0.2 was published after that ruling, on the owner's decision. She has ruled on it too: not approved for release, 96.0 points at publication and 96.25 after the check of the first start, and the approval for the owner's own use continues. File 20 has the words.
