# ShadowCode continuous review

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-a-file-while-working) · For slow files, insert a delay in the file operation itself. Test typing, progress, Quit, failure and an actual retry. Keep cancellation of the file dialog separate from write failure.

[Round 20](CRUCIBLE_2026-12-19_R20.md#exports-and-draft-reads) · Use histories one row beyond display limits. Compare every exported row and both ends of a timestamp tie. Include a pending review-state change. Put timing events in memory and flush after the measured work.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-a-selected-agent-leaves) · When testing a failed send, vary the reason as well as the delay. Simulate an unavailable participant after composing, change the next draft, flush it and verify the original remains recoverable while the newer text stays saved.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Keep the writer and the window in the experiment. Compare the same workload in the optimized kit and the test bundle. Count early and late stalls separately, measure final catch-up and check the closed data before interpreting the timing.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Fail two original writes in different rooms, preserve the later drafts and inject an unrelated error. Verify both recovery actions before Quit is allowed, then check each saved draft against its own room.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Request Quit while the writer is still held. Pair a paused room with an active room and time out one more send while a different draft is visible. Verify the warning controls and the closed store. Checking the clean shutdown marker alone missed the loss of the first text.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Press Return while storage is busy. Switch rooms twice during the same save, once before entering new text and once after. Do not retain a reference to the old editor and mistake its state for the current view. Check both editors, the accessible name and the closed database. A test that never rebuilt the composer missed an accidental second submission. Verified readiness requires the exact GitHub revision and independent distribution evidence.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Interleave builds with identical room histories, sizes and instrumentation. Measure writer admission separately from display catch-up and main-thread scheduling. Include both new and returning rooms. Keep outliers and repeat with an unmodified production path. Read the stored transcript, task IDs and transitions before reopening, then check them again after recovery. Our original count and objective checks accepted changed message bodies and task links. A named setup card and the generic Add Agent button have different starting points. Press both, return with Back and Cancel and inspect the initial viewport. An accessibility title existed for a connection button that still needed scrolling. Recheck with and without prior messages. For each send over 50 ms, record time to enter the coordinator, time in the coordinator and time to return to the main actor. Report them after completing the fill. Check the whole process at equal room counts in a rapid replay as well as after hours of normal pacing. Keep the worst outlier even if the median improves.

[Round 15 · build 924](R15_FOLLOWUP.md#recognizing-complete-replies--build-924) · Test each pair of consecutive line terminators, including a change in style. Check the client’s final token, server accounting and next request. Run one event at the size bound and another one byte larger. A skipped case earns no credit.

[Round 15 · build 923](R15_FOLLOWUP.md#local-model-completion--build-923) · Measure both the final token and the next agent’s wait. Keep the upstream connection open after the final event, cut another response in the middle of a token, and verify the actual client identity used for cancellation. A fast first answer concealed a blocked queue.

[Round 15 · build 922](R15_FOLLOWUP.md#live-queue-order--build-922) · Hold the first agent at startup, move two waiting tasks, and compare the prompts that actually reached the adapter. Include both individual Resume and bulk recovery. A correct final task count missed the ordering error. Measure how long the next agent waits after a stream reports completion.

[Round 15 · build 921](R15_FOLLOWUP.md#queue-order-and-version-recovery--build-921) · Restoring a paused list was insufficient. Press the actual recovery control and compare every transition with the original order, including the first, interrupted task. Test both stale-idle and stale-busy views. Delay an agent while changing versions and compare the actual prompts, including forbidden older text. Run repeated startup and shutdown as well as a single long session. Count open databases and check weak owners. A stable file count in a warm room can miss an entire retained gateway.

[Round 15 · build 920](R15_FOLLOWUP.md) · Measure retained bindings separately from resident memory. Force failed writes, reuse the statement and alter the schema. Measure whole tasks after tuning a query. A faster batch read is insufficient evidence of faster setup or agent connection. Test agent discovery after Continue as well as before it. Verify skipped setup through actual accessibility actions.

[Round 15 · build 909](R15_FOLLOWUP.md) · A test-only reload hid missed room updates. Use passive observation, assert both the queue and transcript, then resize at the end and again while reviewing earlier work. A passing normal-width screenshot alone missed this defect.

[Round 15 · build 907](R15_FOLLOWUP.md) · The same directory can have different paths locally and on a hosted runner. Keep the alias retargeting test alongside removal, replacement and symlink cases.

[Round 15 · build 905](CRUCIBLE_2026-12-17_R15.md) · Use a phase hook to act at exact points around a file exchange; a timed race alone missed microsecond windows on unchanged code. Audit each removed file through a descriptor held from the exchange.

[Round 14 · build 904](CRUCIBLE_2026-12-17_R14.md) · Keep approval pending while adding multiple turns. Observe dispatch timestamps, cancellation and queue order instead of sampling queued state only once.

[Round 14 · build 903](CRUCIBLE_2026-12-17_R14.md) · Hold an external lock, attempt resolution and check the original bytes and both link names. Repeat with a writer ignoring the lock. Inspect displaced files independently of the app.

[Round 13 · build 902](CRUCIBLE_2026-12-17_R13.md) · Repeat approval and immediate disconnect with both a stalled reader and a reader closing mid-line. Run the full Mac suite even if the isolated adapter checks pass.

**[Round 13 opening pass](CRUCIBLE_2026-12-17_R13.md)** · Have a returning reviewer locate a prior decision by keyboard, undo it and compare the on-disk file with an independent editor. An already-open writer remains a risk.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). Run the 4-hour gateway soak with concurrent conflict reviews and an external editor. Time the five jobs on an idle machine with the same interleaved method.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). Race a separate editor against publication on a disposable project. After restart compare the latest disk bytes with the decision history and available Undo actions.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). Resolve two edits that were both already approved, then relaunch. Confirm the review closes and stays closed until Undo.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). Interrupt persistence after a successful replacement in a disposable project. Confirm the review and Undo history agree with the file on relaunch.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Race a separate fixture editor against the final write and test interrupted persistence after a successful file change. Preserve the last independent edit, leave approvals recoverable and verify the next Undo.

Run `python3 -B .ai-learning/loop.py` from the project root to see the next experiments. Start with the first unresolved user risk. Read the cited evidence and [existing lessons](LEARNINGS.md) before changing code. Priority reflects the latest evidence for each case. This plan is separate from the two human scorecards.

## Run a review

1. Repeat the failure or measure a baseline with generated data and isolated storage. Record hardware, load, build and the success condition. Keep credentials, local paths and personal media out of notes.
2. Add a failing regression, make one change and repeat it. Check a neighboring workflow for unintended effects. Preserve failed approaches and the reason a change helped or was rejected.
3. Record the results in a new Markdown file here. Separate direct observations from explanations that still need testing. Include the command, fixture size, distribution, limitations, rollback condition and next comparison.
4. Run `python3 -B .ai-learning/loop.py --draft` and save stdout as a new JSONL draft in workspace scratch. It clears values, results and evidence, carries forward planned experiments and sets the checked-out revision. If earlier rounds have only Markdown reports, supply the actual round with `--draft --round 20` (for example). This keeps the intervening reviews intact without inventing measurements for them. Use the revision actually tested and describe any uncommitted change in the note.
5. Complete each row. Cite a local Markdown filename in `evidence`. Record a nonnegative measurement or `null` when unmeasured. Set status to `blocked`, `regressed`, `open`, `pending` or `passed`. Give a specific lesson, next intervention and check that could rule it out. Add a new case on its own row when a different risk emerges.
6. Run `python3 -B .ai-learning/loop.py --append "$DRAFT"` with DRAFT pointing to the reviewed file. If you chose an explicit round in step 4, pass the same number to the import, for example `--append "$DRAFT" --round 20`. The default still requires the immediately following round. Inspect the Git diff and rerun the plan. Keep the notes and measurements in the same commit. CI validates structure and runs the regression tests. It does not certify that an observation is true.

## How results change the next run

Each blocked fixture stays visible until a measured pass matches its metric, unit, direction and fixture. A pass on a second fixture cannot clear the first. Use the listed round and note to recover the original conditions. A numerical change in the wrong direction prompts a repeat under matched conditions. It does not prove a regression by itself. A changed metric, unit, direction or fixture suppresses the delta. Use a new fixture label for a different workload, test duration, sample size, host class or profile. Do not remove or rename a case to clear its history. Keep skipped cases pending. Only humans assign product and release scores.

## Five experiments from round 4

| Pass | Improvement to investigate | Check before adopting it |
| --- | --- | --- |
| Destruction | Alternate slow, abandoned and cancelled clients while another agent switches models. | Assert the correct model answers, no wrong deliveries and a drained queue after each round. |
| Reconstruction | Run login storage checks on a disposable runner and denial checks with a failing store locally. | Ensure rejected writes never persist plaintext or create a false connected state. |
| Acceleration | Compare memory at matched idle boundaries after the same number of requests. | Track open connections and descriptors separately from allocator growth. |
| Refinement | Have two synthetic agents propose conflicting changes in a temporary project. | Verify keyboard navigation, explicit resolution and surviving edits after cancellation. |
| Certification | Restart after a simulated adapter exits during a streamed response. | Verify one visible failure, no duplicate task and a usable retry on a clean install. |

[Round 4 evidence](CRUCIBLE_2026-12-16_R4.md) · [Append-only observations](experiments.jsonl) · [Open work](IMPROVEMENT_BACKLOG.md)

## Five experiments from round 5

[Evidence and remaining risks](CRUCIBLE_2026-12-16_R5.md). Run the ranked plan first to see any earlier blockers.

| Pass | Next experiment | Decision check |
| --- | --- | --- |
| Destruction | Mix abandoned requests and slow peers with synthetic agent changes. | Require correct response IDs and bounded wait for a healthy client. |
| Reconstruction | Repeat storage denial during a synthetic login and retry in a disposable runner. | Verify no credential appears in preferences, logs or connection state after failure. |
| Acceleration | Separate cache growth from retained gateway objects using equal request counts and idle boundaries. | Compare live allocations and descriptors after quiescence in two matched runs. |
| Refinement | Have two synthetic agents edit overlapping lines and resolve one conflict from the keyboard. | Check the diff announces both authors and preserves unrelated edits after undo. |
| Certification | Terminate a test adapter mid-response and relaunch the workspace offline. | Ensure the transcript marks the interruption and retry does not duplicate a tool action. |
