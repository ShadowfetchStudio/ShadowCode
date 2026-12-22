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
