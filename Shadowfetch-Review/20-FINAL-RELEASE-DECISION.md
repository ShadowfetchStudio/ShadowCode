# Final release decision · ShadowCode for Mac

Catherine Blackwood, Chief Adversarial Review Officer. 23 December 2026. Final, for the product as it is in `52cb8547`. After it only the release notes, the guide and the records changed, up to `c7cdc2a2`. I first decided on `dcbed274`, earlier the same day. A P2 then came to light, the code changed, and I judged it again. The history is at the end.

## Verdict

**CONDITIONALLY APPROVED**

- **Approved for:** the owner's own use, on the owner's own Mac, under the conditions below.
- **Not approved for:** giving this version to anyone else.

**This version has not passed the release gate.** No P0, P1 or P2 is open that I know of, and every step of the local check passed. But both scores are below 97, and GitHub has never tested this code.

**This approval is not for `dcbed274`.** That version still has SEC-C24 and should not be used.

This decision does not authorise publishing, merging, opening a pull request or installing. Those need the owner's own go-ahead.

## The gate

| Condition | State | Result |
|---|---|---|
| Every reviewer at least 95 | The lowest are 95 (CTO, Performance, Product) | Met |
| Weighted score at least 97 | 96.675 | **Not met** |
| Chief at least 97 | 96.0 | **Not met** |
| No open P0, P1 or confirmed P2 | None known | Met |
| All builds and tests pass | Every step of the local check passed on `52cb8547`: 1,174 tests listed, 36 of them skipped, none failed. The guide's own tests passed again after its text changed. GitHub runs its checks only on main or for a pull request, so it has not tested this version | Met on this Mac, **not run on GitHub** |
| Corrections evidenced and verified by someone else | Yes, with a limit that file 13 states: in 52 of the first 80 cases the only verifier had also raised the defect. Some late corrections were checked by reading only | Met with a gap |
| Remaining P3s documented and justified | Twelve, ruled on below | Met |

I calculated the weighted score with the weights in file 17: CTO 95, Principal Engineer 96, CISO 96.5, QA 98, UX 99, Performance 95, Reliability 95.5, Accessibility 99, Product 95, Support 99. The CTO, the Principal Engineer and Performance last looked at `dcbed274`.

## My score

The criteria are those of Round 1, unchanged.

| Area | Points | Round 1 | `dcbed274` | `52cb8547` | Why points are missing |
|---|---:|---:|---:|---:|---|
| The core workflow tells the truth, completes and recovers | 25 | 16 | 24 | 24.5 | 0.5: a finished reply without text still appears as an empty message |
| Modules agree with each other | 20 | 15 | 19.5 | 19.5 | 0.5: upgrades are tested only from library format 7, not from 1 to 6 |
| Tests would catch a real failure | 20 | 15 | 19 | 19 | 0.5: GitHub has never tested this version. 0.5: the new web settings were never tried with the real goose and Open Interpreter, and Open Interpreter's "Change files" refusal has no test |
| Documents match behaviour | 10 | 8 | 9.5 | 10 | None. CPO-C12 to C15 are closed |
| What ships is what was tested | 10 | 7 | 9 | 9 | 0.5: this version's Release assembly has run only on this Mac. 0.5: no notarized build exists |
| Measured performance | 10 | 7 | 9 | 9 | 0.5: the time to a usable window was not measured. 0.5: SC-048 and long code blocks |
| Pictures of the real interface | 5 | 3 | 5 | 5 | None |
| **Total** | **100** | **71** | **95.0** | **96.0** | |

**Two half points came back,** both on terms I had set before:
- Cards that showed too little now list what the agent sent, or say what ShadowCode couldn't read, with tests.
- The release notes and the guide now say what the cards do.

No deduction is for anything the owner removed from scope.

**The notice pictures.** The two notices are readable in light and dark. They say what was declined and why, and a link in a file name stays plain text. In both pictures the sidebar looks wrong: black text on dark, and a black row that hides the room's name. The Accessibility reviewer showed earlier that a plain system sidebar looks the same when it is drawn that way. In a dark picture made in the app's own style, the names are readable. I take no points, but nobody on the board has seen the sidebar in a live window.

## SEC-C24

**P2, older than this review, corrected and closed.** goose sends every request without a kind and cuts long titles. Its picture tool also accepts web addresses. So a person could approve a request without seeing the whole address, and with it data that would leave the Mac. Plain http was open.

I had rated this gap P3 and written that it would become P2 if a supported agent could ask this way to send data. goose can. My condition was right and my first rating was too low.

- **The card:** it now lists the whole input, also beside a command or a change. If that doesn't fit, the request can only be denied.
- **The web:** goose and Open Interpreter now get settings that close http as well as https.
- **Evidence:** I read the correction and its tests, and the tests passed in the full check. The CISO sent 38 requests through the real session code. An old test had required the open setting, and it now requires the closed one.
- **Not shown:** nobody has started the real goose or Open Interpreter with these settings. If one ignored the exception for this Mac, it would get no answers. That would be visible and nothing would be lost, but the agent would be useless.

## Rulings: my three "correct first" items

| Item | Result |
|---|---|
| A request of an unknown kind that shows only its title | Closed, as SEC-C24 |
| A command that holds only the agent's own text | Closed. The card says that ShadowCode can't read a command in it, and lists the input. It can still be approved, and I accept that, because the person is now told |
| CPO-C14, a guessed folder shown as a fact | Closed. The card says that the agent didn't name a folder, and lists the location separately |

## Rulings: open P3s

"Supported agent" means one that ShadowCode offers.

**New, from the CISO's check of SEC-C24.** All six are P3 and **may stay**. He knows of no supported agent that acts on what is hidden.

| Item | Note |
|---|---|
| Extra input beside a change that the agent attached itself is hidden | **Correct this one first.** Attaching the change is the protocol's normal form, so this gap is the easiest one to meet |
| A command that isn't text, with a list of arguments: only the arguments are shown, as if they were the command | **Correct this one second.** Such a card doesn't only leave something out. It shows something untrue. It should only be deniable |
| A path name that holds an object counts as shown | |
| An extra field inside an `edits` entry is hidden, for an agent whose names ShadowCode doesn't know | |
| A title over 200 characters is cut without a mark | |
| Right-to-left and invisible characters aren't marked | Older |

**Any of these becomes P2 if a supported agent can use it to change files, run something or send data that the card doesn't show.** SEC-C24 went exactly that way, so someone must check it again whenever an agent's fixed version changes.

**Ruled on earlier, unchanged.** All may stay.

| Item | Why |
|---|---|
| SRE-C10, any number of waiting cards | It needs a faulty or hostile agent. Stop still worked and nothing was lost |
| SC-099, two developer tests print a real key | Nobody runs those tests with the key set, or shares their output, until the owner allows the one-line correction |
| Two moves to one new name | Both moves are on the card. It is P3 because a file's content can be lost |
| An ACP move that names its target only among its places | ShadowCode can't know which file is the target, and it names them |
| OpenCode's `patch` tool, a move onto an existing file | The tool is offered only for some model names. It becomes P2 if a model that ShadowCode offers gets it |
| A false old text in an agent's own diff | The new text is shown. ShadowCode should compare the old text with the file |

CTO-C8 is P3 and closed.

## Rulings: P4s

- **The CISO's four new P4s:** may stay. The one about Pi's cards is nearly settled, because the guide and the release notes no longer promise that a card shows everything.
- **QA's two missing tests:** P4, may stay. The one for extra input beside an attached change should come with its correction.
- **The web settings, never tried with the real programs:** this is missing evidence, not a known defect, so I give it no severity. It may stay open for the owner's use, with condition 4 below. It may not stay open for a release.
- **Closed:** the Open Interpreter folder that isn't text, which can now only be denied, and CPO-C12, C13 and C15.
- **SC-048 and the other P4s in file 19:** may stay. The reasons are fair.

## The late rounds

Five P2s appeared in what was meant to be the last round, and SEC-C24 after it. Five of the six were older than this review. One was caused by the review's own correction. All six were about approval cards, or what an agent may do after one.

Each was found, corrected and checked, which is to the board's credit. But six in a row in one area means that nobody should call that area finished.

## Conditions

**For the owner's own use:**

1. Before replacing the installed app, keep a copy of it, of its library and of its settings. Upgrades are tested only from library format 7, and no run used the owner's real library.
2. Use it on projects that have a backup or version control. Every agent in the checks was a stand-in.
3. **Deny any card that does not make clear what would change, run or be sent.** Deny it too if it says that ShadowCode can't read or show something.
4. Before relying on goose or Open Interpreter, get one reply from each. If one gives no answer, don't use it, and report it.
5. Don't run the two tests of SC-099 with a real key set.
6. If a card ever shows something other than what happened, stop using the app and report it. This approval is then suspended.

**For APPROVED FOR RELEASE, in addition:**

1. Both GitHub jobs for the Mac app pass on the exact commit that is released. The owner must first allow a pull request or a push to main. A pull request is not a release.
2. The weighted score reaches 97. The CTO, Principal Engineer, CISO and QA must score again after that run. Their stated points for a passing run would give 97.075, but they must decide that themselves.
3. My score reaches 97. The GitHub run returns 1 point, which gives exactly 97.0, with no margin.
4. The real goose and Open Interpreter have each given one reply with the new web settings. README's table of live runs describes 3.0.1, before these changes, so it must be renewed or say so.
5. The two P3s that I marked first and second are corrected, or listed as known issues in the Mac part of the guide.
6. The final package has the real signature and Apple's approval, and its first start is checked.
7. The records carry these rulings.
8. I confirm the verdict again.

If the product code changes, the full local check must also pass again.

| What would return my points | Points |
|---|---:|
| Both GitHub jobs pass | 1 |
| Both real agents answer with the new web settings, and the "Change files" refusal has a test | 0.5 |
| The empty message is corrected, with a test | 0.5 |
| Upgrades from library formats 1 to 6 are tested | 0.5 |
| The time to a usable window is measured in a release build | 0.5 |
| A notarized build is checked | 0.5 |

## Severities settled earlier

| Defect | Ruling | Reason |
|---|---|---|
| SC-077 | P2 | A waiting approval could be out of sight. Nothing was lost |
| SC-080 | P1 | It could silently replace a person's newer work |
| SC-081 | P2 | The tests did not run what customers get |
| SC-082, SC-083 | P2 | A wrong copy could open, or mix with, the real library or settings |
| SC-085 | P2 | A test build ran the person's real agents, signed in |
| SC-092 | P2 | A customer who opened two copies could see good work marked as failed |
| SC-097 | P2 | Nothing prevented the faults above from coming back |
| SC-084, 086, 087, 088, 089, 090, 091, 093, 094, 096 | P3 | Limited to development or a narrow case, with no known loss |
| SC-095, SC-099 | P3 | |
| SC-098 | P4 | |

That no library copy exists until the format changes may stay as a stated limit. It is still an improvement I would make early.

## What this decision covers

It covers only what was checked: one Mac with macOS 27.3, stand-in agents and test libraries. The owner removed these from scope, so they are **not** covered and cost no points: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, removing a drive, power loss, a spoken VoiceOver review by a person, and first-time human users.

For this decision I read the summary and logs of the full check, the code and tests changed since `dcbed274`, the late reviews and the open items. I ran no builds and no product tests. My own tests of ten corrections, in file 12, were on `ef06da3b`. Since then approval cards, the texts of refusals and the web settings of two agents have changed.

## Statement

In Round 1 I blocked this product because it could say that something had happened when it had not. I could not make it do that again.

On `dcbed274` I wrote that an approval card is a promise: this is what you are agreeing to. I said that ShadowCode kept that promise in almost every case. The exception turned out to be worse than I had rated it. It is now corrected, and the product is better for it.

The owner may use this version, with care. I do not approve it for release. The gate was set before the results were known, and this version is below it on both scores. I will not round up. What is missing now is mostly evidence: a run on GitHub, one reply from each of two real agents, and a signed build. None of that can be argued into place. It has to be done.

## History

| Date | Commit | Score | Verdict |
|---|---|---:|---|
| 22 December 2026 | `92eb5ffc` | 71 | Blocked |
| 23 December 2026, provisional | `ef06da3b` | 94.5 | VERIFICATION INCOMPLETE. The full local check was unfinished. It later passed, and then the code changed |
| 23 December 2026 | `dcbed274` | 95.0 | CONDITIONALLY APPROVED, for the owner's own use only. I asked for three P3s to be corrected first. One of them proved to be a P2, SEC-C24. **This approval no longer applies** |
| 23 December 2026, final | `52cb8547` | 96.0 | CONDITIONALLY APPROVED, for the owner's own use only |
