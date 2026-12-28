## Remaining for 1300

Prioritize the complete regression gate, the signed local test archive, the independent rechecks in [the register](13-DEFECT-REGISTER.md) and a new eleven-seat board. Test recovery after abrupt termination at the starter room and Keychain boundaries. Verify accessibility of links embedded in longer paragraphs, real focus and speech. Check the smaller setup size in a running window. Investigate the portable entry chunk size with a user-visible loading measurement before splitting it. Preserve the previous 50 ms outliers and require the original measured matrix, registration, qualification, three clean passes and eight active hours. The blocked external, manual and minimum-platform checks remain separate. No external upload, installation or production change is authorized by the review.

---

# 1299 · Pending work

Address incomplete draft saves first, then ownership and migration, missing branch context, consent, recovery and workflow failures. Retain the original method coverage and deadline for the session lifetime test. Check each confirmed observation against the [register](13-DEFECT-REGISTER.md). Keep requests for new features separate from release blockers. Additional physical, provider, platform, archive, independent and hosted checks remain unverified.

---

# ShadowCode · 25 December 2026 · remaining work

**17 newly confirmed** (P0 1, P1 2, P2 11, P3 3). Corrections implemented for 17. Independent verification supports 17 completed corrections within the scope in [record 13](13-DEFECT-REGISTER.md). All are local results. New open P0 0, P1 0, P2 0, P3 0. No P4 proposal counted as a defect.

The intake register lists zero open P0–P2, fourteen P3 (four numbered and ten unnumbered) and ten numbered P4 plus other proposals. See [the reconciliation](19-REMAINING-IMPROVEMENTS.md) before interpreting the older count of 14. Keep those dispositions until their original acceptance steps are met. SC-142 stays closed by owner direction. SC-138 and SC-048 still lack closure evidence.

1. Trace main-thread layout and SQLite checkpoint times per send while opening a 10,000-message room and sending immediately. Use per-send data to isolate initial layout in the first 50 sends. The four hard-limit logging trials did not correlate any long send with a checkpoint. Retain the 50 ms limit and all queue and write invariants. The two-second diagnostic wait must stay outside production.
2. For SC-138 require three successive complete, nonempty summaries in each style on one release commit and the recorded acceptance. Capture process termination and exit stacks on the first missing summary. This review does not establish a root cause.
3. Check the migration alert and every original database and sidecar under abrupt death or a directory permission change. Review unmarked old temporary files manually. Never delete by prefix.
4. Run current-source CI, minimum OS and cross-platform compatibility, signed upgrade and rollback, permitted live providers including goose and Open Interpreter, and actual credential access on lock and restart. Check a complete first session and returning session with keyboard, VoiceOver, reduced motion, high contrast and long localized labels.
5. Resolve the prior register individually. Recheck cross-room search latency, syntax styling after reopen, and approval redaction timing. Repeat the full Crucible cycle and seek a new board decision on that exact candidate.

### Carry-forward evidence for ShadowCode

Independent source inspection at `88d1f88a` and 25 December run logs. The prior dashboard (00, lines 14–15), register (13) and remaining work (19) distinguish **14 numbered findings, four P3 and ten P4**, from ten additional unnumbered P3s and other unnumbered work. The table covers only the 14 IDs in `review-map.tsv`. SC-142 was already closed by owner direction. No change to prior dispositions is implied.

Log references use line numbers under `scratch/board25/logs`. B = `sc-baseline`, K = `sc-core1`, A1/S1 and A2/S2 = `sc-app1`/`sc-shipped1` and `sc-app2`/`sc-shipped2`. A pass here applies to the named test only. These runs span revisions. The separate Rust reruns are documented below.

| Prior ID | Current implementation | Observed evidence and limits |
|---|---|---|
| SC-099 P3 | `native/core/tests/data_care.rs` 352, 382, 1001 call the file-only reader in `config.rs` 817–819. | Both restore cases passed with a synthetic process value distinct from the file fixtures. No process marker appeared in captured output. |
| SC-130 P3 | `ApprovalKeys.swift` 24–54, 148 and `InspectorView.swift` 234 recheck and track card positions, restarting the click delay. | `movingAnAncestorOrResizingACardRestartsClickDelay` passed B2083, A1 123, S1 109, A2 108, S2 109. No cross-OS click trial inferred. |
| SC-138 P3 | `AppTests.swift` 12–18 records the exit thread and stack. `shipped-style-tests.sh` 60–70 requires a passing summary. | **Cause unresolved.** B2765–76, `sc-model2` 53–54 and `sc-modelstyle2` 43–44 show summaries and exit records. The latter two are filtered. No evidence of three consecutive full checks of one release commit in both styles and written acceptance, as required by old 00 line 120. |
| SRE-C10 P3 | `ACPSession.swift` 210–215 cancels overflow before preview processing. | `burstBoundsOutstandingPermissions` passed B699, K636. The 60-request fixture asserts four cards and a cancellation. Peak memory was not measured. |
| SC-098 P4 | `terminals.rs` 169–183 clears the child environment and sets a private home and /bin/sh. `native_tools.rs` 400, `subagents.rs` 719 and `data_care.rs` 801 use text fixtures or suppress login PATH discovery per `login_path.rs` 18. | All four targeted legacy tests passed in isolated homes after two sandbox-denied attempts. No independent process trace was taken. |
| SC-048 P4 | `RoomView.swift` 277, 376–401 and `AppModel.swift` 132–135 skip unchanged rows and index tasks. | **Window latency unresolved.** `fillBehindAnApproval` in `sc-basebench` and `sc-afterbench` 6–10 logged zero sends above 50 ms across two 230- and two 500-send fills each, history 10,000. This Kit benchmark does not exercise the release window or measure its return delay. |
| SC-052 P4 | `Store.swift` 9–24, 925–959 caches one history, seeks appended rows, refreshes dirty IDs and reads the branch in the transaction. Full reads remain a fallback. | `conversationRefreshReadsOnlyChangedMessages` passed B1837, K1778. Covers appends, unchanged reads, edit/pin and deletion on a small fixture. |
| PERF-C10 P4 | `Coordinator.swift` 40–46, 1084 uses a separate search reader with display fallback. | `textSearchDoesNotShareTheDisplayQueue` passed B717, K654. Checks distinct readers. The old 10,000-message wait was not remeasured. |
| PERF-C11 P4 | `QuickChat.swift` 159 and `RoomView.swift` 405, 436 use saved completion and, in rooms, interruption state. | `codeIsColouredWhenItsBlockIsFinished` B2530 and `oneMoreWordInALongCodeBlockCostsLess` B2543 passed. Neither leaves and reopens the room mid-block. Direct reproduction pending. |
| PERF-C12 P4 | `SQLite.swift` 136–139 normalizes Kannada and Sinhala text and search terms to NFC. | `composedAndSplitVowelSignsMatchBothWays` passed B1839, K1780, testing both forms of one word per script. |
| PERF-C14 P4 | `Store.swift` 1470–1484 caches up to 2,048 byte-identical titles of at most 512 bytes after redaction leaves them unchanged. | `repeatedApprovalReadsKeepRedactingChangedTitles` passed B1851, K1792. Redaction checked. Original 1,000-approval timing remains unverified. |
| A11Y-R4-2 P4 | `Inks.swift` 66 lightens high-contrast dark code numbers. `InkTests.swift` 180–206 includes “42” and a 4.5 minimum. | `codeWordsReadOnTheirBlock` passed all four light/dark × contrast cases B2303, A1 359, S1 345. Separate failures below. |
| CX-R4-4 P4 | `AgentAdapter.swift` 262–263 explains that the edit did not happen and suggests the next request. | `theRoomSaysOnceThatShadowCodeDeclinedAndNobodyIsBlamed` B986, K923 and `aRequestForBlanketWriteAccessIsDeclinedAndLogged` B1402, K1343 passed. |
| CX-R4-5 P4 | `PiRPCSession.swift` 191 and `AppServerSession.swift` 272–276 emit refusals for unknown calls and empty or disabled commands. | `otherDialogsAreCancelledAndUnannouncedCallsRefused` B1478, K1419 and `commandsAreDeclinedUnlessAllowedAndThenShowTheExactCommand` B1406, K1347 passed with fixtures. No live provider trial inferred. |

Both A1 and S1 reported separate InkTests failures (461 and 447). The affected cases passed individually in `sc-model2` 23, `sc-modelstyle2` 13, `sc-tile2` 38 and `sc-tilestyle2` 13. At 19:35 EST A2/S2 had passed ApprovalKeyTests (148 and 149) and were still running. Read their terminal summaries and statuses separately before judging the entire candidate.

#### Targeted legacy reruns on 25 December

Six distinct cases passed. Raw logs and statuses are in `scratch/board25/r0kaszog6/<run>/`. The two SC-099 cases used a synthetic OPENAI_API_KEY marker. Each invocation used `env -i`, a new private working directory, HOME, CFFIXED_USER_HOME, TMPDIR, SHADOWCODE_HOME, /bin/sh and PATH=/usr/bin:/bin. The subagent fixture serves only 127.0.0.1 on an ephemeral port. The desktop command used a temporary profile with vendor agents disabled.

| ID | Run | Rust target and exact test |
|---|---|---|
| SC-099 | 0 | `data_care` · `a_scheduled_restore_finishes_at_the_next_start_after_backing_up_the_current_data` |
| SC-099 | 1 | `data_care` · `remote_pairing_comes_back_only_when_asked_for_and_switched_off` |
| SC-098 | 2b | `data_care` · `the_command_line_backs_up_restores_resets_and_repairs` |
| SC-098 | 3 | `native_tools` · `invalid_args_do_not_panic_and_truncation_is_visible` |
| SC-098 | 4 | `terminals` · `routes_open_type_read_and_close_terminals_per_view` (child and parent counted once) |
| SC-098 | 5b | `subagents` · `subagents_can_be_turned_off_and_nested_guidance_reaches_tool_results` |

Runs 2 and 5 first returned OS error 1 on the backup command and loopback bind. The same filters passed in fresh isolated directories on the approved retries outside the tool sandbox. All attempts are retained.

The 24 December debug binaries came from `scratch/shadowcode-sc142/rust-target`. Local Cargo dependency files, fingerprints, timestamps, `rust2.log`, `desktop.log` and `full-rust.log` tie the builds to the checkpoint. Checkpoint `f4e4d4d1` and candidate `88d1f88a` had clean and identical `native` tree `1b2e092356846b7faa47830cb253bebad0ba9260`, `src-tauri`, Cargo.toml and Cargo.lock. `r0kaszog6/provenance.json` records Git IDs, binary paths and SHA-256 digests. This evidence covers the six reused-binary cases only. No new Cargo build, full Rust suite or release certification was performed.


### Final update

| Check | Baseline | Candidate |
|---|---|---|
| Source | `2b883589` | `88d1f88a` |
| Weighted | 74.25 | 88.15 |
| Chair | 54 | 81 |
| Primary Mac tests | 973 listed, 936 passed, 37 skipped, 0 failed | 985 listed, 948 passed, 37 skipped, 0 failed |
| Shipped control style | See prior hosted run | 275 listed, 269 passed, 6 skipped, 0 failed |

A long room still misses the 50 ms return target. The historical early test exit remains unexplained. No candidate GitHub jobs, full legacy cross-platform suite, real provider matrix, physical Assistive Technology pass, clean upgrade or production distribution trial.

See [the final execution record](16-REGRESSION-REPORT.md) for later measurements and terminal summaries.

---

## Earlier board record

# Remaining improvements · ShadowCode for Mac

Updated on 24 December 2026, for `fc80c2c8`, version 3.0.2. No P0, P1 or P2 is open. The Chief closed SC-117 in the source. Nothing in this file has been done, except where it says so. All open items are also in the published 3.0.2.

**The Chief's rulings, for `7ad464d2`.** All fourteen open P3s may stay for the owner's own use, and so may the P4s: "All may stay." SC-138 may not simply stay open for a release. That no library copy exists until the format changes may stay as a stated limit. Three P3s should be corrected first. They are marked below. **Any of the six P3s from the CISO's check of SEC-C24 becomes P2 if a supported agent can use it to change files, run something or send data that the card doesn't show.** Someone must check that again whenever an agent's fixed version changes. Her three earlier "correct first" items are closed: requests that show only a title, commands that hold only the agent's own text, and CPO-C14.

**3.0.2 as published is NOT APPROVED FOR RELEASE. It was published by the owner's decision.** The Chief's conditional approval for the owner's own use, on the owner's own Mac with macOS 27 only, continues. Since the check of its first start it covers the published 3.0.2 too, with a new condition 10. `20-FINAL-RELEASE-DECISION.md` has her conditions. She rules on the most important P4s marked "new" one by one. The others fall under "All may stay". That was for `7ad464d2`. **For the next version** she wants the three marked P3s corrected: a text in the guide is no longer enough.

Where a reviewer gave a reason why an item may stay, it is used here. The other reasons are the records officer's summary of the evidence.

## Open P3

| ID | What | Why it may stay |
|---|---|---|
| SC-099 | Two Rust tests print `OPENAI_API_KEY` when it is set | Only developers run them, and only with that variable set. Nothing is sent and the Mac app is not affected. The one-line correction needs the owner's permission. **Until then, nobody should run those tests with the key set or share their output** |
| SRE-C10 | The 8 MB limit is for one card, but any number of cards can wait. 60 waiting requests took 549 MB | It needs a faulty or hostile agent that doesn't wait for answers. Stop still worked and saves stayed fast. The CISO, the CTO and the Chief agree that it can stay |
| SC-130 (SEC-C26), new | **Correct first.** Cards can move without a new pause for clicks: in a conversation shorter than the window, when the task strip, a banner or the message field changes height, when a card changes height, and for a moment on macOS 15 and 26. One click aimed at a card can reach its neighbour | By the CISO's reading it needs two or more waiting cards and a move of about a card's height just before the click. A second quick click is refused, and the keys are not affected. Since `56372a6c` a late try to reach the end can move the cards up to about 300 ms later. His correction: refuse a click when another card has come under the pointer within the pause |
| SC-138, new | The program that runs the app tests ended early twice, with no failure. The cause is unknown | The checks now refuse such a run. It did not come back in 20 repeats, `final29`, `final30` and `final31`. It was never seen in the app, and that is not excluded. If it is, Reliability says P2 or worse, and Product and Support must score again |
| No number | Two moves to one new name, or an added file and then a move onto it, give no warning, because nothing is there yet | Both moves are on the card. The Chief ruled P3, because a file's content can be lost. The CISO had said P4 |
| No number | An ACP move that names its target only among its places says "Also names", without a warning | ShadowCode can't know which file is the target. The Chief lets it stay |
| No number | OpenCode's `patch` tool: a move onto an existing file shows the new content, but not that it is a move or may replace a file | OpenCode offers the tool only for some models. The Chief ruled P3. It becomes P2 if a model that ShadowCode offers gets the tool |
| No number | If an agent sends a false old text with its own diff, the card shows it as sent | ShadowCode reads the file only when the agent leaves the old text out. The Chief ruled P3. She says that ShadowCode should compare it with the file |
| CISO | A path name that holds an object counts as shown: `{path, content, destination: {…}}`, also `dest`, `file`, `files`, and extra input inside a `files` entry | For this and the next five: the CISO knows of no supported agent that acts on what is hidden, and the Chief lets them stay |
| CISO | An extra field inside an `edits` entry is hidden, for an agent whose names ShadowCode doesn't know | As above |
| CISO | **Correct third.** If `command` is an object or a number and `args` is a list, only the arguments are shown, as if they were the command | As above. The Chief says that such a card shows something untrue and should only be deniable |
| CISO | **Correct second.** Extra input beside a change that the agent attached itself is hidden. QA counts the missing test for this as P4 | As above. Attaching the change is the protocol's normal form, so this gap is the easiest one to meet |
| CISO | A title over 200 characters is cut without a mark, and with no input the card says that the agent sent no details | As above |
| CISO | Right-to-left and invisible characters aren't marked on any card | As above. Older |

## Open P4

| ID | What | Why it may stay |
|---|---|---|
| SC-048 | Some message sends take up to 65 ms: in 5 of 18 fills with 1,000 earlier messages, and in 9 of 18 with 10,000 | It is at most one send in 230, and nothing is lost. Performance says no customer would notice. No single cause was found, and each candidate removes a visible control |
| SC-052 | Any change reads the whole conversation again | 13 ms for 10,000 messages, off the main thread. Reading only changed rows is not a small change |
| SC-098 | Older Rust tests start the person's shell or code tools | Customers do not get these tests. Changing them is outside the owner's permission |
| PERF-C6, the rest | A 64 KB code block takes 48 ms for each word, and up to 198 ms once when it ends | A 32 KB block now costs about a fifth of what it did |
| PERF-C10 | Approval cards and long rooms wait up to about 0.4 s, or somewhat longer, for a running search | It was measured in a library of 10,000 messages. Saving no longer waits |
| PERF-C11 | An unfinished code block can lose its colour once | It affects looks only |
| PERF-C12 | A few Kannada and Sinhala words are missed when two forms of one letter are mixed | Words typed in the normal way are found |
| PERF-C14 | Reading the list of approvals takes 5 to 8 times as long: 15.5 ms for 1,000 | Off the main thread, and only when an approval changes |
| A11Y-R4-2 | Numbers in a Quick Chat code block are 4.26:1 in dark mode with Increase Contrast | It is 4.66:1 with the setting off |
| A11Y-R4-3, test | No test covers the five corrected lines. The tightest, "Download cancelled…", is 4.67:1 | The lines were measured. A later colour change could undo them unnoticed |
| CTO-C7, the rest | Opening an unknown folder has no time limit when a project drive does not answer | Only that opening waits. Saving and known folders do not |
| Field names | The type that reads an agent's field names sits in OpenClaw's file, although five agents use it | The CTO calls it a tidying step for when that code next changes |
| Repeated JSON key | If a request gives a key twice, ShadowCode reads the first and an agent may read the last | No agent is known through which it can happen. Grok Build is unknown |
| Deny-only cards | The reason can appear twice | Both texts are true |
| Agent check | A program that only echoes its input gives "ShadowCode doesn't offer initialize." | The wrong program is still refused |
| Library copies | The sentence about earlier copies does not say that the person may delete them | It tells the truth about where the content is |
| UX-C7 | The conflict banner says "Keep second agent's edit" without a name | It prints both names in order |
| Small contrast cases | Code words under a yellow accent in dark mode are 4.18:1. The "working" symbol of a chosen thread is 2.79:1 | They need an unusual setting or state, and the symbol's name is spoken |
| Older Activity titles | Titles stored in Activity before SC-071 are not redacted | They stay on this Mac |
| Chief, 1 | A finished reply without text appears as an empty message | Seen in the Chief's own run. She takes 0.5 points for it |
| QA, 2 | Titles of an agent's tool calls are stored and shown without hiding secrets | Older. The card, Activity and the new notice do hide them. QA took no points |
| QA, 3 | Opening a known folder twice at once makes two rooms, if it has no active room | Older. The project stays one |
| UX, 1 | With commands off, Open Interpreter's refused command gets no notice | It follows the person's own setting, and the attempt is listed as a tool call |
| UX, 2 | No test covers Open Interpreter's "Change files" refusal or how notices are drawn | UX read both. The Chief takes part of 0.5 points for the first |
| UX, note, not rated | One line in the inspector about a settled conflict is still 3.80:1 in light mode | The banner gives the result in readable text |
| UX, note, not rated | A card that can only be denied still ends with "Approve Once allows this action only." | The reason is clear and Approve Once is off |
| CX-R4-4 | The notice about a refusal doesn't say that the change wasn't made, or what to do next | It says what happened and why. Support wrote a better text in file 11 |
| CX-R4-5 | Rare refusals stay silent in the room: a Pi request that belongs to no known tool call, and an empty Open Interpreter command | Rare. Reliability noted the Pi case too. The commands-off case is "UX, 1" |
| Support | "The request names too many large files" gives no next step, and also appears when one file is named many times | The reader knows that the content is unseen and can deny |
| Reliability | If saving a refusal notice fails, later refusals in that turn don't try again | Activity still lists them |
| Reliability | While a session looks up a file on a slow drive, its Stop waits. It took 16.5 s in a simulation | Most of it is older, and other saves are not held up |
| Reliability | An ACP request to delete more than 8 MB of text files is declined, but the reason doesn't say that they are too large | The refusal is safe |
| Principal Engineer | If Open Interpreter is refused for two reasons in one turn, the room gives only the first | Activity lists both |
| Principal Engineer | If a requested folder is sent as a list, Open Interpreter's card doesn't mention it | The protocol doesn't allow that form |
| Principal Engineer | A move onto a link that points nowhere gives no warning | There is no file to lose |
| Principal Engineer | An ACP move that also lists its target in `paths` with other capitals gives no warning | It needs an unusual request |
| Principal Engineer | A byte order mark at the start of a file is left out of the text on a card | Older |
| Principal Engineer | A search text of 1 MB that nearly matches everywhere took 105 s to check | It needs a request made for the purpose, and it isn't a regression |
| Principal Engineer, CISO | One folder written as `/p` and `/p/` counts as two, so the command can only be denied | Safe |
| Principal Engineer | If a command also has a `query`, the folder comes before the command | Looks only |
| CISO | With several edits in one request, a file moved to its own name still gets a needless warning | Harmless |
| CTO | The shared card code depends on `OpenClawToolPreview` for reading files and building paths | To move when it next changes, with "Field names" above |
| QA | No test sends the 8 MB limit through an ACP agent itself, or checks "ShadowCode can't run its program at …" | The shared code for the limit is tested |
| QA | The new web settings have not been tried with the real goose and Open Interpreter. Both reach their local model over plain http, so they depend on the exception for this Mac | nanobot already uses the same settings. If a program ignored the exception, it would get no answers at all. **One reply from each would settle it.** The Chief gives it no severity, because it is missing evidence and not a known defect. It may stay open for the owner's use, but not for a release |
| QA | No test records that extra input beside an agent's own attached change is not listed | The test should come with the correction. See the CISO's item under P3 |
| QA | No test for text sent with a move, or for extra input of a "fetch" request | The shared rule is tested in other cases |
| Principal Engineer | The new test for SC-117 guards only three views by name | A search of all 137 view types found no other loop. Not rated |
| CISO | `locations` or `content` of an unexpected type are dropped without a word, and empty text gives an empty card | The CISO knows of no supported agent that acts on it |
| CISO | A line separator inside a value isn't marked, the agent's own text can look like a field, and very large numbers are rounded | As above |
| CISO | `working_dir` is listed, but the card also says that the agent gave no folder | As above |
| CISO | Pi's read cards show only path and pattern | By reading. The guide and the release notes no longer promise that a card shows everything, so the Chief calls this nearly settled |
| UX, new | "Waiting for approval" above the message field could take the person to the card | The row is there to see, and the inspector links to the card |
| QA, new | The pause for clicks is counted from when the app handles a press, not from when the person made it | Older. It needs a stall of over 0.75 s just after a new request. Not shown |
| QA, new | Four picture tests never run on macOS 15 | SC-117 was a fault of that kind. QA suggests switching them on in GitHub's job |
| CISO, new | No test checks that the pause for clicks begins when the app scrolls | By reading: taking it out would fail no test |
| QA, new | The keyboard test states that a scroll key was pressed. The real key codes and the limit of one second are untested | The rule itself is tested |
| CISO, new | If a room's messages can't be read, ⌘Y or ⌘D on a card out of view says "Request shown" but doesn't scroll | It answers nothing |
| CISO, new | `crash-reports.py` prints every crash report in the folder, with its notes uncut | On GitHub these are the runner's own. On a person's Mac it would include other programs. No product code calls it |
| Performance, new | A long code block without line breaks is one piece, so it gains nothing while it grows | By reading. No points taken |
| Coordinator, new | Following can stop after a jump to a message that is already in view at the end | Reported by the coordinator, as the next six. No reason is recorded |
| Coordinator, new | A very new search result can be called missing | As above |
| Coordinator, new | A bounce at the end while a line arrives can stop or disturb following | As above |
| Coordinator, new | A live scroll of another scroll view counts as one of the conversation | As above |
| Coordinator, new | While code arrives, text can be selected only within one piece of 100 lines | As above. A finished block is one text |
| Coordinator, new | On a very busy Mac a jump can end about 100 points off | The message is in view, and a test requires that |
| Coordinator, new | At the end of a conversation, the version arrows go to the other version's end | As above |
| Not explained, new | `aRoomOpensAtTheRequestAskedFor` failed once on macOS 15 at `e8b44c0a`, with the way used before macOS 27: the chosen card was 311 points from the top, and the limit is 120 | It passed in the other job of that run and in 14 other logs, by the coordinator's count. The cause is not known. The Chief: P4, and P3 if it is seen again |
| Not explained, new | `whatArrivesDoesNotMoveSomeoneReadingBack` ended 31 points from the end once on macOS 15 at `e180b3fe`, with a limit of 24 | It passed in every later log that was read |
| QA-C19, new | The last line can stay about 31 points short if the last try lands short | By reading. The next line or a small scroll corrects it. UX: about 11 points of content are hidden |
| QA-C18 and QA, new | A person's first small step up can be taken back once: up to 24 points just before a try, or up to 1.5 points when a line has just come and the notice is late | Only the first step. The next one counts |
| A11Y-R7-1, new | A scroll by an assistive tool can be taken back in narrow cases. A very slow one, 1.5 points or less at a time with no scroll or key reported, never lets go of the end | No tool that scrolls this way is known. If one is found, it becomes P3. Idea: add up the small moves, and let go after 24 points |
| UX, new | On macOS 15 the page can jump back visibly several times in a burst | It passes, and no place is lost. UX: P3 if it is seen in ordinary use |
| Principal Engineer, new | The test that runs five times may measure before the third try | Reported by the coordinator |
| Reliability, new | The record of who ends the test program exists for the shipped style only. `final24` was in the plain style | It helps only if SC-138 comes back. The local queue benchmark and long export also have no check for a summary, by Reliability's reading |
| QA-C15, new | If a row above is measured again at the moment a task row comes, the page can be moved back by mistake, 20 points in QA's program | Whether macOS 15 does this is not known |
| QA-C16, new | A move down by Space or an assistive tool within 0.3 s of a new row is taken back | It works after that |
| QA, new | Over many new rows the page drifts by about half a point a row: 6 points after 12 rows at `48d150db` | Small |
| Coordinator, new | A row that comes and goes within 300 ms, or comes 0.1 to 0.4 s after a jump, still moves the page by 27 points | No reason is recorded |
| Coordinator, new | Nothing limits the number of corrections if a system kept pushing the page | As above |
| QA and CTO, new | A person's own message is shown only if it is less than 10 seconds old by the Mac's clock | It needs a stall or a change of the clock at that moment |
| A11Y-R6-1, new | When a code block ends, its pieces become one text, so someone reading inside it with VoiceOver can lose their place once | By reading, not tried with VoiceOver |
| UX, new | After a jump, the message or request is not marked. Only Find marks its match | Optional |
| Chief, new | README's note for people with 2.x names only 3.0.0 as the version they may be offered | It should name the current one. She wants it for the next version |
| SC-139, the rest | The corrected test keeps no record of what the system reported | It is a fault of the test. For the next version she wants the record, and another reviewer to read the failed log of `9568e8fb` |
| Chief and Support, no number | The page of 3.0.2 links to `main`, which will later describe the next version | No fault today. Requirement 7 for the next version in file 20 covers it |

## Recommendations that would return points

| What | Reviewer | Points |
|---|---|---:|
| Make a checked library copy now and then, for example weekly at launch | Reliability | 2 |
| Move a closed area out of `Coordinator.swift`, now 2,926 lines | CTO, Principal Engineer | 1 each |
| A written routine for updating the fixed agent versions. It must check the path rule and the field names again | CTO | 1 |
| Tests that upgrade a filled library from versions 1 to 6 | CTO, QA, Chief | 0.5 each |
| Fewer `@unchecked Sendable` types (12 now) | Principal Engineer | 1 |
| Close the DNS rebinding gap in web reads. It is documented | CISO | 0.5 |
| Find the cause of SC-138, outside the app | CTO, Reliability, Chief | 0.5 each |
| Finish the check of the published 3.0.2's first start. It was started once, with an empty library, and 0.25 returned. The rest returns when it has opened a library with a room that has an agent and been started a second time with it | Chief, at once | 0.25 |
| Correct SC-130 with a test, and the last line that stays short on macOS 15 | Chief | 0.5 |
| Settle SC-048 and the cost of long code blocks | Chief | 0.5 |
| One interface run with another region's dates and numbers | QA | 0.5 |
| One recorded run of the packaged test app with the keyboard only | Accessibility | 1 |
| One observed walk through setup in the packaged test app | Support | 0.5 |
| Correct the empty message, with a test | Chief | 0.5 |
| Start goose and Open Interpreter once with the new web settings and get one reply from each, and test Open Interpreter's "Change files" refusal | Chief; QA and CISO asked for the replies | 0.5 |
| Correct the three P3s marked above. Since 3.0.2 the guide lists them under "Known problems on Mac". For the next version that is not enough | Chief, for the next version | None |
| Renew the live runs. README says that they were for 3.0.1 and that none was repeated for 3.0.2 | Chief, for a release: said so | None |
| Limit goose to its developer tools. By the CISO's reading, goose switches on more tools by itself, such as `delegate` and `manage_extensions`. Nobody has seen this live | Proposed by the coordinator | None |
| Limit how many requests may wait in one turn, or read the files only when the card opens (SRE-C10) | Reliability | 0.5 |
| See the app in a live window | UX | 1 |
| Show the library lock with two real app copies | Principal Engineer | 1 |

The enhancements from Round 1 are in section 4 of `13-DEFECT-REGISTER.md`.

## Known limits

- A file swapped for a link between ShadowCode's check and the agent's read is not caught.
- An agent that gives no name, or an unknown one, is accepted. The name check is there to catch a mistake.
- The path rule and the field names belong to fixed agent versions. If an agent changes a name, its edits are declined until the rule is updated.
- Commands name no files, so SC-080's check for newer changes does not cover them.
- Hermes, OpenClaw and Pi don't tell ShadowCode which folder a command runs in. The card and the guide say so.
- A project that an older version stored through a link can still open for the folder where the link leads now. Doubled projects from older versions are not merged.
- A person has no library copy to restore until the library's format changes.
- A drive that can't lock opens its library without protection against a second copy. Versions from before this review take no lock.
- Locate refuses a nanobot launcher that starts with `env` or a shell line, and says what to choose.
- On macOS 15 the tests ran only on GitHub's virtual Mac. A real Mac with macOS 15, macOS 26 and a real trackpad were not tried.
- Before macOS 27, a code block over 8 KB has no colours.
- Agents were stand-ins in every check, and VoiceOver was not listened to.

## Decisions for the owner

| Decision | What waits for it |
|---|---|
| Notarize the public build. 3.0.2 is not notarized | CISO 1.5 points, Product 2, Chief 0.5 |
| Turn on private reporting on GitHub | CISO 0.5 |
| Allow the one-line correction of SC-099 | CISO 0.5 |
| Get the YaRN and ggllm.cpp license texts, or record a decision to do without them. 3.0.2 was published with this open. The Chief: settle it at once | CTO 1 |
| Keep a remote copy of the separate release tool | CTO 0.5 |
| Allow a full-disk test on a small disposable volume | Reliability 1 |
| Allow one supervised sleep longer than a task's limit | Reliability 1 |
| Allow one live agent install from GitHub, and one live run of the local model with Open Interpreter | Product 1 each |

**Decided by the owner on 23 December:**

- **The warnings.** The release pages of 3.0.0 and 3.0.1 start with Support's macOS 15 warning and now point to 3.0.2. README on `main` has the warning since `6a27dc05`. The Chief read both pages before they pointed to 3.0.2.
- **The merge.** Pull request 2 is merged, and 3.0.2 was made from `fc80c2c8`. After that `main` got only these records and the texts for SC-140. README's "Get help" section is on `main`. Product had held 1 point for this and Support 0.5. They have not scored again.
- **The publication of 3.0.2.** The owner had been told before that the board had not approved a release, what was missing, and that the licence questions in the release steps were open. Not met when it was published: 1 (the scores), 3 (SC-138), 4 (one reply each from the real goose and Open Interpreter), 6 (Apple's approval, and the first start of the final package) and 8 (the Chief's confirmation). File 00 has the details.

The owner should also know that `9f934e2a` stops one Rust test file from using a personal OpenRouter key. The permission given was about agents only.

## Removed from scope by the owner

Real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, a spoken VoiceOver review by a person, and first-time human users.
