# Final release decision · ShadowCode for Mac

Catherine Blackwood, Chief Adversarial Review Officer. 23 December 2026. Provisional, for commit `ef06da3b`.

## Verdict

**VERIFICATION INCOMPLETE**

No P0, P1 or P2 is open that I know of. But the gate is not met, for three reasons:

1. The complete local check of `ef06da3b` has not finished. The packaging and start checks are among the steps still to come.
2. The weighted board score is 96.725. The gate asks for 97.
3. My own score is 94.5. The gate asks for 97.

This decision does not authorise publishing. That needs the owner's own go-ahead.

## The gate

| Condition | State | Result |
|---|---|---|
| Every reviewer at least 95 | The lowest are 95 (CTO, Performance, Product) | Met |
| Weighted score at least 97 | 96.725 | **Not met** |
| Chief at least 97 | 94.5 | **Not met** |
| No open P0, P1 or confirmed P2 | None known | Met |
| All builds and tests pass | Every step passed on `dd54dc81`. On `ef06da3b` all script checks, 676 engine tests and 244 app tests have passed. The later steps are unfinished | **Pending** |
| Corrections evidenced and verified by someone else | Yes, with the two gaps listed under "Records" | Met with gaps |
| Remaining P3s documented and justified | SC-099 only | Met |

The weighted score uses the weights in file 17: CTO 95, Principal 96, CISO 96.5, QA 98, UX 99, Performance 95, Reliability 96, Accessibility 99, Product 95, Support 99. File 17 still says 96.4, which is out of date.

## My score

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

## What I tested myself

I used my own programs against the built `ef06da3b` code, with stand-in agents.

| Correction | What I did | Result |
|---|---|---|
| SC-080, newer content replaced | Changed the file after the card appeared, twice | Pass. It asked each time, and wrote only after I agreed |
| SC-003, approval lost by a crash | Approved, killed the program, chose Retry | Pass. A new card appeared, the file was written, and the room said the earlier approval can't be confirmed |
| SC-011, cut-off replies shown as done | Ended a reply at the length limit, and by refusal | Pass. Both are marked failed, with a plain message |
| SC-012, history lost after a restart | Restarted after a 13,000-character reply | Pass within the documented limit of 12,000 characters. Older messages that no longer fit are not sent, and by reading, the app reports this |
| SC-007, a held key approving several cards | Held Command-Y with three cards waiting | Pass. One was approved |
| SC-002 and SC-079, Stop with a card open | Stopped a task, then ran 60 races between Approve and Stop | Pass. 32 recorded as approved, 32 files written, no mismatch |
| SC-006, files hidden on a card | 25 files, one outside the project | Pass. The outside file was marked and approval was refused |
| SC-001, rooms with one name | 12 copies of a room with a very long name | Pass. 12 different names |
| **The one I doubted: UX-C9**, silent refusals | Sent an unclear change through a real agent connection | Pass. The room says that ShadowCode declined, and why. I did not test the Open Interpreter path |

I also viewed two pictures from `dd54dc81`: an approval in a small light window and a failure in dark mode. Both were readable and in good order.

## Severities I was asked to settle

| Defect | Ruling | Reason |
|---|---|---|
| SC-077 | P2 | A waiting approval could be out of sight. Nothing was lost |
| SC-080 | P1, now final | It could silently replace a person's newer work |
| SC-081 | P2 | The tests did not run what customers get |
| SC-082, SC-083 | P2 | A wrong copy could open, or mix with, the real library or settings |
| SC-085 | P2 | A test build ran the person's real agents, signed in |
| SC-092 | P2 | A customer who opened two copies could see good work marked as failed |
| SC-097 | P2 | Nothing prevented the faults above from coming back |
| SC-084, 086, 087, 088, 089, 090, 091, 093, 094, 096 | P3 | Limited to development or a narrow case, with no known loss |
| SC-095, SC-099 | P3, confirmed | |
| SC-098 | P4, confirmed | |

All the defects in this table except SC-098 and SC-099 are corrected and verified. These ratings rest on the register and the correction log. I did not test each defect again.

New, from my own runs, both P4: the empty message, and the wrong text for an agent file that can't be run.

## May the open items stay?

- **SC-099: yes, with a warning.** Two developer tests print a real key if it is set. Until the owner allows the one-line correction, nobody should run those tests with the key set or share their output.
- **The P4s in file 19: yes.** The reasons given are fair. The records must add QA's three new P4s and my two.
- **"No library copy until the format changes": yes, as a stated limit.** It is the first improvement I would make next.

## Records to correct before release

1. Files 00, 13, 16, 17 and 19 must describe the final commit, UX-C9 and the current scores.
2. A reviewer must read the customer texts changed in `a6832dfc`.
3. The records must say openly that for 52 of the first 80 defects, the only verifier was a reviewer who had raised it. No engineer verified their own correction.

## What the running check would change

| Event | Effect |
|---|---|
| The local check of `ef06da3b` passes every step | I return 0.5, to 95.0. The verdict becomes **CONDITIONALLY APPROVED**, on conditions 2 to 5 below |
| It fails because of the product, or the packaged app does not start | **RELEASE REJECTED** until it is corrected and checked again |
| It fails because of the check itself | The verdict stays as it is until that step has passed |

## Conditions for APPROVED FOR RELEASE

1. Every step of the local check passes on the final commit.
2. Both GitHub jobs pass on that commit. GitHub runs them only for a pull request or a push to main, so the owner must allow one of these. A pull request is not a release.
3. The CTO, Principal Engineer, CISO and QA score again after that run. Their stated points would bring the weighted score to 97.125, but they must decide that themselves.
4. The three corrections to the records are made, and I am shown a picture of the new notice.
5. I score again. Conditions 1, 2 and 4 return 2.5 points, which is exactly 97.0, with no margin. If anything new is found, the total will miss. Correcting the empty message would add up to 0.5.

If the product code changes, condition 1 starts again.

## What this decision covers

It covers only what was checked: one Mac with macOS 27.3, stand-in agents and test libraries. The owner removed these from scope, so they are **not** covered and cost no points: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, removing a drive, power loss, a spoken VoiceOver review by a person, and first-time human users.

## Statement

In Round 1 I blocked this product because it could say that something had happened when it had not. I tried to make it do that again and could not. Approvals, Stop, crashes and changed files now end with a true account of what happened.

That is not yet a reason to approve it. The gate was set before the results were known. The product is 0.275 below it on the board's score and 2.5 below it on mine, and its last check has not finished. I will not round up. What remains is mostly proof, not repair, and it is a short list.
