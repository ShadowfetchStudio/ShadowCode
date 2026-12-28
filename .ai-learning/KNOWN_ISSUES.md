# Known issues

## 3.0.2 Mac · 1306 recovery copy

The signed recovery copy predates fixes for a renamed file adding a recipient on edit and for edits during draft restoration. On 1306, send a new message for a changed attachment and wait for saved text to appear before typing. Keep 1249 as the public download during [1307 qualification](../Shadowfetch-Review/24-EVOLUTION-V2.md). Personal libraries and external project folders require separate backups.

## [Build 1301 · Evolution](../Shadowfetch-Review/22-EVOLUTION.md)

Package qualification and full workflow evidence are still outstanding. Review the original and repeated failures separately.


## 27 December 2026 · Build 1300 review

The [current register](../Shadowfetch-Review/13-DEFECT-REGISTER.md) has 53 open entries, including verification gaps. Treat this as an unreleased candidate. The earlier full run stopped at Core. A later run exposed a nested draft transaction regression. A scoped savepoint now passes both exercised cases, with clean release replay outstanding. Test transient and saved credentials separately and retain an interrupted setup fixture. Mixed-text links, focus and physical screen-reader operation still need verification. Keep the 616.79 kB portable entry warning visible. The signed production release remains separate.

[25 December 2026 · Adversarial board](BOARD_2026-12-25.md) · A long room still misses the 50 ms return target. The historical early test exit remains unexplained. No candidate GitHub jobs, full legacy cross-platform suite, real provider matrix, physical Assistive Technology pass, clean upgrade or production distribution trial. Preserve SC-142 closure. See [record 19](../Shadowfetch-Review/19-REMAINING-IMPROVEMENTS.md).

[R28](CRUCIBLE_R28.md) · Nine of 4,000 long-room sends exceeded 50 ms. Eight of those waited on the return to the UI, the same count as R27, so that stall is still open. A late tool event no longer crosses into another turn. Previously started actions may still finish.

[Crucible R23](CRUCIBLE_2026-12-20_R23.md) · Four of 920 packaged sends exceeded 50 ms after compilation. The slowest spent 64.79 ms returning to the UI. Verify the low-contrast dark sidebar in a live window.

[Crucible R22](CRUCIBLE_2026-12-20_R22.md) · The packaged room still saw 3 of 920 sends over 50 ms after compilation stopped. The worst return took 61.15 ms while coordinator work took 0.13 ms. Check compact dark sidebar contrast in a live window.

[Round 20](CRUCIBLE_2026-12-19_R20.md#reviewing-changes-at-the-end-of-a-file) · Build 970 omitted tail edits. The local correction passes the paired navigation and file checks. One loaded run still saw a 1.21 s send. The pre-restart endurance sessions did not complete. Unmarked partials left by older downloaders cannot be reclaimed automatically.

[Round 20](CRUCIBLE_2026-12-19_R20.md#making-room-for-the-next-decision) · For ten decisions in a busy room, a four-millisecond wait sometimes took more than 160 ms. Timing only the coordinator misses that pause. Keep measuring a full action, final display and message order separately. The download tests use synthetic files on loopback. Performance over a remote connection or on another volume is still unknown.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-while-the-inbox-refreshes) · On 968 the decision itself can finish in 2 ms while the following inbox refresh delays a send to another room by over 100 ms. Measure the complete window path and the [shared volume timings](CRUCIBLE_2026-12-19_R20.md#shared-volume-timing).

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-while-another-editor-is-writing) · Keep 967 out of distribution. A hosted race lost track of one synthetic edit. The fixed interleavings cover the handoff and equal timestamps. The recovery monitor is bounded to 32 files for up to 30 seconds. Keep writes after the monitoring interval and loss of power outside the guarantee.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-file-comparisons) · A separate read of 32 long files used about 8 MiB more peak resident memory in the isolated comparison. The final file resolution still does synchronous work. Timing a send during preview does not measure saving to disk.

[Round 20](CRUCIBLE_2026-12-19_R20.md#restoring-the-sidebar-and-inspector) · A one-hour normal-priority test of the View menu met the expected state eventually but missed five response deadlines. Keep background menu timing separate from foreground interaction and from the preference fix.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-tool-updates) · A separate reader can add two open descriptors and about 5 MiB of peak resident memory with 50,000 calls. Full histories still take time to read. Under load a send or a window action can still stall. Verify both the saved result and the time until the user sees it.

[Round 20](CRUCIBLE_2026-12-19_R20.md#measuring-long-session-delays) · [Hosted build 963](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50550796621) fixed the 962 compiler break. Database maintenance can still overlap a commit and delay a message. Keep timing both operations.

[Round 20](CRUCIBLE_2026-12-19_R20.md#compact-library-recovery) · [Checks for 962](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50549626716) rejected the draft reader initializer. The replacement caches its fallback inside a coordinator property. Require a new hosted run. Human VoiceOver review and sidebar latency remain open.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-the-library-cannot-grow-or-open) · An earlier failed library backup could separate the main file and its sidecars. Failed renames now trigger a best-effort restore. An unexpected power loss can still interrupt a group of renames. Keep the original files and all matching backup files together. A capacity error offers a retry after freeing space. Historical entries 58–61 below describe earlier builds. The current session adapters queue writes, the current tests check repeated requests, startup checks the library and [Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50545520881) tests Swift on macOS.

[Round 20](CRUCIBLE_2026-12-19_R20.md#idle-maintenance-on-its-own-connection) · The Mac writer can now accept changes during idle maintenance. At the hard log limit, or if the helper cannot open the library, the original writer can still need time to copy pages. The operating system and a busy volume can delay either path. Repeat the loaded window comparison before raising the score.

[Round 20](CRUCIBLE_2026-12-19_R20.md#following-a-commit-in-the-window) · Intermittent delays persisted in the Mac window on 958, including during a database checkpoint. Under heavy load, wait for the save or recovery action before retrying. The display can catch up after the send returns. Avoid sending the same text again without first checking the queue.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-a-file-while-working) · Through 956, diagnostics could close after an unsuccessful save. The preview now stays open and allows retry. Blocking file writes moved off the main actor. The generated export still uses memory proportional to its contents.

[Round 20](CRUCIBLE_2026-12-19_R20.md#exports-and-draft-reads) · Builds through 955 can silently truncate exports above 100,000 messages. The source fix needs a fresh release check. Re-export from the library. A two-second editor deadline was missed during a shared-machine test. Preserve the failed window trace and verify a clean repeat.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-a-selected-agent-leaves) · Through 954, a rejected recipient could leave the original text unavailable once the next draft saved. Fixed for room and Quick Chat submissions. Text recovery lasts only until dismissal. Check the intended agent again before retrying.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Fixed in 953. Build 952 could replace one failed submission’s recovery alert with another. Recovery actions now remain available in completion order. Each original lives in memory until its alert is dismissed. Paste each copy before taking the next. This round still has occasional slow sends and long display updates on a busy Mac.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Through build 950, Quit could get ahead of a send. If its write timed out, the window could close with only the later draft saved. The fix waits for accepted messages and cancels Quit on failure. The original text remains available until the alert is dismissed. As before, Quick Chat is temporary.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Build 948 could submit the next draft during a pending save after a room switch. Fixed in 949. Recheck with the slow-send fixture, including the closed database and the other room. The delayed symbol and accessible name signal a pending save. Copy Unsent Text is available on a storage failure while the alert is open. It copies the message body only. Long histories improved materially under matched load. Fresh rooms still have sporadic delays, including waits in SQLite COMMIT and waits for the main actor after a successful commit. No fixed maximum is guaranteed.

[Round 19](CRUCIBLE_2026-12-19_R19.md) · Six sends exceeded 50 ms during five release rounds. None did in 15 separate rounds. Cause unknown. Keep both results and repeat under controlled load.

[Round 18 · build 929](CRUCIBLE_2026-12-19_R18.md) · Fixed in R18: on build 928, `HTTPConnection.readRequest(bodyLimit:)` accepted `> 32 KB` header blocks when `\r\n\r\n` arrived within the first 64 KB read, silently overwrote conflicting duplicate `Content-Length` headers (stalling the connection), and accepted signed `Content-Length` values (`+2`). Now enforced with `413`/`400` responses and fail-first coverage in `GatewayConnectionLimitTests`. Independent first-use, human VoiceOver review, live-provider runs, and coordinator distribution checks on 929 remain open.

[Round 17 · build 927](CRUCIBLE_2026-12-18_R17.md) · Fixed in R17: on build 926, a concurrent reader pinning a WAL snapshot during the 500 ms idle checkpoint caused `IdleCheckpointer` to exit after a partial passive checkpoint (leaving the WAL uncheckpointed until a later write, and on `SQLITE_BUSY` leaving `growthReported` stuck `true` until 8,000 pages); repeated hard-limit bursts could also spawn duplicate checkpointer tasks. Now `SQLiteConnection.checkpoint()` reports whether the WAL drained, `IdleCheckpointer` is single-flight and retries blocked checkpoints with bounded backoff (`500 ms` → `4 s`), and pre-`attach` growth is queued. Regression: `CheckpointTests.aBlockedIdleCheckpointRetriesAfterTheReaderFinishes`. Independent first-use, human VoiceOver review, live-provider runs, and coordinator distribution checks on 927 remain open.

[Round 15 · build 924](R15_FOLLOWUP.md#recognizing-complete-replies--build-924) · Hold 923. A complete answer may look interrupted when the local server changes its line endings. Review any work already done before resending. Build 924 passed the fixture. Endurance and release verification remain separate.

[Round 15 · build 923](R15_FOLLOWUP.md#local-model-completion--build-923) · Hold 922 and earlier candidates. A prematurely closed streamed reply could appear complete at the gateway. Check the last answer and any work already done before trying again. A live model, independent screen reader review and distribution checks remain open for this candidate.

[Round 15 · build 922](R15_FOLLOWUP.md#live-queue-order--build-922) · Hold build 921. Work resumed individually while another turn was starting could run sooner than requested. Review earlier results before resending dependent steps. A separate local gateway test observed a 623 ms delay after a completed stream. Recheck with a controlled end marker and a waiting request.

[Round 15 · build 921](R15_FOLLOWUP.md#queue-order-and-version-recovery--build-921) · Do not ship 919 or 920. Both use the affected version and queue paths. If you used one, review waiting messages and file changes before resuming or retrying. Build 921 cannot undo a message already delivered to an agent. Build 918 remains on hold for permissions. Live-provider, spoken and independent user checks remain open. Repeated setup and shutdown in one process retained databases before the stream fix. The repair passed 48 isolated ownership checks. Quit does not remove a user’s database or recovery files.

[Round 15 · build 920](R15_FOLLOWUP.md) · Local fixtures exercise account-backed setup decisions without signing into external services. Independent first use and a spoken accessibility review remain open. A local model does not prevent tools from sending requests to other services.

[Round 15 · build 919](R15_FOLLOWUP.md) · Build 918 could reuse earlier command access, deliver a prompt after Stop during startup or misread a damaged setting. Do not distribute it. In 919, changing the setting does not terminate an active turn. Stop that work first. Independent assistive use and real vendor sessions remain open.

[Round 15 · build 918](R15_FOLLOWUP.md) · Build 917 can silently discard draft edits if a Mac previously saved or cleared the draft with a later clock. Do not distribute it. Build 918 addresses both cases. Forced termination before autosave, attachment selection, Quick Chat and previously lost text remain outside this recovery guarantee.

[Round 15 · build 917](R15_FOLLOWUP.md) · Keep 916 out of distribution. Its GitHub Mac job crashed in the compiler before tests began. Build 917 avoids the implicated actor-isolated method conversion. Continue to treat forced termination before autosave as a risk.

[Round 15 · build 916](R15_FOLLOWUP.md) · Do not distribute 915. A room switch during Send or an immediate Quit could lose unsaved draft text. Rejected long messages and embedded nulls exposed two more cases. Build 916 covers these paths. The interval before an ordinary autosave remains vulnerable to forced termination. Quick Chat and attachment selections are temporary. Previously lost text cannot be recovered by this update.


[Round 15 · build 915](R15_FOLLOWUP.md) · A delayed load could show content under the wrong title in 914. Hold that build. The app-model regression now passes. The room switch does not change access to the shared history or withdraw already dispatched work.

[Round 15 · build 914](R15_FOLLOWUP.md) · Do not ship the signed 913 archive. Recipient changes, a failed second task and a late draft write exposed defects after signing. Retest 914. A mention chooses responders within shared history. File references in an unsent draft do not persist across room closure. Real-provider delivery and spoken review still need evidence.

[Round 15 · build 913](R15_FOLLOWUP.md) · Fast participant changes no longer lose the second choice. VoiceOver speech, real providers and independent first use remain unverified. The paired short restart measurements were 12–53 ms slower.

[Round 15 · build 912](R15_FOLLOWUP.md) · The second saved copy is now discoverable after a three-way collision. The 32-file, 30-second watch remains bounded. A write after final inspection can still go unobserved.

[Round 15 · build 911](R15_FOLLOWUP.md) · The hosted 910 save check passed. Quoting prevents copied history markers from changing the scripted current turn. Live agent interpretation, arbitrary late file handles and spoken accessibility still need verification.

[Round 15 · build 910](R15_FOLLOWUP.md) · Build 909 lost an edit under hosted contention. The last comparison and both retired versions now have regression coverage. Keep certification blocked until repeat verification. The monitoring window remains finite.

[Round 15 · build 909](R15_FOLLOWUP.md) · Equal-size edits that restore mtime now have coverage. Descriptor retention is bounded by count, expiry and process lifetime. A failed disk write can still prevent rescue. Speech output with VoiceOver and live provider behavior remain unverified.

[Round 15 · build 907](R15_FOLLOWUP.md) · The post-save monitor covers the last 32 replacements for 30 seconds while the process lives. A late write outside this window, or a crash before the next inspection, can still escape detection.

[Round 15 · build 905](CRUCIBLE_2026-12-17_R15.md) · Resolved: four uncooperative-writer losses and dropped ACLs and extended attributes. Open: a write through an old descriptor after ShadowCode's final read lands in a removed file. Kept copies (`.<name>.shadowcode-kept-<id>`) are hidden and named only in the error; a two-writer storm made about one per 2.6 replaces.

[Round 14 · build 904](CRUCIBLE_2026-12-17_R14.md) · CI exposed a race between sending another turn and pausing it. The session now serializes turns. Stress very long queues and quit during approval next.

[Round 14 · build 903](CRUCIBLE_2026-12-17_R14.md) · Advisory locks depend on cooperation. An already-open writer can still change an old inode. Extended attributes, access control lists and rollback during a third simultaneous save need separate verification.

[Round 13 · build 902](CRUCIBLE_2026-12-17_R13.md) · The CI crash in the input writer has a fix and regression coverage. A completed shutdown still discards queued data that has not started writing. An open external file handle can still race conflict publication.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). An editor that writes in place through a file handle it opened before the exchange can still lose that write. A crash between staging and exchange leaves a hidden `.shadowcode-` file beside the original. Operator testing with spoken descriptions remains open.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). A separate process can still modify the file between the final check and write. Operator testing with spoken descriptions and larger room histories remains open.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). Concurrent external file writes after the final comparison, reviews of two previously approved edits and spoken conflict navigation still need coverage.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). Concurrent external file writes after the final comparison, reviews of two previously approved edits, recovery after a disk write before persistence and spoken conflict navigation still need coverage.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). A noncooperating editor can still write between the final comparison and atomic replacement. Multi-file failure, gateway latency under load, spoken navigation, clean installation and a post-change endurance run remain open.

**Round 6 · 3.0.1 build 893 (candidate from `3a337a8`)** · [Review](CRUCIBLE_2026-12-17_R6.md). Multi-agent offline interruption recovery with idempotent retry & duplicate tool-action blocking, overlapping-edit conflict resolution with surgical undo, and local credential-denial isolation are now implemented and verified. Remaining certification gates: Developer ID signing & Apple notarization, hosted disposable-runner login Keychain CI verification, human VoiceOver-by-ear pass, and 4h/8h endurance runs.

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). A full agent restart, conflicting edits and offline transcript recovery remain open.

## ShadowCode 3.0 for Mac (M1)
1. Resolved: the stray `~/.local/state/hermes/gateway-locks` files from an early live
   Hermes test were deleted by the coordinator with the owner's approval (2026-12-15).
   Since the isolation fix, Hermes's locks go to the profile's `xdg/state`.
2. Seen once, not reproduced: after a fresh build's first launch (2.3 s to window), the
   detail column stayed blank with the room selected. A relaunch and the same sequence
   (launch, then Finder open of a model) were fine. Watch for it.
3. Seen once during the first UI run (while the Keychain was failing): the Add Agent sheet
   closed on the first Check. Not reproduced since.
4. Muse Glimmer 30B at 64K on 24 GB: fits the 16 GB budget, but with other apps open swap
   reached 7.4 of 8 GB. Hermes needs 64K, so context can't be lowered for it. Decode is
   about 8 tok/s; a Hermes turn with tools takes 1.5-2.5 minutes.
5. No Models & Accounts settings tab and no cloud API keys (Keychain wrapper exists and is
   tested; no cloud provider is wired in M1).
6. Resolved in 1.5a: Return sends, Shift-Return inserts a line (NSTextView composer).
7. Hermes doesn't stop instantly on Stop when it is mid tool call; ShadowCode stops the
   process after 10 s if the turn hasn't ended.
8. The 2.x Tauri macOS build and its install script are deprecated on macOS but still in
   the tree; README marks them.
9. Gatekeeper rejects the app (Apple Development signature, not notarized): first launch
   needs System Settings › Privacy & Security › Open Anyway.
10. The adapter boundary still assumes a local executable (`ConnectionConfig.executable`,
    `AgentRecord.executablePath`) and a closed `AgentKind` enum (DESIGN_DECISIONS D9).

11. RESOLVED 2026-12-15 09:36 EST: Grok Build (1.0.112) was not signed in at the first
    live check (auth_required). After the owner's `grok login`, the re-run of `LiveGrokTests`
    passed (handshake plus one synthetic reply). Only a synthetic reply was tested: tools,
    approvals and edits through Grok Build have not been exercised live.

12. Muse Code (in the official ACP registry, muse-code 1.4.28) and DotBot
    (stevederico/dotbot, MIT) are not connectable yet: both are scheduled with ShadowACP
    (DESIGN_DECISIONS D21). Muse Code isn't installed on this Mac.
13. Selectable message text shows the system text menu on right-click, so a message's own
    actions (Pin, Edit, Regenerate, Remember) are in the "…" button on each message (and on
    right-click outside the text).
14. The choose-picture panel (`NSOpenPanel`) runs out of process: UI automation can't
    drive or dismiss it, and under a temporary HOME it still shows the real user's folders.
    Agent pictures are verified by unit tests (`ProfileAndModelTests`), not the UI run.
15. Inbox: approval cards plus failed tasks that need attention (with Retry, Open Room,
    Dismiss); filters by kind and room since 1.6. Not in it yet: @mentions of you.
    ShadowBridge is hidden (no T3 connection in this app yet).
16. RESOLVED in 1.5b: diff line backgrounds now span the full card width (DiffView takes
    the viewport width as its minimum).

17. Replies stored before the ReplyAssembler fix (1.5b) still show Hermes's doubled
    paragraph; history is never rewritten. The upstream Hermes cause could be reported to
    Nous Research (only with the owner's go-ahead).

18. Hermes Agent 1.0.1 sent no ACP `plan` updates in the 1.5b live runs, so Hermes tasks
    show no step progress (by design progress appears only when an agent reports a plan;
    the fixture agent's plan is covered by `ActivityCenterTests`).
19. Notifications were not shown live: turning them on asks macOS for permission, which
    UI runs must not trigger. Covered by `NotificationPlannerTests` (what is announced) and
    code review of the posting path; the owner should try the toggle once.
20. CORRECTED 2026-12-22 (SC-093). macOS does not refuse a global shortcut that another app
    already holds, so ShadowCode can't tell and Settings no longer says it can. Measured on
    macOS 27.3 with two throwaway programs and ⌃⌥⇧⌘F20, each registration held under two
    seconds. The second process got "no error" when neither side, or only one side, asked
    for an exclusive registration. It was refused (-9878, eventHotKeyExistsErr) only when
    both asked. Inside one process the second registration was refused every time. ShadowCode
    registers the ordinary way. The Settings caption now says that there is no warning, and to
    choose another shortcut if Quick Chat doesn't open or the other app responds too. The
    warning for a refusal names no cause. Not measured: which of two apps gets the key press.
    Apple's header (CarbonEvents.h) says every app that registered the ordinary way is told,
    and only the exclusive one when there is one. This entry used to say that
    the second app's registration fails and Settings says so. That was never tested and is
    wrong. A `.test` build that a person opens beside the installed app registers the same
    shortcut, so both can react. Probe builds and the starts made by check-start.sh and
    room-quit.py register none (SC-089).
21. RESOLVED in 1.6: a reply whose task ended without finishing it is labelled in the room:
    "Interrupted" (cut off by a quit or crash, text as it arrived), "Stopped" (you stopped
    the task) or "Incomplete" (the task failed); no "Writing" spinner is shown for it.

22. OpenClaw sets its Gateway's process title over its argument area, so `ps`/`pgrep -fl`
    run by the same macOS user show the Gateway's environment, including the per-start
    Gateway token. Other users can't read another user's process arguments on macOS, the
    token is random per start, bound to loopback, and dies with the Gateway; a same-user
    process could read the environment anyway. Not fixable from ShadowCode.
23. OpenClaw logs "plugin … can't verify where this plugin came from" for ShadowCode's
    guard plugin (a standalone file plugin, not from ClawHub); it loads and runs.
24. OpenClaw with commands allowed (exec through OpenClaw's own ask-mode approvals,
    relayed over ACP) is configured and unit-tested, not exercised live in 1.6. Commands
    are off by default.
25. OpenClaw's prompt overhead is about 8,000 tokens for a trivial turn (its system prompt
    and tool schemas), so an 8K context budget is too small for it: each request is then
    refused with a note in the room. Use 16K or more for OpenClaw.

46. Fixed (found building nanobot, D38): the gateway decoded every chat request into a
    dictionary and re-encoded it with sorted keys before forwarding it to the model. Key
    order in a tool's JSON schema is what the model (and llama.cpp's tool-call grammar)
    sees, so tools reached it with their parameters alphabetised. Qwen3 4B then wrote
    nanobot's `apply_patch` as `action, path, old_text` with a stray `”, ` and no
    `new_text`, every time (live runs 2-4 failed at the edit step). The same requests sent
    straight to llama-server, or through a loopback proxy that only forwarded, gave correct
    calls; through a proxy that only sorted keys, garbled calls again. The gateway now
    forwards the agent's own bytes and replaces only `model` and the token caps in place
    (`JSONObjectEdit`). Every agent that uses the gateway was affected since M1; earlier
    live results with tools (OpenCode, Pi, goose, Open Interpreter, OpenClaw, Hermes) were
    measured with sorted schemas and may improve. Regression tests:
    `GatewayTests.forwardsTheAgentsBytesWithOnlyModelAndCapChanged` (fails on the old
    forwarding), `JSONObjectEditTests` (4).
47. Fixed (Crucible 2026-12-16, ff7b562): Stop during a model load abandoned the load. The
    load ran inside the request that started it; `waitUntilHealthy` slept between health
    checks, the sleep threw when that request was cancelled, and the provider stopped the
    half-loaded runtime and reported "didn't start: CancellationError" as a failure. An
    agent waiting for the same model then loaded it again. Now `LlamaServerProvider` owns
    the load (a task of its own); a cancelled requester only stops waiting, the next request
    for the same model joins the load, and the gateway abandons the load (`cancelLoad`)
    only when nobody in line needs that model, reported as stopped. Load waiters are tied
    to their load, so a model switch during a load can't hand the old load's end to the new
    request. Tests: `SchedulerGatewayTests.stopDuringALoadKeepsTheLoadForTheAgentWaitingFor
    TheSameModel`, `stopDuringALoadNobodyElseNeedsAbandonsIt`, `switchingModelsDuringALoad
    ServesTheNewModel` (each failed on the old code); live with Qwen3 4B
    `LiveSchedulerTests.stoppingTheAgentThatStartedALoadKeepsItForTheNextAgent` (old code:
    2 loads and a failure; new: 1 load, no failure).
48. nanobot (D39): the gate depends on nanobot 0.5.1's internals (`_execute_tool_call_inner`,
    `NanobotAgent._turn`, `V1Agent.on_connect`, `MemoryStore`). It checks each one before
    nanobot starts and refuses to start if any changed, so a nanobot the person installed
    themselves in another version may not connect ("ShadowCode's approval gate couldn't
    load"); ShadowCode's own install is pinned. Fixed after deb91ef (coordinator's request):
    nanobot wrote `.nanobot/workspace-id` into the project; the gate now points
    `SessionLocation._workspace_id_path` at `<profile>/nanobot/workspace-ids/<hash of the
    project path>/` (checked before start, like the other hooks), and the live test expects
    the project to hold only its own files. The in-app install needs Python
    3.15 from Homebrew or python.org (the lock is for CPython 3.15 on Apple silicon) and
    fetches 108 locked packages from PyPI (43 s live). Token counts stay 0 (nanobot's ACP
    reports none). The network guard is an audit hook in nanobot's own process: it covers
    Python sockets, not programs nanobot would start (exec asks first, and commands are off
    unless allowed).
49. ShadowCode's tools (D40), open points. (a) A page is checked by name lookup, on every
    redirect and by the address the connection used, but the request itself can still reach
    a private address if a name changes between the check and the connection (DNS
    rebinding); its answer is then thrown away, not shown. (b) Hermes gives up on a tool call from
    ShadowCode after 30 s (its `session_local_mcp.py` fixes `timeout=30` for MCP servers given
    in `session/new`; not configurable), so its cards run out after 27 s and are then denied.
    That is short for a person. Checked (coordinator's follow-up): Hermes's own
    `config.yaml` `mcp_servers` do take a per-server `timeout` and `${VAR}` headers, but those
    servers live in Hermes's gateway daemon, which one ShadowCode agent's rooms share (the
    `hermes acp` process is only a viewer; `acp_adapter/entry.py`), and its headers can't
    name the session (only env and folder variables). A tool call there couldn't be tied to
    its room or session token, so cards could land in the wrong room. Not done; the
    `session/new` route with its fixed 30 s stays. Found in the app on 2026-12-15: the card stayed up after
    Hermes gave up, and approving it later recorded "approved" for something that never ran.
    Fixed: a card whose call ends without an answer is taken down and recorded as expired
    ("Withdrawn (the agent stopped waiting)" in Activity). OpenClaw stops
    waiting after 590 s and Open Interpreter can withdraw a request, so neither may leave a card
    up after that (SC-023, SC-070). The other agents' limits are unknown. (c) Two tool calls in one turn get one card at a time. (d) Not built: Brave
    search with the owner's key, Buffer `social_post`, the OpenClaw route, task-scoped
    "allow web research". (e) Grok: Actions tools wired but off until a live run after the
    owner's sign-in (no `.actionTools` in its adapter; coordinator's rule: no unverified
    capability). (f) No test fetches real pages or real Wikipedia; tests use the loopback
    fixture with a policy allowing only its port. (One real Wikipedia search went out in the
    UI run when a card was approved by a click the script didn't make; it returned results.)
50. Fixed (coordinator's TSan batch on 3170bf1): `RuntimeInstallTests.
    installsAMatchingArchiveIntoItsOwnFolder` hung for over 2 hours at 0 % CPU. Cause, in
    `shadowcode-watchdog`, which runs every helper: it set its kqueue watch on the program
    after starting it and ignored the result. A program that had already ended (here
    `ditto` unpacking a tiny zip, with the TSan-built watchdog slow to get there) can't be
    watched: kqueue answers ESRCH and never reports the exit, so the watchdog, and the
    install waiting on it, waited forever. Any quick helper could hit it (unpacking, the
    `--version` check, Python lookups); a real install could hang the same way. Now the
    watchdog reaps the program at once when the watch fails and checks with `waitpid`
    after setting it, and it watches signals before starting the program. Regression test
    `ProcessTests.aProgramThatEndsBeforeItIsWatchedIsStillReported` (a test-only
    `--test-delay-ms` makes the program end first): the old watchdog hung in both cases,
    the new one reports exit 0 and 3. The install test alone under TSan passed 20 of 20
    before and after (the race needs load); the full TSan suite is in TEST_HISTORY.
 (found during the 2026-12-15 audit; unchanged, the Mac app no longer uses them)

1. `.cargo/config.toml` sets `GGML_AVX/AVX2/FMA/F16C=ON` for every target.
   They are x86-64 flags for whisper.cpp; on arm64 macOS they are not
   meaningful. Gate them by target when the build is reworked.
2. Integration tests `tests/data_care.rs` and `tests/qualification_real.rs`
   spawn `../../target/debug/shadowcode` (the Tauri desktop binary) relative
   to the repo, ignoring `CARGO_TARGET_DIR`. With build output outside the
   repo they cannot find it.
3. The only `shadowcode` executable is the Tauri crate (`src-tauri`); the CLI
   (`cli::run`) cannot be built without Tauri/WebKit. A headless binary
   needs its own target.
4. API keys default to `secrets.env` (plaintext, mode 600). The Keychain is
   opt-in per key.
5. Local-model recommendation treats GPU memory and RAM as separate pools;
   on Apple silicon both come from unified memory. Not measured on arm64.
6. Redaction's high-entropy rule masks macOS temporary paths
   (`/var/folders/...`), noted upstream in `docs/MACOS_PORT_ESTIMATE.md`.
7. Remote access serves the React bundle that Tauri embeds; without Tauri
   there is no web UI to serve.
8. `updates.rs` checks the deleted GitHub repository for releases.
9. Upstream QA reports (read from `ssh omarchy`, Linux distro team) on the
   Tauri window: first run forces the light theme and overwrites `ui.theme`;
   WebKitWebProcess idles at 120–180 % CPU without a DRM render node; the
   window opens larger than a 1366x768 work area and restores an oversized
   saved size. These are window-layer bugs, not engine bugs.
10. The 2.2.0-era macOS attempt on the iMac is the same Tauri app built for
    Intel macOS; its log shows a local model taking 402 s to first text on
    the Intel GPU. No native Swift code exists there.
26. Small models in a busy room can answer from the room's history instead of acting: in
    the 1.6 UI run, OpenClaw on Qwen3 4B made no tool call for a first edit request and
    replied with a "denied" story copied from an older Hermes message in the same room. A
    more explicit request worked. ShadowCode reports what the agent said; the tool-call
    record shows nothing was attempted.
27. OpenClaw takes several seconds to stop at quit (its Gateway shuts down its own
    workers); ShadowCode waits, then kills what is left. Quit with OpenClaw running took
    between 6 and 14 s in the UI run (not measured more closely), with no processes left.
28. ShadowBridge (T3 Code 0.1.16): T3 Code publishes no event when a thread starts, so a new
    thread appears on the next list refresh (20 s with Mission Control shown, 120 s
    otherwise), while run finished / needs input / answered arrive within milliseconds.
29. T3 Code doesn't report why a run failed through MCP (`t3_thread_read` has the status
    and items, no error text); Mission Control shows "Run failed at …" and nothing more.
30. T3 Code sign-ins last 30 days and have no refresh token; when one ends, Mission Control
    and Settings say so and offer Reconnect (the shared projects are kept for the same
    address).
31. Each sign-in registers a new OAuth client in T3 Code (dynamic registration). Disconnect
    revokes the token; the client registration itself stays in T3 Code (it has no
    endpoint to delete it).
32. Event latency is measured from T3 Code's `occurredAt` to ShadowCode; it assumes both
    clocks agree, true on one Mac, not across machines.


33. RESOLVED (M3 onboarding): ⌘Q did nothing while any sheet was open (Add Agent, room
    editor, onboarding). Cause and fix in D32. Verified by hand in the test app with the
    Add Agent sheet and the onboarding sheet open; no automated test drives the menu yet.
34. Onboarding's Grok sign-in runs `grok login` in the background and relies on Grok
    Build opening the browser; not exercised live (the owner's account must not be used
    by an agent). Covered by a test with a stand-in. Since 2026-12-22 (SC-096) it runs with the
    home folder and the clean environment that the adapter uses afterwards, not with the
    app's own. Still not exercised live, before or after that change.
35. GitHub star counts in the directory are a snapshot from 2026-12-15 shipped with the
    app; they are not refreshed online (no network calls on launch).
36. Grok Bot's live round trip hasn't run: it needs the owner to create the routine, paste
    its URL and key, and allow local execution in Grok Bot. Contract tests cover the
    webhook and drop folder against a fake. Unverified until then: whether Grok Bot can
    write binary files (PDF) into the folder, and whether the JSON body reaches it intact.
37. A Grok Bot task interrupted by quitting ShadowCode isn't resumed on the next launch;
    its result still lands in the drop folder but isn't added to the room. Drop folders
    are not cleaned up automatically yet.
38. OpenCode's in-app Install hasn't downloaded from GitHub live: the download path ran
    against a loopback server (RuntimeInstallTests), and the real 2.5.1 zip was installed
    through "Use My Archive…" (UI matrix, light and dark). The first real Install click is
    the first network run of that path.
39. An OpenCode the person installed themselves (on PATH or `~/.opencode/bin`) is used
    whatever its version. Its config keys (`providers`, `policies`, `permissions`) and env
    flags were verified on 2.5.1 only. Even if another release ignored the provider policy,
    OpenCode runs with a minimal environment and private data folders, so it has no cloud
    credentials to use. Newer releases need a new pin in `RuntimeInstall.pinned`.
40. The Add Agent wizard's "Allow running commands" toggle is still Hermes-only; OpenCode
    follows Settings › Permissions (commands ask when allowed, denied otherwise).
41. Pi's approvals depend on ShadowCode's gate extension running at Pi's `tool_call` hook
    (verified on 1.10.0, live). A Pi the person installed themselves is used whatever its
    version; if a future Pi changed the hook or the RPC dialog records, the gate's
    `ctx.ui.select` could stop arriving. Pi's own docs say only an OS sandbox is a real
    boundary, so the gate is approval UX rather than a sandbox (same as the other agents).
    The in-app download of Pi's release hasn't run live (as in 38).
42. goose's "Always allow" is stored in its private profile (`GOOSE_PATH_ROOT`), so it
    applies to that ShadowCode agent only, but later asks for the same tool then stop
    reaching ShadowCode. A goose the person installed themselves is used whatever its
    version: a future goose could change its ask fields (the card would then show no diff)
    or add HTTPS calls that ignore the proxy setting. The in-app download of goose's release
    hasn't run live (as in 38).
43. Fixed in 8ec4b84: requests that arrived while LlamaServerProvider restarted a crashed
    model got an immediate 502 instead of waiting (found by the stress check of 24228b8).
    They now wait in line for the restart; the request the runtime died on, or a restart
    that gives up, gets 503 with Retry-After. Regression test:
    `StressGatewayTests.modelCrashMidTrafficRecovers`.
44. Fixed (follow-up to 8ec4b84, from the coordinator's review): an agent that left while its
    request waited for a restart kept the model slot until the restart ended. The wait
    ignored cancellation, and a client leaving wasn't noticed anyway while nothing was being
    written (in line, during a load or restart, or while a non-streamed answer was
    generated). The restart wait is now cancellable, and the gateway watches for the client
    closing until the model's answer starts. Regression test:
    `StressGatewayTests.aRequestCancelledDuringARestartLeavesAtOnce` (before: slot still held
    at 2 s with the restart loading; after: freed in 0.02 s).
45. Open Interpreter with Qwen3 4B: the model can't write Open Interpreter's patch format on
    its own (it puts line numbers after `@@`, and the patch fails), and after a successful
    change it may send the same patch again; ShadowCode's instructions ask it not to retry.
    The live test gives it the exact patch. A larger local model should do better (not yet
    measured). Token counts stay 0: over Chat Completions it doesn't request usage
    (`stream_options` absent) and reported none. Read-only commands inside its sandbox run
    without a card (the sandbox allows reading the project only, no writes, no network);
    each still appears in the room's tool calls and Activity. Requests that ask for blanket
    write access (`grantRoot`) are declined until "accept" is shown to stay once-only.
    An Open Interpreter the person installed themselves is used whatever its version; a
    future release could change the app-server messages. The in-app download hasn't run
    live (as in 38).

## Crucible 2026-12-16 (branch crucible/2026-12-16; report CRUCIBLE_2026-12-16.md)
51. Fixed (cab4cf1): JSON nested a few hundred levels deep overflowed the 512 KB stack of the
    thread decoding it and ended the app (SIGBUS; about 250 levels in a debug build, 350 in
    release; JSONDecoder itself refuses only past ~512). Any agent line, MCP body or gateway
    request could do it. `JSONValue.decode` now refuses more than 64 levels after a linear
    pre-scan. Test: `DeepJSONTests` (the test process died with signal 10 before).
52. Fixed (11115dc): ShadowCode didn't ignore SIGPIPE, so a write to a helper whose reader had
    gone (between the helper's exit and ShadowCode noticing it) killed the app. ACP sessions
    write on Stop, on Approve/Deny and when a turn ends with a card open. The helpers' input
    pipe now has `F_SETNOSIGPIPE`; the write throws. Tests: `BrokenPipeTests` (signal 13
    before; made load-independent in 68da693), `AgentCrashWithCardTests` (the user path; its
    race is narrow, 0 crashes in 40 tries without the fix, kept as failure injection).
53. Fixed (ea005cf): a line over the 8 MB limit was dropped only up to the point it went over;
    its tail up to the newline then arrived as a message of its own. Now the whole line is
    dropped. Test: `RunawayLineTests`.
54. Fixed (8c08150): `HTMLText.extract` (web_fetch) used regexes that backtracked on
    unclosed comments, tags and scripts: 32,000 "<" took 13.3 s, 8,000 "<!--" 8.8 s (debug),
    growing with the square of the size; fetches allow 2 MB. Replaced by a linear scanner;
    a 4,000-case differential test against the old regexes on well-formed pages agrees.
    Tests: `HTMLTextHardeningTests`.
55. Fixed (8c08150): the Markdown heading regex for create_document backtracked over runs of
    spaces (16,000 spaces 4.3 s). Replaced by a linear reader; closing #s are stripped only
    after a space ("# Learn C#" keeps its #). Tests: `MarkdownHardeningTests`.
56. Fixed (f6bd923): the gateway held every connection until a whole request arrived, with no
    limit: 300 connections that sent half a header were all open 11 s later. An app gets 256
    open files by default (`launchctl limit maxfiles`), so a local program or broken agent
    could stop ShadowCode opening its database or starting helpers. Now at most 64
    connections (more are refused, counted in `Stats.refusedConnections`) and 30 s to send
    the request. Tests: `GatewayConnectionLimitTests`.
57. Fixed (5cfe13e): an ACP permission request that offered no refusal (only "Allow", or no
    options that parse) left Deny doing nothing (`AppModel.decide` found no option) until
    the card expired, and a read-only agent's such request was shown instead of refused.
    ACPSession now adds a Deny answered with the "cancelled" outcome. Test:
    `ProfileAndModelTests.aRequestWithoutARefusalCanStillBeRefused` (failed before).
58. Open: `ManagedProcess.write` is a blocking write on the session's actor. An agent that
    stops reading its input while more than the pipe holds (64 KB) is pending, for example
    a long room history sent to a busy agent, holds that session's actor, so Stop for that
    room waits until the agent reads. Not seen in a supported workflow; a fix needs
    asynchronous writes (DispatchIO or a writer thread per helper).
59. Open (seen with the fake agent's HOSTILE turn, `HostileAgentTests`): ACP updates that name
    another session id are shown in the room (each agent process has one session, so only
    the agent itself can send them); a request id used twice gets two cards and only the
    first answer reaches the agent; a tool result for a call that never started is shown.
    Nothing crashes and the next turn works.
60. Open: a damaged database is refused at launch with "Database error: ..." and the app shows
    its start-up failure; there is no guided recovery (move the file aside, start fresh or
    restore) and no integrity check on open, so damage inside data pages can go unnoticed
    until a query reads it. `StoreDamageTests` covers five kinds of damage (no crash).
61. Open: GitHub Actions `Checks` doesn't build or test the Mac app (it runs the 2.x UI and
    packaging scripts and the secret check). Every Swift result in TEST_HISTORY is local.
    Adding a macOS job needs a runner with Xcode 16+ / Swift 6 (owner decision; not added
    because it couldn't be verified from here).
62. Open: web_fetch checks every redirect and the address the final connection used, but
    not the addresses of earlier hops; with DNS rebinding (49a) an intermediate request can
    still reach a private address before its answer (a redirect) is discarded. Only pinning
    the resolved address for the connection would prevent the request itself.

63. Open, not reproduced: the first 30-minute endurance attempt (9:32) ended after 8 clean
    rounds (4.8 min): the test process was gone, swift test printed only "Some test targets
    reported failures", no issue was recorded and there was no crash report. That is the
    same output as a death by signal (the C1 and C2 proofs looked identical). No cause was
    found: no unprotected pipe or socket write on the storm's path, and nothing this session
    ran sent a signal (the machine was shared with other agents). The 30-minute rerun and a
    60-minute run passed. If it happens again, run the endurance test under `lldb` or with
    core dumps on to get the signal.
    R16: the 923 and 924 six-hour runs ended the same way at 11:01 on 2026-12-18, when the
    coordinator stopped them at the owner's request (CRUCIBLE_2026-12-18_R16.md). The test now
    prints `ENDURANCE stopped by SIGTERM|SIGINT|SIGHUP` with the last round and exits 128+n,
    flushes each round line, and `scripts/endurance.sh` ends with a verdict (passed, failed,
    stopped from outside, or interrupted without a result for SIGKILL or a crash).
64. Fixed (1b04f1f): ShadowCodeKitTests never removed the folders `temporaryDirectory()`
    made; every full run left about 300 `sc-tests-*` folders in the user's temporary
    folder (15,440, 2.8 GB, on 2026-12-16; with the owner's OK they were moved to the
    Trash that day). They are removed at a normal exit now (SHADOWCODE_KEEP_TEST_FOLDERS keeps
    them). ShadowCodeAppTests still use `NSTemporaryDirectory()` directly with other names.
65. Open, Low: gateway memory per request (probes in `scratch/crucible/work/shadowcode/probes/
    ZZProbeMemory*.swift`, logs `logs/probe-memory-*.log`; malloc in-use, not footprint).
    Every connection holds about 7-8 KB inside Network.framework for 40-60 s after it closes
    (a bare `NWListener` does the same), so a burst of requests raises the process's memory
    high-water mark, which macOS returns only slowly: that is the endurance run's footprint
    rise that levels off. What stays after 60 s idle: about 190 bytes per connection with
    `HTTPConnection` on a bare listener (6,000 connections: +1.1 MB) and about 0.7 KB per
    chat request through the gateway (6,000: +4.3 MB; GET /v1/models 0.19 KB, a refused
    request 0.02 KB). Store queries, URLSession.shared to the model server and task churn
    keep nothing. Not attributed further; at 10,000 requests a day that is about 7 MB.

## Release 3.0.0 prep (2026-12-16, branch release/3.0.0)
66. Resolved in 3.0.0: the agent directory labelled Grok Bot "Supported"
    (`.supported(.grokBot)`) although its live round trip has never run (36). A new status,
    `DirectoryEntry.Support.preview(kind)` ("Preview"), covers an adapter tested only against
    a stand-in; Grok Bot is `.preview(.grokBot)`, still selectable, with the same setup
    button, and still Connected only after a real round trip (D33). The onboarding tile and
    Agents card say Preview and "not yet verified end to end" (VoiceOver too).
    AgentDirectoryTests ties every Supported entry to a Live*Tests suite in the target
    (D41). Grok Bot becomes Supported only after the owner's live round trip passes (36).
67. Open: 2.x installs check `api.github.com/repos/ShadowfetchStudio/ShadowCode/releases/latest`
    once a day (`native/core/src/updates.rs`). With 3.0.0 for Mac as this repository's
    latest release they report "Update available: 3.0.0" with 2.x update steps: AppImage
    says the release has no publisher signature files; the 2.x macOS and Windows one-line
    installers stop because the release has no 2.x checksums or packages. Nothing is
    installed by mistake, but the notice is misleading. README's 2.x Updates section says so.
    Status 2026-12-16: v3.0.0 was published **not** marked Latest; `releases/latest` returns
    404, so 2.x keeps reporting "no published release yet" as before. Marking any Mac release
    Latest would trigger this notice.
68. Open: no 2.x packages are published on GitHub releases, so the README's 2.x download and
    installer steps can't fetch from there (the README says so; the 2.x Windows installer
    link at the top was removed).

## Crucible Round 2 (2026-12-16, branch crucible/2026-12-16-r2; report CRUCIBLE_2026-12-16_R2.md)
69. Fixed (6d76713): `ManagedProcess.consumeError` used ObjC `FileHandle.write(_:)` without
    locking against `finish()` closing `stderrLog` (risking `NSFileHandleOperationException` /
    SIGABRT). Now lock-guarded with throwing `write(contentsOf:)`. Test: `StderrLogLifecycleTests`.
70. Resolved 58 (6d76713): `ManagedProcess.enqueueWrite(_:)` offloads session writes to a serial
    writer queue (8 MB cap), so stalled agents never block session actors or Stop/close. Test:
    `StalledAgentWriteTests` (30.06 s hang before → <0.5 s after).
71. Resolved 59 (6d76713): `ACPSession` now ignores foreign `sessionId` updates, rejects
    duplicate pending permission request IDs (`-32600`), and ignores `tool_call_update` for
    unknown `toolCallId`s. Test: `HostileACPStrictTests`.
72. Resolved 60 (6d76713): `SQLiteConnection` runs `PRAGMA quick_check(1)` on open;
    `Store.quarantineDatabase(at:)` moves damaged DB + WAL/SHM aside safely; `RootView` offers
    "Reveal Data Folder" and "Move Damaged Database Aside…". Test: `StoreRecoveryTests`.
73. Resolved 61 locally (6340c1a): Added `macos-swift` job (`macos-15`, `swift test`) to
    `.github/workflows/ci.yml` (awaits push to run on GitHub Actions).
74. Resolved 62 (6d76713): `WebFetcher` now checks every hop's `remoteAddress` in
    `URLSessionTaskMetrics.transactionMetrics` (not just the last hop). Test:
    `WebFetcherMultiHopTests`.
75. Fixed (6d76713): `InferenceGateway.actions` Origin validation now parses the URL host
    (`isAllowedLoopbackOrigin`) instead of using `hasPrefix` (which accepted
    `http://localhost.attacker.example`). Test: `GatewayOriginSecurityTests`.
76. Fixed (6d76713): Scoped `Coordinator.approvalsByAsk` by task ID, guarded `requestApproval`
    against pre-park `stop()`, fixed `AppServerSession` early-cancel before `turnID` arrives,
    and added task-cancellation/shutdown cleanup to `ModelDownloader` and `Coordinator`.
    Test: `AppServerEarlyCancelTests`.
77. Fixed (49f3fb6, 6340c1a): `SyntaxHighlighter.highlight` accelerated 2.30× + handles
    escaped quotes (`\"`); streaming emissions throttled to ~30 Hz with O(1) `streamingRevision`;
    menu-bar Quit uses sheet-safe `model.quit()`; dark-mode offscreen snapshots fixed.

[R27](CRUCIBLE_R27.md) · Three of 1,000 long-room sends exceeded 50 ms after compilation. Trace UI return latency and test turn replacement during actions.

## 26 December 2026 UTC · Continuation through `194ddf2e`

SC-048 and SC-138 remain open. The new synthetic cases showed that valid SQLite integrity results can accompany missed commits, that cleanup can remove late companion files and that a replacement model can be targeted after confirmation. Another room’s purge could shorten Undo by half a second. See [record 13](../Shadowfetch-Review/13-DEFECT-REGISTER.md) for the open IDs and [record 16](../Shadowfetch-Review/16-REGRESSION-REPORT.md) for the latest checks. Preserve the owner’s SC-142 closure.

### 26 December 2026 · Local build 1278

The repeated shutdown and stale writer cases now pass in focused checks. A pending agent startup still needs a shutdown control. On the shared Scratch disk, an idle checkpoint missed the five-second drain assertion with 1,146 pages outstanding. The isolated diagnostic passed without a source change. Keep the loaded result open for investigation. SC-048 and SC-138 remain open. The retry prompt needs an interactive check. Production remains paused.

### Local build 1279 · 26 December 2026

The new shutdown controls pass on synthetic agents. They do not establish provider behavior. Review the independent findings about cross-room cleanup, cancellation while posting a remote check, and dismissed setup tasks. A pinned snapshot across a new writer opening still needs a dedicated check. The historical large-room threshold and unexplained exit remain open. Workflow, performance, accessibility and formal scores remain pending.

### Local build 1280 · 26 December 2026

Cancellation tests use injected transports and scripted agents. They establish no ability to recall an accepted request. A cancellation after local admission can still use one rate-limit slot. Visible wizard dismissal and spoken feedback need an operator session. Reopening while an old reader remains pinned passed the synthetic test. Workflow, performance, visual and accessibility scores remain pending. No certification evidence transfers across the source change.

### Local build 1281 · Parallel suite

The obsolete permission test barrier caused a circular wait. This is a separate incident from the unknown SC-138 exit caller. The focused test passed in 0.703 seconds after correction. The test adapter deliberately ignores cancellation while paused. A third-party adapter that never returns can still stall a drain and needs bounded shutdown testing.

### Mac build 1282 · 26 December 2026

An agent that does not cooperate with cancellation can still delay shutdown. The process tests exercise a silent local ACP handshake and a stalled version probe. Neither establishes a general bound for every adapter. The two approval methods now require six distinct routes each. The guard expects the English Swift Testing labels. It does not recover the original exit caller. No new score or clean qualification is claimed.

### Mac build 1283 · 26 December 2026

Changing membership or access can race an agent startup. The new checks reject observed changes before startup and before the prompt. A helper already starting can still finish opening. Tests simulate a program replacement in the store and verify that its status survives old results. These checks compare saved paths and model IDs. They do not detect a binary replaced at the same path or order two failed checks of the same target. SC-048 and the original cause of SC-138 remain open.

### Mac build 1284 · 26 December 2026

SC-048 remains open. Two of 1,380 traced immediate sends exceeded 50 ms after reducing menu invalidations. Cold first presentation of a long transcript and writes after WAL maintenance both need attention. Keep ordering, delivery, the original timer and SQLite durability unchanged. SC-138 also remains open. Releasing each synthetic click handler fixed a measured leak. The earlier zero-status exits without a summary still lack a demonstrated caller. An interrupted supervisor does not count as a test outcome.

### 26 December 2026 · ShadowCode 3.0.2 build 1285

SC-138 remains open. Native button activation reproduced two status-zero main-thread exits in a new offscreen scenario. The SwiftUI control completed, but no trace identifies the caller in final24 or final28. SC-048 still needs three complete, cold 2,300-send trials without a single result above 50 ms on a frozen candidate. SC26-73 tracks the returning-user relaunch delay. See the new follow-up cases in the session handoff. Dedicated physical assistive testing, hosted verification and independent certification are pending.

### 26 December 2026 · ShadowCode 3.0.2 build 1286

SC-048, SC-138 and SC26-73 remain open. The programmatic assistive checks inspect exposed labels, synthetic focus and the announcement queue. They do not test a physical screen reader, two SwiftUI controls using one hosting responder, or every combination of keyboard navigation and appearance. A busy announcement batch retains the most recent direct result. Older items can still be summarized. A recovery read has the normal history limit for each room. An expired task outside both histories does not establish current progress.

### 26 December 2026 · ShadowCode 3.0.2 build 1287

SC26-73 remains open. In two instrumented returning workflows, the running marker took 414.4 of 419.5 ms and 179.4 of 184.6 ms. Neither the measured statement nor the much shorter journal-mode request isolates a kernel cause. Synthetic trials used small databases and cannot represent every library or crash. The temporary app timing markers were removed.

Measurement on a physical accessibility setup, task delivery beyond the current synthetic cases, SC-048 worst-case send latency and historical SC-138 exit attribution still need evidence. See the regression report for scope.

### 26 December 2026 · ShadowCode 3.0.2 build 1288

The correction targets plan display during update loss. Recovery of a long room adds a query on its display connection. Large-library latency under concurrent updates needs observation. The history tests do not measure a user's time to notice the corrected plan or the contrast on every physical display.

SC-048, SC-138 historical attribution, SC26-73 reopening performance, independent votes and the full campaign are still open. The latest immediate-send result is a traced diagnostic with failures above the limit.

### 26 December 2026 · ShadowCode 3.0.2 build 1289

SC-048 is open. In six large-room fills with extra view markers, omitting the unused panel eliminated hidden work but one send still took 51.620 ms. A separate editor experiment hit the existing whole-process timeout. An isolated copy of the interrupted store recovered correctly. The repeated experiment took up to 57.337 ms, and a separate trace stopped while a passive checkpoint was in progress. See SC26-84. Final acceptance requires three original untraced 2,300-send trials with no call over 50 ms, plus the other outstanding certification requirements.

### 26 December 2026 · ShadowCode 3.0.2 build 1290

Checkpoint intervals cut by the start or stop of a trace provide only observed overlap. The complete background runtime is unknown. The original interrupted editor experiment still has no valid complete trace. SC-048 and SC-138 require separate evidence. A test build with extra measurement support cannot establish readiness to ship.

### 26 December 2026 · ShadowCode 3.0.2 build 1291

SC-048. Six ordinary and six traced diagnostic fills with the separate task row each had zero sends over 50 ms. At 46.275 and 48.670 ms, the two maxima were close to the limit. The untraced comparison had less host load than the earlier trial. Final qualification remains open. The historical premature exit and the cause of the rejected editor timeout still lack definitive attribution.

### 26 December 2026 · ShadowCode 3.0.2 build 1292

The cross-platform tests still need execution against this exact revision. A positive memory reading alone establishes no memory ceiling. A sequence of restarts is distinct from a long-lived process test. The test-specific socket scope requires a controlled debug build and a private directory. A standard desktop build still uses the normal per-user transport. No Linux or Windows pass can be inferred from local Mac checks.

### 27 December 2026 · ShadowCode 3.0.2 build 1293

SC26-88 through SC26-93 remain open for candidate evidence. In the build 1292 serial sweep one concurrent settings test timed out. The first test group reported success even though the relay compiler failed and its test returned early. The supervisor stopped after 90 minutes. The resulting 404 unmatched identities include the unverified relay test. A separate SSD probe does not complete that sweep.

Treat recovery as release-blocking until the data protection tests pass. Preserve the complete profile, before-restore backup and any .restore-pending folder together when recovery is incomplete. Check real restart behavior and both task control styles. SC-048, SC-138, cold launch and assistive usage still need independent evidence. No current score or hosted verification.

### 27 December 2026 · ShadowCode 3.0.2 build 1294

SC26-94 through SC26-99 need clean-build verification. The previously failing full suite saw a missing selected task and a 20.95 ms long-reply median. Render costs varied by test order. Confirm both styles, preserved file contents and all six dismissed alerts. Recheck direct quit, lost and connected setups, lookup failure and quitting while the gateway starts.

Cold histories beyond the short-list bounds, assistive use with a physical keyboard and retained memory over a long session remain open. SC26-92 still blocks release. Check safety-copy completeness, restart after a failed rename or flush, journal recovery and a complete successful restore. Protect original data until recovery is verified.

### 27 December 2026 · ShadowCode 3.0.2 build 1295

SC26-100 now has tests for an unresponsive listener, timeout, cancellation, clean restart and a busy port. The bind that sends no update is simulated. Recheck the full program and any real network transition separately.

SC26-92 remains open. Failure injection checks the default location on first use and retry. The matching command-line case, physical interruption and end-to-end recovery still require evidence. Preserve the original database and sidecars when startup reports incomplete recovery.

### 27 December 2026 · ShadowCode 3.0.2 build 1296

SC26-95 remains open until the full candidate tests pass. A small selection on build 1295 passed even though the complete app check failed. Repeat both timing limits after earlier tests, and check the entire accessible reply. The splitter still reads the full text on each update and allocates line strings. Windows-style line endings retain the original path. Separate system-version and long-session measurements remain pending.

### 27 December 2026 · ShadowCode 3.0.2 build 1297

SC26-101 is open for full regression. The old stalled download test expired during local connection setup and reported the fixed service error. The revised test passed locally and rejected early and late expiry. Linux execution and the complete candidate run remain pending.

SC-048 remains open. Build 1296 met the original deadline in 6,900 sends, but delayed first writes after idle and a separate traced commit over two seconds need further investigation. Keep the actual first write and all deadlines.

### 27 December 2026 · ShadowCode 3.0.2 build 1298

SC26-102 remains open for frozen regression. In build 1297 the ownership test observed zero foreground requests when it expected one. The diagnostic reproduced the race by delaying the local server. Check both queued tasks and workflows after the change. The original failed pass is retained. Separate late sends, end-to-end recovery, hosted verification and independent review remain outstanding.

### 27 December 2026 · ShadowCode 3.0.2 build 1299

SC26-103 remains open. The first room stayed empty after switching back in the full customer-style app run on build 1298. An isolated comparison reproduced it on Scratch. Timing probes did not isolate which read was slow. Keep the original five-second check and require full app runs in both styles. Test external changes even when the message count stays constant. Large histories, latency, recovery, endurance and hosted evidence remain separate checks.
