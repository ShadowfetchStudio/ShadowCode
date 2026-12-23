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

## Final review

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

### Note from the records officer

Two of her three corrections to the records were made after she wrote this. File 17 now has the current scores, and Product's reading of the texts in `a6832dfc` is recorded in file 10. The third, the statement about who verified what, stands in file 13. She has not scored again.

**Later the same day.** This review and `20-FINAL-RELEASE-DECISION.md` describe `ef06da3b`, and both stay provisional. What has changed since:

- The complete check of `ef06da3b` passed every step.
- The code then changed, up to `8a129e64`, and is changing once more. By her own condition, the complete check starts again.
- Five more P2s were found, corrected and verified. She has not seen them.
- The weighted total is 96.625, not 96.725. The CTO is at 94.5, so her condition "Every reviewer at least 95" is no longer met.
- Her second new finding is corrected as CX-R4-2. Support checked it by reading.
- The test that could hang has a time limit now.
