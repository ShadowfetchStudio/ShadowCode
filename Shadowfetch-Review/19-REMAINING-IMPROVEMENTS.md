# Remaining improvements · ShadowCode for Mac

Updated on 23 December 2026, for `dd54dc81`. No P0, P1 or P2 is open. Nothing in this file has been done.

Where a reviewer gave a reason why an item may stay, it is used here. The other reasons are the records officer's summary of the evidence, and the Chief may reject them.

## Open P3

| ID | What | Why it may stay |
|---|---|---|
| SC-099 | Two Rust tests print `OPENAI_API_KEY` when it is set | Only developers run them, and only with that variable set. Nothing is sent and the Mac app is not affected. The one-line correction needs the owner's permission |

## Open P4

| ID | What | Why it may stay |
|---|---|---|
| SC-048 | Some message sends in a long room take up to 56 ms | Performance says no customer would notice. No single cause was found, and each candidate removes a visible control |
| SC-052 | Any change reads the whole conversation again | 13 ms for 10,000 messages, off the main thread. Reading only changed rows is not a small change |
| SC-098 | Older Rust tests start the person's shell or code tools | Customers do not get these tests. Changing them is outside the owner's permission |
| PERF-C6, the rest | A 64 KB code block takes 48 ms for each word, and up to 198 ms once when it ends | A 32 KB block now costs about a fifth of what it did |
| PERF-C10 | Approval cards and long rooms wait up to about 0.4 s, or somewhat longer, for a running search | It was measured in a library of 10,000 messages. Saving no longer waits |
| PERF-C11 | An unfinished code block can lose its colour once | It affects looks only |
| PERF-C12 | A few Kannada and Sinhala words are missed when two forms of one letter are mixed | Words typed in the normal way are found |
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

## Recommendations that would return points

| What | Reviewer | Points |
|---|---|---:|
| Make a checked library copy now and then, for example weekly at launch | Reliability | 2 |
| Move a closed area out of `Coordinator.swift`, now 2,907 lines | CTO, Principal Engineer | 1 each |
| A written routine for updating the fixed agent versions. It must check the path rule and the field names again | CTO | 1 |
| Tests that upgrade a filled library from versions 1 to 6 | CTO, QA | 0.5 each |
| Fewer `@unchecked Sendable` types (12 now) | Principal Engineer | 1 |
| Close the DNS rebinding gap in web reads. It is documented | CISO | 0.5 |
| Measure the time to a usable window in an ordinary release build | Performance | 1 |
| One interface run with another region's dates and numbers | QA | 0.5 |
| One recorded run of the packaged test app with the keyboard only | Accessibility | 1 |
| One observed walk through setup in the packaged test app | Support | 0.5 |
| Show the library lock with two real app copies | Principal Engineer | 1 |

The enhancements from Round 1 are in section 4 of `13-DEFECT-REGISTER.md`.

## Known limits

- A file swapped for a link between ShadowCode's check and the agent's read is not caught.
- An agent that gives no name, or an unknown one, is accepted. The name check is there to catch a mistake.
- The path rule and the field names belong to fixed agent versions. If an agent changes a name, its edits are declined until the rule is updated.
- Commands name no files, so SC-080's check for newer changes does not cover them.
- A project that an older version stored through a link can still open for the folder where the link leads now. Doubled projects from older versions are not merged.
- A person has no library copy to restore until the library's format changes.
- A drive that can't lock opens its library without protection against a second copy. Versions from before this review take no lock.
- Locate refuses a nanobot launcher that starts with `env` or a shell line, and says what to choose.
- Agents were stand-ins in every check, and VoiceOver was not listened to.

## Decisions for the owner

| Decision | What waits for it |
|---|---|
| Notarize the public build | CISO 1.5 points, Product 2 |
| Push this version and see its checks pass on GitHub | CTO 1, Principal Engineer 1, CISO 0.5, QA 0.5, Product 1. SC-062 has never run there |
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
