# Final release decision · ShadowCode for Mac

Catherine Blackwood, Chief Adversarial Review Officer. 23 December 2026, last changed on 24 December. This file now covers ShadowCode 3.0.2, build 1214, from `fc80c2c8`, as it was published. The decision on `7ad464d2`, on which it rests, is kept below. The history is at the end.

## Verdict on 3.0.2 as published

**NOT APPROVED FOR RELEASE. It was published anyway, by the owner's decision and not mine.**

The owner was told before publishing that the board had not approved a release, and what was missing. Publishing was the owner's right. This file records it and does not approve it afterwards.

- **What still holds:** my conditional approval for the owner's own use, on the owner's own Mac with macOS 27 only. It now covers the source of 3.0.2, because the app's behaviour has not changed since `7ad464d2`. Since the check of its first start it covers the published package too, with condition 10 below.
- **What it does not cover:** release, macOS 15, macOS 26 or anyone else.
- **My score for 3.0.2: 96.25.** The source keeps its 96.5. I had taken 0.5 from "What ships is what was tested", because the published app was never started before customers could download it. Half of that returns: see "The first start of the published app".
- No P0, P1 or P2 is known to be open.

**I do not ask for 3.0.2 to be withdrawn.** It corrects a P1 that is in both earlier public versions, and its release page states its limits honestly: not notarized, not started before publishing, agents only as stand-ins, the unexplained early end, and that the review did not reach its score. For the people who already have 3.0.0 or 3.0.1, it is the better version. That is a comparison, not an approval.

### My release conditions at publication

| Condition | Result |
|---|---|
| 1. Every reviewer 95, weighted 97, Chief 97 | **Not met.** CTO and Reliability 94.5, weighted 96.525, Chief 96.0 at publication |
| 2. All GitHub jobs pass on the exact commit | Met. Run 51495175044 passed 10 of 10 on `fc80c2c8` |
| 3. SC-138 explained, or three complete checks in a row with an exit record in both app-test suites | **Not met.** `final31` is one complete check of this commit |
| 4. One reply each from the real goose and Open Interpreter; README's table of live runs renewed or says so | **Not met.** README says that no agent was run live again, but no reply exists |
| 5. My three "correct first" P3s corrected or listed in the guide | Met, by listing them |
| 6. Real signature, Apple's approval, first start checked | **Not met.** It has the owner's development signature. It is not notarized, and the published app was not started before it was published. It was started once afterwards |
| 7. Warnings on both release pages and in README on `main` | Met |
| 8. I confirm the verdict again | **Not met** |

Two steps of the project's own release procedure were not done either: opening the app from the ZIP on another Mac, and settling the licence questions before giving the app to anyone else.

### What changed since `7ad464d2`

I read the whole difference under `macos`: the version number in five source files, two tests and nothing else. The version numbers do not change what the app does. The complete check `final31` passed on `fc80c2c8` with 684, 264 and 266 tests.

### The failed job on `9568e8fb`

**A fault of the test. It reopens nothing.** I give it the number SC-139, P4, corrected in `fc80c2c8`.

- **What the log shows:** in one shipped-style job, `anOlderScrollToTheEndDoesNotStopFollowing(back: 0)` read the page at 900, about 50 ms after rows were added. It should have been at 1,050 by then. The page was later 31 points from the end, and after five more rows 181 points. So in that run the room had stopped following.
- **Why I call it the test's fault:** the test then moves the page to one point above the place it had read, so to 899. If the app's own scroll had arrived in between, that is a move up of about 150 points. The app must take such a move for a person's. The last position, 1,049, fits a scroll by the app that arrived late. The test was meant to move the page by one point.
- **What is not proven:** this test writes no record of what the system reported, so the order of the events is my reading. "The first scroll was lost" is also only one possibility. It could have been late. An independent reading by another reviewer is still missing.
- **The correction is right.** The test now waits up to half a second for the page, and still fails if the page does not get there. In both macOS 15 jobs on `fc80c2c8` it passed.

If this test, or a room in use, stops following again on macOS 15 without such a move, SC-137 opens again.

**One macOS 15 pass on `fc80c2c8` is enough.** My rule of two separate passes applies when the scrolling code changes. It did not. That code passed both app-test jobs in both attempts on `7ad464d2`, and again on `bb0e7d7a` and `fc80c2c8`. The one failure, on `9568e8fb`, is explained above. A second run for the same commit, 51498691735 on `main`, then passed too. Six jobs ran there, with both macOS 15 app-test jobs among them. Three packaging jobs are skipped on `main`: packaging-changes, the packaging dry run and flatpak. So `fc80c2c8` now has two separate macOS 15 passes.

### The first start of the published app

On 23 December, after the publication and with the owner's agreement, the coordinator started the app from the public ZIP once, on the owner's Mac with macOS 27.3. I read the record of the check, compared the checksums of the library files, and opened copies of the library from before and after. I did not see the app run.

| I had asked for | Result |
|---|---|
| It starts | Yes. It ran for about two minutes. No crash report was found |
| It shows 3.0.2 (build 1214) | Yes |
| It opens a library with a room that has an agent | **Not done.** The library was empty |
| It quits | Yes, through the menu, and no process was left |

- **The library:** the app first wrote its own copy in format 7, then moved the library to format 8. Both are intact. The owner's library was put back afterwards.
- **Not covered:** a room, an agent or a message, a library with content, a second start, another Mac or account, and what a person meets after a download with a browser. The system's own check rejects the app, as it must for one that is not notarized. The ZIP in this check had no download mark, so the "Open Anyway" step was not seen.

**Half of the 0.5 returns.** The published app does start, and that was the main doubt. The room with an agent was the part of my condition that comes closest to real use and to SC-117, and it is missing. The other 0.25 returns when the published app has opened a library with a room that has an agent, and has been started a second time with it. The "Open Anyway" step belongs to the missing notarization, for which I already take 0.5.

### SC-140 to SC-144: going back to an older version

*Ruled again on 24 December 2026, after the Support reviewer checked the correction, and again after each change of the release page.*

**What happens.** 3.0.2 moves a library in format 7 to format 8 when it first opens it. The public versions 3.0.0 (build 879) and 3.0.1 (build 885) know only format 7. By their source, they then refuse the library with "This database was made by a newer ShadowCode (schema 8). Update ShadowCode to open it." That refusal is right, because an older version must not write to a format it doesn't know. 3.0.0 then offers only Quit. 3.0.1 also offers **Move Damaged Database Aside…** as its main button, for a library that is not damaged. Whoever chooses it and opens the app again sees an empty library. Nothing is deleted: the old library stays in the folder under another name. All of this was read from the source. Nobody ran it.

| Finding | Severity | State |
|---|---|---|
| **SC-140.** The changelog, README's update steps and the guide did not say that going back needs a copy made before the update | **P3**, raised from P4 | **Closed.** Corrected in `9e597594`, confirmed by Support, by reading, and on GitHub's `main` since 24 December |
| **SC-141.** 3.0.1 calls an intact, newer library damaged and offers to move it aside | **P3**, older than this review | **Closed in the source.** `f1d92550` corrected it on 19 December, before the review: only an unreadable library gets that button. `newerLibraryOffersUpdateWithoutMovingFiles` tests it. 3.0.1 keeps the fault, so the warnings stay |
| **SC-142.** Missing recovery instructions after the 3.0.1 move | **P4** | Closed by owner direction after [testing](SC-142/README.md). Reopen as P3 on a user report. |
| **SC-143.** The release page of 3.0.2 does not name the button. Its links lead to the changelog and README of the tag `v3.0.2`, which will never have the corrected texts | **P4** | **Closed** on 24 December. The page names the button and says not to choose it, and its links lead to the corrected texts on `main` |
| **SC-144.** The release page says to drag the new version to Applications, and only then to keep a copy of the library folder | **P4** | **Closed** on 24 December. The copy is now the step before the ZIP is opened, and only people who are updating are told to make it |

**My P4 for SC-140 was too low.** I had said that it would become P3 if a person was shown to lose access to their rooms. Nobody has reported that. But the source shows a short way there, along the button that the app itself puts first, and that is enough. I had that button on my screen when I ruled on 23 December, and I did not report it. The text I suggested then did not warn about it either. Support found it, and that is why someone else checks a correction.

**The first correction was wrong.** `4e654060` said that the earlier versions leave the library alone. The public changelog and guide gave that false assurance until `9e597594` was pushed to `main` on 24 December.

I read the new texts against the source of 3.0.0, 3.0.1 and 3.0.2, and they are right.

**The release page (SC-143).** By the coordinator's report the owner agreed to the warning. The coordinator added it on 24 December. Support checked the live page, and I read its text on GitHub myself. After "don't go back to an older version with it" it says since then:

> "If you go back to 3.0.1 and it offers **Move Damaged Database Aside…**, don't choose it: your library isn't damaged. Quit and install 3.0.2 again. The current README says how to go back with your copy."

The last sentence was not in my suggestion. It is right, and its link leads to the README on `main`, which has the corrected steps. Nothing else in the page's text changed that time. The tag, the ZIP's size and checksum, and its place as the latest version are the same as before.

**The links and the order (the rest of SC-143, and SC-144).** By the coordinator's report the owner then said to fix the page first, before the records are pushed. The coordinator changed it twice on 24 December.

1. "Install on a Mac", the changelog and "Known problems" now lead to `main`, and the copy comes before the ZIP is opened, in the words I had suggested. Support checked the live page and confirmed this.
2. **My wording had a fault.** I had left out "before you update", so it also told people who install ShadowCode for the first time to copy a folder that they don't have. Support found it. The coordinator put Support's sentence on the page, and I checked that change. By the times of the saved copies, my wording was public for less than two minutes. It belongs to SC-144 and gets no number of its own.

The step now reads:

> "If you are updating, quit ShadowCode and copy the whole `~/Library/Application Support/ShadowCode` folder first. Then open the ZIP and drag **ShadowCode** to Applications."

I read the live text on GitHub. Only four lines differ from the page before these two changes: the three links and this step. No link leads to the tag any more. The README, changelog and guide on `main` are the same as at `9e597594`, and both linked sections are there. The step agrees with README. The release, its tag and its two files are unchanged.

The second change went public without a separate question to the owner. The coordinator says that the owner will be told.

**Links to `main` move with `main`.** I recommended them, and they have a price: when `main` describes a later version, the page of 3.0.2 leads to that text. That is no fault today. It is part of requirement 7 for the next version.

I did not look at the page in a browser, open the ZIP again or run 3.0.1. Nobody has tried the way back with a copy.

**SC-142 follow-up, 24 December.** The [guide](../docs/USER_GUIDE.md#recover-a-library-moved-aside-by-301) now covers quitting, preserving a fresh library and restoring copies of all three matching files. Both synthetic cases passed. This update records owner-directed closure without a new ruling by the Chief.

### What I require now

**At once, for 3.0.2:**

1. **Finish the check of the first start.** Done: it starts, shows its version, moves an empty library to the new format and quits. Missing: a library with a room that has an agent, and a second start with it. Keep a copy of the library and settings first.
2. **Settle the licence questions** for the YaRN code and the code from ggllm.cpp. The app is now with other people, so this no longer waits for a next version. I judge no legal question here.
3. **Watch the reports.** If anyone reports that the app closed by itself, lost data, or did something that a card did not show, treat it as P1 or higher until it is explained. Put a warning at the top of the release page the same day, and stop offering the version as the latest if there is no safe way around the fault.
4. Keep the warnings on the pages of 3.0.0 and 3.0.1, and the limits and the warning about 3.0.1's button on the page of 3.0.2. Do not write that the board approved 3.0.2.

**For 3.0.3, or any next version:**

1. Correct SC-130, so that a click is refused when another card has come under the pointer. Correct the two P3s where a card leaves out input or shows only a command's arguments. For 3.0.2 a text in the guide had to do. For the next version it does not.
2. Explain SC-138, or meet the condition for it below. Both app-test suites need the exit record.
3. One reply each from the real goose and Open Interpreter. Until then nobody can say that they work with the new web settings.
4. A notarized package, whose first start is checked **before** it is published.
5. `anOlderScrollToTheEndDoesNotStopFollowing` records what the system reported, and another reviewer reads the failed log of `9568e8fb`.
6. README's note for people with 2.x still names only 3.0.0 as the version they may be offered. It should name the current one (P4).
7. The texts of SC-140 stay in the changelog, README and guide, and the way back after SC-141's button is described and tried (SC-142). Before `main` describes the next version, someone checks that the way back from 3.0.2 and its known problems are still there. If not, the links on the page of 3.0.2 must lead to a fixed commit that has them.
8. All scores reach the gate, and I confirm the verdict **before** publishing.

## The decision on `7ad464d2`

*From here on this is the decision given before 3.0.2 was published. Conditions and counts that changed since then are in the section above.*

**CONDITIONALLY APPROVED**, for the owner's own use, on the owner's own Mac with macOS 27 only, under the conditions below. Not approved for release, macOS 15, macOS 26 or anyone else.

**This version did not pass the release gate.** Three conditions are not met: two reviewers are below 95, the weighted score is 96.525, and my score is 96.5. No P0, P1 or P2 is open.

**SC-117, the crash on macOS 15, is closed in the source.** Versions 3.0.0 and 3.0.1 still contain it.

This decision did not authorise publishing, merging, tagging or installing.

## The gate

| Condition | State | Result |
|---|---|---|
| Every reviewer at least 95 | CTO 94.5, Reliability 94.5. The other eight are at 95 or more | **Not met** |
| Weighted score at least 97 | 96.525 | **Not met** |
| Chief at least 97 | 96.5 | **Not met** |
| No open P0, P1 or confirmed P2 | None known | Met |
| All builds and tests pass on this Mac | The complete check `final29` passed on `7ad464d2`: 684 engine, 264 app and 266 shipped-style tests. The check before it on the same code, `final28`, did not complete (SC-138) | Met, with SC-138 open |
| GitHub | All ten jobs passed twice on `7ad464d2`. All ten jobs also passed on `bb0e7d7a`, in run 51489256435 | Met |
| Corrections evidenced and verified by someone else | Yes, with limits. In 52 of the first 80 cases the only verifier had also raised the defect. Many of the late corrections were checked by reading only | Met with a gap |
| Remaining P3s documented and justified | Fourteen, ruled on below | Met |

The weighted score uses the weights in file 17: CTO 94.5, Principal Engineer 95, CISO 97, QA 98, UX 99, Performance 96, Reliability 94.5, Accessibility 99, Product 95, Support 98.5. All ten approve. Nobody was asked to change a score to meet the gate.

## My score for `7ad464d2`: 96.5

The criteria are those of Round 1, unchanged.

| Area | Points | Round 1 | `52cb8547` | `dada19b4` | `7ad464d2` | Why points are missing now |
|---|---:|---:|---:|---:|---:|---|
| The core workflow tells the truth, completes and recovers | 25 | 16 | 24.5 | 23.5 | 24 | 0.5: a finished reply without text still appears as an empty message. 0.5: request cards can still move under a click (SC-130), and on macOS 15 the last line can stay short of the view |
| Modules agree with each other | 20 | 15 | 19.5 | 19.5 | 19.5 | 0.5: upgrades are tested only from library format 7, not from 1 to 6 |
| Tests would catch a real failure | 20 | 15 | 19 | 19 | 19 | 0.5: the new web settings were never tried with the real goose and Open Interpreter, and Open Interpreter's "Change files" refusal has no test. 0.5: the test program ended early twice and nobody knows why (SC-138) |
| Documents match behaviour | 10 | 8 | 10 | 10 | 10 | None |
| What ships is what was tested | 10 | 7 | 9 | 9.5 | 9.5 | 0.5: no notarized build exists |
| Measured performance | 10 | 7 | 9 | 9 | 9.5 | 0.5: SC-048 and long code blocks |
| Pictures of the real interface | 5 | 3 | 5 | 5 | 5 | None. Nobody has seen a live window |
| **Total** | **100** | **71** | **96.0** | **95.5** | **96.5** | |

| Change since `dada19b4` | Points |
|---|---:|
| SC-117 is closed, as I had said | +1.0 |
| GitHub tested this version and it passed, as I had said | +0.5 |
| The time to a usable window was measured: median 460 ms with 1,000 messages. It was the packaged test app, not a notarized one | +0.5 |
| New: SC-130, and what is left of the macOS 15 scrolling faults | −0.5 |
| New: SC-138 | −0.5 |

On `dada19b4` I wrote that a pass on GitHub would bring me to 97.0. I give those 1.5 points. The two new deductions are for things that nobody knew then. No deduction is for anything the owner removed from scope.

## SC-117: closed

**P1, older than this review, corrected in `dada19b4`.** AgentAvatar contained DirectoryLogo, which contained AgentAvatar. macOS 15 followed that loop until the stack overflowed. I had set three conditions:

| Condition | Evidence |
|---|---|
| Both app-test jobs pass on macOS 15 | Four full jobs on `7ad464d2`, on macOS 15.8.3, with 266 tests passed in each. I read the four logs |
| `avatarsAndLogosDoNotContainEachOther` ran and passed there | Yes, in all four. It also passed in every earlier app-test log I looked at from `986f11f4` on, including the runs that failed for scrolling |
| The Principal Engineer's verification is in the records | Yes, in file 03 |

I read the code again: neither view contains the other. If a crash of this kind is seen again on macOS 15, SC-117 opens again. A failed scrolling test is not a reason to open it.

**What closing does not mean:**

- **3.0.0 and 3.0.1 still have the fault.** The warnings in the README, the changelog and the guide must stay as long as those versions can be downloaded. They are now public. On the owner's instruction, both release pages start with a warning, and README on `main` has one too. Since 3.0.2 they tell people to install that version.
- Nobody has run the released app on macOS 15. The evidence is from GitHub's virtual Mac. There the packaged app was started only with an empty library.
- Every review round missed this fault, including mine. I approved `52cb8547` with it.

## SC-138: the test program ended early, cause unknown

**P3, open. It may stay open under this verdict. It may not simply stay open for a release.**

- **What happened:** in `final24` and `final28` one app-test suite stopped in the middle of a test, with exit code 0 and no failed test. So an unfinished run looked like a pass, and `e8b44c0a` was first recorded as having passed the complete check. That was wrong.
- **What is known:** the system logs show that the exit began on the program's main thread. A normal end begins on another thread. No crash and no forced end was found. It did not come back in 18 targeted repeats, 2 whole repeats and `final29`.
- **What is not known:** who asked for the exit, and whether the app itself can do this. It has never been seen in the app. Both cases were on macOS 27, the system this approval is for, so I do not dismiss it.
- **Why P3:** the only shown effect is on the checks. A run without a summary now fails, on this Mac and in GitHub's app-test jobs. `bb0e7d7a` adds the same rule to GitHub's engine tests, queue benchmark and long export.
- **Why it may stay for the owner:** an ordinary quit saves drafts and closes the library first. After a sudden end, saved work survives. Text that was not saved yet could be lost.

**If the app itself is ever seen to end like this, it is a P1 and this approval is suspended.**

## Severities of SC-118 to SC-137

I confirm the proposed severities and rate the three that had none.

| Defect | Ruling | Reason |
|---|---|---|
| SC-118 | P2 | It took the page away from someone who was reading. Nothing was lost |
| SC-119 | P2 | Every card named keys that answer only the first request. A person could answer another request than the one they meant |
| SC-120 | P2 | README offered a version with a known P1 to the people it affects |
| SC-121, SC-132 | P2 | A page could freeze for good. Both came from our own corrections, were shown only in test programs and were never released. In a released version, or seen in a real room, each would be a P1 |
| SC-122 to SC-129, SC-131, SC-133, SC-134 | P3 | A wrong place, a slow moment, a missing text or a loose test, with a simple way back |
| SC-130 | P3, partly open | See below |
| **SC-135** | **P3** | The room stopped following a reply until the person scrolled down. No text was lost |
| **SC-136** | **P3** | A person's first small scroll up was taken back. Never released. QA checked the correction in a program of its own, so it is closed |
| **SC-137** | **P3** | The page landed one point higher, and the room stopped following. The same effect as SC-135. Corrected in `7ad464d2` and closed |

**On SC-137.** The same scrolling code passed four macOS 15 jobs and then failed two. On `7ad464d2` its test passed 20 of 20 times in four jobs, and a new case fails on the old code. That is enough to close it. It is not proof that no rare timing fault is left. After `1690a8c8`, the app tests on GitHub failed for eight of the eleven versions that were sent there. This code is fragile. After any change to it, the macOS 15 app tests must pass twice, in runs that are really separate.

## Open P3s: fourteen

"Supported agent" means one that ShadowCode offers.

**New since `52cb8547`:**

| Item | Ruling |
|---|---|
| SC-130, cards can move without a new pause for clicks | May stay for the owner's use. It needs two or more waiting cards and a move of about a card's height just before the click. **Correct this one first**, because one click could then approve the wrong request. It becomes P2 if anyone shows a click that reaches the wrong card |
| SC-138 | May stay for the owner's use, as above |

**From the CISO's check of SEC-C24.** All six may stay. He knows of no supported agent that acts on what is hidden.

| Item | Note |
|---|---|
| Extra input beside a change that the agent attached itself is hidden | **Correct second.** Attaching the change is the protocol's normal form, so this gap is the easiest one to meet |
| A command that isn't text, with a list of arguments: only the arguments are shown, as if they were the command | **Correct third.** Such a card shows something untrue. It should only be deniable |
| A path name that holds an object counts as shown | |
| An extra field inside an `edits` entry is hidden, for an agent whose names ShadowCode doesn't know | |
| A title over 200 characters is cut without a mark | |
| Right-to-left and invisible characters aren't marked | Older |

**Any of these six becomes P2 if a supported agent can use it to change files, run something or send data that the card doesn't show.** SEC-C24 went exactly that way. Someone must check it again whenever an agent's fixed version changes.

**Ruled on earlier, unchanged.** All may stay.

| Item | Why |
|---|---|
| SRE-C10, any number of waiting cards | It needs a faulty or hostile agent. Stop still worked and nothing was lost |
| SC-099, two developer tests print a real key | Nobody runs those tests with the key set, or shares their output, until the owner allows the one-line correction |
| Two moves to one new name | Both moves are on the card. It is P3 because a file's content can be lost |
| An ACP move that names its target only among its places | ShadowCode can't know which file is the target, and it names them |
| OpenCode's `patch` tool, a move onto an existing file | The tool is offered only for some model names. It becomes P2 if a model that ShadowCode offers gets it |
| A false old text in an agent's own diff | The new text is shown. ShadowCode should compare the old text with the file |

## Open P4s

All may stay. These are the new ones that matter most:

| Item | Ruling |
|---|---|
| The last line can stay about 31 points short on macOS 15, if the last try lands short (QA-C19) | P4. The next line or a small scroll corrects it |
| A first slow step up of 1.5 points or less can be taken back once | P4. The next step counts |
| A very slow scroll that the system reports neither as a scroll nor as a key never lets go of the end | P4. It becomes P3 if a real assistive tool scrolls that way |
| Visible jumps back in a burst on macOS 15 | P4. It becomes P3 if it is seen in ordinary use |
| A room once opened 311 points from the top, at `e8b44c0a`, not explained | P4. It becomes P3 if it is seen again |
| No record of who asks for an exit in the plain app-test suite | P4. It should come with the work on SC-138 |

- **The web settings, never tried with the real programs:** this is missing evidence, not a known defect, so I give it no severity. It may stay open for the owner's use, with condition 4 below. It may not stay open for a release.
- **SC-048 and the other P4s in file 19:** the reasons are fair.
- That no library copy exists until the format changes may stay as a stated limit. I would still improve it early.

## Conditions

**For the owner's own use:**

1. Before replacing the installed app, keep a copy of it, of its library and of its settings. Upgrades are tested only from library format 7, and no run used the owner's real library.
2. Use it on projects that have a backup or version control. Every agent in the checks was a stand-in.
3. **Deny any card that does not make clear what would change, run or be sent.** Deny it too if it says that ShadowCode can't read or show something. With several requests waiting, look at the card again just before you click.
4. Before relying on goose or Open Interpreter, get one reply from each. If one gives no answer, don't use it, and report it.
5. Don't run the two tests of SC-099 with a real key set.
6. If a card ever shows something other than what happened, stop using the app and report it. This approval is then suspended.
7. Use it only on macOS 27.
8. **If the app ever closes by itself, stop using it, note the time and report it.** This approval is then suspended (SC-138).
9. This approval replaces all earlier ones. Do not go back to an earlier version of this branch.
10. *Added for the published 3.0.2:* copy the whole library folder before the first start. Then make a room with an agent, quit, and start the app again before you rely on it. If the app closes by itself, condition 8 applies.

**For APPROVED FOR RELEASE, in addition:**

1. Every reviewer reaches 95, the weighted score reaches 97, and my score reaches 97.
2. All GitHub jobs pass on the exact commit that is released. If the scrolling code changes, both macOS 15 app-test jobs must pass twice, in runs that are really separate.
3. SC-138 is explained and not a fault of the app. If it can't be explained, the exact release commit needs three complete local checks in a row, each with a record of who asks for an exit in both app-test suites, and I must then accept in writing that the cause stays unknown.
4. The real goose and Open Interpreter have each given one reply with the new web settings. README's table of live runs describes 3.0.1, so it must be renewed or say so.
5. The three P3s marked first, second and third are corrected, or listed as known problems in the Mac part of the guide.
6. The final package has the real signature and Apple's approval, and its first start is checked.
7. The warnings about 3.0.0 and 3.0.1 stay on both release pages, and README on `main` has its warning before or with the release.
8. The records carry these rulings, and I confirm the verdict again.

If the product code changes, the complete local check must also pass again. A check without the summaries of all three test suites is not complete.

| What would return my points | Points |
|---|---:|
| SC-130 is corrected with a test, and the last line no longer stays short on macOS 15 | 0.5 |
| SC-138 is explained, and the cause is not in the app | 0.5 |
| Both real agents answer with the new web settings, and the "Change files" refusal has a test | 0.5 |
| The empty message is corrected, with a test | 0.5 |
| Upgrades from library formats 1 to 6 are tested | 0.5 |
| A notarized build is checked | 0.5 |
| SC-048 and the cost of long code blocks are settled | 0.5 |

Any one of these brings my score to 97.0. The other gate conditions are separate.

## Settled earlier

**SEC-C24, P2, closed on `52cb8547`.** goose sends every request without a kind and cuts long titles, so a person could approve a request without seeing the whole address or the data that would leave the Mac. The card now lists the whole input, or can only be denied. goose and Open Interpreter get settings that close http and https. I had first rated the gap P3, and that was too low. `dcbed274` still has the fault and should not be used.

**My three earlier "correct first" items are closed:** a request that shows only its title, a command that holds only the agent's own text, and CPO-C14, a guessed folder shown as a fact.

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
| SC-095, SC-099, CTO-C8 | P3 | SC-099 is open. The other two are closed |
| SC-098 | P4 | |

## What this decision covers

It covers only what was checked: one Mac with macOS 27.3, GitHub's virtual Mac with macOS 15.8.3, stand-in agents and test libraries.

**Never tried:** macOS 26, a real Mac with macOS 15, a real trackpad there, the released 3.0.x app on macOS 15, and the real goose and Open Interpreter with the new settings.

The owner removed these from scope, so they are **not** covered and cost no points: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, removing a drive, power loss, a spoken VoiceOver review by a person, and first-time human users.

For this decision I read the correction of SC-137 and the whole file that keeps a room's place, GitHub's logs of both app-test jobs and the engine tests in both attempts, the failed logs of `cad1c172`, the summaries of `final24`, `final28` and `final29`, the system logs around both early ends, the latest sections of eight reviewers, and the register. Performance and the Principal Engineer reported their final scores only to the coordinator. I ran no builds and no tests. My own tests of ten corrections, in file 12, were on `ef06da3b`.

## Statement

*Written for `7ad464d2`, before 3.0.2 was published.*

In Round 1 I blocked this product because it could say that something had happened when it had not. That is corrected.

Since then a new system found a crash that eleven reviewers had missed, and correcting the scrolling there took many attempts. Several of them brought a new fault. The board found those faults, recorded them and did not hide them. That is how it should work. It also shows that a green run is evidence and not proof.

The owner may use this version, with care, on macOS 27. I do not approve it for release. It is close, and close is not the gate. I gave back every point I had promised, and I took two half points for what we have learned since. I will not round up.

## History

| Date | Commit | Score | Verdict |
|---|---|---:|---|
| 22 December 2026 | `92eb5ffc` | 71 | Blocked |
| 23 December 2026, provisional | `ef06da3b` | 94.5 | VERIFICATION INCOMPLETE. The full local check was unfinished. It later passed, and then the code changed |
| 23 December 2026 | `dcbed274` | 95.0 | CONDITIONALLY APPROVED, for the owner's own use only. One of the P3s I named proved to be a P2, SEC-C24. **This approval no longer applies** |
| 23 December 2026 | `52cb8547` | 96.0 | CONDITIONALLY APPROVED, for the owner's own use only. Replaced |
| 23 December 2026 | `dada19b4` | 95.5 | CONDITIONALLY APPROVED, for the owner's own use on macOS 27 only. SC-117 was open. Replaced |
| 23 December 2026 | `7ad464d2` | 96.5 | CONDITIONALLY APPROVED, for the owner's own use on macOS 27 only. SC-117 is closed. SC-138 is open |
| 23 December 2026 | `fc80c2c8`, published as 3.0.2 (build 1214) | 96.0 | NOT APPROVED FOR RELEASE. Published by the owner's decision. The conditional approval for the owner's own use on macOS 27 continues |
| 23 December 2026, after the first start was checked | the published 3.0.2 (build 1214) | 96.25 | Unchanged: NOT APPROVED FOR RELEASE. The conditional approval for the owner's own use on macOS 27 now covers the published package. SC-140 is open |
| 24 December 2026, after the texts for SC-140 were corrected | the published 3.0.2 (build 1214) | 96.25 | Unchanged. SC-140, P3, is closed: `9e597594` is on `main`. SC-141, P3, is closed in the source. SC-142 and SC-143, both P4, are open |
| 24 December 2026, after the release page was changed | the published 3.0.2 (build 1214) | 96.25 | Unchanged. SC-143, P4, is closed in part: the page of 3.0.2 now warns about 3.0.1's button. The rest of SC-143, SC-142 and the new SC-144, all P4, are open |
| 24 December 2026, after the links and the order on the release page were corrected | the published 3.0.2 (build 1214) | 96.25 | Unchanged. SC-143 and SC-144, both P4, are closed. SC-142, P4, is open |
| 24 December 2026, after recovery testing | the published 3.0.2 (build 1214) | 96.25 | SC-142 closed by owner direction. Documentation and test evidence only. No rescore or change to the verdict. |
