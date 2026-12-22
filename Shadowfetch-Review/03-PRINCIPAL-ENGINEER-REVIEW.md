# Principal engineer review: ShadowCode

Reviewer 02, Alexander Hayes. Round 1. Baseline commit 92eb5ffc. Mac app only (`macos/`).

## 1. Executive summary

**Score: 72 / 100. I would not approve this baseline.**

The foundation is strong: Swift 6 strict concurrency, warnings treated as errors, no third-party packages, careful file replacement and few unsafe escapes. The defects are in the coordinator's less-travelled paths. Three are P1:

- Duplicating a room whose name is at the 80-character limit hangs the whole coordinator.
- Stopping a task while its approval card is open leaves a card nobody can answer, or marks the task Failed with an internal error message.
- Retry treats "you approved it" as "it finished", so an approved change that was never written can't be applied by retrying, and the log says it completed.

I reproduced each of these against the built code with the scripted test agent. All have small, local fixes. None needs a new abstraction.

## 2. Scoring criteria and initial score

These criteria are locked for later rounds. The checks the owner removed carry no weight here. No criterion depended on them, so no weight moved.

| Criterion | Weight | Score | Why |
|---|---:|---:|---|
| Correctness of the core logic | 30 | 18 | Three P1 and three P2 defects in room, approval, retry and conflict logic |
| Concurrency and lifecycle | 20 | 15 | Reentrancy is mostly handled with care. Stop and the time limit each miss a path |
| Error handling and honest reporting | 15 | 11 | Errors are rarely swallowed. The log claims an action completed when it did not, and an internal state error reaches the user |
| Type, memory and compiler safety | 10 | 9 | No forced casts, one `try!`, 12 `@unchecked Sendable`, no build warnings |
| Structure, readability, dead code | 10 | 8 | Clear names and useful comments. `Coordinator.swift` is 2,282 lines, with a little dead code |
| Regression protection for risky paths | 15 | 11 | 572 tests ran. Stop with an open card, time limit against an uncooperative agent, and name limits have no outcome test |
| **Total** | **100** | **72** | |

## 3. Areas inspected

- **Read in full:** Coordinator, TurnQueue, DeadlineScheduler, Store, EditConflict, ShadowBridge, Gateway, HTTPConnection, ManagedProcess, and the ACP, app-server, Pi, Grok Bot and action sessions.
- **Read in part:** AppModel, ModelScheduler, InferenceProvider, MCPClient.
- **Also checked:** package manifest, selected tests and fixtures, and counts of unsafe constructs.

## 4. Evidence collected

- Baseline build: succeeded with 0 warnings.
- Baseline suite: 483 tests ran with 1 failure, and a second set of 89 passed.
- The failure is `activityShowsSandboxedCommandsAndBlanketAccessDeclines`. It is a test assumption, not a product fault. The code shortens the folder shown to 300 characters and the test expects the full path. The review folder made that path about 342 characters. After the harness moved to a short path, the test passed in three reruns of its group (16 tests each). The full suite had not been rerun when I finished.
- A standalone program linked to the built `ShadowCodeKit`, with an isolated home and the project's scripted agent, reproduced C1 to C7. C8 is a code trace.

## 5. Confirmed deficiencies

| ID | Severity | Location | Defect |
|---|---|---|---|
| PSE-C1 | P1 | `Coordinator.swift:309-318` | Duplicating a room with a name near 80 characters loops forever |
| PSE-C2 | P1 | `Coordinator.swift:1050-1070`, `1463-1484` | Stop with an open approval card leaves a dead card or reports a failure |
| PSE-C3 | P1 | `Coordinator.swift:992-1048`, `1613-1635` | Retry blocks an approved action that never finished and says it completed |
| PSE-C4 | P2 | `Coordinator.swift:1524-1536` | After the time limit, an agent that ignores cancel blocks its queue |
| PSE-C5 | P2 | `Coordinator.swift:820-842` | Regenerating a reply that made an approved edit auto-denies the same edit |
| PSE-C6 | P2 | `EditConflict.swift:222-245` | An edit built on another agent's applied edit is shown as a conflict |
| PSE-C7 | P3 | `Coordinator.swift:2039-2041` | "Remember" fails on messages older than the latest 500 |
| PSE-C8 | P3 | `GrokBotSession.swift:72` | Messages to Grok Bot are cut at 20,000 characters without notice |

All files are under `macos/Sources/ShadowCodeKit`.

### PSE-C1. Duplicating a long-named room hangs the coordinator (P1, reliability)

- **Reproduce:** create a room with an 80-character name and duplicate it.
- **Expected:** a copy with a shortened, unique name.
- **Actual:** the call was still running after 5 seconds and had used 4 seconds of CPU. A name of 75 to 79 characters reaches the same loop on a later copy.
- **Impact:** the coordinator is an actor, so sending, stopping and quitting all wait behind it. The user must force quit.
- **Root cause:** the number is added and then the whole string is cut to 80 characters. The number is cut off, so every candidate is identical and already taken.
- **Smallest fix:** shorten the base name to leave room for the suffix, then add the suffix.
- **Regression test:** duplicate rooms with 74, 75, 79 and 80 character names three times each. Expect unique names within the limit.

### PSE-C2. Stop with an approval card open (P1, workflow)

- **Reproduce:** ask an agent for an edit, wait for the card, then press Stop. The result depends on how the agent ends its turn.

| Agent's reply to Stop | Task | Card |
|---|---|---|
| Reports "cancelled", as the protocol asks | Stopped | Still pending. Approve and Deny both fail with "A task can't go from Stopped to Running." It was still pending 3 seconds after its expiry time |
| Ends the turn normally | **Failed**, with "A task can't go from Waiting for approval to Done." in the room | Expired |

- **Expected:** the task is Stopped and the card is gone. The comment above `stop` says pending approvals expire, and the user guide says so for a stopped session.
- **Impact:** the dead card counts in the inbox, sidebar and "waiting for you" status until the app is relaunched. The other outcome shows a false failure. No file was written in either case.
- **Root cause:** `stop` hands a nil answer to the waiting request but never expires the stored card. The request's own expiry timer is cancelled at the same moment. The normal finish path then assumes the task is already back in Running and ignores that the user asked to stop. `budgetExceeded` does expire the cards, so the two paths have drifted.
- **Smallest fix:** in `stop`, expire the task's cards in the store before resuming the waiter. When a turn finishes for a task in `stopRequested`, record Stopped whatever reason the agent gave.
- **Regression test:** both agent behaviours above. Expect Stopped, no pending cards and no error message. An existing test stops a task with an open card but checks nothing afterwards (`ActivityAndMemoryTests.swift:23`).

### PSE-C3. Retry confuses approval with completion (P1, incorrect result)

- **Reproduce:** approve an edit, have the agent die before it writes the file, then press Retry.
- **Expected:** a new card, or the edit applied.
- **Actual:** no card appears. The edit is denied automatically and the file is still missing. The task ends as Done. Activity says "Skipped duplicate action already completed before interruption".
- **Impact:** the user's approved change is lost and the record says it happened. By the same code, a command that was approved in a failed attempt, such as running the tests, can't be approved again on Retry.
- **Root cause:** the check compares the new request with every *approved* request of earlier attempts. It does not check that the action completed. The recovery note tells the agent the same thing.
- **Refutation attempted:** the block is intended for actions that did complete, and a test covers that case. Nothing covers approved but unfinished work.
- **Smallest fix:** skip automatically only when completion is proven, which for an edit means the file already contains the approved text. Otherwise show the card with a note that an earlier attempt was approved. Change the recovery note to match.
- **Regression test:** agent dies after approval and before writing. Retry must show a card, and approving it must write the file. Keep the existing completed-duplicate test.

### PSE-C4. Time limit does not release an uncooperative agent (P2, reliability)

- **Reproduce:** give a task a 2-second limit and an agent that ignores cancel. Send the same agent another message.
- **Actual:** the first task failed at 2 seconds. The next message was still queued 25 seconds later, and pressing Stop on the failed task did not help. When the user pressed Stop on a running task instead, the next message succeeded.
- **Root cause:** `stop` schedules `abandon` after 10 seconds. `budgetExceeded` does not. The turn and token limits also only ask the agent to cancel (`Coordinator.swift:1437` and `1453`).
- **Impact:** that agent's queue is blocked and its process keeps running until relaunch.
- **Smallest fix:** schedule the same 10-second `abandon` fallback from all three limits.
- **Regression test:** the reproduction above, expecting the second message to finish.

### PSE-C5. Regenerate is treated as an interrupted retry (P2, incorrect result)

- **Reproduce:** approve an edit, remove the file, then regenerate the reply.
- **Actual:** no card. The agent is told the request was denied, and Activity claims the action was completed "before interruption". Nothing was interrupted.
- **Root cause:** `regenerate` sets `dependencies: [old.id]`, which marks the new task as a retry.
- **Smallest fix:** do not record the old reply as a dependency. The `revisionOf` field already links them. PSE-C3's fix alone reduces the harm but leaves the misleading prompt.
- **Regression test:** regenerate a reply with an approved edit and expect a normal card.

### PSE-C6. False edit conflicts for sequential work (P2, workflow)

- **Reproduce:** Ada changes a line from version 1 to 2, which is approved and applied. Bob then proposes version 2 to 3.
- **Expected:** an ordinary card. Bob has built on Ada's work.
- **Actual:** a conflict is reported while Bob's edit is pending, and again after it is approved. The base shown is the outdated version 1.
- **Impact:** false warnings in the product's main multi-agent feature. People learn to ignore them.
- **Root cause:** the detector compares each agent's latest proposal without checking whether the later one started from the earlier one's result.
- **Smallest fix:** skip a pair when the earlier edit is approved and the later edit's original text equals the earlier edit's new text.
- **Regression test:** sequential edits give no conflict. Two edits from the same original still do.

### PSE-C7. "Remember" fails on older messages (P3)

- **Reproduce:** in a room with more than 500 later messages, remember the first one. The transcript showed all 512 messages, including that one. The action answered "That message is gone."
- **Root cause:** `remember` searches a default page of 500 messages.
- **Smallest fix:** load the message by ID and check its room. **Test:** the reproduction above.

### PSE-C8. Grok Bot messages are silently shortened (P3)

- **Trace:** a message may have 32,000 characters (`PathGuard.swift:80`). The request body sends only the first 20,000. Nothing tells the user or the agent.
- **Smallest fix:** refuse a longer message with a clear explanation, or send it all if the service allows it. **Test:** a 25,000-character message must be complete or refused.

## 6. Concerns needing verification

- `serverRequest/resolved` in the app-server session does not withdraw its card, although a comment says it does. I did not reproduce a visible effect.
- `deleteModel` has no check that the model is in use.

## 7. Preferences and P4 enhancements

- `OpenInterpreterTests.swift:257` fails when the temporary folder path is longer than 300 characters. Apply the same limit in the expected text.
- `removeWorkspace` (`Coordinator.swift:237`) has no caller. If it is kept, `Store.deleteWorkspace` should also remove conflict-resolution records.
- The version "3.0.1" is written by hand in the agent handshake. Read it from the bundle.
- `searchMessages` ignores case only for basic Latin letters, unlike search elsewhere.
- `Coordinator.swift` holds several jobs. Splitting it for size alone has no proven benefit. Giving Stop, the limits and shutdown **one** shared "end this turn" routine does, because C2 and C4 both come from those paths drifting apart.

## 8. Required tests

1. The regression tests listed for PSE-C1 to C8.
2. A table test that ends a task by Stop, time limit, turn limit, token limit and quit, each with and without an open card, against cooperative and uncooperative agents. It should check the task state, the cards, the queue and the process.
3. A full suite with no failures.

## 9. Unverified areas

- I did not read SQLite.swift, NanobotGate, GuardedFileReplace, WebFetcher, RuntimeInstall, ModelDownloader or most views.
- I took no memory or CPU measurements.
- Out of scope: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review by a person, and first-time human users.

## 10. Initial release recommendation

**Reject this baseline.** Correct PSE-C1 to C6, add the tests and get a clean full suite. The fixes are contained, and I expect a much higher score once they are proven.
