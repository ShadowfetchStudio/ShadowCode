# Remaining improvements · ShadowCode for Mac

Updated on 23 December 2026, for `dada19b4`. One P1 is open: SC-117, a crash on macOS 15. It is corrected in the code and awaits confirmation on macOS 15, so it is not listed below. No P0 or P2 is open. Nothing in this file has been done, except where it says so.

**The Chief's rulings on P3s and P4s, given for `52cb8547`.** All twelve open P3s may stay, and so may the P4s: "The reasons are fair." That no library copy exists until the format changes may stay as a stated limit. Two of the P3s should be corrected first. They are marked below. **Any of the six P3s from the CISO's check of SEC-C24 becomes P2 if a supported agent can use it to change files, run something or send data that the card doesn't show.** Someone must check that again whenever an agent's fixed version changes. Her three earlier "correct first" items are closed: requests that show only a title, commands that hold only the agent's own text, and CPO-C14.

Her verdict on `dada19b4` is CONDITIONALLY APPROVED, for the owner's own use on macOS 27 only. `20-FINAL-RELEASE-DECISION.md` has her conditions.

Where a reviewer gave a reason why an item may stay, it is used here. The other reasons are the records officer's summary of the evidence.

## Open P3

| ID | What | Why it may stay |
|---|---|---|
| SC-099 | Two Rust tests print `OPENAI_API_KEY` when it is set | Only developers run them, and only with that variable set. Nothing is sent and the Mac app is not affected. The one-line correction needs the owner's permission. **Until then, nobody should run those tests with the key set or share their output** |
| SRE-C10 | The 8 MB limit is for one card, but any number of cards can wait. 60 waiting requests took 549 MB | It needs a faulty or hostile agent that doesn't wait for answers. Stop still worked and saves stayed fast. The CISO, the CTO and the Chief agree that it can stay |
| No number | Two moves to one new name, or an added file and then a move onto it, give no warning, because nothing is there yet | Both moves are on the card. The Chief ruled P3, because a file's content can be lost. The CISO had said P4 |
| No number | An ACP move that names its target only among its places says "Also names", without a warning | ShadowCode can't know which file is the target. The Chief lets it stay |
| No number | OpenCode's `patch` tool: a move onto an existing file shows the new content, but not that it is a move or may replace a file | OpenCode offers the tool only for some models. The Chief ruled P3. It becomes P2 if a model that ShadowCode offers gets the tool |
| No number | If an agent sends a false old text with its own diff, the card shows it as sent | ShadowCode reads the file only when the agent leaves the old text out. The Chief ruled P3. She says that ShadowCode should compare it with the file |
| CISO | A path name that holds an object counts as shown: `{path, content, destination: {…}}`, also `dest`, `file`, `files`, and extra input inside a `files` entry | For this and the next five: the CISO knows of no supported agent that acts on what is hidden, and the Chief lets them stay |
| CISO | An extra field inside an `edits` entry is hidden, for an agent whose names ShadowCode doesn't know | As above |
| CISO | **Correct second.** If `command` is an object or a number and `args` is a list, only the arguments are shown, as if they were the command | As above. The Chief says that such a card shows something untrue and should only be deniable |
| CISO | **Correct first.** Extra input beside a change that the agent attached itself is hidden. QA counts the missing test for this as P4 | As above. Attaching the change is the protocol's normal form, so this gap is the easiest one to meet |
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
| Principal Engineer | The plain app-test job on GitHub doesn't check that any test ran, so a filter that matches nothing might pass | The shipped-style job does check. The "Test run with" lines must be read when the jobs finish. Not yet ruled on by the Chief |
| Principal Engineer | The new test for SC-117 guards only three views by name | A search of all 137 view types found no other loop. Not rated |
| CISO | `locations` or `content` of an unexpected type are dropped without a word, and empty text gives an empty card | The CISO knows of no supported agent that acts on it |
| CISO | A line separator inside a value isn't marked, the agent's own text can look like a field, and very large numbers are rounded | As above |
| CISO | `working_dir` is listed, but the card also says that the agent gave no folder | As above |
| CISO | Pi's read cards show only path and pattern | By reading. The guide and the release notes no longer promise that a card shows everything, so the Chief calls this nearly settled |

## Recommendations that would return points

| What | Reviewer | Points |
|---|---|---:|
| Make a checked library copy now and then, for example weekly at launch | Reliability | 2 |
| Move a closed area out of `Coordinator.swift`, now 2,926 lines | CTO, Principal Engineer | 1 each |
| A written routine for updating the fixed agent versions. It must check the path rule and the field names again | CTO | 1 |
| Tests that upgrade a filled library from versions 1 to 6 | CTO, QA, Chief | 0.5 each |
| Fewer `@unchecked Sendable` types (12 now) | Principal Engineer | 1 |
| Close the DNS rebinding gap in web reads. It is documented | CISO | 0.5 |
| Measure the time to a usable window in an ordinary release build | Performance, Chief | 1 and 0.5 |
| One interface run with another region's dates and numbers | QA | 0.5 |
| One recorded run of the packaged test app with the keyboard only | Accessibility | 1 |
| One observed walk through setup in the packaged test app | Support | 0.5 |
| Correct the empty message, with a test | Chief | 0.5 |
| Start goose and Open Interpreter once with the new web settings and get one reply from each, and test Open Interpreter's "Change files" refusal | Chief; QA and CISO asked for the replies | 0.5 |
| Correct the two P3s marked above, or list them as known issues in the Mac part of the guide | Chief, for a release | None |
| Renew README's table of live runs, or say that it describes 3.0.1 | Chief, for a release | None |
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
- macOS 15 is unproven until the app tests pass there, and macOS 26 was not tested.
- Agents were stand-ins in every check, and VoiceOver was not listened to.

## Decisions for the owner

| Decision | What waits for it |
|---|---|
| Notarize the public build | CISO 1.5 points, Product 2, Chief 0.5 |
| Put a warning about macOS 15 on the release pages of 3.0.0 and 3.0.1 and in the README. Both versions contain SC-117. The Chief and the Principal Engineer recommend it. The Chief's text is in file 20 | People with macOS 15 can download 3.0.1 today |
| Merge to `main`, after the checks pass. Pull request 2 is open, and its checks had not finished at 13:17 UTC on 23 December. A pull request is not a release | Product 1. The points for a GitHub run (CTO 1, Principal Engineer 1, CISO 0.5, QA 0.5) wait for the app tests, and then for those reviewers |
| Publish README's "Get help" section before or with the release | Support 0.5. Report a Problem opens it |
| Turn on private reporting on GitHub | CISO 0.5 |
| Allow the one-line correction of SC-099 | CISO 0.5 |
| Get the YaRN and ggllm.cpp license texts, or decide without them | CTO 1 |
| Keep a remote copy of the separate release tool | CTO 0.5 |
| Allow a full-disk test on a small disposable volume | Reliability 1 |
| Allow one supervised sleep longer than a task's limit | Reliability 1 |
| Allow one live agent install from GitHub, and one live run of the local model with Open Interpreter | Product 1 each |

The owner should also know that `9f934e2a` stops one Rust test file from using a personal OpenRouter key. The permission given was about agents only.

## Removed from scope by the owner

Real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, a spoken VoiceOver review by a person, and first-time human users.
