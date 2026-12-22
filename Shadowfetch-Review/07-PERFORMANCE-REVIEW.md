# Performance review · ShadowCode for Mac

Reviewer 06, Marcus Chen, Performance Engineering Lead. Round 1, 22 December 2026, commit 92eb5ffc.

## 1. Executive summary

**Score: 81/100.** ShadowCode starts quickly, does not poll when idle and stays under 190 MiB with a 10,000-message room. I found no P0, P1 or P2 in my area. There are five P3 defects.

The known "10,000-message stall" is mislabelled. In 18 fills of the real test app, one-off stalls over 50 ms appeared at every history size. The worst was 95 ms at 1,000 messages and 75 ms at 10,000. The database took under 0.5 ms in every measured slow send. The time went to the main thread before the send could resume. Shortening history alone will not fix it.

Is the hardware used as efficiently as reasonably possible? At rest, yes. In long rooms, no: Find, streaming replies and room refreshes all redo work already done.

## 2. Criteria and initial score

These criteria are locked for later rounds.

| Criterion | Weight | Score | Why |
|---|---:|---:|---|
| Launch and idle cost | 15 | 14 | App start-up step took 263 to 627 ms on a busy Mac. No app-wide polling found |
| Main-thread responsiveness | 25 | 18 | PERF-C1, C2 and C3 |
| Large rooms and database | 20 | 15 | PERF-C4 and C5. Message queries are indexed |
| Memory | 10 | 9 | 149 to 161 MiB peak for an empty room, 178 to 188 MiB with 10,000 short messages |
| Background and network work | 10 | 9 | Database work is off the main thread and the resource timer stops when hidden |
| Installed size | 10 | 8 | 44 MB test bundle. Symbols make up 9.5 MB |
| Repeatable performance evidence | 10 | 8 | Good real-window probe, but its fixture messages are about 10 characters long |

Scope note: no criterion depended on a check the owner removed, so no weight was moved.

## 3. Areas inspected

Launch, room loading and refresh, conversation view, Find, Markdown, streaming, the store and its indexes, approvals, timers, Quick Chat, session context and the packaged bundle.

## 4. Evidence collected

All runs were on one Apple silicon Mac mini with 24 GB, macOS 27.3. Other reviewers were using it, with load averages of 4 to 9. Small differences are therefore noise.

**Real test app, 230 sends into a room** (`room-quit.py --count 230 --measure`, sizes interleaved, six fills each):

| Earlier messages | Fills with a send over 50 ms | Worst send | Median time to settle | Peak memory |
|---:|---:|---:|---:|---:|
| 0 | 1 of 6 | 52 ms | 44 ms | 149–161 MiB |
| 1,000 | 5 of 6 | 95 ms | 38 ms | 151–159 MiB |
| 10,000 | 4 of 6 | 75 ms | 87 ms (48–123) | 178–188 MiB |

**Other checks**

- Profile of one 10,000-message run: the main thread was mostly waiting. The rest was largely layout and drawing. No app function stood out.
- Find scan, 10,000 messages, seven samples: 15 ms at 400 characters each and 45 ms at 1,500, with no match.
- Streaming, the product's Markdown view, one added token, two runs: 14 ms at 32 KB, 20 to 24 ms at 64 KB, 42 to 47 ms at 128 KB.
- Approvals, product table definition with 40 KB diffs, 15 samples: see PERF-C4.
- Synthetic 10,000-row list: 20 ms per whole-list update, against 2 ms at 1,000.
- Start-up integrity check, synthetic database: 5 ms at 13 MB, 27 ms at 68 MB, 108 ms at 274 MB.
- Coordinator's baseline: 89 app tests passed. The 483 kit tests had one failure, in the Open Interpreter activity test, which is outside my area.

**Disclosure.** While setting up a time-ordered profile, Apple's tracing tool started the installed ShadowCode instead of the test bundle. That broke the review's rules. The app ran for about 20 seconds with an isolated home and data folder. That folder's database had no rooms, messages or agents. A second, suspended copy was confirmed as mine and stopped. I did not check the real profile or Keychain. That trace is not used as evidence, and I did not repeat the method.

## 5. Confirmed deficiencies

| ID | Severity | Defect |
|---|---|---|
| PERF-C1 | P3 | One main-thread stall of 50 to 95 ms when a room starts filling, at any history size |
| PERF-C2 | P3 | Find rescans the whole conversation about four times per keystroke on the main thread |
| PERF-C3 | P3 | Each streaming update redraws the entire reply |
| PERF-C4 | P3 | Approval lookups read the whole table, including stored diffs |
| PERF-C5 | P3 | Any change reloads the entire conversation |

### PERF-C1 · Stall as a room starts filling

- **Category and place:** Main-thread responsiveness. `macos/Sources/ShadowCodeApp/Model/AppModel.swift:512-530` publishes the room and `Views/RoomView.swift:200-268` draws it.
- **Reproduce:** Run the probe above with `--history 1000`.
- **Expected:** No send waits more than 50 ms, the limit the project's own probe uses.
- **Actual:** 10 of 18 fills went over it, usually once or twice.
- **Impact:** A brief hitch when a busy room opens. Nothing is lost.
- **Root cause:** Partly known. The delay is always in returning to the main thread, never in the database. It comes in the first sends at 0 and 1,000 messages, and mostly around sends 40 to 50 at 10,000, when loading takes longer. This fits the first full layout of the room, but I have not proved which view is responsible.
- **Smallest correction:** Add timing marks around the first publish and first layout, then fix the view they identify. Do not shorten history on this evidence.
- **Regression test:** Six probe fills each at 0, 1,000 and 10,000 messages, with no send over 50 ms on a quiet Mac.

### PERF-C2 · Find repeats its scan

- **Category and place:** Main-thread responsiveness. `Views/RoomView.swift:121-125`, used at lines 136 to 142 and 151.
- **Reproduce:** Search a long room for text that is not there.
- **Expected:** One scan per change of query.
- **Actual:** `matches` is a computed property. With no match, the label, both buttons and the change handler each scan again.
- **Impact:** Four scans come to about 60 ms per keystroke at 400 characters per message and 180 ms at 1,500. These totals are calculated from the measured single scan. At 1,000 messages the cost is about a tenth of that.
- **Root cause:** Results are not stored.
- **Smallest correction:** Compute matching IDs once when the query or messages change, keep them in state, and wait briefly between keystrokes.
- **Regression test:** Count scans per query change and require one.

### PERF-C3 · Streaming redraws the whole reply

- **Category and place:** Main-thread responsiveness. `Views/MarkdownView.swift:13`. `ShadowCodeKit/Coordinator/Coordinator.swift:1405-1420` sends the full text up to every 33 ms.
- **Reproduce:** Stream a reply longer than 64 KB.
- **Expected:** Finished paragraphs are not laid out again.
- **Actual:** At 128 KB one update costs 42 to 47 ms, longer than the 33 ms between updates. Parsing is at most 1.6 ms of that. Layout is the rest.
- **Impact:** Typing and scrolling get slower during very long replies. Replies under 8 KB cost about 4 ms and are fine.
- **Root cause:** Every block is rebuilt from the full text and identified only by position.
- **Smallest correction:** Make each block an equatable view so unchanged blocks are skipped. Slow the updates for very long replies if that is not enough.
- **Regression test:** One token added to a 128 KB reply takes under 16 ms at the median.

### PERF-C4 · Approval lookups have no index

- **Category and place:** Database. `ShadowCodeKit/Persistence/Store.swift:46` (table), 1341 and 1353 (queries).
- **Reproduce:** Ask SQLite for the query plan. It reports a scan of `approvals`.
- **Expected:** A lookup by task or pending state does not grow with history.
- **Actual:** Rows are kept until their room is deleted. The pending-list query took 12 ms with 1,000 approvals (39 MB) and 51 ms with 5,000 (195 MB). With two indexes it took 1.6 to 1.9 ms.
- **Impact:** A slowly growing cost, off the main thread.
- **Root cause:** Only the ID is indexed, and large diffs sit in the scanned rows.
- **Smallest correction:** Add indexes on `task_id` and on `(state, created_at)` in a migration.
- **Regression test:** Require both query plans to use an index.

### PERF-C5 · Every change reloads the whole conversation

- **Category and place:** Large rooms. `Model/AppModel.swift:512-530`, called by the refresh loop at 620-643. Quick Chat at line 785 also reads a full transcript to keep six messages.
- **Reproduce:** Compare settle times at 0 and 10,000 messages in section 4.
- **Expected:** Adding one message costs about the same in any room.
- **Actual:** Messages, tasks, tools, conflicts and memories are all read again. Settle time doubled and peak memory rose by about 27 MiB, with messages of only about 10 characters.
- **Impact:** Extra work in long rooms. The refresh loop pauses between loads, which keeps it modest.
- **Root cause:** The refresh has no "changed since" read.
- **Smallest correction:** Load only the changed rows, or limit Quick Chat's query first as the low-risk step.
- **Regression test:** One new message in a 10,000-message room reads a bounded number of rows.

## 6. Concerns needing verification

- **Realistic long rooms.** The probe's messages are about 10 characters. Real replies are far longer, so 10,000-message figures here are best cases. This is my top concern.
- A new agent session loads every earlier message to build at most 12,000 characters of context (`Coordinator.swift:1296`). I did not time it.

## 7. Preferences and P4 enhancements

- Strip local symbols from the release app and keep a separate symbol file for crash reports. On the test build this cut the program from 17.6 to 8.1 MB, or about 1.3 MB compressed.
- Considered and rejected: changing the start-up integrity check. It protects data and costs about 27 ms at 68 MB.

## 8. Required tests

1. The PERF-C1 probe matrix with 1,000-character messages added.
2. The regression tests for PERF-C2 to C5.

## 9. Unverified areas

- Energy use over a full day and memory over a multi-hour session.
- The exact view behind PERF-C1.
- The local model helper's speed and memory.
- Start-up in a normal release build. My figures come from the instrumented test bundle.

Out of scope: microphones and cameras, live broadcasts, paid providers and accounts, a clean second Mac, older Macs, drive removal, power loss, spoken VoiceOver review and first-time users.

## 10. Initial release recommendation

**Not yet at the 95 minimum.** Nothing in my area is severe enough to block release on its own. Fix PERF-C2 and C4 first because they are small and certain. Then find the view behind PERF-C1.
