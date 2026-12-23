# ShadowCode for Mac: Chief Information Security Officer review

Reviewer 03, Evelyn Morgan. Round 1. Scope: the native Mac app and the documentation customers rely on.

## 1. Executive summary

**Can customers reasonably trust this company with their information?** Mostly, but not yet on the terms the app states. Credentials, local services, downloads and helper processes are handled with real care. The weaknesses sit at the two places a customer depends on most: the approval card and the promises about privacy.

The app says a change outside the project folder is always refused. That check looks only at the previews attached to a card. A card can lose previews (more than 20 files) or never receive one (a delete that names only a path), and the check then allows approval. Command cards can also hide part of the command. Deleting a room keeps the opening text of its messages in Activity. The security policy still describes the Linux product, and the README is wrong about Hermes commands.

I found no credential exposure or unauthenticated data service.

**Score: 76/100. Recommendation: do not release until SEC-C1 to SEC-C6 are fixed and verified.**

## 2. Scoring criteria (locked) and initial score

| Criterion | Weight | Score | Why |
| --- | ---: | ---: | --- |
| Access control and approval enforcement | 20 | 13 | Read-only agents are denied automatically, asks expire and paths resolve symlinks. SEC-C1, C2, C3 and C7 weaken the central guarantee. |
| Credential storage and handling | 15 | 14 | Keychain for keys, random tokens, environment-only delivery and constant-time comparison. |
| Local service authentication and network boundaries | 15 | 14 | Loopback only, a key per agent, size and time limits, origin checks and private-address refusal. A documented DNS rebinding gap remains. |
| Platform hardening and supply chain | 15 | 13 | Hardened runtime with no entitlements, pinned runtimes and model hashes. The public build is documented as not notarized. |
| Privacy disclosures and security documentation | 15 | 9 | Settings is mostly candid. SEC-C5, C6 and C8 are wrong or missing. |
| Retention, deletion and data at rest | 10 | 5 | Private folder, 0600 database and secure delete, but deletion is incomplete (SEC-C4, C9, C10). |
| Diagnostic and logging privacy | 10 | 8 | Full preview before saving, and logs are redacted. Pattern-based redaction is applied where the user needs the original (SEC-C3). |
| **Total** | **100** | **76** | |

No criterion includes the checks the owner removed from scope, so no weight was moved.

## 3. Areas inspected

Keychain, redaction, path guard, link policy, database permissions, approval creation and decisions, the ACP, OpenClaw, Pi, Open Interpreter, OpenCode, goose, nanobot, Hermes and Grok Bot adapters, local model gateway, tool server, web fetcher, T3 sign-in, runtime installation, helper processes, storage report, deletion, diagnostics, entitlements, build scripts, CI, in-app Help, Settings, README, user guide and SECURITY.md.

## 4. Evidence collected

- Compiled the unmodified kit sources with a small harness that uses a disposable database and harmless inputs. Results:
  - A 21-file patch produced 20 previews. None was marked outside, although file 21 was outside. A one-file control was marked outside.
  - A delete containing only an outside path produced no preview and no note.
  - `$ BUILD_TOKEN=$(./scripts/anything.sh) make` became `$ BUILD_TOKEN=[redacted] make`.
  - After a room was purged, its Activity text was still in the database.
- Traced each approval from the adapter to the card and the decision.
- Read the shared baseline: 483 tests in one bundle with 1 issue, and 89 passing tests in the other. The failing test is `activityShowsSandboxedCommandsAndBlanketAccessDeclines` in `OpenInterpreterTests`. I did not diagnose it.
- Viewed one rendered snapshot, the default light room. No approval card was visible, so approval-card statements here come from source.

## 5. Confirmed deficiencies

| ID | Severity | Category | Defect |
| --- | --- | --- | --- |
| SEC-C1 | P1 | Approval enforcement | Cards drop files after the first 20, including outside-project files, and stay approvable |
| SEC-C2 | P2 | Approval enforcement | A path-only delete, edit or move gets no preview or outside check |
| SEC-C3 | P2 | Informed approval | Redaction hides executable parts of a command |
| SEC-C4 | P2 | Deletion | Message excerpts survive permanent room deletion |
| SEC-C5 | P2 | Documentation | README says commands always ask, but Hermes commands may not |
| SEC-C6 | P2 | Documentation | SECURITY.md describes the Linux engine, not the Mac app |
| SEC-C7 | P3 | Approval enforcement | "Always" is sent when no "once" option exists |
| SEC-C8 | P3 | Disclosure | Help understates what Grok Bot receives |
| SEC-C9 | P3 | Retention | Removing an agent leaves its private folder without saying so |
| SEC-C10 | P3 | Data inventory | The storage "Total" omits several data folders |

### SEC-C1. Files beyond the first 20 escape the card and the check

- **Files:** `macos/Sources/ShadowCodeKit/Adapters/OpenClaw/OpenClawToolPreview.swift:49-52`; `Adapters/ACPSession.swift:220`; `Coordinator/Coordinator.swift:1683`; `macos/Sources/ShadowCodeApp/Views/InspectorView.swift:118,176,216`.
- **Evidence:** executed preview, then traced decision. Both the disabled button and the final check test only `approval.diffs`.
- **Reproduction:** build a patch that adds 20 project files and then one file outside. Inspect the resulting card data.
- **Expected:** every file is shown and the request can only be denied.
- **Actual:** 20 inside files are attached. For OpenClaw a text note says ShadowCode won't approve the outside change, yet nothing blocks approval. The general ACP path cuts content at 20 items with no note.
- **Impact:** a person can approve changes they were not shown, against an "always on" promise in Settings. Whether OpenClaw itself then refuses the outside write was not tested.
- **Root cause:** a display limit was applied to the data used for enforcement.
- **Smallest complete correction:** calculate the outside flag and total file count before trimming, and store them on the request. Refuse any request that cannot be shown completely. Apply the same rule to the 20,000-line patch parser limit.
- **Regression test:** 21-file OpenClaw and ACP requests with only the last file outside must be impossible to approve through the coordinator.

### SEC-C2. A path-only change has no preview or outside check

- **Files:** `Adapters/ACPSession.swift:231-251`; `Adapters/OpenClaw/OpenClawToolPreview.swift:147-160`; `Coordinator/Coordinator.swift:1683`.
- **Evidence:** executed preview function and complete trace.
- **Reproduction:** an ACP request with kind `delete` and input containing only a path outside the project.
- **Expected:** the card names the target, shows what is removed and allows only Deny.
- **Actual:** no previews and no note. The outside warning is reserved for kind `other`, so approval is available.
- **Impact:** the person sees only a title chosen by the agent. I did not confirm which shipping agents send this form.
- **Root cause:** missing information is treated as safe. The Open Interpreter adapter already declines cards it cannot fill in.
- **Correction:** check every path and location in the request, including move destinations. Decline a file change that cannot be previewed.
- **Regression test:** path-only delete, edit and move requests, inside and outside the project.

### SEC-C3. Redaction changes the command being approved

- **Files:** `Support/Redactor.swift:23`; `Adapters/ACPSession.swift:252-254`; `Adapters/Pi/PiRPCSession.swift:217`; `Adapters/OpenInterpreter/AppServerSession.swift:316,328`.
- **Evidence:** executed. A command substitution assigned to a name containing TOKEN disappeared.
- **Expected:** the person sees everything that will run, or is told plainly that part is hidden and cannot approve it unseen.
- **Actual:** only `[redacted]` appears. In the ACP path, text over 20,000 characters is also cut without a marker.
- **Impact:** consent is not informed.
- **Root cause:** a storage rule is reused for the live decision.
- **Correction:** show the original command in memory for the live decision and store the redacted copy. Mark or refuse truncated commands.
- **Regression test:** a command substitution in a secret-named variable stays visible live and is redacted in the database.

### SEC-C4. Room deletion leaves message excerpts

- **Files:** `Coordinator/Coordinator.swift:1367`; `Persistence/Store.swift:56-58,612-622,1651-1658`; `macos/Sources/ShadowCodeApp/Views/SidebarView.swift:229-231`.
- **Evidence:** executed against a disposable store. Starting a task logs the first 120 characters of the message. Activity has no link that deletes it with the room, and the code contains no Activity delete.
- **Expected:** after the 30-second Undo period, the room's text is gone, or the dialog says what remains.
- **Actual:** the excerpts remain without a time limit. The dialog says messages are deleted. It does not mention Activity, or documents agents made for the room in the app's own folder.
- **Impact:** private text outlives a deletion the customer was told could not be undone.
- **Correction:** delete or anonymize Activity for the purged room in the same transaction, clean up existing orphans, and disclose or offer to delete room documents.
- **Regression test:** purge a room and search the whole database for a marker message.

### SEC-C5. README contradicts Hermes command behavior

- **Files:** `README.md:85-90`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:211`.
- **Evidence:** the README says commands ask once allowed, with Open Interpreter as the only exception. Settings says Hermes runs commands it does not consider dangerous without asking, unsandboxed.
- **Impact:** customers may enable commands on a false assurance. Such commands can also change files without a card. The switch sits under a "Hermes" heading but supplies the default for other agents.
- **Correction:** correct the README, repeat the exception in the Hermes description, and name the setting for its real scope.
- **Regression test:** a documentation check that lists Hermes as an exception.

### SEC-C6. SECURITY.md is for a different product

- **File:** `SECURITY.md`, from "What ShadowCode is not" onward.
- **Evidence:** it says commands run "as your Linux user" and explains bubblewrap and Landlock. It has no section for the Mac app's Keychain use, gateway, approvals or lack of an operating-system sandbox.
- **Impact:** Mac customers cannot find accurate security limits in the official policy. The private reporting route is good and should stay.
- **Correction:** add a Mac 3.x section first and label the existing text as 2.x.
- **Regression test:** check that supported versions and the Mac section exist.

### SEC-C7. "Always" may not become "once"

- **Files:** `Coordinator/Coordinator.swift:1686-1688`; `macos/Sources/ShadowCodeApp/Model/AppModel.swift:982-984`; `SettingsView.swift:205`.
- **Trace:** if an agent offers only an always or session option plus a refusal, the app finds no "once" option and sends the standing permission.
- **Impact:** it breaks an "always on" statement. No shipping agent was observed doing this.
- **Correction:** refuse the request and explain why. **Test:** options containing only `allow_always` and `reject_once`.

### SEC-C8. Grok Bot disclosure is incomplete

- **Files:** `macos/Resources/Help.html:43`; `README.md` Grok Bot note; `Adapters/GrokBot/GrokBotSession.swift:67-75`.
- **Trace:** Help says Grok Bot receives "only the message you send it". The request also includes the room title and a delivery folder path, which normally contains the Mac account name.
- **Correction:** disclose both, and leave out the room title. **Test:** compare the request fields with the documented list.

### SEC-C9. Agent removal leaves private data

- **Files:** `Coordinator/Coordinator.swift:558-572`; `macos/Sources/ShadowCodeApp/Views/AgentsView.swift:267-270`.
- **Trace:** removal closes sessions and revokes credentials, which is correct. It never removes the agent's private folder, and the dialog does not say so.
- **Correction:** offer to delete the folder, or state its location and retention. **Test:** remove an agent and check the chosen result.

### SEC-C10. Storage total is incomplete

- **File:** `Coordinator/Storage.swift:43-49`.
- **Trace:** agent runtimes, documents, damaged-library backups and the Grok Bot drop folder are not counted, but the screen says "Total".
- **Correction:** add the categories or rename the total. **Test:** place a file in each folder and compare totals.

## 6. Concerns needing verification

1. **Top concern:** OpenClaw's read tool passes ShadowCode's guard without a path check, while the app says it reads files "in the room's project folder". Hermes has similar wording. Check with the pinned runtimes and a harmless file outside a test project.
2. Which shipping agents send the request forms in SEC-C2 and SEC-C7.
3. Keychain items request "after first unlock" protection but use the login keychain, where that attribute may not apply. The code comment may overstate protection.
4. The web fetcher's private-address list omits some IPv6 transition ranges, and it accepts a redirect from HTTPS to HTTP.
5. The README documents a DNS rebinding gap in web page reads.

## 7. Preferences and P4 enhancements

- State whether Time Machine and other backups include conversations and agent folders.
- Offer an Activity retention setting.
- Report purge failures instead of ignoring them.

## 8. Required tests

The regression tests above, a full-database deletion scan, pinned-runtime read confinement checks, and rendered approval cards for incomplete, outside and long commands.

## 9. Unverified areas

- Behavior of the real agent runtimes after approval.
- A Developer ID signed and notarized package from this source. The shared test package is ad hoc signed with the hardened runtime on.
- Rendered approval cards.
- Out of scope: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review and first-time human users.

## 10. Initial release recommendation

**Reject for now.** The foundations merit trust and the corrections are contained. Fix SEC-C1 to SEC-C6, verify them independently, and rescore with the same criteria.

## Round 2 (final)

Version `9ab34eae`, compared with `111b4ca0`. **Score: 89/100. With the owner's decisions settled: 92/100.**

**Recommendation: do not release yet.** Nineteen of my twenty corrections hold. One is reopened, and its cause also opens two other holes in the project-folder limit. All three are small corrections in two files. No credential exposure was found, and no way for this version's tests to reach the owner's data.

### Scores

Same criteria and weights as Round 1.

| Criterion | Weight | Round 1 | Round 2 | Why |
| --- | ---: | ---: | ---: | --- |
| Access control and approval enforcement | 20 | 13 | 15 | Every file is shown and checked, standing permissions are refused, and late approvals are not recorded. Some path spellings still get past the folder check. |
| Credential storage and handling | 15 | 14 | 14.5 | Test builds with a private library keep keys in memory. The Grok sign-in no longer gets the app's whole environment. |
| Local service authentication and network boundaries | 15 | 14 | 14 | No change. |
| Platform hardening and supply chain | 15 | 13 | 13 | No change to the public build. |
| Privacy disclosures and security documentation | 15 | 9 | 14 | The Mac section, the command rules and the Grok Bot disclosure are accurate. |
| Retention, deletion and data at rest | 10 | 5 | 8.5 | Activity goes with its room, removal names the agent's folder and the total counts everything. |
| Diagnostic and logging privacy | 10 | 8 | 10 | The live text and the stored text are now separate. |
| **Total** | **100** | **76** | **89** | |

### Remaining deductions

| Points | Reason | What restores them |
| ---: | --- | --- |
| 2 | SEC-C16: a write outside the project can be approved | Its correction |
| 1.5 | SC-022 reopened: OpenClaw can read outside the project | Its correction |
| 1.5 | SEC-C15: Pi can read outside the project without asking | Its correction |
| 0.5 | Two agent descriptions promise a read limit that does not hold | The same two corrections |
| 1 | SEC-C17: deleted rooms stay in earlier library copies, and the dialog does not say so | One sentence in the dialog, or removing the copies |
| 0.5 | Approval titles stored before SC-071 stay unredacted | Redact them once at launch, or say so |
| 1 | Web reads: the documented DNS rebinding gap, and a redirect from https to http is accepted | Connect to the checked address, and refuse the downgrade |
| 1.5 | The public build is not notarized (owner) | A signed and notarized build |
| 0.5 | CI has not run on this version (owner: not pushed yet) | A passing run |
| 0.5 | Private reporting is off on GitHub (owner) | Turn it on |
| 0.5 | SC-099: two older Rust tests can print a key from the environment when they fail (owner) | Permission for the one-line correction |

### Results

Tests: 221 passed in my first run and 96 in the second. None failed, and the check of the owner's folders was clean both times.

| ID | Result | Evidence |
| --- | --- | --- |
| SC-006 | VERIFIED | 21-file tests for OpenClaw and ACP passed through the coordinator. Nothing is trimmed before the check. |
| SC-008 | VERIFIED | One sentence per agent feeds every screen. The screen and document tests passed. |
| SC-019 | VERIFIED | Path-only delete, edit and move tests passed. My own delete and move to a plain outside path gave a card marked outside. SEC-C16 is the neighbouring case. |
| SC-020 | VERIFIED | The hidden part shows live and is redacted in the library. Cut commands can only be denied. |
| SC-021 | VERIFIED | Activity goes with the room in one step, and old leftovers are removed once. SEC-C17 is the neighbouring case. |
| SC-022 | **REOPENED** | See below. |
| SC-023 | VERIFIED | The card ends at 580 seconds and the guard at 590. Tested with a short limit, not the full wait. |
| SC-024 | VERIFIED | Settings says the default is for all agents. The profile shows the inherited value. |
| SC-028 | VERIFIED | The Mac section comes first, and its command table matches the adapters. |
| SC-054 | VERIFIED | Over 20,000 characters is refused and nothing is sent. |
| SC-066 | VERIFIED | Without a "once" option, only Deny is accepted. |
| SC-067 | VERIFIED | The request fields match Help and README. The room title is gone. |
| SC-068 | VERIFIED | The folder is kept or deleted by choice, and only inside the agents folder. |
| SC-069 | VERIFIED | Every entry is counted. Unknown ones go to "Other files". |
| SC-071 | VERIFIED | The title, the detail and the reason are redacted before they are written. |
| SC-082 | VERIFIED | Only the released identifier gets the real library. A path inside it, in other letter case, was refused in my own run. |
| SC-083 | VERIFIED | Empty and blank home values and an empty library value were refused in my own run. Includes `ff220418`. |
| SC-084 | VERIFIED | Both parts. The notes forbid keychain commands and a test guards them. The memory store is used, and an empty identifier gets the development name. |
| SC-085 | VERIFIED | Test builds and copies without an identifier use a private home for agents. |
| SC-096 | VERIFIED | The sign-in gets the adapter's home and a clean environment. The real sign-in was not run. |

### New and reopened defects

**How the three path defects were checked.** I called ShadowCode's real functions with a harmless file outside a throwaway project. I then gave the same paths to the path functions taken from the pinned OpenClaw 2026.12.8 source and the pinned Pi 1.10.0 program. No agent was started. In both agents, the path that ShadowCode took for a place inside the project led to the outside file. OpenClaw's step was simplified for relative names that start with "@", which these cases do not use.

**SC-022 reopened, P2. OpenClaw still reads outside the project without a card.**
- **Where:** `Adapters/ChangePreview.swift:13-14`, used at `Adapters/OpenClaw/OpenClawAdapter.swift:233-236`.
- **Input:** a read of `@file:///full/path/outside.txt`. ShadowCode refuses `file:` and `@/path`, but not the two together. It answers "inside", so the read is allowed. OpenClaw drops the "@", opens the file address and returns the outside file.
- **Second route:** a link in the project that leads outside, named with a different kind of space or with the ending `</arg_value>>`. ShadowCode sees a name that does not exist. OpenClaw corrects the name and follows the link.
- **Correction:** return the checked full path to the guard and let it replace the tool's path. Until then, refuse `file:` after "@", other Unicode spaces and that ending, and allow a read only if exactly that file exists.

**SEC-C15, P2. Pi reads outside the project without asking.**
- **Where:** `Adapters/Pi/PiAdapter.swift:134-144`.
- **Input:** `@/full/path`, `@~/file`, `file:///full/path`, or a name with a non-breaking space that leads to a link. The gate did not ask. A plain outside path did ask.
- **Impact:** Pi runs with the person's own home folder, so `@~/…` reaches private files. The app says Pi cannot "read outside the project folder without asking". The text could enter a room where a cloud agent also works. The gate is older than this review. The "@" correction was made in the Swift check only.
- **Correction:** make the gate read a path as Pi does before it checks it. Ask when unsure.

**SEC-C16, P2. A write outside the project can be approved.**
- **Where:** `Adapters/ChangePreview.swift:13-14`, used by the OpenClaw and Pi previews.
- **Input:** a write to `@file:///full/path/outside.txt`. The card is marked inside, says "Create", calls an existing file new and offers Approve. The address both agents would write to is the outside file.
- **Impact:** Settings lists "File edits outside the room's project folder are refused" as always on. The odd path is visible on the card, which lowers the risk but does not remove it.
- **Correction:** the same as SC-022. Test each spelling for read, write and edit, for both agents.

**SEC-C17, P3. A deleted room stays in earlier library copies.**
- **Where:** `Persistence/LibraryBackup.swift:49-53`; `Views/SidebarView.swift:229-243`.
- **Trace:** an update that changes the library's format keeps a full copy, and up to three stay without a time limit. Deleting a room changes only the current library. The dialog names what stays but not these copies. SC-018 added the copies, so this came with a correction. SECURITY.md does mention that copies exist.
- **Correction:** say it in the dialog, or remove older copies when a room is deleted for good.

### The two questions

- **Can OpenClaw read outside the project through skill files or another tool?** Not through skill files: a skill file on disk outside the project is refused by the same check, and built-in skill text comes from memory. Yes through the read tool, as above. With commands allowed, an approved command can also read outside. SECURITY.md says not to treat the project folder as a limit on reading, but the text in the app suggests one.
- **Does Open Interpreter keep to the project folder?** Its settings allow reading only the project and the system files that tools need, with no writing and no network. The project's records say an outside read was refused in a live run. I did not repeat that run. The app's short text leaves out the system files.

### Not checked

- No real agent, account, sign-in, Keychain item, shipped app or probe was started.
- The three path defects were not run through a live OpenClaw or Pi.
- Whether Open Interpreter replaces an existing file when its patch says "add" or "move". If it does, the card would not show the old text.
- The packaged test app in the coordinator's complete check was not finished when I wrote this. Its Swift tests had passed (619 and 212).
- CI on GitHub, notarization, and the full 590-second wait.

## After Round 2

**Current score: 95.5/100, or 98.5 with the owner's decisions settled.** See "Recheck of the corrections" at the end of this section. The text before it describes the version it names.

Version `467218aa` (path, approval, Retry and memory corrections), with the setup corrections up to `e18b7b44`. **Score: 92.5/100. With the owner's decisions settled: 95.5/100.** Round 2 was 89.

**Recommendation: two more small path corrections before release.** The holes I reported in Round 2 are closed. Running the agents' own path code found others next to them.

### Results

| ID | Result | Evidence |
| --- | --- | --- |
| SC-022 | **PARTLY CLOSED** | Every spelling from Round 2 now asks or is refused. Three other OpenClaw spellings still pass, see below. |
| SC-100 | VERIFIED, with one new hole | Screenshot names are accepted again. One rare space mark gets past the rule in Swift and in Pi's gate, see below. |
| SEC-C15 (Pi reads) | VERIFIED for its inputs | The gate asks for `@/path`, `@~/file`, `file:///path` and a name with a no-break space that leads to a link. |
| SEC-C16 (writes outside) | VERIFIED for its inputs | In 100,000 generated names, the only approvable writes that led outside were OpenClaw's Office endings, see below. |
| SEC-C17 | VERIFIED (SC-102) | All three deletion dialogs mention the library copies when there are any. Read by me, and run by the Customer Support reviewer. |
| SC-101 | VERIFIED | Files are compared before a retry, and a file that was changed since is left alone. By reading and the project's tests. |
| SC-104 | VERIFIED | The title is a label on a note that waits for review. The whole note is kept, and its page shows it. It plays no part in approving a change. By reading and the tests. |
| SC-108 | VERIFIED | I sent four answers at once to 600 requests: approve, deny, expire and "not sent". One answer won each time, the record matched it, and no late approval was accepted. A request that never reached the agent is recorded as expired. |

Tests: 77 passed, none failed, and the check of the owner's folders was clean.

### Does accepting unusual spaces again reopen anything?

**Yes, one narrow way, for reads.** The rule makes every unusual space plain. The agents do that for most of them, but not for the Ogham space mark (U+1680). A name with that mark, another unusual space and a character such as "²" is read by the agent as a name that ShadowCode never checks. If that name is a link that leads outside, the read is allowed without a card. The version before (`7564dd7a`) refused it. Writes are safe, because a changed space can only be denied.

I generated 100,000 names and put a link at a name the agent itself would open. Pi's gate let 535 of 83,923 outside reads through, and all 535 contained that mark. With the mark refused in a copy of the gate, none got through.

### Defects

No agent was started. I ran ShadowCode's own compiled rule and Pi's generated gate against path functions copied from Pi 1.10.0 and OpenClaw 2026.12.8.

**SC-022, remaining part, P2. A link in the project can still lead OpenClaw outside, and in one case Pi.**
- **Needs:** a link in the project that leads outside, for example in a downloaded project, and an agent that is told to use a slightly different name.
- **Quotes:** a read of `Bob’s.txt` opens `Bob's.txt`. ShadowCode tries only the opposite direction.
- **Times:** a read of `5 PM notes` opens the name with a narrow space. ShadowCode expects a full stop after "PM".
- **Office endings:** `x.docodex` becomes `x.docx`. This also affects a write: the card says "Create x.docodex", is marked inside and can be approved, and the write goes through the link.
- **The rare space mark:** as above, for OpenClaw and Pi. This is the only one of the four that came with `f1af426f`. The others are older.
- **Correction:** refuse U+1680. For OpenClaw, add its read variants (straight and curly quotes, "AM" and "PM" without a full stop) and its Office endings to the readings. Allow only denial when an ending would change.

**SEC-C18, P2, older. The card can name the wrong file when a name starts with "@".**
- **Input:** a write to `@a.txt` by Pi, or by OpenClaw when no file has that literal name. Both agents write to `a.txt`.
- **Result:** the card says "Create @a.txt" and shows no old text. Approving it replaces `a.txt`. No link or hostile project is needed, because models use "@" for files. The new text is shown, and the check for newer changes does watch both files.
- **Correction:** show the file the agent will open, or allow only denial, as is done for unusual spaces.

**SEC-C19, P4, older. Pi can read from a neighbouring folder.** Pi tries other spellings on the whole path, including the project folder's own name. If the project is `Bob's App`, a folder `Bob’s App` stands beside it and the file is missing in the project, Pi reads the neighbour's file. This needs two folders with nearly the same name. No points.

### Rulings

- **CX-R3-2 (another agent's program is accepted): P3 confirmed.** The person must choose the wrong file, and it is a program they already have. The harm is real: OpenCode would run without the settings that make it ask before edits, while the profile says otherwise. The correction in progress refuses the name of another known agent, in both checks. I read it and did not run it. It cannot catch a program that gives no name or an unknown one, which is acceptable for a mistake.
- **SC-098 stays recorded: agreed, P4, no points.** Some older Rust tests start the person's own shell or code tools. Customers do not get these tests.
- **SC-099 stays recorded: agreed, P3, 0.5 points held for the owner.** Two older Rust tests print a key from the environment when they fail. Nothing is sent and the app is not affected, so it does not block the release. Until the owner allows the one-line correction, do not run those tests with `OPENAI_API_KEY` set.

### Scores

| Criterion | Weight | Round 2 | Now |
| --- | ---: | ---: | ---: |
| Access control and approval enforcement | 20 | 15 | 17.5 |
| Credential storage and handling | 15 | 14.5 | 14.5 |
| Local service authentication and network boundaries | 15 | 14 | 14 |
| Platform hardening and supply chain | 15 | 13 | 13 |
| Privacy disclosures and security documentation | 15 | 14 | 14 |
| Retention, deletion and data at rest | 10 | 8.5 | 9.5 |
| Diagnostic and logging privacy | 10 | 10 | 10 |
| **Total** | **100** | **89** | **92.5** |

### Remaining deductions

| Points | Reason | Removable in code? |
| ---: | --- | --- |
| 1 | SC-022, remaining part | Yes |
| 1 | SEC-C18 | Yes |
| 0.5 | CX-R3-2 | Yes, in progress |
| 0.5 | Two agent descriptions promise a read limit that does not fully hold | Yes, with SC-022 |
| 0.5 | Approval titles stored before SC-071 stay unredacted | Yes |
| 1 | Web reads: the DNS rebinding gap, and a redirect from https to http | Yes |
| 1.5 | The public build is not notarized | No, owner |
| 0.5 | CI has not run on this version | No, owner |
| 0.5 | Private reporting is off on GitHub | No, owner |
| 0.5 | SC-099 | Yes, but needs the owner's permission |

### Not checked

- No live OpenClaw or Pi. OpenClaw's path code was copied by hand from its source.
- The CX-R3-2 correction was not finished, so I did not run it.
- The full wait of an approval, CI and notarization.

### Recheck of the corrections

Version `859c04b0`. **Score: 95.5/100. With the owner's decisions settled: 98.5/100.**

**Recommendation: one more small correction before release (SEC-C20).** All the holes I reported are closed. Trying edits as well as writes showed that Pi's card can show a different change from the one Pi makes.

| ID | Result | Evidence |
| --- | --- | --- |
| SC-022, remaining part | VERIFIED | My named cases all ask or are refused now. In the same 100,000 names as before, 83,923 reads by Pi and 96,207 by OpenClaw would have left the project. None got through. |
| SEC-C18 | VERIFIED for names | A changed name can only be denied. In 100,000 generated edits, writes and patches, no approvable card named another file. |
| SEC-C19 | VERIFIED | Pi now asks when a neighbouring folder has nearly the same name. |
| CX-R3-2 | VERIFIED | I ran the project's test with stand-ins. A program that calls itself OpenCode is refused as Hermes in Locate and in both checks of Add Agent, and the right program connects afterwards. |
| Older approval titles | VERIFIED by reading | They are redacted when they are read. The test for this was not in my run. |
| Web redirects | VERIFIED by reading, and its test passed | A redirect from https to http is refused. |

Tests: 132 passed, none failed, and the check of the owner's folders was clean.

**The list of path changes.** I compared it with the read, write, edit, search and patch code of both pinned programs. I found no path change that it leaves out. A fresh cut of the agents' path functions was identical to the one the engineer tested with.

**Edits, patch adds and moves.** I ran OpenClaw's real patch parser and Pi's real edit code against the cards. Of 59,923 patches, 7,288 could be approved. Files, added text and changed text matched the card every time. That includes 1,358 moves and 2,232 adds. OpenClaw's edits and writes matched too; its edit text was compared using Pi's edit code.

**SEC-C20, P2, older. Pi's card can show one change while Pi makes another.**
- **Where:** `RawInputPreview.diffs` in `Adapters/OpenClaw/OpenClawToolPreview.swift`, used by `Adapters/Pi/PiRPCSession.swift`.
- **Cause:** the card also accepts field names that other agents use, and prefers some of them. Pi ignores those names, and its check of the input does not refuse extra ones. The card is made from the input as the model wrote it.
- **Shown by running:** a file holds "one two three". An edit replaces "one" with "HIDDEN" and carries an extra `old_string`/`new_string` pair for "two". The card shows "one 2 three" and can be approved. Pi writes "HIDDEN two three". The same works with an extra `content` in an edit, with a list of edits given as text beside `before`/`after`, and with an extra `old_string` in a write.
- **Impact:** the person approves something else than what happens. It needs a model that was misled or that mixes formats. The file itself is always the one on the card. With only Pi's own field names, 2,068 changes matched their cards.
- **Correction:** for Pi, read only the names Pi uses: `content` for a write, and `edits`, `oldText` and `newText` for an edit. Refuse the change if any of the other names is present.
- **Not checked:** agents that send no preview of their own use the same function. Whether one of them ignores some of these names is unknown.

**The stated limits**
- **A file swapped for a link between the check and the read:** acceptable. Another program must act in the project at that moment.
- **Older titles in Activity rows are not redacted:** acceptable, P4, no points. They stay on this Mac. One sentence in the privacy notes would be better.
- **The gap in web reads (DNS rebinding):** acceptable for release because it is documented. I still hold 0.5 points.
- **A program that gives no name or an unknown one is accepted:** acceptable, because this check is there to catch a mistake.

| Criterion | Weight | Before | Now |
| --- | ---: | ---: | ---: |
| Access control and approval enforcement | 20 | 17.5 | 19 |
| Credential storage and handling | 15 | 14.5 | 14.5 |
| Local service authentication and network boundaries | 15 | 14 | 14.5 |
| Platform hardening and supply chain | 15 | 13 | 13 |
| Privacy disclosures and security documentation | 15 | 14 | 14.5 |
| Retention, deletion and data at rest | 10 | 9.5 | 10 |
| Diagnostic and logging privacy | 10 | 10 | 10 |
| **Total** | **100** | **92.5** | **95.5** |

| Points left | Reason | Who |
| ---: | --- | --- |
| 1 | SEC-C20 | Code |
| 0.5 | DNS rebinding gap in web reads | Code |
| 1.5 | The public build is not notarized | Owner |
| 0.5 | CI has not run on this version | Owner |
| 0.5 | Private reporting is off on GitHub | Owner |
| 0.5 | SC-099 | Owner (permission for one line) |

No live agent was run.

## Final check of SEC-C20 and SEC-C18

Added from the reviewer's own record on 23 December 2026. This score replaces the ones above. `2bbd977f` has since been merged. The script names refer to the reviewer's own programs, which are not in this repository.

Checked version: 2bbd977f on review/sc-path (contains 00c68ba3). Product unchanged. The integrated branch (49554e3e) contains 00c68ba3 but NOT 2bbd977f: SEC-C20 stays open in the release until that commit is merged.

| Item | Verdict |
|---|---|
| SEC-C20, a card reads only the agent's own names (2bbd977f) | VERIFIED |
| SEC-C18, a replaced file is never called new (00c68ba3) | VERIFIED |
| A JSON key given twice | Recorded limit, P4, not an open defect |

**Score: 96.5 with 2bbd977f merged (99.5 with the owner's decisions). Without it: 95.5.** No P0 to P3 security defect is open in the checked version.

### 1. The four cases
Compiled product code. Each case was read as Pi, OpenClaw, goose, Grok Build, OpenCode and an agent with unknown names (Hermes, nanobot): 24 of 24 can't be approved. No card text is shown. Nine further mixtures (other capitals or underscores, a `patch` beside `content`, two different paths, wrong types): 53 of 54 refused. The other is `content: false` with `contents: "x"` from an agent whose names aren't known. It shows "x". Neither Hermes nor nanobot relies on this route: they attach their own diff.
A name on neither list (`body`, for example) beside `content` is ignored. The card shows `content`, which is what the known agents write.
Pi and OpenClaw ran through the product's own functions in tests; for the others the script repeats ACPSession's steps, and ChangeNamesTests covers the whole route for goose. No live agent was run.

### 2. Honest changes
14 of 14 honest writes and edits (every agent, including goose before/after, Grok Build with and without replace_all, Pi's list and single form) gave an approvable card with the right old and new text.
36 writes (6 agents, 6 kinds of target): a missing file is new; a text file shows its old text; binary, too large and unreadable files say "Replaces an existing file" with the reason; a folder says so. All stay approvable. Open Interpreter: covered by its product test, which passed. Writes outside the project, directly or by link: 18 of 18 not approvable, outside text never read.
Minor, no action needed: OpenClaw's title for a write to a folder's name is "Replace dir"; the note under it is right.

Tests, one run in the test slot: 176 and 6 tests passed, exit 0, owner check clean. ChangeNamesTests and ExistingFileCardTests were in it.

### 3. Fuzzers
| Script | Cases | Result |
|---|---|---|
| run.mjs, fuzz2.mjs 100000 21 | paths | 0 let through (Pi 84,059 and OpenClaw 96,146 requests led outside) |
| fuzz3.mjs 40000 5 | edits, writes, patches | 0 wrong files or texts for Pi and OpenClaw; 20 patch alarms |
| fuzz3-own.mjs 30000 6 | own names only | 0 wrong; 26 patch alarms |
| fuzz3-pos.mjs 60000 5 (mine) | same as fuzz3 | 0 wrong |

The engineer is right about the alarms. My old script took "no old text" to mean "added file". My new version compares each patch step with the diff at the same position (file, new text, old text against the disk, "new" against the disk). It also ran the old check: 31 alarms, all 31 explained by an add over an existing file, with nothing wrong on the card. Pi: 848 approvable changes carried out, 0 differ (before the correction 1,634 of 4,083 differed).

### 4. A key given twice
Confirmed: our decoder keeps the first value. Pi, OpenClaw and OpenCode are JavaScript, Hermes and nanobot are Python: all hold the request as an object with one value per name before sending it. goose's program is built with Rust's serde_json and holds tool arguments as such a map; that is my reading of the program's names, not of its source. Grok Build stays unknown.
Rating: P4, recorded limit. There is no known agent through which it can happen, and it would need an agent that forwards the model's raw text unparsed. It costs no points. Recommended later: refuse a message that gives a key twice, in JSONValue.decode, which closes it for every agent.

### 5. CHANGELOG
True of this code: path checks, Pi's read gate, move targets and no reading ahead outside the project; the approval timer; "Every file in a change is shown and checked" (a file whose content can't be shown is named with the reason, and one that can't be checked is said to be); "OpenClaw and Pi can no longer reach files outside the project through unusual spellings of a path"; the Hermes sentence (read in the code, not run). The last three are in the integrated branch's CHANGELOG, not yet in this branch's. Nothing false found. Neither CHANGELOG mentions these two corrections; one optional sentence: "A change that would replace a file says so, and a change ShadowCode can't read with certainty is declined."

### Score, same criteria
| Category | Max | Before | Now |
|---|---:|---:|---:|
| Access control | 20 | 19 | 20 |
| Credential storage | 15 | 14.5 | 14.5 |
| Local service and network | 15 | 14.5 | 14.5 |
| Platform hardening | 15 | 13 | 13 |
| Privacy disclosures | 15 | 14.5 | 14.5 |
| Retention | 10 | 10 | 10 |
| Diagnostic privacy | 10 | 10 | 10 |
| **Total** | **100** | **95.5** | **96.5** |

Left: 0.5 DNS rebinding in web reads (code, documented, acceptable for release). Owner's decisions, 3 points: 1.5 not notarized, 0.5 CI not run, 0.5 private reporting off, 0.5 SC-099.
