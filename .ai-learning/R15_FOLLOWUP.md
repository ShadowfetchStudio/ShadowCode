# Crucible 15 follow-up • ShadowCode for Mac

This continues the [build 905 review](CRUCIBLE_2026-12-17_R15.md). All local trials use disposable projects and memory-only test secrets. The separate Shadow Studio repository owns media workflows.

## Keep a concurrent editor's version discoverable

Build 906 added a Reveal in Finder action to the error and Activity log. A kept copy and the activity link are recorded together in the existing schema. A room cannot claim another project's file. A removed copy, a new file at the same name and links to another file all fail closed.

A writer may keep a descriptor open across an atomic replacement. The coordinator watches the last 32 displaced files for up to 30 seconds, polling every half second and checking again at quit. The monitor retains file descriptors, not complete file bodies. It cannot recover every late write. Examples include writes after expiry and a process killed before a poll. Build 909 addresses equal-length writes that restore the modification time. A separate copy never silently replaces the reviewed version.

Build 906 passed locally, but [the hosted run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50211635005) failed two reveal tests. An aliased ancestor reproduced the local denial. Build 907 checks the original leaf with lstat, resolves the parent within the selected project and verifies that the canonical leaf still names the same regular file. Only that relative path and file identity are kept. A new test retargets the alias, tries a symlink in place of the saved file and attempts a path outside the project. The combined local development tree passed 23 focused tests, including this previously failing case. A successful lookup in a test does not establish Finder or VoiceOver usability.

## Queue boundary • build 908

At 231 turns, the oldest approval and 30 queued turns fell outside a 200-row history window. Tests exposed missed work in Pause, Stop All and Quit. Reading only pending approvals also missed two of 202 cards. After 201 decisions the final pending card disappeared from the default list.

The coordinator now selects every outstanding turn or pending request plus at most 200 completed records for display. Room actions and agent checks use the open set. Quit and restart settle turns, approvals and partial replies in one transaction with separate reasons. A failed settlement leaves the running marker set. Unsent turns wait for Resume. Dispatched turns do not replay. The direct storage query with a caller-specified limit still returns exactly a history page.

- All 77 focused tests across 10 suites passed after the changes. In the 231-row local debug fixture, shutdown took 155.6 ms before the fix and missed work. After the change it took 1.96 and 1.93 ms in two runs and the next recovery had nothing left to repair. These are observations under concurrent load, not a general speed ratio.
- An instrumented release-mode test bundle exercised Cancel then Quit and SIGKILL in a real Mac app process with a local scripted agent, disposable homes and memory-only secrets. Four 30-turn and six 230-turn launches reopened with one interrupted turn, every unsent turn paused, no outstanding approval, no project edit and no lingering fixture process. The final two large trials also checked the WAL before launch repair. The four initial 230-turn fills took 8,138–9,425 ms.
- To reproduce from macos, point SHADOWCODE_BUILD_ROOT, HOME, CFFIXED_USER_HOME, TMPDIR and SHADOWCODE_HOME to disposable workspace folders. Build with SHADOWCODE_ROOM_PROBE=1 bash scripts/build-app.sh --test. Then run python3 -B scripts/room-quit.py "$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test.app" "$TMPDIR" --count 230 --rounds 2. Production bundles omit this entry point and the fixture.

## Busy rooms and delayed saves • build 909

Reproductions used the same disposable local agent and an unanswered permission to edit note.txt. The test never grants this permission. Queued sends, app relaunch, Quit and deliberate termination were exercised in the separately identified arm64 test bundle. Screenshots are of this process's own window.

| Trial | Outcome |
| --- | --- |
| 230 waiting, before | Four queue fills took a median 8,890 ms, peak sampled RSS 281.2 MiB. |
| 230 waiting, candidate | Six fills took a median 2,918.5 ms, peak 186.3 MiB, with only event-driven updates. |
| 30 and 500 waiting, candidate | Six fills at 30 took a median 433 ms. Four at 500 took a median 5,583.5 ms. |
| Relaunch | At each size, exercised Cancel then Quit and forced termination equally often. All 16 restarts found the exact paused count, one interrupted request, zero actionable stale approvals and zero writes. |
| Compact layout | Resizing from a light 1180 × 760 window to a compact dark window clipped an approval. With a 230-message burst a sequence of animated jumps sometimes stopped several rows early even at full width. Edge-based positioning passed the visible-end checks at both widths. After navigating into history a resize did not return to the end. |

Sampling includes other work on this Mac. Queue fills are elapsed time to submit and observe work with a local fixture. They exclude agent inference. The before and after samples differ in load, so the magnitude is indicative. The transcript and revision switchers share a read, obsolete room loads cannot publish late, and the task list only draws visible rows. The transcript uses [SwiftUI scroll positioning](https://developer.apple.com/documentation/swiftui/scrollposition) to follow the bottom without a new animation per token.

An equal-length write with the original mtime restored escaped detection. The proposed bytes are now rechecked before reporting success. After unlink, the monitor checks size, mtime and ctime and uses a content digest to distinguish real edits from metadata changes. Ninety-six sequential saves with outstanding writers yielded exactly 96 recoveries, at most 32 extra directory handles, and zero remaining handles after shutdown. A quit requested at the file-replacement boundary left a matching journal and file. Reopening and undoing restored the original bytes. This protection is bounded. A full disk or loss of access can still prevent a recovery copy.

Run the two Mac test products serially. The local run selected 403 tests, executed 380, skipped 23 and saved 36 visual samples. Review skips separately. For the packaged check, add SHADOWCODE_PROBE_SHOT=1 and SHADOWCODE_PROBE_PASSIVE=1 to the room-quit invocation above and repeat at counts 30, 230 and 500. A manual reload would conceal a missed event.

## Writes during the last comparison • build 910

[Hosted checks on build 909](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50220463774) caught a lost token in the unlocked writer test. The run attempted 1,853 exchanges, acknowledged 121 and reported 673 saved copies. Four writes happened after release and one earlier write was unaccounted for. Treat this as a release blocker. The random test alone had passed locally.

The old file was checked before reading the proposed file. A writer could use its earlier descriptor during that second read. An optimized replay at precisely that boundary reproduced a missed or misreported edit in 100 of 100 attempts on the previous algorithm. The candidate rechecks the displaced file after the proposal check, using size and both modification and change time to decide when to reread. All 100 replays preserved the other edit. This reproduces a real gap in the algorithm. The hosted trace cannot identify the precise instruction where the token changed.

A second forced ordering held the old file and the proposal open through a compensating exchange. Initially only one late write was recoverable. Now both are recoverable, each in its own copy. Recovery inspects the oldest descriptor before eviction even if one operation retired multiple versions. Report generation no longer suspends the coordinator between descriptor handoffs.

| Check | Local result |
| --- | --- |
| Original randomized race, unchanged assertions, after final comparison fix | 30 runs, 86,581 attempts, 3,630 acknowledged, 34,114 reported copies matched 34,114 on disk |
| After also monitoring the compensating exchange | 15 runs, 42,581 attempts, 1,815 acknowledged, 16,600 reported copies matched 16,600 on disk. Five writes arrived after the standalone guard released its file. Zero unexplained losses under the test's definition. |
| Room-level burst and cleanup | 96 distinct recoveries, peak 32 monitored folders, zero retained after drain |
| Two local Swift test products | 360 + 45 selected, 382 executed and passed, 23 skipped. Saved 36 isolated interface images. |

Run swift test --no-parallel --filter 'EditConflictTests|UnlockedWriterTests' in macos with the disposable environment described above. The standalone randomized guard has no background monitor. The room-level tests exercise the additional 32-file, 30-second monitor. Neither protects arbitrary writes after the app exits, permanently open handles or a full recovery volume. Repeat hosted checks and keep these limitations explicit before certification.
