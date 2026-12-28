# Changelog

## 3.0.2 build 1307 — Unreleased Mac candidate

- Wait for a saved draft to load before accepting input. Retry a failed read without replacing saved text or attachments. Keep keyboard focus on the most recently requested field.
- Keep corrected filenames from adding unintended recipients when editing a message. Ambiguous file lists now ask you to clarify the intended recipients before sending.
- Document how to recover the program and source separately on a replacement Mac.

## 3.0.2 build 1306 — Earlier review build

- Include the YaRN and ggllm.cpp license texts with the Mac runtime and verify both during packaging.

## 3.0.2 build 1305 — Earlier review build

- Keep pinned text visible when a growing reply shifts the target above the viewport. Allow a small margin for further movement.

## 3.0.2 build 1304 — Earlier review build

- Correct the position of a pinned message when earlier rows finish laying out during a streaming reply. Leave newer navigation and manual scrolling alone.

## 3.0.2 build 1303 — Earlier review build

- Separate asynchronous palette waits from test assertions to prevent a hosted compiler error. The app and its deployment target are unchanged.

## 3.0.2 build 1302 — Earlier review build

- Select Xcode 26.3 for all three hosted Mac test jobs so Swift Testing can compile the recovery subprocess assertions. Print Xcode and Swift versions before building. No runtime changes.

## 3.0.2 build 1301 — Earlier review build

- Check the audience again if a reviewed draft would reach different agents, including after editing a plain message. Quick Chat uses the same check. Review pasted names and restored mentions before sending.
- Keep the last streamed reply when quitting during approval. A retired session rejects late writes and the next launch can reclaim the library. Drives without exclusive locking are refused.
- Preserve original upgrade backups and show recovery guidance when setup or an agent download fails. The command palette requires deliberate selection before stopping work.
- Improve light appearance contrast and reduce repeated mention lookup time in long messages.
- Avoid refreshing link handling for unchanged sections of a long streaming reply.
- Enlarge command palette click targets, explain overlong messages in Recipients and distinguish retry status for assistive technology.
- Include the project notice and verify the signing team, hardened runtime and secure timestamp on distribution builds.
- Verify staged binaries against the receipt, serialize concurrent installs and preserve the previous rollback copy if the app starts during preparation or activation fails.

## 3.0.2 build 1300 — Earlier review build

- Room drafts save text and file references together. Recipients lets you check who will reply before you send. Setup asks before sending a Grok test message.
- Check the warning if a library update could not save a recovery copy. Deleting a room explains when Undo ends and which work stays cancelled. The agent list identifies incomplete cleanup.
- On the earlier desktop client, review the diagnostic preview before saving. It shows how many checks, runs and log lines the file includes.

## 3.0.2 build 1275 — Earlier review build

- On Mac, Undo follows elapsed time even when the system clock changes. Startup stops if a damaged log header could conceal a restored room before cleanup.
- Backup checks reject incompatible settings constraints. Model setup checks that the selected file still matches the verified file and protects documents that appear during a download. Removal and updates also check for edits made between launches, even if the size and modification date stayed the same.
- In the earlier desktop client, worktree attachment copies protect existing files. The editor waits for initial diagnostics within the existing edit deadline.

The Mac build number comes from Git history. Production remains paused.

## 3.0.2 — 2026-12-23

- On Mac, cancelling a turn keeps a late tool update out of the next turn. A pending action must still belong to the active turn before ShadowCode presents its approval or starts the work.
- Long conversations now group recipient tasks once per refresh. Message order, retries and participant selection are covered by [R28 checks](.ai-learning/CRUCIBLE_R28.md).

On macOS 15, ShadowCode no longer crashes when it shows agents' pictures side by side, as it does for a room in the sidebar. Versions 3.0.0 and 3.0.1 contain this fault. If you use macOS 15, update to 3.0.2. Your rooms and settings are not the cause: keep them. We did not see it on macOS 27.

On Mac, a room opens at the message or request you chose, also when requests are waiting in it. If you scroll up, a new reply or request no longer takes you away from what you are reading. A search result from another version of a conversation says so. Only the first waiting request's buttons name ⌘Y, ⌘D and ⌘R, because the keys answer that one.

On Mac, only one copy of ShadowCode can have a library open. A second copy says "ShadowCode is already open with this library." and leaves it alone.

On Mac, ShadowCode copies your library before an update changes its format. If the library can't be opened later, the window that says so offers **Restore Copy**, says what the copy leaves out and has a **Report a Problem** button. Deleting a room, a project or a memory now tells you when such copies exist, because they may still contain it.

On Mac, 3.0.2 changes the format of your library when it first opens it. It normally keeps a copy in the old format first, and offers that copy only if the library can't be read. The earlier public versions 3.0.0 and 3.0.1 can't open the new format: they say the library was made by a newer ShadowCode. If 3.0.1 then offers **Move Damaged Database Aside…**, don't choose it: your library isn't damaged. Quit and install 3.0.2 again. To be able to go back, quit ShadowCode and copy the whole `~/Library/Application Support/ShadowCode` folder before you update.

On Mac, **Approve Once** warns you if a file has changed since the agent asked. Every file a change names is listed and checked. A request no longer calls a file in your project new when it would replace one: it shows the current text, or says why it can't. If ShadowCode can't tell exactly what an agent would change, it declines the request without a card. The room then says so, except with nanobot, where only the agent is told why. A task that ends because of a declined request no longer says that you denied it. When a file would be moved to a name that is already used, the request says that it may be replaced, or shows the text it would replace. A command's card shows the folder it runs in, or tells you that the agent didn't say. A request that is neither a command nor a file change shows its details, not only its title. goose and Open Interpreter get settings meant to stop their own web requests from leaving this Mac. A command you approve can still use the web. After you stop a task, no approval reaches the agent. A request is taken down when its agent stops waiting, and quick clicks answer only one request. Press ⌘D to deny.

On Mac, a turn that was cut short, refused or stopped by a limit is shown as failed with the reason, not as done. Retry no longer takes an earlier approval as proof that a change was made: it checks the file, or asks you again. If the file has changed since, Retry leaves it as it is and tells you and the agent.

On Mac, permission text says what each agent does. Hermes, for example, asks only before commands it considers dangerous, and only when you allow commands. A file change whose path is written in an unusual way that could lead outside the project can only be denied. OpenClaw can't read a file by such a path, and Pi asks you first.

On Mac, a request whose expiry can't be saved no longer leaves its agent waiting.

On Mac, your Mac stays awake while an agent works. It can sleep while a task only waits for your answer, and time asleep doesn't count toward a task's limit.

On Mac, setup and Models take your Mac's memory and your limits into account before they suggest a model. You can choose **Continue While Downloading**: agents that need the model connect when it is ready, as long as setup stays open. An install that was interrupted is put right at the next launch.

On Mac, an agent's profile has **Check Again**. If its program has moved, **Locate** lets you choose it, for OpenClaw and nanobot too. If you choose another agent's program, ShadowCode names it and asks for the right one. When you remove an agent, you choose what happens to its folder. Signing in to Grok uses the same home folder as the agent.

On Mac, opening a folder you already added goes to its project and keeps its memories, even if you archived or deleted its rooms, or reach the folder through a link or with different capitals.

On Mac, you can remove a project or delete a room template. Each deleted room keeps its own Undo. Attachments stay with a room's draft. An edited message goes only to the agents its new text names. Very long messages are shortened in an agent's history instead of emptying it.

On Mac, Memory stays on the project you chose. A note you just remembered is always in the list, and **Show All** appears when a filter hides everything. **Remember** also works when the first line of a message is only spaces.

On Mac, searching messages ignores case in every alphabet, and is faster for words with accents and for other alphabets. Long replies and code blocks take less work to show while they arrive; a code block gets its colors when it is finished. Before macOS 27, a code block over 8 KB stays without colors, because macOS 15 took seconds to draw them. Checking a downloaded model uses less memory.

On Mac, VoiceOver speaks new requests, finished replies, search results, and how setup, connection tests, agent downloads and library repairs end. A result that arrives while another app is in front is spoken when you come back. Tool calls and failed connection steps are described in words. Small text, links, badges and symbols are easier to read in light and dark mode, and with Increase Contrast.

On Mac, Settings no longer promises a warning when another app uses the Quick Chat shortcut, because macOS doesn't tell ShadowCode. A setting that can't be saved goes back to its old value and says why. The storage total counts every folder.

On Mac, the Help menu opens these notes, the download page and the page for reporting a problem. Exported diagnostics name the build as well as the version.

On Mac, Grok Bot waits for usable text or an accepted attachment even if a blank reply arrives first. Files whose names become identical after cleanup get distinct names.

Room mentions now require a complete name. A participant named Alex will not be selected by typing `@Alex-pkg`, `@Alex_id` or `@Alex.ext` alone.

Overlapping edits retain the preferred lines during a three-way merge. If replacing an installed runtime fails, ShadowCode attempts to restore the previous installation.

On Mac, paths such as `@Agent/library` and `@Agent\notes` no longer ask an extra participant to respond. [Choose recipients](docs/USER_GUIDE.md#choose-who-responds-on-mac) before sending.

On Mac, the approval timer now includes time spent opening a card. Decisions after its recorded deadline are refused.

On Mac, approval expiry, cancellation, and decisions arriving while a request is opening can no longer deadlock the task or block later turns for that agent.

Workspace path checks, Pi's read gate, link opening, and patch/move previews now follow dangling symlinks, `symlink/..` traversals, `~/` paths, move targets, and resolved file extensions strictly, and refuse pre-reading files outside the project folder.

The local inference gateway now counts draining half-open sockets against its connection limit and cancels active tool-approval and MCP handlers immediately on shutdown. OAuth discovery validates scheme, host, and port on all endpoints including revocation, log redaction covers JSON-formatted secrets and local gateway tokens, and interrupted downloads recover cleanly from empty reservation files.

On Mac, **Review…** and **Resolve Conflict…** now include the ends of long edits. The card starts near the first change and tells you when the preview leaves out added lines. You can jump between changes in the full comparison. Conflict review opens near the lines both agents changed.

Cancelling a remote download now covers the time before it starts. If ShadowCode stops during a transfer, retry that download to recover the space it used.

On Mac, the inbox can load large proposed edits while you send messages in another room. Refreshing the list also needs less temporary disk space. Pending requests stay visible even with a long decision history.

Model and runtime downloads now use temporary space on the destination volume. Cancelling during verification keeps the previous copy in place.

Mac saves now check for an editor writing through an old file handle or replacing the file during a save. A second window cannot approve an edit while ShadowCode is saving it. Large reviews leave other rooms free to accept messages.

On Mac, sending a message can proceed while ShadowCode compares competing edits to long files. When you answer several requests, the active room refreshes its comparison without making each card wait for a new comparison.

On Mac, leaving Presentation Mode restores the sidebar and inspector as you left them. Opening Activity preserves your room’s inspector setting. Resizing a window takes less work and keeps a closed inspector from reopening.

On Mac, you can send while ShadowCode loads a long tool history. Replies show the number of calls without rescanning the whole room each time a status changes.

On Mac, the recovery window keeps the library path and next steps readable at small sizes. You can cancel a move with Escape. After a successful move, ShadowCode shows the backup name and how to start again.

On Mac, switching rooms can restore the saved draft and its recipients while a long conversation is still loading. The extra reader opens only on demand.

On Mac, ShadowCode can explain a library opening failure even when it cannot create a temporary database. If a save runs out of space, the message tells you what to do next. Newer or busy libraries stay in place. Moving a damaged library now restores earlier moves if one fails and identifies the backup if restoration is incomplete.

On Mac, sending just as routine database maintenance starts no longer requires waiting for that work on the main writer. If typing turns into a new burst before the copy starts, ShadowCode defers it. A busy disk can still slow a save.

On Mac, you can keep typing while an export finishes. Quit waits for pending saves. If saving diagnostics fails, the preview stays open so you can choose another destination.

Mac room exports now include the full conversation, even beyond 100,000 messages. If you exported a larger room from an earlier build, export it again from the original library. Room and memory exports use a consistent view of saved changes. A busy writer no longer has to finish before the editor can fetch a saved draft.

When a selected recipient has left or the room has changed, **Copy Unsent Text** now offers the original message in both the room and Quick Chat. Retrying still requires you to review the recipients and send again.

Quit waits for pending sends before counting work in progress. A failed send cancels that quit so you can recover the original text and keep a newer draft. When several saves fail together, each message has its own recovery alert.

Leaving a room during a slow save and coming back no longer re-enables Send early. The pending message and any newer draft stay separate. Quick Chat keeps its own state.

A slow save now changes the Mac Send button and its accessibility label. You can keep editing. If the write fails, **Copy Unsent Text** keeps the original text available without replacing your newer draft.

The Mac app now shares database column names across rows. Reading a conversation with no edits or branches skips building a version list for each message. Edits and alternate branches still use the full history.

The Mac source installer keeps the current app in place while it prepares the previous copy. It refuses to replace an unrelated folder in the backup location. An interrupted update before the final swap leaves the current app available.

Ordinary Mac messages now skip an unnecessary database index entry. Existing libraries keep their messages and edit history.

On Mac, refreshing a long conversation can now run alongside saving a new message. ShadowCode also spaces out database maintenance retries when an older reader is still active. See [Round 20](.ai-learning/CRUCIBLE_2026-12-19_R20.md).

During a burst of messages the Mac app leaves time to draw between refreshes. Opening an empty room no longer creates an empty toolbar item. Recovery tests compare the saved conversation and its task links before and after reopening.

Choosing an agent in the directory opens its own setup. The first lookup can finish while you are on that step. Locating a copy manually enables Check Connection, and a different copy needs its own checks. Long licence labels wrap in a narrow directory.

Completed turns release their deadline waits sooner. This reduces memory use when opening and closing many rooms. Timeout notices now include seconds for limits such as 30 or 90 seconds.

On the Discover step, Command-Return checks the selected agent. Escape closes the sheet. Discovery shows higher-contrast status, cost and check instructions. The handshake message now confirms that the agent responded, since the check closes the session immediately. Joining a queue no longer invalidates the sidebar's unchanged status and inbox count.

[Round 19](.ai-learning/CRUCIBLE_2026-12-19_R19.md) adds automated checks for lost, duplicated, reordered or prematurely dispatched messages after interruption.

On Mac, the local inference gateway now strictly enforces its 32 KB HTTP header limit on single-chunk requests (`413`) and rejects conflicting duplicate or signed `Content-Length` headers (`400`) ([Round 18](.ai-learning/CRUCIBLE_2026-12-19_R18.md)).

On Mac, if another reader holds a database snapshot when an idle log copy runs, ShadowCode now retries with bounded backoff once the reader finishes instead of leaving the log uncopied, and keeps idle checkpointing single-flight across write bursts ([Round 17](.ai-learning/CRUCIBLE_2026-12-18_R17.md)).

On Mac, a burst of messages no longer stops every 75th or so while the database copies its log. The copy now waits for a half-second pause in writes, and a log that keeps growing is still copied at about 32 MB.

A local model can switch line endings between parts of a reply. ShadowCode now recognizes the final token even in that case. An oversized event stops that reply and releases the waiting queue.

A Mac agent waiting for a local model can start as soon as the previous reply ends, even when the model server keeps the connection open. If the server stops mid-reply, the gateway returns an error and excludes the incomplete reply from its success count.

On Mac, resuming a paused message puts it at the end of the waiting list, including when the agent is still starting. A late response from the earlier request cannot send it again.

On Mac, closing the workspace releases its database and update listeners. Repeated starts in a single process no longer keep the earlier gateways alive.

Mac build 921 fixes two ways that recovery could send the wrong work. A room no longer submits both the original and edited prompts when it resumes. **Resume Paused** uses submission order within each room and agent. **Open Version** lets you inspect an earlier version before deciding whether to send it.

An unsuccessful retry leaves the original task in the Inbox. Retrying in a paused room keeps the new task paused. Quit checks saved work even if the visible list is still catching up. Large rooms also avoid repeated searches through unrelated rooms and agents.

On Mac, you can return to agent setup from an empty workspace, open a folder from the sidebar and connect an account without downloading a model. The Models badge appears when a local model is required. Setup explains which work can leave the Mac. A late search for installed agents now respects your choices.

The Mac database releases input values when each operation finishes, including failed writes. It reuses column names while the query plan is current. Calls with the wrong number of values fail before a write starts.

On Mac, switching an agent to read-only or changing its command access now takes effect on the next turn, even in an open room. Stop and Quit prevent a message from being sent if the agent is still starting. A permission change during startup can require a reviewed retry.

Damaged command settings fail closed. Draft saves distinguish different UTF-8 sequences that look the same. Invalid numeric values in a local database no longer trap integer conversion or pin ordering.

A clock correction no longer causes a fresh draft to lose to an older save or clear. If another edit wins in storage, ShadowCode keeps the local text available and stops Quit for review.

The Mac composer now stages edits through an explicit SwiftUI binding closure for compatibility with Swift 6.1.2.

Quitting immediately after typing now saves pending room drafts. If a write fails, ShadowCode keeps the draft and stays open. A blocked send after a room change retains the text in its original room. Long drafts survive a rejected send. A pasted null character no longer cuts off the rest of a draft. Remove it before sending.

Switching rooms clears the previous messages, search result and task list before the new transcript loads. Quick Chat checks the room attached to the message before displaying it. Busy conversations group repeated screen updates while keeping streamed replies and approval events separate.

A failed send to several participants now leaves the turn unsent for everyone. Editing and regenerating keep the original conversation visible if saving fails. Pausing and resuming also keep the whole queue together.

A removed participant no longer causes a targeted message to go to everyone. Overlapping names, email addresses and attachment paths no longer select extra agents in the tested cases. A failed send keeps your text, and a delayed autosave cannot bring back a cleared draft.

Empty rooms offer a direct action to connect or select participants. Selecting two agents quickly now saves both choices. Renaming the room during selection keeps the new name. The toolbar exposes Participants to assistive technology, and the packaged test exercises Command-R and Escape without changing an approval.

An editor can save while ShadowCode is already restoring a competing save. Both kept copies now appear in Activity after reopening the project. Late writes through a displaced file are copied in small chunks. Background checks wait for a stable sample, with an immediate final inspection at quit.

When a new session receives earlier room messages, quoted history and retry notes are separated from the individual request. Pasting old prompts or resuming after a crash no longer creates a second current-message marker in context.

If a second editor writes to the old file while ShadowCode checks the replacement, the save now gets a final check before returning. When restoring the other editor's work, the recovery monitor follows both displaced versions. Late writes can appear as separate copies in Activity.

Busy rooms show active work first, followed by the oldest queued messages. Scroll through the compact list to see more. Approvals stay in view through a window resize at the end of a conversation. Looking back through history no longer starts a scroll animation on every streamed update.

Quit lets a conflict resolution or Undo already in progress finish recording its outcome. Late-save recovery now catches equal-length edits even if another editor resets the modification date. A permission change or an identical rewrite alone creates no extra copy.

Pause, Stop All, Quit and pending approval lists now include older unfinished work even with more than 200 records. Quit pauses unsent turns and expires unanswered approvals in one transaction.

When an editor writes during conflict resolution or Undo, a recovered copy can be opened with Reveal in Finder from the warning or Activity log. Folder aliases are supported. The last 32 displaced files are watched for up to 30 seconds while the app runs. Review both versions if another editor was writing at the same time.

A busy agent now processes one turn at a time in each room. Later turns stay queued through approval, so Pause still works before dispatch. Shutdown prevents the queue from advancing.

Conflict resolution and Undo decline locked or multiply linked files. Filesystems without atomic exchange require a separate copy. The guard also checks for another edit during rollback. [Round 14](.ai-learning/CRUCIBLE_2026-12-17_R14.md).

During shutdown, helper input now closes on the serial writer queue. New writes fail immediately and Stop can still signal a program blocked on a full pipe. [Round 13](.ai-learning/CRUCIBLE_2026-12-17_R13.md).

A save by another program during a conflict resolution or Undo is put back instead of overwritten. The conflict journal keeps full text only for the 20 decisions Undo can reach, and closing an agent session no longer waits a fixed 300 ms. [Round 12 results and open checks](.ai-learning/CRUCIBLE_2026-12-17_R12.md).

A resolved pair of already approved edits stays closed after relaunch. Undo makes that exact review available again. [Round 11 results and open checks](.ai-learning/CRUCIBLE_2026-12-17_R11.md).

ShadowCode saves each conflict resolution before it replaces the file. Undo now survives a relaunch, and a resolution that cannot be recorded puts the original file back. [Round 10 results and open checks](.ai-learning/CRUCIBLE_2026-12-17_R10.md).

ShadowCode checks that a conflict still exists before writing. A stale review left open across Undo can no longer replay a closed pair of pending edits. [Round 9 results and open checks](.ai-learning/CRUCIBLE_2026-12-17_R9.md).

Conflict resolution and Undo now refuse unreadable or conflicting changes and preserve the Undo record on failure. Retrying an older job finds its existing successful retry even after hundreds of later jobs. [Round 8 results and open checks](.ai-learning/CRUCIBLE_2026-12-17_R8.md).

### ShadowCode for Mac · Flagship multi-agent resilience upgrade (Crucible Round 6)

- **Offline multi-agent interruption recovery & idempotent retry.** When one agent stops or crashes mid-response while another finishes, restarting offline preserves the completed reply and marks the interrupted reply with an inline Retry control. Repeated or concurrent retries coalesce into exactly one retry task (`Coordinator.retry`), include predecessor recovery context, and automatically block duplicated tool actions that were already approved before the interruption.
- **Overlapping-edit conflict detection, keyboard resolution & surgical undo.** When two agents edit overlapping lines in the same workspace file, ShadowCode detects the conflict (`EditConflictDetector`), announces both authors and line ranges in the room banner, Inspector, and VoiceOver, and opens a keyboard-driven `ConflictResolutionSheet` (`⇧⌘C`, `⌘1`/`⌘2`/`⌘3`, `⌘Z`, `Esc`). Resolution preserves non-overlapping edits from both agents and enforces workspace boundaries (`PathGuard`); Undo reverts only the conflict region while preserving unrelated edits made elsewhere in the file.
- **Credential denial hardening & gateway responsiveness.** Keychain write denials roll back partial setup state, redact logged errors, and leave zero secrets in SQLite or preferences. Abandoned gateway connections close immediately without a 2-second drain loop, and returning-user room hydration completes eagerly before first frame. See [Crucible Round 6](.ai-learning/CRUCIBLE_2026-12-17_R6.md) and [Product Excellence Round 6](.ai-learning/PRODUCT_EXCELLENCE_R6.md).

The local gateway completed an hour of synthetic concurrent requests and queue checks. [Round 5 results and open checks](.ai-learning/CRUCIBLE_2026-12-16_R5.md).

Added a [continuous review](.ai-learning/LEARNING_LOOP.md) with measured baselines, five prioritized experiments and automated checks for missing evidence and stale updates.

Scheduler tests keep the first streaming client attached until cancellation. The hosted login Keychain integration passed on build 889.

Local tests now use a memory store for the credential lifecycle. A disposable macOS CI runner also exercises the login Keychain. Incomplete staged apps are rejected before replacement. [Verification](.ai-learning/CRUCIBLE_2026-12-16_R4.md).

### ShadowCode for Mac · 3.0.1 build 890

Reject unusable numeric model settings and mark disconnected agents unavailable as soon as their output ends. Declare the gateway connection before its first capture so older Swift compilers can build the response shutdown path. Build scripts now stage the complete Mac app before replacing the previous output in one filesystem operation. A mismatched bundle identifier stops replacement. Use a full Git clone for commit-count builds. Shallow checkouts now fail early. Hermes cleanup rechecks process arguments before escalating. Its test now verifies termination by signal. The login Keychain test remains blocked. See the [Crucible review](.ai-learning/CRUCIBLE_2026-12-16_R4.md).

### ShadowCode 2.x (Linux and Windows)
- About → Website now opens https://shadowcode.org (was shadowfetchlinux.org/shadowcode); the AppStream homepage URL matches.

## 3.0.1 — 2026-12-16

Crucible Round 2 hardening, performance and reliability release for ShadowCode for Mac
(Apple silicon, macOS 15 or later; signed with Apple Development, not notarized).

- **Stability & crash prevention.** Fixed a concurrent `stderrLog` close/write race in
  `ManagedProcess` that could raise an uncaught ObjC `NSFileHandleOperationException`;
  switched agent stdin writes (`ACPSession`, `PiRPCSession`, `AppServerSession`) to a
  non-blocking serial queue with an 8 MB cap so stalled agents no longer hang `Stop` or
  `close()` (was 30.06 s, now <0.5 s).
- **Concurrency & cancellation.** Scoped approval lookups per room/agent to prevent
  cross-room ACP request ID collisions, closed a `requestApproval` stop race, ensured
  early `AppServerSession.cancel()` before `turnID` arrives still sends `turn/interrupt`,
  and added task cancellation and session invalidation to `ModelDownloader` and
  `Coordinator.shutdown()`.
- **Security & data integrity.** Replaced prefix-based loopback `Origin` checks in
  `InferenceGateway` with strict URL host parsing (blocking spoofed origins such as
  `http://localhost.attacker.example`); extended `WebFetcher` to verify every redirect
  hop's resolved address against the private-network policy; hardened `ACPSession` to
  filter foreign `sessionId` updates, duplicate pending permission IDs, and unknown
  `tool_call_update` events; added `PRAGMA quick_check(1)` on SQLite open with
  non-destructive database quarantine and guided recovery UI ("Reveal Data Folder",
  "Move Damaged Database Aside…").
- **Performance & responsiveness.** Accelerated `SyntaxHighlighter.highlight` by 2.30×
  (19.2 ms → 8.4 ms per 400-line Swift block) and fixed backslash-escaped quotes in
  string literals; throttled streaming updates to ~30 Hz with O(1) `streamingRevision`
  scroll observation; moved `InferenceGateway` upstream traffic to a dedicated ephemeral
  `URLSession` and cleared `HTTPConnection` handlers on close.
- **UI & CI.** Routed the menu bar popover's Quit action through `model.quit()` so open
  sheets dismiss cleanly on macOS 27; added `accessibilityReduceMotion` guard to the
  floating inspector transition; fixed offscreen dark-mode snapshots; added `macos-swift`
  job to GitHub Actions CI.
- **Verification.** 351 automated tests (308 + 43) pass cleanly under both Thread
  Sanitizer and Address Sanitizer (0 warnings/errors), 2-minute endurance run clean
  (364 requests, 0 wrong replies, flat 32 open FDs), 36/36 light/dark snapshots, and
  0 secrets in tracked files. See `.ai-learning/CRUCIBLE_2026-12-16_R2.md`.

## 3.0.0 — 2026-12-16

ShadowCode for Mac: a new native app for Apple silicon (macOS 15 or later) in `macos/`, built
from the rebuild directive (`docs/rebuild/`). It is a multi-agent harness: agents work in
rooms on your project, share one local model on your Mac and ask before they change
anything. The 2.x Tauri app and Rust engine are unchanged and remain for Linux and Windows;
on macOS this app replaces them. Signed for development (Apple Development) and not
notarized.

- **Native app.** SwiftUI and AppKit, arm64 only, strict Swift 6. Rooms by project, the
  Inbox, Activity, Agents, Models, Memory and Projects in the sidebar, an inspector, full
  menus and shortcuts, Settings, light and dark appearance, and VoiceOver names for every
  control on the audited screens. ⌘K searches rooms, agents, memory, messages and commands.
- **Simple first launch.** Choose agents, get a local model if one is needed, connect (an
  agent is Connected only after it really answers), then open a first room with a starter
  prompt that waits for you to send it. Skip works on every step; File › Set Up Agents…
  reopens it.
- **Agent directory.** Your subscriptions first, then open-source agents ranked by GitHub
  stars (a snapshot from 2026-12-15), each with its official logo and licence and a plain
  status: Supported (passed a live test with the real agent), Preview (tested only against a
  stand-in so far), Coming soon or Not supported (with the reason). Installed agents are
  found without running them.
- **Open-source agents.** OpenClaw, Hermes Agent, OpenCode, Pi, Open Interpreter, goose and
  nanobot connect. Each runs in a private profile that never reads your own settings for
  it, uses only ShadowCode's local model, and passed a live test with Qwen3 4B Instruct: a
  reply, an approved edit, and a denied edit that left the file unchanged. Pi and nanobot
  don't ask before acting on their own, so ShadowCode adds the approval step; Open
  Interpreter runs its commands in a read-only sandbox with no network; goose runs in
  Manual Approval mode. OpenHands is Coming soon; AutoGPT is Not supported (a Docker-hosted
  web platform, not an agent that runs on your Mac).
- **Grok** (Grok Build, with your own Grok sign-in) was verified live for web research,
  approved and denied edits and Stop. **Grok Bot** (your Grok app, through a routine
  webhook and a watched drop folder) is a **Preview**: built and tested against a stand-in
  only. Its live round trip with Grok Bot hasn't been run, and it shows Connected only after
  a real round trip.
- **Install agents.** For OpenCode, Pi, Open Interpreter, goose and nanobot, Install
  downloads the pinned official release only when you click (version, size and source
  shown first), checks its size and SHA-256 and keeps it in ShadowCode's own folder; Use My
  Archive… runs the same checks on a copy you already have. nanobot also needs Python 3.15
  and installs hash-locked packages. OpenClaw sets up from its offline archive, every file
  checked, or uses an installed OpenClaw. In testing the archives were installed from local
  copies and the download path from a local test server; a download straight from GitHub
  inside the app hasn't run yet.
- **Approvals.** Every file change waits as a card with the diff: Approve Once (⌘Y),
  Review (⌘R) or Deny (⌘⌫). Commands are off unless you allow them in Settings ›
  Permissions, and then they ask too. Changes outside the project folder can only be
  denied, unanswered requests are denied after 15 minutes, and read-only agents are never
  asked: their change requests are denied and recorded.
- **One local model, shared fairly.** llama.cpp b13331 with Metal is built into the app,
  behind one private gateway on 127.0.0.1 with a key per agent and no cloud fallback.
  Agents take turns, and rooms, Activity, Models and the menu bar show who has the model
  and who waits. A memory limit from unified memory, a context budget per agent, unloading
  when idle and Measure Speed. Model downloads show their size and licence first and are
  checked against a pinned SHA-256; a known model file opened from the Finder is checked
  and used in place.
- **ShadowCode's tools for agents.** Hermes can search Wikipedia, read a public web page or
  make a PDF (with a Markdown copy) for the room, each only after you approve its card.
  Pages are read without cookies, and addresses on your Mac or local network are refused.
- **Durable work.** Messages become tasks with limits for turns, tokens and time. Activity
  shows every agent's work; the Inbox holds approvals and tasks that couldn't finish.
  Quitting with work open asks first; interrupted work is labelled and never re-sent on its
  own. Editing a message or regenerating a reply makes a new version; nothing earlier is
  rewritten. Rooms can be pinned, archived, exported and deleted (undoable for 30 seconds;
  project files are never touched).
- **Memory** with its source, version history and review: only records you approve reach
  agents. Export as Markdown or JSON.
- **Menu bar and Quick Chat.** Working agents, waiting approvals and measured memory and
  model speed in the menu bar; closing the window leaves agents working. Quick Chat
  (⌃⌥⌘Space, changeable) messages a room from any app. Notifications are off until you turn
  them on.
- **ShadowBridge, read-only.** File › Connect T3 Code… shows the threads of the T3 Code
  projects you choose in Mission Control, through T3 Code's official MCP endpoint and
  sign-in (verified against T3 Code 0.1.16). It never starts, messages or stops threads.
  The sign-in is kept only in your Keychain.
- **Hardened before release.** The Crucible pass fixed two ways an agent could crash the app
  (messages nested hundreds of levels deep, and a write to an agent that had just exited),
  a Stop during a model load that threw the load away, Deny doing nothing on requests that
  offered no refusal, slow reading of hostile web pages and Markdown, a gateway that held
  unused connections without limit, and an over-long agent line whose tail arrived as a
  message of its own. Each fix has a regression test. Report:
  `.ai-learning/CRUCIBLE_2026-12-16.md`.
- **Install script.** `macos/scripts/install.sh` verifies the signature, swaps the app in
  atomically and keeps the previous copy; it refuses while ShadowCode is running unless
  `--force`.
- Not in this release (see `docs/MAC_PARITY.md`): cloud model providers and API keys,
  review and rewind, worktrees, git actions, Ollama import, a command-line tool, Muse Code
  and DotBot (they arrive with ShadowCode's general ACP connection), delegating work to T3
  Code, ShadowCode's tools for Grok and OpenClaw, Brave search and posting to social media.

## 2.3.1: Delegation prerequisites

- Write-subagent guidance now states that an existing Git commit is required.
  A failed prerequisite check directs the parent to its own editing tools or
  read-only agents instead of asking it to create Git history just to delegate.
- Check the prerequisite before preparing a worktree. Regression coverage
  includes plain folders, repositories without commits, and committed repositories.
  Windows AppContainer restrictions remain in force; this does not grant external
  programs access to the null device or move shell commands outside the sandbox.

## 2.3.0: Windows

- **Windows.** ShadowCode builds and runs on 64-bit Windows 10 (1809 or
  later) and 11: `ShadowCode_VERSION_x64-setup.exe`, a per-user NSIS
  installer (no administrator rights), not code-signed (GitHub is the
  channel; `scripts/install-windows.ps1` installs from a release after
  checking `ShadowCode_VERSION_windows.sha256`). The app lives in
  `%LOCALAPPDATA%\ShadowCode`, settings in `%APPDATA%\ShadowCode\config`.
  The engine connection is a named pipe that only this user may open;
  terminals are pseudoconsoles (ConPTY) running PowerShell; subscription CLIs
  and agent commands run in job objects, so stopping or closing ShadowCode
  ends everything they started; llama.cpp is built with MSVC (CPU) and
  installed beside the app.
- **Windows sandbox.** Agent shell commands run in an AppContainer: the
  project and a scratch folder are writable, Windows, Program Files and
  read-only toolchains readable, the rest of the home folder hidden; the
  network is off (no capabilities, this computer's own services included)
  or on. Commands run in a bundled busybox-w32 `sh`, built from a pinned
  commit with patches for the sandbox null-device handle and waiting for
  foreground commands to finish inside AppContainer; its complete source
  is attached to each release as `ShadowCode_VERSION_busybox-w32-source.tar.gz`.
  The network allow-list is refused on Windows. `shadowcode doctor` and
  **Settings › Permissions & network** report the Windows sandbox.
- **Windows release workflow.** `.github/workflows/release-windows.yml`
  builds the installer from the release tag, installs it through the
  install script, requires the doctor's sandbox check to pass and attaches
  the installer, the busybox source and their checksums; `release.yml`
  dispatches it with the macOS and Flatpak builds.
- **Contested writes.** Settings files replaced by two writers at the same
  moment are retried (Windows refuses the second replacement), and writers
  in one process queue for a database's write lock instead of polling it.
- **Windows startup and command results.** Bundle the required Microsoft CRT
  beside the app and managed runtime, remove the runtime's unused OpenSSL
  dependency, and preserve sandboxed child output and exit status. Debug
  desktop builds reserve enough stack for the async CLI.
- **Windows editing and worktrees.** Support both Ctrl+Y and Ctrl+Shift+Z
  redo, and use the platform shell when setting up a worktree.
- **Local model selection.** Selecting a configured GGUF model from a fresh
  CLI process no longer requires opening the picker first; stale catalog
  entries cannot select files removed from the profile's configuration.
- **Native runtime pins** follow Alpine 3.21's current package revisions,
  including libcurl, libexpat, musl and zlib updates. Retained source archives
  include the matching distribution patches and verified source checksums.

## 2.2.0: macOS, Flatpak downloads and your own model servers

- **macOS.** ShadowCode builds and runs as a Mac app: `ShadowCode.app` in
  `ShadowCode_VERSION_aarch64.dmg` (Apple silicon) and `_x64.dmg` (Intel),
  macOS 12 or later, ad-hoc signed and not notarized (GitHub is the channel;
  `scripts/install-macos.sh` installs from a release after checking
  `ShadowCode_VERSION_macos.sha256`). Settings and history live in
  `~/Library/Application Support/ShadowCode`; opened from Finder the app
  adopts the login shell's `PATH`; agent shell commands run under Seatbelt
  (`sandbox-exec`) mirroring bubblewrap: hidden home and other volumes, an
  empty `HOME` with read-only toolchains, writes only in the project and
  scratch, network off, on or limited to the allow-list proxy; API keys can
  live in the login Keychain; terminals, the dev-server preview, worktree
  cleanup and SQLite inspection work without `/proc`; helpers die with the
  app through a kqueue watcher; llama.cpp is built with Metal and
  precompiled shaders. `.github/workflows/release-macos.yml` attaches the
  images to each published release. Details: `docs/MACOS_PORT_ESTIMATE.md`.
- **Flatpak bundles on every release.** `.github/workflows/release-flatpak.yml`
  builds `ShadowCode_VERSION_x86_64.flatpak` and `_aarch64.flatpak` (Vulkan
  runtime) from the release tag, installs and starts them, and attaches them
  with `ShadowCode_VERSION_flatpak.sha256`. The publisher leaves these
  later attachments alone when it re-checks a published release.
- **Paths on approval cards.** The high-entropy secret rule judges a path
  under a well-known root (`/Users`, `/Volumes`, `/home`, ...) one segment at a
  time, so a command's folder is no longer shown as `[redacted secret]`; a
  secret that is itself a segment is still hidden.
- **Free memory.** Local models that run in RAM (or Apple silicon's shared
  memory) note when they need more memory than is free right now
  (`MemAvailable` on Linux, free and reclaimable pages on macOS);
  `hardware.available_bytes` reports it.
- **Your own model servers.** **Settings › Accounts › Your own endpoints**
  connects Ollama, LM Studio, a llama.cpp or vLLM server, xAI, OpenAI or any
  OpenAI-compatible API. **Find models** lists what the server offers; the
  models you tick appear in the picker (servers on this computer under *On
  this computer*, others under *API keys*, off in offline mode) and run with
  ShadowCode's own agent. **Test** and **Remove** sit beside each one. A typed
  key is saved on this computer only when you add models, under a name chosen
  for the service (`api.deepseek.com` uses `DEEPSEEK_API_KEY`), so two services
  never overwrite each other's key; a remote device never makes the desktop
  send a saved key to an address it typed. New routes `POST
  /api/providers/models`, `POST /api/models/endpoints` and `POST
  /api/models/remove`; `GET /api/picker` lists these rows with `custom: true`.
- **Settings › Agent.** Steps per task, the token budget and autonomy profile,
  tool time limit and output size, history shortening and summaries, provider
  retries, fix attempts, the stuck check, subagent limits, checkpoints and the
  commands that count as checks can be changed without editing `config.yaml`.
  Each setting shows what it does, its range and default, and has a Reset;
  out-of-range values are caught before saving and a refused save shows the
  engine's reason. Only the settings you changed are saved, so a project's own
  agent settings are never copied into your profile.
- **Find in conversation.** `Ctrl+F` (or *Find in conversation* in the command
  palette) searches the open conversation's prompts, answers and notes, older
  saved messages included, and shows *3 of 12*. `Enter` / `Shift+Enter` and
  `F3` / `Shift+F3` step through matches, opening older messages as needed;
  matches on screen are highlighted (the row is outlined where the webview
  cannot highlight text). A file editor and the terminal keep their own
  `Ctrl+F`.
- **Search finds words in answers.** Task search in the sidebar and the Tasks
  tab also matches the agent's answers, and a result whose title doesn't show
  the words shows the message or answer that matched, with the words marked.
  `GET /api/sessions?q=` rows carry `match: {field, snippet, start, end}`.
- **A smarter command palette.** `Ctrl+K` matches letters in order, so *rev ch*
  finds **Review changes**; word starts rank first and matched letters are
  bold. Typing also lists matching **Conversations** and **Projects** to open,
  and with nothing typed **Recent** shows the last five commands you ran.
  Screen readers follow the highlighted entry; `Page Up`/`Page Down` and
  `Home`/`End` move through the list.
- **Text size.** `Ctrl+=` (or `Ctrl++`), `Ctrl+-` and `Ctrl+0` zoom the whole
  window from 80% to 175%, with the new size shown briefly; it is saved as
  `ui.zoom` and the window reopens at that size. The desktop zooms its webview;
  in a browser over remote access the terminal and editor still put the
  pointer on the right text. A phone or browser using remote access keeps its
  own size in its own storage, starting at 100%, and never changes the
  desktop's. **Settings › Appearance** gains a Text size
  control, and theme and text size now change as you pick them: leaving
  without saving puts back what you had. The palette offers *Theme: same as the
  system*, *light* and *dark* (the old toggle could never get back to System)
  and *Zoom in*, *Zoom out* and *Reset zoom*.
- **Message times.** Prompts and answers show when they were sent, quietly at
  their edge ("14:32", "Yesterday 14:32", or the date), with the full date and
  time on hover; a quick reply keeps its time hidden until hovered. Times come
  from the conversation's record.
- **All of a tool's output.** Long output in the activity timeline and in hook
  cards offers **Show all (N lines)** / **Show less** and **Copy**, which copies
  all of it; very long output shows its last 2,000 lines and says so.
- **Composer `/` menu.** `Enter` picks the highlighted command, as `Tab` and
  the `@` menu do, and the next `Enter` sends it. Commands whose name or
  description contains what you typed follow the name matches.
- **Notifications wait while you read them.** A notification stays while the
  pointer is on it or focus is inside it, then finishes its remaining time.
- **Screen readers hear milestones, not every update.** Only the status bar's
  state is announced, and the conversation is a named log that isn't read out
  while it streams. One announcement says when an answer finished, a task
  failed or stopped, or an action needs approval; approval cards are named for
  their action.
- The page title names the open conversation, with a dot while a task runs,
  so a browser tab on a paired device says what it shows.
- Deleting an automation asks in the app's own dialog. The drawer's tabs are a
  tab list (arrow keys, Home/End). *Latest activity* jumps instead of gliding
  when the system asks for reduced motion.
- **The theme follows the desktop by default.** `ui.theme` now defaults to
  `system` in the engine and `config.example.yaml`, as the window and
  onboarding already assumed; a profile that never chose a theme no longer
  opens light on a dark desktop. Saved choices are unchanged.
- `docs/NATIVE_ROUTING.md` no longer points at a *Custom model…* control that
  does not exist.
- **Subagent settings are checked when saved.** A `subagents` value that is
  misspelled, the wrong type or out of range (for example `max_parallel: 20`)
  is refused with the allowed range, instead of being clamped or ignored
  without a word. A `config.yaml` saved earlier still loads as before.
- **Settings › Agent shows what it saves.** It showed the open project's own
  `agent` values (from `.shadow/config/config.yaml`) as if they were the
  profile's, while saving to the profile. It now shows and compares against
  the profile's values and notes under a setting when the project uses
  another, for example "This project uses 200.". `GET`/`PUT /api/config`
  return `agent_profile` and `agent_project` for this.
- **Stop at a spending limit** always ends the task as *cancelled*; it could
  end as *failed* when the answer reached the task before the engine did.

## 2.1.0: ARM64, a signed APT repository and a safer installer

- **Signed APT repository.** Each release's authenticated `.deb` is indexed in
  an APT repository on GitHub Pages (`stable`/`main`, amd64 and arm64), signed
  with a dedicated OpenPGP key held in the protected release environment.
  Install it with a deb822 `.sources` file and a `Signed-By` keyring in
  `/etc/apt/keyrings`; updates and downgrade protection then come from APT.
  See the README's Debian section and `docs/DISTRIBUTING.md`.
- **ARM64 (aarch64) builds.** The AppImage (`_aarch64.AppImage`), Debian package (`_arm64.deb`, `Architecture: arm64`), Flatpak (`_aarch64.flatpak`), the source-built AppImage runtime and the bundled llama.cpp runtime are built natively on aarch64. x86_64 package names and contents are unchanged.
- Native CI runs on x86_64 and on GitHub's `ubuntu-24.04-arm` runners. The release workflow qualifies aarch64 packages with every required gate, signs them with their own envelope and publishes them in the same release as x86_64. Their signature files carry an `-aarch64` suffix (`RELEASE-AUTH-aarch64`, `RELEASE-AUTH-aarch64.sig`, `RELEASE-MANIFEST-aarch64.json`, `SHA256SUMS-aarch64`); the x86_64 names are unchanged. The APT repository indexes the arm64 `.deb` too.
- On ARM64, the in-app update notice names the aarch64 AppImage and its signature files, and treats a release as signed only when they are present.
- Release authentication accepts `aarch64-unknown-linux-gnu` envelopes with their own asset names. Trust policies may list several targets; releases for a target the policy does not name, or that switch target against accepted history, are refused. The publisher's trust policy now names both `x86_64-unknown-linux-gnu` and `aarch64-unknown-linux-gnu`.
- The AppImage installer installs only the AppImage for the machine's architecture and requires the signed target to match it.
- `build-flatpak.py` gains `--arch`, `--state-dir`, `--install-deps-from` and `--cpu-only-llama`.
- Pull requests that touch packaging, scripts, the desktop, the core or workflows build the Flatpak with the GNOME 50 SDK and run the packaging checks on both architectures.
- Flatpak: hostname allow-list mode for agent shell commands now works. The host bubblewrap gets its own private network namespace, and a small packaged relay forwards loopback port 3128 to ShadowCode's allow-list proxy over a Unix socket. If the relay or proxy socket cannot be set up, the command is still refused.
- **The window remembers its size again.** ShadowCode now saves the size of
  the window's content, without the title bar or the shadow the desktop
  adds, and reopens at that size. On Wayland desktops such as KDE Plasma
  the window opens at the size you left it and no longer grows from launch
  to launch. The remembered size is still fitted to the screen (at most 90%
  of it, never below 520x640), so it fits a smaller screen too. Sizes saved
  by earlier versions are ignored, so the first launch after updating opens
  at the default size.
- **The AppImage installer checks the first window and can roll back the
  database.** Before activation it snapshots the profile database with
  SQLite's `VACUUM INTO` and refuses while ShadowCode is running. With a
  display, it then starts the new version, which must report within 120
  seconds that its database opened (and migrated) and its main window loaded.
  Otherwise the new version is stopped and the previous AppImage, llama.cpp
  runtime, launchers, desktop entry and database snapshot are restored.
  `--recover` does the same after an installer crash during the check. The
  durable highest accepted release is not lowered by this rollback.
  `SHADOWCODE_FIRST_START_CHECK` (`auto`, `require`, `skip`) and
  `SHADOWCODE_FIRST_START_TIMEOUT` control the check; without a display it is
  skipped.
- The desktop app writes the installer's first-start report after the
  database opened and the main window finished loading, and a hidden
  `shadowcode install-snapshot FILE` command makes the installer's database
  snapshot. An older version still refuses a database a newer version changed,
  without changing it.
- **Model history per project in the picker.** Every finished task records
  the model that ran it, how long it took, its tokens, its cost when the
  provider, vendor CLI or this computer reported it (otherwise shown as
  *cost unavailable*, never estimated), and whether observed verification
  passed. Picker rows show the median time, median reported cost, pass count
  and number of tasks in this project, and **Compare history** shows all
  models side by side. Stored in a new `model_outcomes` table (database
  format 28, migrated with a backup like earlier formats).
- **Opt-in suggestion: the cheapest model that passed here before.** Turn on
  **Suggest the cheapest model that passed here** (`routing.suggest_from_history`)
  to see a suggestion you can accept or dismiss. ShadowCode never switches
  models on its own; offline only local models are suggested, and spending
  limits for paid API models are respected.
- New experimental endpoint `GET /api/models/outcomes`.

## 2.0.0: Flatpak, brand identity, and remote-access fixes

- Update repository, contributor, release and package links for the ShadowfetchStudio GitHub account rename. Preserve verification of existing signed releases with the same pinned repository and publisher IDs.
- Introduce the Shadowfetch and ShadowCode trademark policy, update the project introduction, and show publisher, website, repository, and contributor information in About.
- Preserve host terminal job control, resizing, Ctrl-C, and cleanup through a host PTY relay.
- Build the native desktop and CPU/Vulkan llama.cpp runtime inside GNOME SDK 50 and export a single-file Flatpak. Host Git, terminals, and installed coding CLIs are reached through an explicit host bridge.
- Prevent remote projects from overlapping private profile directories, including a parent folder or an inherited desktop conversation.
- Remove secret-file contents from aggregate diff hunks and correctly decode Git-quoted filenames.
- Update source-map-js to its patched version.
- Flatpak uses its own application profile. Agent shell commands require host bubblewrap; host-name allow-list mode is refused in this package.
- This is a local build; publication and Flathub submission are separate steps.

## 1.0.1: A window that fits

- **The window no longer grows each time it opens.** On Wayland desktops
  such as KDE Plasma, every launch opened the window about 52 px wider and
  99 px taller, until it no longer fit on the screen. The window draws its
  own title bar there, and the saved size included that title bar and the
  window's shadow, so restoring it added them again. ShadowCode no longer
  remembers the window's size on any desktop, so it opens at its default
  size, fitted to the screen. It still reopens maximized or full screen if
  you left it that way, and on X11 at the same place; on Wayland the desktop
  chooses where the window opens. A window that already grew opens at its
  normal size again.
- **The window fits small screens.** The window opened at 1380x920 even on a
  1366x768 screen, so the composer and status bar sat under the panel. It
  now opens at no more than 90% of the screen, title bar included (1229x691
  on a 1366x768 screen), and still at 1380x920 on larger screens. On X11 it
  fits the screen it reopens on, and a window last left low on the screen
  moves up until it fits. On Wayland, where the desktop picks the screen, it
  fits every screen. It opens maximized only when no screen can hold the
  smallest window (520x640). A window that was maximized when you closed it
  opens maximized again.

## 1.0.0: Easy to start, ready for real work

For people starting out:
- **Free models first.** Until a subscription is connected, the picker lists
  the free models on this computer first (*Free · your code stays on this
  computer*).
- **What went wrong, in plain words.** A task that fails for a common reason
  (key refused, out of credits or allowance, conversation too long, unknown
  model, rate limit, provider trouble, local model not running or failing,
  offline) explains it and offers the next step: **Try again**, **Continue on
  another model…**, **Choose a model** or **Open Local models**.
- **Words you'll see.** Help (`?`) explains worktree, checkpoint, rewind,
  context, tokens, hunk and more; some words in the app show their meaning
  when you point at them.
- **Approvals you can read.** Every approval card says in one sentence what
  the action does, how much it can affect (*Read-only* to *Needs admin*) and
  whether Rewind can undo it. A real shell parser reads pipelines, `&&`
  lists, `$(…)`, heredocs, `sudo` and `bash -c`; subscriptions' requests are
  explained the same way.

Safety and trust:
- **Always allow here** for exact test, build and lint commands, per project
  and revocable; never for anything that deletes, installs, uses the network,
  rewrites history or runs outside the project, and never for Codex, which
  asks only to leave its sandbox.
- **Secret checks** before every commit, push and pull request from
  ShadowCode (**Remove from commit**, **Add to .gitignore**, **Commit
  anyway**); binary key files, PEM/OpenSSH/PGP private keys and merge
  resolutions are covered, a check that can't read everything says so, and
  **Push anyway** sends only the commits that were checked. The agent's own
  commits never include a staged secret.
- **Project Git hooks** are asked about once per project, and again when a
  hook or a hook tool's settings (`package.json`, `.pre-commit-config.yaml`,
  `lefthook.yml` …) change; **new packages** are looked up on npm, PyPI and
  crates.io (does it exist, how new is it, is it one typo from a popular
  name); **lockfiles** are summarized.
- **Keys in the system keyring.** **Settings › Accounts › Where your keys
  are kept** moves API keys into the Secret Service keyring (GNOME Keyring,
  KWallet, KeePassXC) and back; the private file stays the default. Backups
  with API keys include the keyring's keys.
- Small Git-ignored files that are costly to lose (`.env`, local databases,
  keys) are saved before each step and restored by Rewind.
- **Heads-ups** when a task skipped or deleted tests, removed assertions,
  changed CI or switched off a check. **Only change these** keeps a task to
  the files you @-mentioned.

Real work:
- **One rulebook for every agent.** Your profile's rules, skills, commands
  and agents reach ShadowCode's agent and every subscription CLI through each
  CLI's own per-run option (**Settings › Rules & skills**, skill checker,
  starter skills, import from Git).
- **Second opinions.** Review staged changes or one task with another model
  before committing, with findings on the lines they concern and **Ask the
  agent to fix this**; **Ask another model** checks an answer. Reviewers
  never edit files.
- **Roles.** A model or subscription per step: plan, implement, review
  (**Settings › Roles**, **More › Roles**).
- **Spending limits** for paid models (ask at $1 a task and $10 a day by
  default; the GitHub Action's `max-cost` input sets its limit), a price
  estimate before sending, *Provider busy, retrying (2 of 5)*, **Resume at**
  a plan's reset time, **Try on…** another model, and **Run details** for
  every task.
- **Stuck detection** pauses a task that fails the same way three times or
  edits a file back and forth (**Keep going**, **Give a hint**, **Try
  another model**, **Stop**); automations and editor tasks are told to
  change course instead. `/compact [what to keep]` shortens the
  conversation whatever its size, and `/pin` keeps what matters through
  shortening; local models' malformed tool calls are repaired.
- **Large projects.** The code index is kept between runs, covers up to
  250,000 files, fills in progressively and can focus on one folder.
- **Review by risk.** Changed files are grouped (config and CI,
  dependencies, source, tests, generated, docs); **Explain this change**
  describes one file's change in plain words, on request.
- **Worktree tasks** can start from another branch and get setup commands,
  copied files (such as `.env`), teardown commands and their own `PORT`.
- A test caps what ShadowCode adds to each first request (system prompt and
  tool definitions) at today's size plus 10%.

Reliability:
- **Your data.** Settings › Your data (and `shadowcode backup`, `restore`,
  `doctor --repair`, `reset`) backs up, restores, repairs and starts over;
  upgrades from every release since 0.28 are tested against saved profiles,
  and a newer profile is never opened by an older version.
- A stable, checked API contract (`docs/API_CONTRACT.md`) for 1.x.
- A local model that runs out of GPU memory offers a smaller context or
  another model; a task that fails before any output ends cleanly with its
  reason; subscriptions' usage is kept when a turn fails; Rewind of a
  subscription turn keeps the files you saved during it; a window render
  error shows a reload screen.
- A rotating, redacted app log is included in health reports.
- The real-window test runs in a private Wayland session.

## 0.34.2: Ready for everyone

For people starting out:
- **Start with no account.** If no model is ready after you open a project,
  the first run offers a free model to run on this computer (recommended for
  your memory and graphics card, with its size and download time), an
  OpenRouter key, or a subscription.
- **Free models built in.** Settings › Local models lists five Apache-2.0
  models, from Granite 4.2 3B (2.1 GB) to Qwen3.6 35B-A3B (19 GB), each
  pinned to an exact Hugging Face file and checked with SHA-256. Downloads
  start only on click, can be paused and resumed (even after a restart),
  check disk space first and stop in offline mode. gpt-oss now runs from its
  upstream file.
- **Updates you can see.** At most once a day ShadowCode asks GitHub for the
  newest release (no identifiers sent) and shows a quiet notice with the right
  way to update. New **Settings › About** shows version, commit, install
  type, license and NOTICE. Distributions can switch the check off in
  `/etc/shadowcode/policy.yaml` or at build time.

Everyday use:
- **A calmer composer.** Reasoning effort, Compare and Worktree move under
  **More** (Escape or an outside click closes it); `Ctrl+Shift+Enter` still
  starts a worktree task. Unavailable options say why.
- **Polish everywhere.** Errors read as plain sentences with **Try again**;
  Escape closes every dialog and shortcuts no longer act behind one; the
  status bar says "Not connected" when the engine is down; the drawer's
  **Tasks** panel has keyboard-reachable Rename, Fork, Export and a confirmed
  Delete; a sidebar hidden by a narrow window comes back; `/new` keeps typed
  text until the new task opens. Every screen passes axe in light and dark.
- Visible task summaries refresh their check results together in one batched
  request after edits.

Vendors, verified live on current releases (Codex 0.158.0, Claude Code
2.1.284, Cursor Agent 2026.09.26, Grok 1.0.41, Antigravity agent server
1.2.1):
- Claude Code lists its real models, honours effort through `--effort` and
  shows its 5-hour and weekly usage in Allowance.
- Codex applies effort on follow-ups and no longer warns on every resume;
  Grok switches models on resumed conversations and takes an effort setting;
  a Cursor "Upgrade your plan" reply ends as a plan limit; replies no longer
  run together after a tool call.
- OpenRouter shows your account balance and explains refused requests with
  the provider's own message.

Reliability (each fix has a regression test):
- Rewind and Undo never delete files that existed before a task, and rewind
  restores permission changes.
- Automations, write subagents and cleanup keep any worktree that still holds
  work; subagent usage counts toward the parent task and subagent
  conversations are deleted with their parent.
- Long answers from slow local models are no longer cut off after ten
  minutes, and a CPU-only machine may take up to 15 minutes to start
  answering a long prompt; a taken port no longer moves a model to the CPU;
  local tasks in different projects no longer block each other.
- Compare lanes never continue on another model after a plan limit; hung
  language servers, runtime wrapper scripts, stalled downloads, background
  save errors, remote address changes and cancelled sign-ins can no longer
  hang or leave processes behind. `shadowcode acp` follows progress through
  push events; the voice model is freed after five idle minutes.

Security and privacy:
- Secret files can no longer be read through odd spellings or symlinks; keys
  are redacted from stored terminal, slash-command and hook output; @-mentions
  skip secret files.
- "Allow for this task" no longer covers wrappers, interpreters or
  `git -c`; ShadowCode never runs a repository's own Git filters and stays out
  of nested repositories.
- Remote access answers only its own host names (no DNS rebinding) and every
  API family has an explicit remote-access decision; the Landlock fallback
  restricts Unix sockets and signals; the network allow-list judges
  IPv4-mapped IPv6 correctly; a local conversation never starts a cloud
  subagent. `cargo audit` and `npm audit` report no known vulnerabilities.

Packaging:
- The Debian package passes lintian with no errors or warnings: copyright and
  NOTICE, changelog, man page, bash/zsh/fish completions (also
  `shadowcode completions`), icons at every size, correct dependencies, and
  purging it leaves your data in place. `docs/DISTRIBUTING.md` explains how
  to verify, ship and configure ShadowCode.
- Richer AppStream metadata, validated strictly on every package build.
- The AppImage build uses the pinned, source-built runtime instead of
  upstream's newest.

## 0.34.1: Failed release attempt (unpublished)

[Release run 36507326107](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36507326107)
at `206fd03` passed `native-source` but stopped in the required
`native-window` gate. On a clean CI host no model is ready, so the welcome
offers a free model, an OpenRouter key or a subscription instead of
"Choose a model"; the window test only knew the second case. The test now
checks both. Nothing was signed or published; the `v0.34.1` tag stays
unchanged, and 0.34.2 ships the same changes.

## 0.34.0: Failed release attempt (unpublished)

[Release run 36499751141](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36499751141)
at `3409d59` stopped in the required `native-source` gate: every Rust test
passed, but two new opt-in network tests (the Hugging Face catalog check and
a multi-GB download) were not on the gate's list of allowed optional tests,
and the gate refuses any unlisted skip. Nothing was signed or published. The
`v0.34.0` tag stays unchanged.

## 0.33.1: Reliability and daily workflow

- Runtime builds and notices refreshes preserve tracked source pins and reference metadata; actual build provenance stays in generated runtime output. Regression coverage reproduces the source-integrity failure that stopped the unpublished 0.33.0 attempt.
- Code highlighting, line numbers, undo/redo and recoverable editor drafts, with revision-checked saves and newline preservation.
- Bounded attached-context inventory with exclusions, truncation notices and approximate token counts.
- **Run a check…** from completed tasks: explicit commands, existing approvals, fresh output and verification receipts, no model selection or extra model turn, and preserved composer drafts.
- Independent provider sign-in recovery after navigation; cancellation remains **Stopping…** until acknowledged. Cached account state survives uncertain progress reads, and refresh waits for ongoing sign-ins.
- Safer Compare snapshots and recovery, unsaved-draft guards, and coordination of short workspace writes across cooperating ShadowCode processes.
- Shared native event listeners prevent per-task listener growth. A real source-built X11 endurance run passed 100 tasks after bounded warm-up; this is not GPU or physical Wayland endurance evidence.
- AppImage launch preserves an explicitly selected display backend; package normalization accepts only the exact expected linuxdeploy version field.
- Authenticated installer recovery and staged release verification are strengthened. [Version 0.33.1](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v0.33.1) was published on September 28, 2026 from `e15c448`, after all 15 required build gates and protected signing passed. The workflow publication job failed on a transient draft-listing response; publication resumed locally with the same frozen publisher and signed artifact, with all seven remote assets compared before publication. See the release notes for the exact evidence and remaining limits.

See [release notes](docs/RELEASE_NOTES.md) for scope and remaining qualification.

## 0.33.0: Failed release attempt (unpublished)

[Release run 36414378697](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/36414378697) at `9e385cb` failed the managed-runtime source-integrity gate after the runtime built and its six tests passed. The builder rewrote tracked runtime pin/COMMIT timestamps. Signing and publication were skipped. The existing `v0.33.0` tag remains unchanged; the separately qualified successor is 0.33.1. Earlier local 0.33.0 package and latency results remain evidence for those exact bytes only.

## 0.32.0: The big upgrade

Everyday use:
- **Composer.** `@` searches project files and folders (local and OpenRouter
  models read their contents; subscription CLIs get `@path`) and lists
  subagents. ↑ recalls earlier prompts, a Code / Plan / Ask switch sets the
  mode, and an effort control appears for models that support one (OpenRouter
  `reasoning.effort`, Codex `model_reasoning_effort`, Claude Code thinking
  budget, local thinking switch).
- **Message actions.** Edit & resend (a fork, optionally rewinding later file
  changes), Retry and Copy on your messages; Copy and Fork on answers.
- **Approvals show the change.** File changes show a diff (or the new file),
  commands show the full command and folder. "Allow for this task" grants the
  same kind of action until the task ends (never for chained, `sudo`,
  deleting or history-rewriting commands); "Deny with note" sends a reason.
- **Per-task Review.** A full-width view of just the files a task changed,
  unified or split, with Keep / Undo per hunk and per file and Undo all.
- **Safer rewind.** Rewind asks first, marks the conversation and can be
  undone. It now also covers files changed by shell commands and by
  subscription CLIs (Codex, Claude Code, Cursor, Grok, Antigravity), through
  hidden checkpoint commits that never touch your index.
- **Parallel tasks.** **Worktree** next to Send (Ctrl+Shift+Enter) runs a
  task in its own copy of the project; Apply (checked first, conflicts
  listed), Keep as branch or Discard when it's done.
- **Notifications** for approvals (with a warning before one expires),
  failures, plan limits and finished tasks; clicking one opens the
  conversation. Sidebar badges for running, needs approval, failed and
  unread; a right-click menu; Alt+↑/↓ and Ctrl+Tab.
- **Context and cost chip** for every model, e.g. `42% · 38k / 128k · $0.12`,
  with a breakdown on click.
- **Real terminal.** Your own login shell on a pseudo-terminal (xterm.js),
  with tabs, kept while you switch tabs or the agent works; never shown to a
  model.
- **Git tab.** Create or switch branches, an editable suggested commit
  message, push with your own sign-in, and pull requests through `gh` or
  `glab` with live CI checks (or the web compare page).
- **Tools tab** in the drawer for Goals, Background processes, Worktrees,
  Automations and Issues; Settings › Advanced keeps configuration only.
- **Preview.** The drawer's Preview tab finds the project's dev servers and
  shows them through a private loopback proxy (phone, tablet and desktop
  widths; hot reload kept). **Pick element** sends an element's selector,
  text, role, size, key styles and HTML to your next message; page console
  errors can be attached too. Unavailable over remote access.
- **Voice input.** Hold the mic button (or Ctrl+Shift+Space) to dictate into
  the composer with whisper.cpp on this computer; models (74–141 MB) download
  only on request. OpenRouter transcription is optional and off by default.

A smarter agent (ShadowCode's own loop for local, OpenRouter and API models):
- **Subagents.** `spawn_agent` runs read-only `explore`, `plan` and `review`
  helpers, or `general`, which edits an isolated worktree and returns a diff
  the agent applies with your approval; up to four at once. `@name` runs
  one. Agent definitions from `.shadow/agents`, `.claude/agents`,
  `.opencode/agent`.
- **Reads other tools' files:** `CLAUDE.md`, nested `AGENTS.md`/`CLAUDE.md`,
  Cursor rules, Claude Code commands and skills; the agent loads skills on
  its own. MCP tools are offered directly as `mcp__server__tool`, and enabled
  servers are passed to Codex, Claude Code, Cursor, Grok and Antigravity.
- **Code intelligence.** Persistent language servers (rust-analyzer,
  TypeScript, Pyright, gopls, clangd) report the errors an edit introduced;
  go-to-definition and references; tree-sitter index for Python, Go, C, C++,
  Java and JavaScript; a ranked repo map; `search_code` with keyword (BM25)
  and optional embedding search through the bundled llama.cpp.
- **Long conversations** are summarized by the model instead of cut; prompt
  caching for Claude and Gemini on OpenRouter; per-task tokens and cost;
  retries on rate limits, overloads and dropped streams (never repeating a
  tool); full tool descriptions for large-context models.

Safety:
- **Real shell sandbox.** Commands see an empty home folder with read-only
  toolchains; SSH keys, cloud credentials, `~/.config` and ShadowCode's keys
  are never visible; only the project is writable. "Require sandbox" refuses
  commands without bubblewrap; otherwise Landlock applies with a warning.
  Shell network can be off, on, or limited to an allow-list enforced by a
  private network namespace and filtering proxy.

Beyond the window:
- **Remote access.** Settings › Remote access (or `shadowcode serve
  --remote`) serves the interface to a phone or another computer: off by
  default, loopback unless you choose an address, QR pairing with a key per
  device, secrets hidden. Terminals work remotely only if you allow them;
  the host computer's microphone never does. Optional ntfy phone
  notifications.
- **Editors.** `shadowcode acp` runs ShadowCode as an Agent Client Protocol
  agent for Zed, JetBrains and other ACP editors, with its models, modes and
  approvals.
- **Automations.** Scheduled prompts (hourly, daily, weekdays, weekly or
  cron) in fresh worktrees, with catch-up, history and cost. "Start from an
  issue" turns a GitHub or GitLab issue into a task and a closing pull
  request. A GitHub Action runs a checksum-verified release headless from an
  issue comment or label (`shadowcode run --approval approve` for disposable
  runners).

Under the hood:
- The application router is split into per-domain modules with typed
  requests; database work no longer blocks async workers; Compare state is
  updated transactionally.
- The window is split into hooks and components, reads one push feed instead
  of polling, keeps drawer state per project, and the light theme is really
  tested.

## 0.31.1: Apache License 2.0

- **License changed from MIT to Apache-2.0.** A new `NOTICE` file credits
  Shadowfetch as ShadowCode's original creator; copies and derivative works
  must carry it (section 4(d)). The AppImage and deb ship it as
  `ShadowCode-NOTICE` next to `ShadowCode-LICENSE`, and the package check
  requires it. Releases up to 0.31.0 remain available under MIT.

## 0.31.0: Allowance, keep going on a local model, Compare

- **Allowance.** A status-bar button and panel (`GET /api/allowance`) list
  each subscription's reported usage windows and reset times, OpenRouter
  credits left on the key, and local models ready to run. Only reported
  figures; states are ok, low (10% or less), limit reached, usage not
  reported, not signed in, not installed, offline and no key.
- **Keep going on a local model.** When a subscription reports its plan limit,
  the same conversation continues on a local model (`limits.on_limit`:
  `local`, the default, or `ask`; `limits.fallback_model` picks the model,
  otherwise the last local model used in the project, then the first ready
  one with tools). The conversation says "Codex reached its plan limit.
  Continuing on qwen3:14b on this computer." or why it could not. ShadowCode never retries on the same plan or buys more usage.
- **Compare.** `POST /api/compare` runs one task on 2 or 3 models, each in a
  managed worktree from a snapshot of HEAD plus uncommitted work (taken with a
  temporary index; the checkout and index are untouched). Keep applies one
  lane's diff to the working tree only after `git apply --check`; conflicting
  files are listed and nothing changes. Lanes are removed after keep or
  discard, and a per-project scoreboard counts wins. UI: **Compare** button
  next to Send, a Comparisons view with lanes side by side, lane
  conversations, and keep/discard/stop.
- Lane conversations are hidden from the sidebar and never become a project
  or the folder reopened at startup.
- Live harness: `--allowance` and `--compare <id>`.

## 0.30.2: Web for OpenRouter, key hygiene, docs

- **Web toggle for OpenRouter rows.** The 0.29.0 notes said OpenRouter tasks
  could use web tools, but the composer only showed **Web** for local rows.
  It now appears for OpenRouter rows too, and those rows no longer show the
  vendor-CLI note ("runs its own tools…"), since they run on ShadowCode's own
  loop.
- **`OPENROUTER_API_KEY` is removed from vendor CLIs.** A key set in
  ShadowCode's environment was inherited by subscription CLIs; it is now on
  the same removal list as the other provider keys.
- **Secret scan.** `scripts/check-secrets.mjs` fails on real-looking API keys,
  private keys or a tracked `.env`/`secrets.env` (and, with `--value-file`, on
  an exact value without printing it). It runs in the Checks workflow.
- **Docs** brought up to date for OpenRouter, Antigravity's agent server, the
  live test harness, data locations, API contract and test counts.

## 0.30.1: Antigravity verified live, cleaner answers

- **Antigravity prompts wait for the model switch.** Checked against the real
  server after sign-in: a prompt sent while `session/set_config_option` was
  still pending ended at once with no output. Prompts now wait for the switch
  (Cursor's `session/set_model` too). A live task ran `date +%Y` through a
  ShadowCode approval and answered; a follow-up resumed the same session.
- **Answers from subscriptions appear once.** Vendor turns now send
  `model.stream_end`, and the final result no longer repeats a reply with the
  same text, including in older conversations.
- **"Using Cursor · Auto · Cloud"** instead of "Using auto · Cloud": the model
  note names the product, as the picker does.
- **Quiet summary for answers.** A finished task that changed no files and ran
  no checks shows one line ("Finished · 7s · No files were changed.") without
  a *Review changes* button, which now appears only when there are changes.

## 0.30.0: Antigravity that asks first

- **Antigravity runs through Google's official ACP agent server** (the
  `antigravity-acp` entry in the ACP registry) instead of `agy`'s print mode.
  It now sends permission requests, so ShadowCode's approvals apply to its
  commands and edits, it accepts images, and it resumes sessions with
  `session/load`. Models come from the session's `model` config option and are
  switched with `session/set_config_option`.
- **Install from Accounts.** The server is downloaded only when you choose
  **Install** (334 MB from dl.google.com, size and SHA-256 pinned), unpacked
  into `~/.local/share/shadowcode/antigravity-acp/1.2.1`, and can be removed
  again. A built-in unzip handles the archive.
- **Private sign-in.** The server keeps its Google sign-in in a profile owned
  by ShadowCode. **Connect** opens the browser and relays the link;
  **Disconnect** deletes the profile. Status checks and tasks can't open a
  browser: a printed sign-in link marks the row *Sign in*, and a task stops
  with that message at once.
- **Clean launches.** Each launch gets its own temp directory, removed
  afterwards, and runs without Google API-key or cloud-project variables. On
  hosts without an IPv6 loopback, the server's own
  `--enforce_kernel_ipv6_support=false` switch is passed.
- Questions the server asks through the permission channel are skipped with a
  note for now.

## 0.29.0: OpenRouter, working web search

- **OpenRouter API keys.** People without a subscription can paste an
  [OpenRouter](https://openrouter.ai) key in **Settings › Accounts ›
  OpenRouter** and pick any of its text models from a new **API keys** group
  in the picker, labelled as billed per token. The key is checked with
  OpenRouter before it is saved to the profile's private `secrets.env`, and is
  never shown again. Rows show price per million tokens, *Vision* and *Chat
  only* from OpenRouter's model list. Tasks run on ShadowCode's own agent loop,
  so permissions, approvals, checkpoints, the Web toggle, image attachments and
  review all apply. Offline mode turns the rows off. The group sits below *On
  this computer*, so a search that matches both picks the free local model.
- **Web search works again.** DuckDuckGo refuses ShadowCode's honestly
  labelled requests with a bot check. `web_search` now falls back to
  Marginalia Search's public API instead of returning nothing, and reports
  both reasons if that fails too.
- **VPN DNS no longer blocks sites.** Some VPN resolvers (NordVPN) answer
  names such as `www.google.com` with an address in 192.0.0.0/24, which
  `web_fetch` refused as reserved. Only that block's special-purpose hosts are
  refused now.
- **Antigravity no longer reports an empty success.** `agy`'s headless mode
  denies any tool it would ask about, because it can't ask ShadowCode. When
  that leaves it with no answer, the task now fails and explains why.

## 0.28.1: Polish

- **Settings › Accounts is shorter.** Each card is headed by the product name
  (for example *Codex*), shows the version once, and puts the signed-in email
  and plan on one line. Ready accounts no longer repeat the status text or the
  usage reason. With
  reported rate-limit windows, the usage list is built from the structured
  snapshot, so reset times stay current and nothing appears twice. Credits
  appear only when the vendor says the account has some. Sign-in hints read
  "Choose Connect to sign in on <vendor>'s page", with the official command as
  the alternative.
- **Reset times round correctly.** A window resetting in 2 h 59 min 50 s reads
  "resets in 3h", not "2h 60m".
- **Stopped tasks are quiet.** A task you stop that changed nothing shows one
  line ("Stopped · 2s · No files were changed.") instead of a red card. A
  partial reply is kept without an "Interrupted response" label, and no
  "Needs attention: Model request cancelled" note is added.
- **A newly added local model always appears in the picker.** Overlapping
  picker refreshes could let an older, slower answer replace a newer one; only
  the newest answer is applied now.
- **Local model names come from the model.** File-based GGUF rows use the
  file's `general.name`, plus the quantization from the file name when there is
  one (for example *Qwen3 14B · Q4_K_M*). Files without a name keep the file
  name; Ollama imports keep their tag.
- **Layout fixes.** Notifications appear at the top centre, clear of the
  composer and the drawer's close button. The Settings navigation no longer
  wraps "Permissions & network". The drawer close button is a 32 px icon
  button.
- **Onboarding no longer probes providers.** `GET /api/onboarding` returns the
  folder and permission defaults only; it no longer starts local-server or
  vendor checks the window never shows.

## 0.28.0: One picker, real backends

- **One composer picker, filled from `GET /api/picker`.** It has
  **Subscriptions** (Codex, Claude Code, Cursor, Antigravity, Grok) and
  **On this computer** (GGUF) groups. Routing uses stable IDs (`cli:<vendor>[:<model>]`,
  `local:gguf:<hash>`). Rows show Local or Cloud, availability, Vision and
  Chat only badges, and usage. The selection is stored per conversation.
- **Vendor runtimes use official interfaces.** Codex runs through
  `codex app-server`. Claude Code runs through `claude -p` stream-json with
  host permission prompts. Cursor runs through `cursor-agent acp`. Antigravity
  runs through `agy --print=` stream-json (rewritten to the documented event
  protocol). Grok runs through `grok agent stdio`. Sign-in, models and image
  support come from each vendor's documented status commands or protocol
  handshakes, never from credential files. The non-existent `codex models`
  path and the fake "Codex · Auto" row are gone.
- **Accounts page.** Connect runs the official login command and relays its
  URL or device code. Disconnect runs the official logout after a
  confirmation, then clears cached status, stored usage and vendor sessions.
  Antigravity sign-in and sign-out stay inside `agy`.
- **Usage shows only reported figures.** Codex shows rate-limit windows per quota
  pool, with plan, reset times and credits when reported, including updates
  pushed during a turn. Claude Code, Cursor, Antigravity and Grok show
  *Usage unavailable* with the reason. Usage snapshots are stored in SQLite
  (schema 25, backed up before migration). API-key logins are labelled
  *API key login · billed per token*.
- **Plan limits stop the job.** When a vendor reports its plan limit, the job
  stops with the new status `limit_reached`. ShadowCode doesn't retry.
- **Provider API keys are removed from vendor CLIs.** `OPENAI_API_KEY`,
  `ANTHROPIC_API_KEY` and similar variables are removed from every vendor task,
  login and logout.
- **Native sessions resume per conversation** (`thread/resume`, `--resume`,
  `session/load`, `--conversation`).
- **Switching providers needs consent.** Switching provider mid-conversation
  sends a bounded handoff (at most 12,000 characters). Before local content or
  first images go to a cloud route, a consent dialog asks first.
- **The local engine reads GGUF metadata.** It gets the architecture, context,
  chat template and projector from the file. Compatibility comes from the
  runtime's `architectures.txt`. The memory plan sizes the context to VRAM or
  RAM and accounts for per-layer KV heads and sliding windows.
- **Bundled llama.cpp runtime.** A pinned llama.cpp (Vulkan module plus every
  x86-64 CPU variant) ships in both the AppImage and the deb, with its license
  notices. One model is loaded at a time. The server gets a per-launch key and
  has no web UI. If the GPU start fails, it retries once on the CPU. A task's
  lease prevents swapping the model mid-task. Load and Unload are in
  Settings › Local models.
- **Ollama import by reference.** Models from an existing Ollama store are
  imported without copying and without the daemon.
- **Local vision.** Vision on local models comes from the paired projector, and
  vision models get a `view_image` tool.
- **Web tools for local models.** `web_fetch` and `web_search` (DuckDuckGo
  HTML, sent as POST) block private networks. They pin DNS, re-check
  redirects, and limit time and size. Sources appear in the activity timeline.
- **Network modes** online, web off and offline. Offline starts no vendor
  process and refuses cloud jobs.
- **Permission modes.** The user-facing modes are *Ask before actions* and
  *Allow project edits*, and older configs are migrated. New installs start in
  Ask mode. Each vendor's enforcement is explained in Settings. Read-only tasks
  deny vendor approval requests automatically.
- **Safety.** Stored tool and approval events are redacted. The trust gate
  covers every entry point, goals included. Control sockets left by dead
  engines are removed at startup.
- **Interface.** A quiet welcome with three suggestions. The activity timeline
  and the task summary are built from recorded events. Settings are split into
  Accounts, Local models, Permissions & network, Appearance and Advanced.
  Skills, goals, background processes, health, MCP, plugins, hooks, worktrees
  and Guardian moved under Advanced. Dead controls were removed (mode tabs,
  vendor chip, old model chooser, thinking card, custom model dialog).
- **Installer.** `scripts/install-appimage.sh` takes the llama.cpp runtime from
  the AppImage, checks it, and swaps it into `~/.local/lib/shadowcode`
  atomically, with rollback. `SHA256SUMS` is required unless `--unverified` is
  given.
- **CI.** CI builds the managed llama.cpp before packaging and verifies the
  runtime in both packages. The release checks `ui/package.json` and the
  desktop entry against the tag.
- **Removed.** The legacy 0.19 Python harness is gone, along with its pytest
  suite, packaging and `serve-test-ui.py`. The Playwright suite now runs against
  `vite preview` with a fake engine. Historical release ledgers moved to
  `docs/archive/`.

## 0.27.0 — Managed local inference

- Local GGUF rows load through a ShadowCode-managed llama.cpp runtime
  (`~/.local/lib/shadowcode/llama-server`). The engine prefers that binary over
  PATH. It does not start Ollama or LM Studio. Removing a catalog entry still
  never deletes weights. One GGUF is loaded at a time.
- Codex, Claude Code, and Cursor now receive real image bytes on their official
  interfaces (Codex `localImage`, Claude image source blocks, ACP `image`).
  Antigravity still rejects attachments because its stream-json input does not
  document image blocks. Local GGUF vision is enabled only when an mmproj
  companion file is present.
- CPU llama.cpp is compiled from a pinned upstream commit and installed with
  the AppImage. Models are never auto-downloaded.

## 0.26.0 — Desktop coding agent

- One searchable composer picker with **Subscriptions** and **On this computer**.
  Rows are Codex, Claude Code, Cursor, Antigravity, and local GGUF/Ollama
  compatibility targets. Routing uses stable IDs, never display names.
- New Cursor ACP adapter (`cursor-agent acp`) and Antigravity `agy` stream-json
  adapter. Grok remains available but is not featured in the primary menu.
- Usage labels are truthful: unknown is "Usage unavailable", never a made-up
  percent. Local rows say they run on this computer with no subscription quota.
- Local GGUF catalog: add a file or folder you already have. Removing an entry
  does not delete weights. llama.cpp is optional and not auto-downloaded.
- Images attach only when the selected route actually supports vision. Vendor
  CLIs reject images until the adapter forwards real image bytes.
- Quieter home: four suggestion chips, compact tools control, activity timeline.
  Provider chip stack and permanent Build/Plan/Review/Test tabs are off the
  default composer. Settings leads with Accounts and Local models.

## 0.25.0 — "Supreme"

- **Welcome Banner**: redesigned empty-state with 8 smart starter cards (Build a
  feature, Fix a bug, Explain this codebase, Write tests, Review my changes,
  Plan a refactor, Security audit, Optimize performance). Each card populates
  the composer and sets the correct mode in one click.
- **Mode Tabs**: replaced the cryptic "Build/Plan/Review/Test" dropdown with
  accessible `role="tablist"` icon-tabs that show a hover description of exactly
  what each mode does.
- **Header declutter**: consolidated the "20-Min Flow" and "Open Weights" text
  pills into clean icon-only buttons — less noise, same functionality.
- **Context bar**: replaced the "Context X% · Ntokens" text in the status bar
  with a compact 48 px visual fill-bar that shows remaining context at a glance
  (turns danger-red above 80%). Full detail is available on hover.
- **Status bar cleanup**: removed the model name from the status bar (visible in
  the composer model picker) and moved the git branch inline for less clutter.
- **CSS micro-polish**: composer ring glow on focus; send-button subtle
  scale-up/down on hover/active; suggestion cards lift on hover; smooth
  `fade-up` animation on the welcome banner; improved font rendering.
- **Dark mode parity**: all new components (WelcomeBanner, ModeTabs, starter
  cards, ctx-bar) have matching dark-mode tokens and no flash-of-wrong-colour.
- **Mobile**: starter-grid collapses to 2-column below 540 px; mode tab labels
  are hidden on very small screens (icons remain).

## 0.24.0


- Vendor CLI agent backends: spawn the official Claude, Codex, or Grok CLI in a
  trusted workspace. ShadowCode never reads, stores, or proxies vendor OAuth
  tokens. Login remains `claude auth login`, `codex login`, and `grok login`.
- Codex uses `codex app-server` JSON-RPC, with `codex exec --json` only when
  app-server is unavailable. Grok uses ACP (`grok agent stdio`). Claude uses
  headless stream-json. Vendor tools and sandbox stay with the vendor; Pause
  and Steer interrupt and follow up. Rewind does not apply.
- Doctor reports not installed / not logged in / ready without printing
  credentials. The model picker groups local vs vendor agents; knobs live in
  Settings → Advanced, including a Claude adapter disable flag.
- Anthropic policy note: third-party clients may not use Pro/Max OAuth tokens
  directly (enforced 2026); driving the official `claude` binary with the
  user's login is currently tolerated but not guaranteed.

## 0.23.0

- Verification gate: the last test/build/lint command decides. A deliberately
  observed failing test before a fix no longer prevents the final passing run
  from counting as verified; `verification.summary` reports `red_green` when
  that sequence was observed. A failure after the last passing check still
  blocks it, and model prose never upgrades the claim level.
- Bug-fix policy matches whole words; prompts about a "prefix", a "fixture" or
  "debug logging" no longer receive the failing-test-first instruction.
- Pausing a queued task is rejected before the steer control is flagged. A
  rejected pause previously parked the task forever once it started running.
- Parallel plan cleanup recovers when a worker checkout was deleted by hand:
  the stale Git record is pruned, the worker is listed as missing, and every
  branch is retained. Integration checks name the missing checkout.
- `.env.example`, `.env.sample`, `.env.template`, `.env.dist` and
  `.env.defaults` are readable; their contents still pass through redaction.
- Symbol index touch removes deleted files by their normalized path.
- Steering strip: one Steer action pauses at the next boundary and records the
  instruction; the toast states the task stays paused until Resume. Removed an
  unused prop.
- A failed scratch-directory cleanup after a sandboxed shell command is
  reported in the tool result instead of discarding the command's output.
- The AppImage installer records `X-ShadowCode-GitSha` in the desktop entry
  (from `SHADOWCODE_GIT_SHA` or the checkout it runs from) and no longer
  duplicates the line on reinstall.
- User guide documents the verification gate and secret redaction; parallel
  workspace docs describe missing-checkout recovery. Version bumped across
  crates, desktop, UI, Python package, desktop entry and docs.

## 0.22.3

- Preserve the caller directory and relative project/profile paths in AppImage
  launches. Replace the generic launcher that selected the extraction directory
  and injected nonexistent Python and GStreamer paths. External Python tools
  remain usable without bundling Python.
- Verify both extraction modes, relative paths with spaces and external Python
  execution in packaged runtime checks. Install both `shadow` and `shadowcode`
  aliases from the same verified release.

## 0.22.2

- Retain the selected Cargo home when sanitizing packaging PATH, so clean
  Rustup-based runners can invoke the compiler and package manager. Add compiler
  discovery and unsafe-node-link regression checks. Includes the native 0.22
  workflow and reliability upgrade below.

## 0.22.1 — unpublished candidate

- Fix clean-build CI ordering: build the real desktop executable before running
  process-death and reconnection tests. Repeat qualification through the release
  workflow before publishing. Includes the 0.22 upgrade described below.

## 0.22.0 — unpublished candidate

- Native desktop controls for context windows, Ollama residency, response forks,
  parallel workspace preparation and combined integration checks.
- Durable, workspace-scoped parallel plans; cleanup refuses dirty or active
  checkouts and retains worker branches. Git filters and custom merge drivers
  cannot execute through these operations.
- Event forks retain completed tool context, exclude later turns and reject
  events belonging to other sessions. Original deletion preserves fork context.
- Rewind waits for a confirmed pause boundary and reserves idle workspaces;
  in-flight commands and other tasks cannot race checkpoint restoration.
  Task pause/resume controls are distinct from goal scheduling controls.
- Attached windows close promptly during owner reconnection and retain live
  event notifications across engine replacements and subsequent disconnects.
- Private AST cache with path confinement, content hashes, Unicode-safe
  signatures, deletion refresh, exact-name priority and syntactic call sites.
- Managed temporary scratch cleanup, corrected project mount order, operational
  bubblewrap probing and no automatic shell replay after an execution failure.
- Guardian state and proposal approvals scoped to profile/workspace. Diagnostics
  and draft proposals now accurately describe their limited behavior.
- Validated Ollama residency, numeric unload/indefinite wire values and saved
  routing preferences. Removed unused prompt hash computation.
- Fixed Ctrl+N after session activation and shortcut modifier overlap; improved
  model badge contrast in light, dark and dimmed dialog layouts.
- Split Markdown rendering into a separate UI bundle. Updated Happy DOM to a
  patched release and declared the supported Node minimum.
- Updated native build, packaging version, regression coverage and feature docs.

## 0.21.0

Crate, Tauri, CLI, AppImage, and Debian versions are **0.21.0**. Rebuild
packages from this tag; existing 0.20.0 AppImage/Debian filenames are stale.

- Long sessions keep an inspectable layered budget and a structured keep-list
  (intent, constraints, decisions, failures, plan). Compaction is still
  deterministic history truncation, not a model-written summary. Compact must
  not replace a request that already fits the hard 256-token reserve with a
  keep-list note that no longer fits; the 4096-token tester route was not
  raised.
- An attached desktop can reattach to a replaced engine process without
  starting jobs or replaying tools. GET/event catch-up is retried; mutating
  POST is not.
- Crash recovery classifies replay: reads may be repeated, shell and Git
  history need confirmation, file mutations and `git_reset`/`git_clean` are
  never auto-replayed. `recover_jobs` marks interrupted work and does not
  execute tools.
- Tool results that hit a byte or range budget set `truncated` and a
  model-visible note (`next_offset` on `read_file` when applicable).
- Autonomy caps are named profiles that never raise the configured limits.
  Repeated identical tool calls warn, ask for a replan, then pause. Changing
  arguments continue.
- `verification.summary` distinguishes model claim, observed tool evidence,
  and verified commands. Prose such as “tests passed” is not `verified`.
- Provider streams treat malformed JSON as an error, synthesize missing tool
  ids without inventing text, and do not execute tools on HTTP 429/500.
- Destructive Git stays behind elevated permission plus approval. Relocated
  worktrees are not guessed.
- Doctor and local stats stay on the machine. There is no product telemetry
  upload.
- Packaging constructs its own PATH and ignores host `/usr/local/bin` and
  Hermes node hijacks. The caller does not sanitize PATH.
- The live-WAL interoperability test drives the writer with system
  `python3` and stdlib `sqlite3`. It does not require Node 22 `node:sqlite`
  (Ubuntu `/usr/bin/node` is often 18).
- Shell execution is a lexical word list. **It is not an OS sandbox.**
  Checkpoints cover native file-tool changes, not arbitrary shell or Git side
  effects.
- Local models receive explicit runtime capability guidance and a read-only
  `system_info` tool for grounded OS and connected-display answers. Incomplete
  host detection is represented as unknown; greetings do not trigger tools.

## 0.20.0 — native development (unreleased)

- 0.21 autonomy (feature branch): inspectable context budgets, structured
  compaction keep-lists, replay classification, progressive loop
  warn→replan→pause, named autonomy caps that never silently kill, claim vs
  observed vs verified completion, local Doctor store metrics, engine-process
  auto-reattach that does not retry mutations, explicit tool-result
  truncation notes, and worktree recovery that refuses path guessing. Not
  released. Package version remains 0.20.0.

- Independent audit: Markdown keeps only fragment and credential-free http(s)
  links clickable; compatible streams continue unindexed tool-argument deltas
  and ignore repeated call ids/names; restart recovery writes a durable
  interrupted completion event.

- The desktop previews a very large Markdown response before rendering all of
  it, with an explicit control to expand the complete durable response.

- Desktop windows can attach to an existing headless/TUI engine with independent
  navigation and a visible shared-lifetime notice. Closing an attached window
  leaves engine-owned work running. A bounded private event feed supports
  live updates and completion notifications without an idle-window wake timer.

- Live response updates reuse unchanged Markdown messages instead of reparsing
  earlier answers and code blocks on every update. Native catch-up combines
  adjacent fragments of the same response while preserving durable cursors and
  task/completion boundaries.

- Native desktop saved-history pages support older/newer/latest navigation
  without loading thousands of events or tasks at once. Live work continues
  while browsing; original records remain available through export.

- Reviewed desktop and CLI repair restores missing managed Git connection files
  while preserving the original index and local edits, with private recovery
  journals and refusal of conflicting or lost metadata.

- Reviewed CLI and desktop copying carries staged, unstaged, binary and regular untracked
  edits into a new worktree while preserving the source. It rejects stale
  snapshots and retains partial destinations after failure.

- Native terminal input uses level-triggered polling after CI exposed dropped
  keys around resize events. Full-color PTY checks verify Escape closes Help
  before the next task submission.

- Reviewed CLI and desktop worktree return prepare incoming commits in the source index
  without committing. Stale reviews and active work are rejected; conflicts and
  ignored local files are preserved for explicit resolution.

- CI now exercises 200 native tasks, stalled-provider cancellations and output
  floods while checking memory, descriptors, child cleanup and history integrity.

- Native development: reviewed CLI and desktop rescue for missing worktrees restores retained
  commits into a new checkout while preserving the original branch, index and
  registration; missing uncommitted files are not reconstructed.

- Desktop Settings adds worktree creation, opening through project trust,
  inspection and reviewed removal. Actions bind to the displayed source project;
  dirty or stale reviews cannot authorize removal.

- Managed worktrees support inspection and reviewed clean removal. Dirty/ignored
  files, detached or locked checkouts, active tasks and background servers block
  removal. Branches and commits remain; private records are archived after success.

- Native worktree creation starts an isolated branch from a local commit while
  preserving source checkout edits. CLI inventory and private recovery records
  retain visibility into interrupted creation. The complete worktree workflow
  remains in development.

- Desktop polling uses compact recent/active job records instead of repeatedly
  transferring full saved results. Older active jobs remain visible; expanding
  queued prompts and opening conversations fetch their complete records on demand.

- CLI conversation and job IDs resolve against the full saved history instead
  of recent-list limits. Old records remain available for continuation, export,
  rename and job inspection; default conversation selection is project-scoped.
  Indexed lookup avoids loading unrelated job results just to resolve a prefix.

- Native `tui` frontend shares the Rust engine with desktop and CLI: Unicode
  input, conversation/model/project pickers, task modes, queued follow-ups,
  explicit approvals, tool cards and paged saved history. Terminal-owned workflows
  cancel on disconnect while unrelated work in an attached engine continues.
  Real PTY checks exercise submission, approval, planning and terminal restoration.

- Concurrent desktop/CLI settings changes preserve unrelated fields, project
  trust, integration grants and secret entries. Read–modify–write operations are
  serialized through the owning native engine. Rejected updates preserve the
  saved file; configuration/secret reads reject special files and remain bounded,
  and writes cannot exceed the size accepted on restart.

- Native project plugins install reviewed built-in or local JSON bundles into
  real skills, slash commands, hooks and MCP definitions. Settings and CLI show
  contents and require current project/content hashes; executable integrations
  need separate activation. Private journals support interrupted-install cleanup,
  uninstall preserves local edits, and legacy plugin directories remain intact.
  Native Python/Linux/iOS workflows replace executable Python plugin loading.

- MCP registration prints Codex, Claude Code and Cursor configuration for stdio
  or an existing authenticated HTTP gateway. Output references credential
  variables without exposing secrets; literal path encoding and option validation
  prevent accidental configuration changes. Independent official TypeScript SDK
  1.x/2.x probes exercise both transports with real native approvals and test jobs.

- Native MCP serving supports authenticated loopback Streamable HTTP alongside
  stdio. Both expose the same project-scoped tools, approvals and owned tasks.
  HTTP reconnects preserve the gateway's jobs; gateway shutdown cancels unfinished
  owned work while unrelated engine tasks continue. Mandatory credentials, host
  checks, denied browser origins, bounded traffic and protocol validation apply.
  The executable probe runs both transports against source and packaged builds.

- Rust task engine with confined file tools, bounded processes, streaming local
  and compatible models, scoped approvals, checkpoints, persisted queues, and
  recovery. Settings and legacy history are migrated with backups.
- Tauri desktop window embeds the compiled interface and communicates through
  IPC, without a Python runtime or browser launcher. Native dialogs, external
  links, window state, notifications, and managed shutdown are implemented.
- Native profile directories are private to the current account, including
  existing profiles, without deleting data or changing existing parent-directory
  permissions. Unsafe profile leaves and lock files are rejected. Notifications
  keep full text contrast throughout their entrance animation.
- Native SQLite tools, CLI and MCP queries replace the Python built-in reader,
  with parameter binding, live WAL support, confined paths, denied SQL writes
  and bounded/cancellable results. Bundled SQLite is updated to 3.53.2, including
  its WAL-reset corruption fix.
- Required task inspection recognizes successful native database reads. Small
  model contexts can use a shorter, enforced response budget while retaining
  required input; requests that still cannot fit fail before contacting the model.
- The native desktop can queue follow-up messages while the current task streams,
  show waiting work across project conversations and cancel individual queued
  tasks. Reloads select the running task first; queue cancellation cannot stop a
  task that has already begun. Sidebar activity and transcript progress now
  distinguish queued, running and completed work.
- Native goals preserve milestone results, pause and resume, require recorded
  inspection/verification for the default checklist, and stop on failed checks.
  Goal tasks appear live in the conversation; results and progress are accessible
  from the drawer.
- Native model routing adds editable Plan/Build/Review/Test selections, explicit
  task overrides, and recorded selection/fallback notices. Model registration
  distinguishes identical names on different endpoints and preserves saved
  credential references and context limits during discovery.
- Native background processes run development servers and watchers alongside
  tasks, retain bounded live logs and durable history, honor project permissions,
  and stop managed child processes when the application closes. Legacy history
  is imported without signalling stored PIDs or replaying old commands.
- Models can start project servers under shell permissions and command hooks,
  inspect bounded status/logs, and request scoped approval to stop them. Plan
  and Review retain read-only access. Background servers appear in the shared
  panel and survive coding-task completion or cancellation until explicitly
  stopped or the owning application closes, with durable task attribution.
  Background cards use readable labels and explicit start/stop prompts; approval
  headings wrap on compact windows and warning labels meet light-theme contrast.
  Following new activity now scrolls before paint, including task submission,
  so a newly added approval remains in view.
- Native slash commands run real tasks and terminal actions, persist command
  cards, and support explicit project skills with source/hash provenance. Skills
  preserve Plan/Review restrictions and queued instructions; the editor validates
  metadata and rejects stale saves. Project notes guide subsequent tasks.
- Native CLI runs tasks without a display, streams ordered event JSON, handles
  terminal and external approvals, and exposes sessions/export, checkpoints,
  goals, model settings, skills, and background controls. It shares an open
  desktop or explicit headless owner through a private Unix connection while
  keeping project selection independent. Interruptions, broken output pipes,
  and disconnected manual commands clean up their owned work.
- Native window automation covers actual tool execution, approvals, reload,
  cancellation, goal progression/pause, accessibility, and subprocess cleanup.
- Native lifecycle hooks use reviewed YAML/JSON command definitions with explicit
  project/content approval in Settings or the CLI. Command/commit gates block
  failed actions, completion checks drive bounded repair, and persisted results
  survive reload. Changed definitions require review; read-only tasks keep hooks
  inactive, and cancellation/shutdown wait for command cleanup. Legacy Python
  callbacks are surfaced for migration without importing them.
- File tools explain how to create files with `expected_hash: missing` and reject
  malformed hashes with actionable guidance. Existing read/stale-hash protections
  remain in force. Completion-check diagnostics are bounded before model repair.
- Ollama requests preserve runtime repair and compaction instructions for model
  templates that ignore later system messages. Original positions remain labelled,
  user/tool data retains its role, and saved conversation order is unchanged.
- Native AppImage and Debian build scripts preserve per-format executable
  metadata, include versioned dependency notices, and check startup, versions,
  matching compiled code, notice hashes, and absence of Python sidecars. The
  packaged AppImage runs the same real-window workflow as the debug executable.
- Source-built AppImage runtime gives every extraction-mode launch a private
  directory, forwards shutdown signals, and cleans up after payload exit.
  Concurrent CLI/window launches preserve each other's resources. The build
  retains runtime source archives, patches, notices, and compiler provenance;
  verification checks the packaged runtime code and matching source artifact.
- Manual native-window probes with installed Ollama models cover minimal coding
  edits, visible command approval, independent verification, saved continuation,
  cancellation during actual streaming, checkpoint rewind, and process shutdown.

This development branch is not yet the replacement release. Remaining
integrations, broader stress checks, packaging, and installation are tracked in
[the migration gates](docs/archive/NATIVE_MIGRATION.md).

## 0.19.0 — 2026-09-19

### Workspace

- Persistent project/task sidebar with search and pinned tasks.
- Refined light and dark surfaces, responsive composer, consistent iconography.
- Markdown responses, code-copy buttons, task plans, saved text drafts, and
  scrolling that respects the user's position.
- Accessible modal dialogs, labeled controls, keyboard navigation, reduced-motion
  support, and explicit approval buttons.
- Integrated bounded terminal and staged/unstaged review, including new files.

### Runtime and correctness

- Durable desktop job records, interrupted-run recovery, and active-run reconnect.
- ID-based SSE replay fixes duplicate prior tasks and the 800-event stall.
- Tool-call identifiers correctly correlate parallel operations.
- Session activation switches the backend workspace; follow-ups recover bounded
  conversation context and preserve custom titles.
- Cancellation waits for worker exit and releases pending approvals.
- Concurrent workspace jobs are rejected; direct edits wait for active jobs.
- Live and final plan changes are persisted and displayed.
- Git uses literal paths/NUL-delimited status; stale hunk requests are rejected.
- Cross-origin browser requests and untrusted Host headers are rejected.
- Direct workspace mutations enforce read-only mode.

### Distribution and maintenance

- Standalone Linux x86_64 AppImage and portable archive with checksums.
- Python wheels include the compiled interface; MCP is a declared dependency.
- Source installer uses an isolated venv without uninstalling system packages.
- AppImage installer validates the executable before replacing earlier builds.
- CI checks Python, TypeScript, browser workflows, and accessibility; tag workflow
  produces release assets. Updated architecture, security, usage, and release docs.

## 0.18.0

Introduced the minimal drawer-based desktop, Goal Mode, per-task rewind, session
management, model picker, notifications, and source-checkout updater. Release
history is available on [GitHub](https://github.com/ShadowfetchStudio/ShadowCode/releases).
