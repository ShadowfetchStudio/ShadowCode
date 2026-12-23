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

## Round 2 (final)

22 December 2026, commit 9ab34eae. Same criteria and weights.

**Score: 87/100** (Round 1: 81). No P0, P1 or P2 in my area. Two P3 corrections are still open by plan, and I found three more P3 defects. Two of those three came from corrections in this review.

| Criterion | Weight | Round 1 | Round 2 | Why |
|---|---:|---:|---:|---|
| Launch and idle cost | 15 | 14 | 14 | The app's start step took 230 to 260 ms for a new library. The new lock and start check add almost nothing |
| Main-thread responsiveness | 25 | 18 | 21 | Find and long prose replies are fixed. SC-048 is open, and long code blocks got slower |
| Large rooms and database | 20 | 15 | 16 | Approval lookups are fixed. SC-052 is open, and some searches now hold up the library |
| Memory | 10 | 9 | 8 | Checking a 2.5 GB file takes 2.4 GB of memory |
| Background and network work | 10 | 9 | 10 | No new polling. The session read I was unsure about takes about 13 ms in a 10,000-message room |
| Installed size | 10 | 8 | 10 | 42 MB. The only deduction was for symbols, which I had listed as a P4 idea, and those cost nothing |
| Repeatable performance evidence | 10 | 8 | 8 | See the deductions |

### Remaining deductions

| Points | Reason | What would restore them |
|---:|---|---|
| 1 | Time to a usable window in an ordinary release build is unmeasured | That measurement on a quiet Mac |
| 2 | SC-048: the cause of the stall is unproven, and this version was not measured with earlier messages in the room | Six fills each at 1,000 and 10,000 messages with none over 50 ms, or the cause found and fixed |
| 2 | PERF-C6: a long code block is redrawn whole | Correct it |
| 2 | SC-052: the room reads every message on any change | Read only the changed rows |
| 2 | PERF-C7: searches with accents or other alphabets are slow and block the library | Correct it |
| 2 | PERF-C8: file checks keep the whole file in memory | Correct it |
| 2 | The room probe still uses messages of about 10 characters, and its final run had no earlier messages | Add 1,000-character messages and the two history sizes |

No points are held for owner decisions or because GitHub has not run this version.

### Results for my assigned corrections

The 75 tests I selected passed. My timings come from optimized builds of the old and new code, run in turn at a load of 5 to 7.

| ID | Result | Evidence |
|---|---|---|
| SC-009 | VERIFIED | All four tests passed. At 8 GB there is no recommendation and no Download button. 16, 18, 24 and 32 GB keep the model |
| SC-048 | NOT DONE | No fix was made. In the coordinator's final probe, 6 of 6 fills stayed under 50 ms (worst 34 ms), but only in an empty room. Round 1 saw most stalls at 1,000 and 10,000 messages |
| SC-049 | VERIFIED | One scan per change. The main thread was never away for more than 2.1 ms during a 39 ms scan of 10,000 messages |
| SC-050 | VERIFIED | One word added to a 128 KB prose reply: 30.9 ms before, 3.0 ms now. The nearby case it misses is PERF-C6 |
| SC-051 | VERIFIED | With 5,000 stored approvals (195 MB): 39.9 ms before, 0.07 ms now. The first start after the update took about 50 ms longer, once |
| SC-052 | NOT DONE | The first step works: Quick Chat's read went from 15.4 ms to 0.03 ms. The room still reads all messages, 13 ms for 10,000, off the main thread |
| SC-080, cost | VERIFIED | Each check took 0.2 ms for one 20 KB file, 6 ms for 50 such files and 25 ms for one 64 MB file. Twenty 64 MB files took 0.55 s. It runs off the main thread and off the coordinator |
| SC-083, cost | VERIFIED | 0.01 ms for the released app and 1 ms for a test copy with its own library |
| SC-092, cost | VERIFIED | 0.03 ms to take the lock and 0.02 ms to be refused. It does not wait or poll |

### New defects

**PERF-C6 · P3 · A long code block is redrawn whole on every update, and more slowly than before**

- **Place:** `Views/MarkdownView.swift`, `CodeBlockView` and `SyntaxHighlighter`.
- **What happens:** SC-050 skips finished blocks, but a code block is one block. Each update colours and lays out all of it.
- **Evidence:** One word added to a 32 KB block (about 480 lines) took 42 ms before and 52 to 58 ms now. At 16 KB it went from about 22 to 27 ms. Updates can arrive every 33 ms. Putting the system colours back was faster in all seven paired runs at 32 KB, usually by about 20%, so the SC-035 colours cause the added time.
- **Smallest correction:** Send updates less often while a long block grows, or colour it only when it is finished.
- **Regression test:** The existing long-reply test, with one 32 KB code block.

**PERF-C7 · P3 · Search Everything is about 130 times slower for words with accents or other alphabets**

- **Place:** `Persistence/SQLite.swift`, `contains_text`, used by `Store.searchMessages`. Caused by the SC-059 correction.
- **What happens:** The search runs on the store that also saves, so every save waits for it. Each pause in typing can start another search.
- **Evidence:** 10,000 messages of 1,000 characters. An English word took 6 to 9 ms, "naïve" 0.8 s and Russian or Japanese words 1.2 s. The old code took 6 ms but missed some matches. A draft save started during the search waited 0.8 to 1.2 s.
- **Smallest correction:** Compare through `NSString`, which took 3.5 instead of 73 microseconds per message with the same option. Better still, also use the display reader's connection.
- **Regression test:** Search a 10,000-message library for a non-English word and save a draft at the same time, with a limit on both.

**PERF-C8 · P3, older fault · Checking a file's checksum keeps the whole file in memory**

- **Place:** `Coordinator/AppPaths.swift`, `FileHash.sha256`.
- **What happens:** The file is read in 8 MB pieces, but the pieces are not released until the end. This happens after each model download, on Macs that may have only 16 GB. SC-080 now uses the same code.
- **Evidence:** A 2.5 GB file raised memory from 2 to 2,393 MiB. With each piece in an `autoreleasepool`, the peak was 11 MiB and the time and checksum did not get worse. The SC-080 check of twenty 64 MB files added about 1 GB.
- **Smallest correction:** That `autoreleasepool`.
- **Regression test:** Check a large sparse file and limit the memory added.

### Not checked

- The room probe with 1,000 or 10,000 earlier messages, and with realistic message lengths, on this version.
- Time to a usable window in an ordinary release build.
- Energy over a day, memory over several hours, and the local model helper's speed.
- The lock and file checks on network drives.

### Recommendation

**Conditional.** Nothing in my area blocks release. Correct PERF-C7 and PERF-C8 first, because both are small and the first came from this review. Then PERF-C6. The score stays below the 95 minimum until SC-048 and SC-052 are closed too.

## After Round 2

23 December 2026, commit b2a26cc3. Same criteria and weights.

**Score: 95/100** (Round 1: 81, Round 2: 87). The three corrections work as speed and memory corrections. SC-105 also makes the search miss whole words in Burmese and a few other languages, so **it needs one more change before release**.

### Results

Optimized builds of the old and new code, run in turn, load 6 to 9.

| ID | Result | Evidence |
|---|---|---|
| SC-105, speed (PERF-C7) | VERIFIED | Typing a Russian word in a library of 10,000 messages: the last result came about 10 s after the last key before, 0.26 to 0.49 s now. A draft save waited 119 to 294 ms before, at most 1.4 ms now |
| SC-105, results | REOPENED | PERF-C9. Accents, capitals, combining forms, whole emoji and the other large alphabets give the same results as before |
| SC-105, fresh data | VERIFIED | 500 messages were found straight after they were saved, 200 of them while another task kept writing |
| SC-106 (PERF-C8) | VERIFIED | A 2,500 MB file took 2.4 GB of memory before, 4 MB now. The checksums are right |
| SC-107 (PERF-C6) | VERIFIED | One more word in a 32 KB code block: 112 to 131 ms of processor time before, 23 to 27 ms now. Stopped, failed and finished replies end up coloured |
| Room probe | VERIFIED | It can now fill a room with 1,000 or 10,000 earlier messages of real length |
| SC-048 | NOT FIXED, now P4 | With 1,000 earlier messages, 1 of 6 fills passed 50 ms (51 ms). With 10,000, 2 of 6 did (worst 56 ms) |
| SC-052 | NOT DONE, now P4 | A full read of 10,000 messages of 1,000 characters takes 13 ms, off the main thread |

**Would a customer notice SC-048 or SC-052?** No. I sent messages one at a time, as a person does. In a room of 10,000 messages the longest wait after each was 32 to 40 ms at the median and 58 ms at worst. With 1,000 messages it was at most 27 ms. Neither should hold a release.

### New defects

**PERF-C9 · P3 · Search Everything misses whole words in Burmese, Kannada and Sinhala**

- **Place:** `Persistence/SQLite.swift`, `contains_text`. Caused by SC-105.
- **Reproduce:** Save "ရန်ကုန်မြို့" (Yangon city) and search for "ရန်ကုန်" (Yangon). The version before found it. This one says nothing matches.
- **Cause:** `NSString` refuses a match that ends inside a joined letter group.
- **Smallest correction:** When nothing is found, search again with `.literal` added. In a small program this found all the Burmese cases again and stayed about four times faster than the old search.
- **Regression test:** That pair of words.
- **Points:** None here, because it is about right results and not speed.

**PERF-C10 · P4 · Approval cards and long rooms now wait for a running search.** Reading the approval list took 221 to 439 ms during such a search, against under 1 ms before. Caused by SC-105.

**PERF-C11 · P4 · An unfinished code block can lose its colour once.** This can happen when someone leaves a room and returns while the block is still arriving. Otherwise colour never came and went, with replies sent one letter at a time.

### Score by criterion

| Criterion | Weight | Round 1 | Round 2 | Now | Why it changed |
|---|---:|---:|---:|---:|---|
| Launch and idle cost | 15 | 14 | 14 | 14 | Not measured again |
| Main-thread responsiveness | 25 | 18 | 21 | 23 | Code blocks cost about a fifth. SC-048 was measured with real rooms and is small |
| Large rooms and database | 20 | 15 | 16 | 18 | The slow search no longer holds up saving. SC-052 is small at real message lengths |
| Memory | 10 | 9 | 8 | 10 | PERF-C8 fixed |
| Background and network work | 10 | 9 | 10 | 10 | Not measured again |
| Installed size | 10 | 8 | 10 | 10 | Not measured again |
| Repeatable performance evidence | 10 | 8 | 8 | 10 | The probe now covers both room sizes and real message lengths |
| **Total** | **100** | **81** | **87** | **95** | |

### Remaining deductions

| Points | Reason | Can work in this code remove it? |
|---:|---|---|
| 1 | Time to a usable window in an ordinary release build is unmeasured | It needs a measurement on a quiet Mac. A start mark in the code would make it repeatable |
| 1 | SC-048: some fills still pass 50 ms | Yes, but the gain is uncertain. Make the message row lighter, starting with its menu. Then six fills at each size with none over 50 ms |
| 1 | PERF-C6, the rest: a 64 KB block still takes 48 ms for each word, and 183 to 198 ms once when it ends | Yes. Update long blocks less often, or lay them out in parts |
| 1 | SC-052: every message is still read on any change | Yes, but not with a small change. Read only the changed rows |
| 1 | PERF-C10 | Yes. Give the search its own reader, or drop a search that a newer letter has replaced |

Two of the points returned are judgements: one each for SC-048 and SC-052. Nothing in that code changed. In Round 2 their effect with messages of real length was unknown, and now it is measured.

### Not checked

A real model download, a day of use, and the installed app. The Mac was not quiet: the load was mostly between 6 and 9.

Out of scope, by the owner's decision: paid accounts, other Macs, power loss, and tests with people.

### Recommendation

**Conditional.** Correct PERF-C9, then approve. The other open items can wait.

### PERF-C9 checked again

Commit e1c34487, in the merged version c1f279d4. **VERIFIED.** This replaces "REOPENED" and the recommendation above.

- The search finds the Burmese, Tamil and Khmer cases again, and the Kannada and Sinhala words as they are normally typed. The project's 21 storage and search tests passed, with a new one for this.
- I repeated the comparison of every alphabet. Only historic letters, musical signs and a few Hindi pieces that begin inside a word still differ from the old search.
- A search that finds nothing costs 1.5 to 1.8 times as much as with one comparison. It is still four to five times faster than before SC-105.
- **PERF-C12 · P4 · new:** a few Kannada and Sinhala words are missed when the message and the search use different forms of the same letter, one composed and one decomposed. Bringing both to the composed form should correct it. I did not try that.
- PERF-C10 and PERF-C11 stay open as P4. The wait in PERF-C10 gets longer by about the same factor.

**Score: 95/100, unchanged.** PERF-C9 had cost no points. The five deductions above remain.

**Recommendation: approve.** Nothing open in this area is above P4.
