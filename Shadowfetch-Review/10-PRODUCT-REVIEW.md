# Product review · ShadowCode for Mac

Reviewer 09, Charlotte Bennett, Chief Product Officer. Round 1, independent review of baseline 92eb5ffc.

## 1. Executive summary

**Initial score: 66/100. Recommendation: do not release yet.**

The idea is good and uncommon: several independent agents in one room on one project, sharing one local model, with each file proposal shown as a diff. Approval review, conflict resolution, durable queues and private agent profiles are real features. They are reasons to choose the product.

The promise is weaker than the wording. The app tells people a supervised agent asks before it runs any command. For Hermes, a preselected agent, the app itself says elsewhere that this is false. Setup recommends a 2.5 GB model to 8 GB Macs that can never load it. It also says other models a person already owns are available, when the app accepts exactly two known files. There is no route inside the app to a fix, a release or a problem report.

**Why choose it?** Multi-agent rooms with a local model and per-change approval, free and open source.
**Why keep using it?** Saved rooms, approved memory and safe recovery.
**Why recommend it?** Not yet. A first-time user faces about 18 actions and two downloads, and the consent wording must be exact before anyone can vouch for it.

Pricing: not applicable. The app is free and Apache 2.0, with no purchase or subscription. Grok uses the customer's own paid account.

## 2. Scoring criteria (locked) and initial score

| Criterion | Weight | Score | Reason |
|---|---:|---:|---|
| Value and differentiation | 20 | 15 | Rooms, shared model and approvals are distinctive. Provider coverage is narrow |
| Truthful claims and trust | 20 | 11 | C1, C3 and C4 affect consent and expectations. Limits are often disclosed candidly elsewhere |
| Time to first successful outcome | 20 | 13 | Clear steps and real connection checks, held back by C2, C5 and a long install |
| Completeness of the core job | 15 | 11 | Review, conflicts and recovery are strong. One downloadable model, no change rewind |
| Discoverability and simplicity | 10 | 8 | Good empty states, command search and menus. Customer documentation is hard to use |
| Updates, support and retention | 15 | 8 | Good local durability. No update or support route in the app |
| **Total** | **100** | **66** | |

No criterion depends on a check removed by the owner's scope change, so no weight moved.

## 3. Areas inspected

README, Mac user guide, bundled Help, parity document, changelog, onboarding, Add Agent, agent directory, model catalog and import, Models, Settings, menus, Hermes adapter, runtime installation, and the welcome, room, models, agents and settings renders.

## 4. Evidence collected

- Compiled the shipped `ModelCatalog.swift` with a small harness and printed the recommendation for five memory sizes.
- Searched for 19 labels and support strings. All 17 documented interface labels exist. "Report a Problem" and any project repository address do not.
- Viewed five baseline renders. The Models render shows one model card.
- Read the baseline results: 483 tests in one bundle with one failure, and 89 in another passing. I did not run the suite.

**Steps to a first reply**, counted from the documentation and source for someone with no agent:

| Stage | Customer actions |
|---|---|
| Get the public build | Download ZIP and checksum, run a Terminal check, unzip, move the app |
| Pass Gatekeeper | Open, dismiss, visit System Settings, Open Anyway, confirm |
| Setup | Get Started, pick an agent, Continue, download 2.5 GB, wait, Continue, install the agent, wait, Continue |
| First room | Choose a project folder, send the starter prompt |

This is about 18 actions, two downloads and no account. Hermes and Grok must be installed outside the app first. Grok also needs an account.

## 5. Confirmed deficiencies

| ID | Severity | Category | Summary |
|---|---|---|---|
| CPO-C1 | P1 | Trust, consent | The app and README say commands always ask. Hermes runs many without asking |
| CPO-C2 | P1 | Onboarding | 8 GB Macs are told to download a model that cannot load |
| CPO-C3 | P2 | Trust, settings | The switch labelled Hermes also grants commands to other agents |
| CPO-C4 | P2 | Overclaim | Setup says models you already have are available. Two exact files are accepted |
| CPO-C5 | P2 | Onboarding | Continuing during the model download ends in a dead end |
| CPO-C6 | P2 | Updates, support | No release, update or problem-report route in the app |
| CPO-C7 | P3 | Documentation | The Mac guide is mostly another product, and 2.x download claims conflict |
| CPO-C8 | P3 | Overclaim | README says the setup tile shows licence and Supported status. It shows neither |

### CPO-C1 · Supervised agents do not always ask before commands
- **Files:** `macos/Sources/ShadowCodeKit/Domain/Models.swift:127`; `macos/Sources/ShadowCodeApp/Views/AgentsView.swift:217,223`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:203,211`; `macos/Sources/ShadowCodeKit/Adapters/HermesAdapter.swift:101`; `README.md:85-89`.
- **Evidence and trace:** The Supervised text says "Asks you before it changes a file, runs a command or uses the network. You decide each request." The agent profile adds "Changes to files always need your approval." Settings says Hermes "runs other commands without asking, inside your user account." Allowing commands adds the `terminal` toolset, and ShadowCode sees only the requests Hermes chooses to send. README says allowed commands "ask too" and names Open Interpreter as the only exception.
- **Repro:** Open a Hermes profile, keep Supervised and select Allow running commands. Compare the two captions with Settings › Permissions.
- **Expected:** One accurate statement wherever consent is given. **Actual:** Contradictory statements, with the reassuring one beside the per-agent control.
- **Impact:** A person can grant unsandboxed command access believing every command and file change will be shown. A shell command can change files without a diff.
- **Root cause:** Generic autonomy text ignores adapter behavior.
- **Smallest complete correction:** Make the explanation depend on agent kind and command access. Correct the profile caption, the "Always on" line and README. Forcing Hermes to ask for every command would be better, but is a larger change.
- **Regression test:** For Hermes with commands allowed, assert that no consent text promises approval for each command or file change.
- **Limits:** The off-by-default switch and the accurate Settings caption reduce exposure. I traced this and did not run Hermes.

### CPO-C2 · Setup recommends a model an 8 GB Mac cannot load
- **Files:** `macos/Sources/ShadowCodeKit/Inference/ModelCatalog.swift:80-84,92-98`; `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:235,261`; `macos/Sources/ShadowCodeKit/Inference/InferenceProvider.swift:140-143`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:116`.
- **Executed result:** 8 GB gives a budget of 0 GiB, a model needing 7.68 GiB, fit `tooLarge`, and still a recommendation. The slider stops at 4 GB, so the error's advice to raise the limit cannot work. 16 GB is `tight`; 18, 24 and 32 GB fit.
- **Repro:** On 8 GB, choose any local agent. Setup shows "Recommended for this Mac" and Download.
- **Expected:** Say before the download that local agents need more memory, and offer an account-backed agent. **Actual:** A 2.5 GB download followed by a refusal.
- **Impact:** The local workflow is unavailable on a supported Mac after the customer has invested the most effort. README documents the memory need, but setup contradicts it. The model summary also says "any Apple silicon Mac".
- **Root cause:** The fallback returns the smallest model regardless of fit, and setup omits the fit label.
- **Smallest complete correction:** Return no recommendation when nothing can load, show the reason in setup, fix the summary and fix the error advice.
- **Regression test:** At 8 GB, expect no recommendation and no Download button. Replace the test that currently expects Qwen at a 1 GiB budget (`AgentDirectoryTests.swift:95`).

### CPO-C3 · A Hermes switch controls every agent's command access
- **Files:** `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:208-212`; `macos/Sources/ShadowCodeKit/Coordinator/Coordinator.swift:445-449`.
- **Trace:** The switch sits under "Hermes" and its caption describes only Hermes. The coordinator applies the same setting to any agent without an override. OpenCode, Pi, nanobot, OpenClaw and Open Interpreter all read the result.
- **Repro:** Enable the switch, then start a supervised Pi agent that inherits the default. Its tool list includes `bash`.
- **Expected:** The label names its scope. **Actual:** Consent for one agent extends to others. Those agents are configured to ask, which limits the harm.
- **Root cause:** The setting outgrew its first agent.
- **Smallest complete correction:** Rename the section "Commands", state that it is the default for all agents, and describe the Hermes difference.
- **Regression test:** Verify the inherited value per adapter and the visible scope text.

### CPO-C4 · "Models you already have" are not accepted
- **Files:** `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:249`; `macos/Sources/ShadowCodeKit/Inference/ModelCatalog.swift:41,60,76`; `macos/Sources/ShadowCodeApp/Model/AppModel.swift:1208-1214`; `README.md:9`.
- **Trace:** Setup says "Other models, including ones you already have, are in Models." Import accepts a file only when its size and SHA-256 match one of two catalog entries. One is downloadable. The other is a community 30B file hidden until imported. The Models render shows one card.
- **Repro:** Drop any other valid GGUF on Models. The app says it doesn't know the file.
- **Expected:** Accurate choice before setup continues. **Actual:** A likely Ollama or LM Studio user is promised support that does not exist. The headline "One harness. All models." amplifies this.
- **Root cause:** Copy describes a planned catalog.
- **Smallest complete correction:** Say that this version supports the listed models only, and qualify the headline for the Mac app. Wider import is a P4 decision.
- **Regression test:** Assert setup copy against the number of downloadable entries.

### CPO-C5 · Continuing during the download strands setup
- **Files:** `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:69,342,358-359`; `macos/Sources/ShadowCodeApp/Model/OnboardingModel.swift:156-164,220-226,308-312`; `macos/Sources/ShadowCodeApp/Model/AppModel.swift:209,685-688`.
- **Trace:** The button stays enabled as "Continue Without a Model" while the file downloads. Connect then marks each local agent `needsModel`. Its only action, Open Models, finishes setup and discards the choices. When the download completes, `modelsChanged` updates the model list but does not retry the connection.
- **Repro:** Choose a local agent, start the download, continue, then wait for it to finish.
- **Expected:** Resume connecting or offer Check Again. **Actual:** The row still says it needs a model.
- **Impact:** Setup looks broken at its slowest point. Going Back and forward recovers it, but nothing says so.
- **Root cause:** Connection state does not observe model installation.
- **Smallest complete correction:** Show download progress on Connect and retry `needsModel` rows when a model installs. Keep Check Again available.
- **Regression test:** Move a row to `needsModel`, install a synthetic model and expect a connection attempt without leaving setup.

### CPO-C6 · No path from the app to a fix or to support
- **Files:** `macos/Sources/ShadowCodeApp/ShadowCodeScene.swift:206-211`; `macos/Sources/ShadowCodeApp/Views/SettingsView.swift:98`; `README.md:136-137`.
- **Trace:** Help contains only local Help. No Mac source contains the project address or a problem-report action. README states that the app does not check for updates.
- **Impact:** README says older builds omit early messages from very large exports. Someone on public build 885 cannot learn that from the app or reach the release that will fix it. Settings shows only 3.0.1, which every build since shares.
- **Expected:** A customer can see their build, open releases and report a problem. **Actual:** They must remember the repository. This limit is documented.
- **Root cause:** The 2.x update check was dropped without a replacement.
- **Smallest complete correction:** Add Release Notes, Download Updates and Report a Problem links to Help, and show version and build in Settings. No background network call is required.
- **Regression test:** Check the menu items, destinations and build label.

### CPO-C7 · Customer documentation mixes two products
- **Files:** `docs/USER_GUIDE.md:74` onward; `README.md:1-60,311-597`; `docs/MAC_PARITY.md` row 38.
- **Evidence:** The Mac guide occupies 73 of 1,370 lines. The rest describes 2.x with different shortcuts and features, and one later section returns to Mac instructions. README opens with round-by-round build notes before saying what the product is. It says 2.3.1 packages exist for Linux and Windows, then says no 2.x release is published here.
- **Expected:** A Mac customer reads one product's instructions. **Actual:** They can follow features the Mac app lacks, such as Compare, Rewind and OpenRouter.
- **Root cause:** New material was added in front of the old manual.
- **Smallest complete correction:** Split the guides, lead README with purpose, download, setup and limits, and state one 2.x availability position.
- **Regression test:** A documentation check that the Mac guide contains no Ctrl shortcuts or 2.x-only features.

### CPO-C8 · Setup tile claims do not match
- **Files:** `README.md:145-147`; `macos/Sources/ShadowCodeApp/Views/OnboardingView.swift:140-190`.
- **Trace:** README promises each agent's licence and a Supported status. The tile shows rank or publisher and "Installed" or "Not installed". Licence appears on the later Agents page.
- **Expected:** Matching description. **Actual:** Two promised facts are absent. **Impact:** Minor.
- **Root cause:** The tile was simplified after the text was written.
- **Smallest complete correction:** Correct the sentence. **Regression test:** Include it in the documentation label check.

## 6. Concerns needing verification

- The baseline suite had one failure, `activityShowsSandboxedCommandsAndBlanketAccessDeclines`. README reports 538 passes. The cause may be the isolated test path; I did not diagnose it.
- The in-app agent download has not been exercised against its real source, as README discloses.
- Onboarding downloads the model without the licence checkbox used on Models. This may be intentional.

## 7. Preferences and P4 enhancements

These change the product and are not defects.

1. **Add Claude Code and Codex through a general agent connection.** The intended audience already uses them. This is the largest commercial gap.
2. Accept any compatible GGUF with a clear "not tested" label.
3. Offer one recommended first agent, with a single action that installs it and the model.
4. Add an optional, privacy-preserving update check.
5. Hide or group agents that cannot be selected during setup. AutoGPT and OpenHands take space without offering an action.
6. Add checkpoints or rewind for approved changes.
7. Keep Mission Control secondary until T3 Code users show demand.

## 8. Required tests

- Consent copy for every agent and command setting.
- Recommendations at 8, 16, 18, 24 and 32 GB, including the memory slider's maximum.
- Setup when a model finishes downloading after the customer continues.
- Help links, build label and documentation labels.
- A clean full suite run.

## 9. Unverified areas

- Onboarding was reviewed from source. The supplied renders do not include its steps.
- The project's remote release and issue pages were not opened.
- Actual elapsed time to a first reply was not measured.
- Out of scope: real microphones and cameras, live broadcasts, paid providers and agent accounts, a clean second Mac, older Macs, physical drive removal, power loss, spoken VoiceOver review by a person, and first-time human users.

## 10. Initial release recommendation

**Reject for release at 66/100.** Correct C1 and C2 first, then C3 to C6. These are small, contained changes. Broader provider support should be decided separately and does not block this review.
