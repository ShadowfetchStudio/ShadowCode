# ShadowCode for Mac verification

Start in a full checkout. Use a disposable directory with several GiB available on the volume you want to measure. In the shared workspace, set `SHADOWCODE_QA_ROOT` to the workspace's `scratch` directory. Run the blocks in the same disposable shell. Do not point the fixture at your own ShadowCode profile.

Use Swift 6.2 or later for the test targets. The recovery and interrupted-session tests use Swift Testing subprocess exit assertions and capture the child process output. On hosted macOS 15, Checks selects Xcode 26.3 for all three test jobs. Check the printed versions before diagnosing macro or key-path errors. This does not change the deployment target.

## Isolate one run

From the repository root, set up the test environment before starting Swift. Record the revision, build count, toolchain, machine and volume with each result.

```bash
set -eu
cd macos
run="$(mktemp -d "${SHADOWCODE_QA_ROOT:?}/shadowcode-check.XXXXXXXX")"
mkdir -p "$run/home" "$run/tmp" "$run/cache"
export HOME="$run/home" CFFIXED_USER_HOME="$run/home" TMPDIR="$run/tmp/"
export SHADOWCODE_HOME="$run/home/data" SHADOWCODE_BUILD_ROOT="$run/build"
export XDG_CACHE_HOME="$run/cache" CLANG_MODULE_CACHE_PATH="$run/cache/clang"
export SWIFTPM_MODULECACHE_OVERRIDE="$run/cache/swift"
unset SHADOWCODE_TEST_LOGIN_KEYCHAIN SHADOWCODE_ROOM_PROBE
for name in $(env | sed -n 's/^\(SHADOWCODE_LIVE_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$name"; done
git rev-parse HEAD HEAD:macos/Sources HEAD:macos/Tests
git rev-list --count HEAD
swift --version
sw_vers
sysctl -n machdep.cpu.brand_string hw.ncpu hw.memsize vm.loadavg
df -h "$run"
```

These variables do not separate everything. macOS keeps settings and saved keys per bundle identifier, wherever the library and the home folder are. Start only a build made with `--test`. If its `HOME` is your own, it gives its agents a `Home` folder inside the test library, so they start without your sign-ins. A bare `swift run`, which has no bundle identifier, does the same. The released app refuses to start when `SHADOWCODE_HOME` is set or `CFFIXED_USER_HOME` names another home folder. A private `HOME` alone protects nothing: the released app then opens your real library. Set `SHADOWCODE_SKIP_SYSTEM_UI=1` when a script starts a test build: the build then leaves the global shortcut and the menu bar to the copy you use. `check-start.sh` and `room-quit.py` set it.

The normal local tests use temporary stores and scripted agents. Run developer and provider opt-ins separately. Keep real accounts and login Keychain tests out of local offline runs.

The loop in the block above clears every `SHADOWCODE_LIVE_` variable an earlier session left in the shell. Set the ones you need after it. The Grok tests spend the usage of the account they sign in with, so they do not run on your own home folder unless you also set `SHADOWCODE_LIVE_GROK_USE_MY_ACCOUNT=yes`. Ask the owner each time.

```bash
swift test --scratch-path "$run/debug" -j 3 --no-parallel
scripts/shipped-style-tests.sh --scratch-path "$run/debug" --skip-build
python3 -B scripts/test_room_quit.py
swift scripts/promote.swift --test
bash scripts/test_install.sh
bash scripts/test_build.sh
bash scripts/test_check_start.sh
scripts/shots.sh "$run/shots" --scratch-path "$run/debug" --skip-build
```

Swift reports kit and app results separately. Count individual passing tests, failed tests and skipped tests. Exclude the two run summaries. Check that opt-ins ran by looking for their named result lines. `shipped-style-tests.sh` runs every app test a second time, in the control style customers get. macOS draws controls, and SwiftUI chooses some behaviour, from the SDK version stamped in the running program. Plain `swift test` runs in a program with a newer stamp than the app (`scripts/stamp.sh`): its window is white where the app's is grey, its raised fills are lighter, and it gives some combined accessibility elements a role that the app's do not get. A test can pass there and fail in the app, so both runs must pass. The script runs the app's test bundle in a copy of Swift's runner with the app's stamp. It prints the stamp it ran with (`runner stamp: minimum 15.0, SDK 15.0`) and fails when a test fails or none ran. Add `--filter REGEX` to run part of the suite. `shots.sh` draws the snapshot suite through the same script. The suite refuses to write images in a program with another stamp. It renders ten empty interfaces, six of a room at work and five setup pages, at two sizes in both appearances. Include the startup recovery view at 480 × 360. In a disposable test window, verify Cancel and Escape leave unreadable bytes intact, a confirmed move preserves them in one dated backup and Quit is still available. A blocked data folder or newer library must never offer a move. Confirm selected sidebar rows, toolbar and contrast in the packaged window as well.

## Recheck recipient selection and approval timing

After the isolated setup, run the two focused suites from `macos`.

```bash
swift test --scratch-path "$run/debug" --no-parallel --filter 'CrucibleR22Tests|CrucibleR23Tests'
```

Confirm that the delayed card expires and its task finishes. The recipient fixture checks both parsing and the owners of the tasks created by Send. It covers slash and backslash paths, overlapping names and punctuation. See the [R23 measurements](../.ai-learning/CRUCIBLE_2026-12-20_R23.md) for the separate headless and packaged queue results.

## Check a full or unavailable library

```bash
swift test --scratch-path "$run/tests" -j 2 --no-parallel \
  --filter 'aFullStorePreserves|StartupFailureTests|StoreRecoveryTests'
```

The capacity test limits pages on one disposable SQLite connection. A temporary trigger makes a task insert exceed the limit. Check that the draft and recipients survive, with no partial task or message. After restoring capacity, retry once and reopen. Expect exactly one matching paused task with a linked message. Never fill the host disk for this test.

Test an obstructed folder, an unavailable disk, a newer schema and unreadable bytes separately. Check whether the library is closed before offering recovery. For every failed rename, compare the original database, WAL and shared memory byte for byte. If a new file appears during restoration, keep it and identify the remaining backup in the error.

## Check large exports and committed reads

```bash
swift test --scratch-path "$run/debug" --filter 'readOnlyExportAndDraft|memoryExportReads|cursorFailure|projectedExport'
SHADOWCODE_BENCH=1 swift test -c release --scratch-path "$run/release" --filter 'exportBeyondOneHundredThousand'
```

The opt-in test writes 100,001 messages with the same timestamp and compares every JSON body in insertion order. The smaller tests exercise a pending write, rollback, review state, cancellation, statement reuse and byte-for-byte agreement with both export formats. Repeat the large test with at least several hundred MiB of storage and memory available.

Run `swift test --scratch-path "$run/debug" --filter FileExportTests` to hold a writer, queue a second save, simulate a missing parent folder and check an export from a removed room. In the test app, check **Settings → Privacy & Storage → Export Diagnostics**. A failed write must leave the preview available. Retry to another scratch file and compare its contents with the preview. Verify progress labels on the macOS busy indicator.

## Switch rooms during a transcript read

```bash
swift test --scratch-path "$run/debug" --no-parallel \
    --filter 'draftDoesNotShareALongDisplaySnapshot|readOnlyExportAndDraftSeeCommittedRoomWhileWriterIsBusy'
```

Keep the display reader on an earlier snapshot in the fixture. Save a new draft, including a recipient, on the writer. The composer must see the newly committed text and recipient while the display reader still sees the earlier version. Also hold an unfinished write and check that the editor sees only committed changes.

For the timing comparison, populate a conversation with 50,000 messages. Save a draft in another room. Warm both reads and record the first draft cost separately. Start a conversation read and request the other draft after 8 ms. Record actual overlap, completion order, both durations and the change in open file count. Repeat with the revisions interleaved in both orders.

## Save while another editor is writing

```bash
swift test --scratch-path "$run/debug" --no-parallel \
    --filter 'UnlockedWriterTests|EditConflictTests|reviewSeesCommittedApprovalsAndResolutionRechecksTheWriter'
```

Run the [fixed interleavings and randomized writers](Tests/ShadowCodeKitTests/UnlockedWriterTests.swift) together. During descriptor handoff, test an in-place write and a replacement by rename separately. A different editor's bytes must remain available and ShadowCode must not claim the other editor's save. Simulate matching timestamps during final inspection and require exactly one recovery copy. Check later writes through the old descriptor after a normal Quit in [RecoveryCopyTests](Tests/ShadowCodeKitTests/RecoveryCopyTests.swift).

Hold the journal between recording and replacing an edit. Try a second decision and a second file review for the same request. Check that a failed save frees the request and that a denial before the reservation or a newer proposal during comparison requires a new review. Count lost or unreported edits, including the first failing run. Repeat with a new process and database. Passing a random sample cannot cancel a deterministic failure.

## Review the end of a long file

```bash
SHADOWCODE_BENCH=1 swift test -c release --scratch-path "$run/release" --no-parallel \
    --filter 'ReviewLinesTests|EditConflictTests'
```

The [review tests](Tests/ShadowCodeAppTests/ReviewLinesTests.swift) check that both versions can be reconstructed from the full comparison. Include an empty file, a final newline change, CRLF, Unicode spellings and distant edits. Report comparison time separately from window timing.

In a disposable room, propose two changes after line 5,000 of a 6,200-line file. Check that the first edit appears on the card. Use ⌘R, jump to the other edit, return, and press Escape. Repeat in light and dark appearances. Check that the text on screen matches each requested change, then verify the draft, original file and pending decision. A successful accessibility action alone cannot establish that the right text appeared.


Repeat with one early change per author and an overlap near the end. Check the original line number against the row selected in each pane. For a large replacement whose preview contains only removals, check the notice about omitted additions. A partial proposal supplied by an agent cannot show changes outside that proposal.

## Send during a local download

```bash
SHADOWCODE_BENCH=1 swift test -c release --scratch-path "$run/release" --no-parallel \
    --filter 'DestinationDownloadTests|DownloadQueueBenchmark|downloadsVerifiesAndInstalls'
```

The [download tests](Tests/ShadowCodeKitTests/RuntimeInstallTests.swift) use loopback. Check the partial file on the destination volume, cancellation at both stages, duplicate requests, shutdown, a failed replacement and retry. The benchmark sends 230 messages to a paused room after the first download progress event. Report how many finished before the 64 MiB file was verified and installed, p95 and worst send time, and late sends above 50 ms. Check order, no dispatch and exact saved contents. Run with the ordinary test environment and enough space. There is no need to change free space on the system volume.

## Send during a file comparison

```bash
SHADOWCODE_BENCH=1 swift test -c release --scratch-path "$run/release" --no-parallel \
    --filter 'EditReviewBenchmark|EditConflictTests|reviewSeesCommittedApprovalsAndResolutionRechecksTheWriter|denyingAnEditRefreshesTheSelectedReviewAcrossRoomSwitches|inboxAndRoomCardsShowOnlyCommittedDecisions|inboxCatchesUpAcrossABurstAndKeepsNewRequestsInOtherRooms|cardOrderUsesCreationTimeThenInsertionAcrossTheHistoryBoundary'
```

The [benchmark](Tests/ShadowCodeKitTests/EditReviewBenchmark.swift) adds 32 files of 2,600 lines to a two-agent review and sends six messages to another paused room during comparisons (`EDIT-REVIEW`), then six more during inbox reads (`APPROVAL-INBOX`). Report overlap, completion order and durations. A sample with `overlap=false` tests correctness only. Compare the saved messages, pending approvals and files after the run. Repeat after any change to the review reader, approval history or conflict detector.

For a [window comparison](../.ai-learning/CRUCIBLE_2026-12-19_R20.md#making-room-for-the-next-decision), interleave ten denials with ten sends and check both rooms and their drafts. Measure from Deny through the return from Send, including the intended four-millisecond wait. Separately time Send and the final display of all decisions. Use the same temporary volume for both runs. A low-space check with SQLite defaults is separate. Never fill the system disk to run it.

In a disposable project, leave a review open in one room, change rooms and return. Deny an edit, then try the old resolution. Verify that it cannot modify the file or create an Undo entry. Reopen the project, resolve a still-current conflict, add an unrelated line and use Undo. Verify that the line survives. For rapid decisions, time the last card update and the last correct comparison separately.

## Send during a tool history read

```bash
SHADOWCODE_BENCH=1 swift test -c release --scratch-path "$run/release" --no-parallel \
    --filter 'ToolHistoryBenchmark|ToolHistoryTests|toolLogNeverPublishesAPartialStatusChange|longToolLogChangesReaderWithoutMixingReplies'
```

The [benchmark](Tests/ShadowCodeKitTests/ToolHistoryBenchmark.swift) changes six statuses among 50,000 calls while sending into a second paused room. Record the actual overlap, read and send durations, completion order and hardware load. A timing comparison requires overlapping samples. The correctness checks apply to every sample. The small fixtures cover the reader boundary, commit and rollback, late notifications and switching rooms.

In an isolated window, leave the log collapsed for a burst of tool activity. Expand two replies with different numbers of tools. Compare counts, titles, order and final statuses with the saved calls for those tasks. Switch to another room and back during an update. Keep drafts intact. Confirm that a tool event in an inactive room never replaces the active log. Check the final visible state separately from event handling time.

## Send while the library is busy

Run `swift test --scratch-path "$run/debug" --filter CheckpointTests`. Hold the idle copy, commit another change and release the copy. Require the next commit to keep growing the same log, then verify a fresh idle checkpoint, a second connection, a pinned reader and the hard threshold under uninterrupted writes. A separate check passes a missing library to the worker and requires that it leave no files behind. The lock has an eight-second escape in the test. Do not treat that induced delay as a latency sample.

## Measure queue admission

```bash
for prior in 0 10000; do
    SHADOWCODE_BENCH=1 SHADOWCODE_BENCH_ROUNDS=5 SHADOWCODE_QUEUE_SIZES=230,500 \
    SHADOWCODE_QUEUE_HISTORY="$prior" swift test -c release -j 3 --no-parallel \
        --scratch-path "$run/release" --filter QueueFillBenchmark
done
```

The scripted agent holds one decision open. Each `QUEUE-FILL` line measures sequential admission while a reader refreshes tasks and messages. Read `ms` for the entire batch, `p99Ms` and `slowestMs` for individual sends, and `over50ms` for their count above 50 ms. Check order and the last message even on a fast run.

For a comparison, compile both revisions before timing. Use identical test source, volume, queue sizes, history, runtime flags and optimization. Give each revision a separate build directory. Alternate A/B/B/A and B/A/A/B and log background load before each block. Report both medians and tails with the sample sizes. Separate a quiet run, a run during other work and a run with intentionally added load. Retain slow and failed trials.

### Repeat with bounded competing work

After the optimized build above, use the same run directory. Prebuild a separate checkout and run directory for each revision. Keep their logs separate. This command runs the existing Release test without rebuilding it. Recompile after any source or compiler change.

```bash
for prior in 0 10000; do
    nice -n 10 python3 -B scripts/queue-load.py "$run" --history "$prior" --rounds 5
    nice -n 10 python3 -B scripts/queue-load.py "$run" --history "$prior" --rounds 5 --pressure
done
python3 -B scripts/test_queue_load.py
```

Only `--pressure` adds work. Three threads compress data for about 30 ms then pause for 20 ms. A writer reuses a temporary file of up to 16 MiB, writing 256 KiB and requesting a flush every 40 ms. The command declines to add work above a one-minute load of 22. Check the recorded cycles and writes. A slower run can overlap more of them. The test ends the workers on exit.

`QUEUE-SUMMARY` reports median and nearest-rank p95 for batch time, the median of individual fills’ send p99s, the largest send, and the total above 50 ms. The summary rejects missing, duplicate and mixed-history measurements. Keep the raw lines. Five repeats give a useful smoke check but their p95 is the maximum. Use more observations to assess variability. The runner never adds load in CI.

## Exercise the actual test window

A machine with Xcode, CMake and the pinned llama.cpp checkout can build the probe locally. The build script fetches the pinned dependency on first use if `LLAMA_SRC` is unset. The test bundle uses a separate identifier, a local scripted connection and an in-memory secret store. It never starts the model server. Keep these test bundles out of distribution.

```bash
SHADOWCODE_ROOM_PROBE=1 SIGNING_IDENTITY=- scripts/build-app.sh --test
app="$SHADOWCODE_BUILD_ROOT/dist/ShadowCode Test.app"
python3 -B scripts/room-quit.py "$app" "$run/fresh" --count 230 --measure --rounds 1
python3 -B scripts/room-quit.py "$app" "$run/long" --count 500 --history 10000 --measure --rounds 1
python3 -B scripts/room-quit.py "$app" "$run/busy" --count 500 --history 10000 --pressure --rounds 1
SHADOWCODE_PROBE_SHOT=1 python3 -B scripts/room-quit.py "$app" "$run/window" --count 500 --measure --stale-quit --rounds 1
SHADOWCODE_PROBE_SHOT=1 python3 -B scripts/room-quit.py "$app" "$run/write" --slow-send --rounds 1
python3 -B scripts/room-quit.py "$app" "$run/clock" --correct-clock --rounds 1
```

One queue round tests Cancel then Quit, forced termination and a fresh process after each. The checker reads the store before reopening, including the exact task links, earlier messages and dispatch history. The stale-quit option requests explicit Resume Paused after a crash. The clock test adjusts only a synthetic database. The screenshot option interacts only with the test app's own controls.

Use `--measure` to time the window with its ordinary refresh listener. After each fill, `WINDOW-FILL` gives the number of sends over 50 ms, how many fell in the first 25, and how often each phase was the longest part of a slow send. The checker compares the count, maximum and nearest-rank p99 with the individual slow sends. If p99 is below the recorded tail, it can only check that it is at most 50 ms. Verify the subsequent reopen too. Compare the same count, history and quit mode in both orders.

The optional `--pressure` run includes `--measure`. It uses the same bounded workers and load limit as the command-line test. It adds work during the first process, including startup and quit, then stops the workers before reopening. Keep the `QUEUE-LOAD` lines with the results. Omit the busy run when the Mac is already under heavy load. Both options require a queue fixture.

Also run `swift test --filter rejectedRecipientLeavesOriginalRecoverableBesideNewDraft` in the isolated environment above. The test removes a selected recipient before delivery, edits the next draft and checks that the user can still recover both the room submission and a separate Quick Chat attempt. It requires zero messages or tasks addressed to the remaining agent.

The slow-send option holds a local writer in seven disposable libraries. While a save is pending, the fixture enters a second Unicode draft and presses Return again. Each trial checks the exact draft, task links, dispatch history and clean shutdown marker on disk. It never presses Copy or reads the clipboard.

1. Force a timeout. Verify the editor, empty queue and recovery controls, press OK, then retry once.
2. Switch to another room and back before and after typing. The first save must stay busy and the other room must stay empty.
3. Request Quit while saving to a paused room, then release the writer. The first three trials each leave exactly one paused task and no dispatch.
4. Repeat with an active room. Cancel the first warning and confirm the next. Require one interrupted task, one expired approval and no file write.
5. Keep the writer blocked until the send fails. Require Quit to be cancelled, the original recovery action to remain available and the next draft to survive a second quit with an empty queue.
6. Block both room submissions and refuse only their original writes. Verify two distinct recovery alerts, two later drafts in the right rooms and no task or message created by either failure.
7. Remove the selected recipient before a blocked send completes. Request Quit. Verify the specific error, both recovery controls and the new draft. Require an empty queue and zero deliveries to the other agent.

- `enqueue_ms` is elapsed time from first send until the window model shows the expected queue. `settle_ms` is its final portion, from return of the last send until the display state catches up. Passive mode requires the event listener to finish without a manual reload.
- For each send over 50 ms, `enter_ms`, `coordinator_ms` and `return_ms` separate the two scheduling waits from the coordinator's work. The latter includes storage and other waits.
- `tick_gap_ms` samples a nominal 16 ms main-actor pulse. It can include CPU starvation. It does not measure frames drawn.
- `bootstrap_ms` starts at model creation. The separate process duration includes startup, the workload and teardown. Peak RSS and CPU seconds describe the test process.

## Temporary panel visibility

In an isolated test window, open a room and show both the sidebar and inspector. Test at 1,240 and 890 points wide.

1. Enter Presentation Mode from View. Both panel commands should read **Show** and be disabled. Check the inspector button too. Exit and confirm that both panel commands read **Hide**.
2. Open Activity and confirm that the inspector command is unavailable. Returning to the room should restore the inspector. Repeat with both panels hidden and ensure they stay hidden.
3. Test ⌘0, ⇧⌘I and ⌥⌘P. Record the time to reach each state, including delayed transitions. Check the split view and the compact overlay separately from the menu and model. Keep the test window's focus, visibility and any process sampling intervals with the result.

Run `swift test --filter temporarilyHidingPanelsPreservesRoomPreferences` in the isolated test environment to cover the model and the stored preference.

## Long sessions and distribution

```bash
set -o pipefail
python3 -B scripts/test_session_timing.py
SHADOWCODE_SESSION_PHASES=1 SHADOWCODE_SESSION_SECONDS=21600 \
    swift test --scratch-path "$run/debug" --skip-build --filter keepOneCoordinatorAliveAcrossRooms \
    2>&1 | tee "$run/debug-session.log"
python3 -B scripts/session_timing.py "$run/debug-session.log" --minimum-seconds 21600
SHADOWCODE_SESSION_PHASES=1 SHADOWCODE_SESSION_SECONDS=28800 \
    swift test -c release --scratch-path "$run/release" --skip-build --filter keepOneCoordinatorAliveAcrossRooms \
    2>&1 | tee "$run/release-session.log"
python3 -B scripts/session_timing.py "$run/release-session.log" --minimum-seconds 28800
SHADOWCODE_ENDURANCE_MINUTES=240 swift test --scratch-path "$run/debug" \
    --skip-build --filter EnduranceTests
```

The room runs set `SHADOWCODE_SESSION_PHASES=1` to write one `LIFE-PHASE` record per completed cycle. Start is system uptime in seconds. The other times are milliseconds. Setup creates the room and sets the initial permissions. Pair includes the first two turns, including any pause and resume. Policy includes the permission change and third turn. Draft covers writing and reloading text. Export covers reading the conversation and exporting. Cleanup includes deletion, any Undo and the closing checks. Total excludes logging and the pause between cycles. Keep traced and untraced runs distinct.

The [session report](scripts/session_timing.py) reads one completed plain-text log. It reconciles the timed cycles with the sampled batches, final counts and named Swift test result. It includes the last few cycles even if the test finishes between sample points. Compare median, nearest-rank p95 and p99, maximum, and counts above 250 ms and one second for each phase. The slowest phase in the slowest cycle is a starting point for investigation. A successful report checks the evidence format and duration. Review the actual delays separately.

The two room tests run for six hours in Debug and eight in Release. The gateway test runs for four hours. Keep them separate from timing comparisons. Record the final test exit, completion marker, post-warmup footprint, open file count, helper cleanup and any wrong replies. A partial progress line cannot certify endurance. Run address and thread sanitizers separately with distinct scratch paths. Match the commit in hosted Checks. Independently verify the signed archive's receipt, digest, fresh extraction, helpers, hardened runtime, stapled ticket and Gatekeeper result. See [Crucible 20](../.ai-learning/CRUCIBLE_2026-12-19_R20.md) for observations and limits. After all processes exit, retain the evidence and clear only the disposable run's build files and synthetic profiles.

## R28 turn isolation, routing and bridge rollback

Use the isolated environment above. Run `swift test --no-parallel --filter 'CrucibleR28Tests|BridgeRollbackTests|RoutingIndexTests'`. Repeat under each sanitizer in a separate build directory. The held fetch is denied before network I/O. Its ID must never appear in the next turn. The database tests inject a nonfinite date and a delete trigger at the 2,000-event limit. Both require the prior state to survive and the next write to work.

Run `SHADOWCODE_BENCH=1 swift test -c release --no-parallel --filter RoutingIndexTests` for six alternating scans and index builds. Compare the 20-row and 10,500-row medians separately. Then use the window procedure above in ABBA and BAAB order, with A as the prior test bundle and B as the candidate. Use a distinct scratch directory per invocation, 500 sends, 10,000 earlier messages and one round. Count both normal and forced exits. Check the subsequent reopens and retain every slow send. See the [R28 report](../.ai-learning/CRUCIBLE_R28.md).
