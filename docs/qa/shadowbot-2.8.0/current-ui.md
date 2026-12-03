# ShadowBot interface qualification on Apple Silicon

December 2, 2026. The installed baseline was ShadowCode 2.8.0 on an Apple M6 Mac mini with 12 CPU cores, 24 GB RAM and macOS 27.2.1. [Source and executable identity](current-cycle.md)

## Native baseline

The Mac accessibility interface reached the installed app's existing test project. Opening Bots displayed its roster and conversation. New bot focused the name field and disabled Create while it was empty. Cancel returned to the roster. Opening the conversation details focused Close details. Switching to Library exposed the existing test attachments and their star states. Closing details returned keyboard focus to the conversation-details button. The starting Code workspace was restored. The following 1,380 × 920 captures contain the disposable project and were inspected at full resolution.

| New Bot | Conversation and Activity |
| --- | --- |
| [![Installed baseline Bot identity dialog](current-native-before.jpg)](current-native-before.jpg) | [![Installed baseline conversation and details](current-native-details-before.jpg)](current-native-details-before.jpg) |

## Large Bot Libraries

A synthetic file list exercises a project that accumulates thousands of changed files and attachments. Previously the Library mounted every file and star control. The candidate renders 60 files per page, searches and sorts the complete list, and returns to page one after a filter changes. A regression opens the final page, steps back, finds a file outside that page and retrieves it through Starred.

| Fixture size | Initial file rows, before → after | Open Library, before → after | Narrow to one file, before → after | Clear search, before → after |
| ---: | ---: | ---: | ---: | ---: |
| 100 | 100 → 60 | 33 → 30 ms | 5 → 2 ms | 25 → 15 ms |
| 1,000 | 1,000 → 60 | 164 → 17 ms | 25 → 2 ms | 153 → 7 ms |
| 5,000 | 5,000 → 60 | 1,462 → 16 ms | 190 → 2 ms | 1,274 → 6 ms |

Each cell is the median of three fresh mounts on this Mac. The baseline used feature PR commit `a58628b`. The candidate used the new paging code with the same fixture, row names and dependency installation. Vitest ran the React app with Happy DOM and a deterministic simulated engine. Open measures activation through the first committed file controls. Search measures the input change and synchronous DOM update. Layout, paint, voice, inference, SQLite query time and IPC are outside these timings. Candidate acceptance requires at most 60 rendered files and access to all 5,000 by search or paging. Nine existing and new App navigation tests plus the separate measurement fixture passed in 2.83 seconds.

From `ui/`, run the permanent regression with `node_modules/.bin/vitest run src/App.navigation.test.tsx -t 'pages a large bot library'`. [Regression source](../../../ui/src/App.navigation.test.tsx) · [Bot roster performance](current-roster.md)

## Rendering environments

The Mac's managed command session rejected a loopback listener with EPERM. Local Playwright Chromium, WebKit and Firefox all exited during native process registration before creating a page. The installed Mac screenshots above came directly from the running desktop app. Hosted browser results and packaged-app tests have separate receipts.

## Candidate visuals and controls

A private Safari window rendered the 2.8.0 candidate from a local bundle with the project’s test transport. The 272 production renderer source and configuration files used by the fixture matched `dbb4a116`. The narrow light-editor capture was repeated after the placeholder-opacity correction. The screenshots use seeded project content. The narrow frames set the viewport to exactly 520 × 844 and 390 × 844 CSS pixels. Cropping removed browser chrome. Each retained image was inspected visually and its JPEG format verified.

| Wide conversation, 1,293 × 888 | Project room, 1,293 × 888 |
| --- | --- |
| [![Candidate conversation, roster and Activity](current-webkit-workspace.jpg)](current-webkit-workspace.jpg) | [![Room note and recipient follow-up actions](current-webkit-room.jpg)](current-webkit-room.jpg) |

| Bot identity, 520 × 844 | Finder, 390 × 844 |
| --- | --- |
| [![Light compact identity editor with name, job and standing instructions](current-webkit-profile-520.jpg)](current-webkit-profile-520.jpg) | [![Dark narrow roster search for a hidden teammate](current-webkit-finder-390.jpg)](current-webkit-finder-390.jpg) |

- The identity form displayed name, job title and standing instructions directly. Entering all three enabled Create. Choosing a shape and color changed the preview. The 520 px layout kept the footer and both actions inside the viewport.
- Safari's file picker loaded a 300 × 100 test bitmap with three solid color bands. Its initial 50% horizontal crop displayed the center band. Moving the control to 100% displayed the right-hand band. Reset restored the 50% position. At minimum zoom the vertical slider explained why it was unavailable.
- Finder announced zero matches for an unknown phrase and one hidden Bot for a matching job. Down moved focus to the result. Return opened the intended Bot's conversation and Show roster restored visible teammates.
- Adding a saved procedure inserted its steps into the current composer's draft. Expanding an existing Project room note listed its named recipients. Choosing Rowan’s draft activated Rowan's conversation, focused its composer and included the selected note. Library returned the seeded three-file list with its star controls.
- The wide view retained the three columns. The 390 px Finder fit over the compact roster. After capture, all seven temporary fixture tabs were closed.

Axe-core 4.13.0 scanned the application root in real WebKit against WCAG 2.0/2.1 A and AA. The 520 px identity dialog had 17 passing checks, the 390 px Finder had 19 and the wide room dialog had 20. Each scan found zero violations and zero horizontal viewport overflow. All three marked color contrast for manual review. Checking the live styles identified a 4.329:1 light placeholder. After the shared CSS correction, the light Finder and identity placeholder measured 6.108:1; the corrected 520 px identity screenshot above shows the new result. [Post-fix measurements in both appearances](current-roster.md#safari-contrast-verification) These results cover those three states. Screen-reader speech, engine IPC, OS permissions and real provider responses have separate verification requirements.

## Workspace-wide navigation in WebKit

The updated renderer reached all 13 Settings sections, including Accounts, Local models, Roles, Agent, Code intelligence, Rules & skills, Voice, Permissions & network, Appearance, Remote access, Your data, Advanced and About. Within Advanced, all seven selectors accepted activation. The Skills list and the Guardian parallel-status read reported missing simulated-service routes. These outcomes establish navigation and error visibility for those two sections. The remaining sections rendered their expected controls.

The file drawer opened and all seven tabs accepted selection. Files showed Quick Open, and Terminal changed the window's dock toggle. The Preview servers read was unavailable in this fixture. Mission Control displayed the seeded completed task. Comparisons displayed its empty state, Review displayed Changed files, and the command palette focused its search combo box.

The Bot voice panel listed an installed system voice. Invoking Preview voice changed its control to Stop voice preview and returned it to Preview voice after local synthesis finished. No microphone turn was started. The test observed the playback state change. Audio intelligibility remains unverified. Both additional fixture tabs were closed after this walkthrough.

## Local service failures and project instructions

The Advanced Skills smoke exposed a data-loss path. With nonempty synthetic instructions in storage, making only the skill catalog read fail left the project instructions editor empty and enabled its Save button. Clicking it replaced the stored text with an empty string in the pre-fix renderer.

The editor now reads instructions independently, disables writes through an unresolved read and keeps a draft across skill saves and retries. A deliberate clear after a successful read remains possible. Each write sends the hash and project returned by the last read. After a conflict, Try again retrieves the saved version for comparison and leaves the draft editable. A response from a different project keeps Save disabled. Five permanent renderer regressions exercise these cases and typing during a pending write. [Regression tests](../../../ui/src/components/settings/AdvancedPage.test.tsx) · [Workspace service contract](../../API_CONTRACT.md)

Three additional deterministic component and bridge scenarios passed in 0.54 seconds. Guardian reported an interrupted parallel-status read, then Refresh status recovered and displayed its disabled diagnostics state. The Preview panel surfaced a failed server discovery and its Find dev servers again control retrieved the synthetic server listing. No server was started or opened. A guarded write through the real frontend API and test transport rejected mismatched projects and stale revisions and kept the previously saved test text.

## Mixed interaction endurance

The disposable fixture renders the full React app on Happy DOM with 45 distinct Bots and a simulated reply listing 25 files. On each cycle it opens Details and Library, checks all 25 rows, searches for one file, toggles its star, searches for an absent file, closes Details, verifies keyboard focus, opens New bot, and dismisses the editor with Escape. Every fifteenth cycle remounts the app with a fresh simulated engine. The harness samples resident memory and cycle duration and waits 2.5 seconds between completed cycles. No model, speech service or network traffic is part of this workload.

An initial intermediate-build run ended when the execution environment disconnected. Its last sample recorded **370 completed cycles, 25 app mounts and 1,003 seconds**. Median and p95 cycle execution times were 192 and 291 ms, with peak test-worker RSS of 353 MiB. It did not record completion of the requested one-hour run.

The uninterrupted replacement ran for **3,602 seconds** (3,605.51 seconds including Vitest startup and teardown). All **1,350 interaction cycles and 90 app mounts** completed. The maximum gap between recorded samples was 16 seconds. Cycle execution took 150 ms median and 225 ms p95. The test worker peaked at 346 MiB RSS and ended at 342 MiB. This run started on the intermediate UI snapshot. Eight production renderer files subsequently changed, covering Bot room and voice, shared styling, project instructions and their API. The following exact-source check and the focused room run cover the later behavior. [Time series for all four runs](current-ui-endurance.csv)

| Elapsed | Completed cycles | Mounts | RSS | Cumulative median / p95 |
| ---: | ---: | ---: | ---: | ---: |
| 4 min 58 s | 110 | 8 | 283 MiB | 190 / 528 ms |
| 14 min 58 s | 335 | 23 | 281 MiB | 160 / 341 ms |
| 29 min 54 s | 670 | 45 | 319 MiB | 156 / 276 ms |
| 44 min 57 s | 1,010 | 68 | 341 MiB | 150 / 247 ms |
| 60 min 02 s | 1,350 | 90 | 342 MiB | 150 / 225 ms |

A separate run on the exact release-candidate renderer source (`d4e36c1`, unchanged in `12c7907`) used the published 45-Bot fixture for **902 seconds**. All 339 cycles and 23 mounts passed. Median and p95 cycle latencies were 150 and 197 ms. Test-worker RSS peaked at 330 MiB and ended at 299 MiB. The worker used 65.0 user and 1.3 system CPU seconds, averaging 7.4% of one core.

### Room handoff, failure and memory

The focused room and Finder workload ran for **721 seconds** against the production renderer at `dbb4a116`. Later changes affected the shared placeholder color and project settings. Each iteration searched a roster of 85 for both an absent term and a hidden Bot, checked keyboard focus, moved a room note to its recipient, edited the recipient draft, and verified the original Bot's independent draft. The simulated engine created zero model jobs. On every seventh iteration the first recipient activation failed. Retrying had to preserve the original draft and open the intended recipient.

All **423 cycles, 43 app mounts and 61 injected failures and recoveries** completed. Execution time excluding the 1.5-second pacing delay was 184 ms median and 269 ms p95. The test worker consumed 105.1 user and 2.4 system CPU seconds (14.9% of one core averaged over wall time). Its RSS peaked at 528 MiB and ended at 344 MiB.

An accelerated 160-cycle teardown probe tracked 16 root containers with weak references. After the last unmount, 12.5 seconds of idle time and explicit garbage collection, 15 of the 16 containers had been collected, no document nodes remained attached, and active timeout resources fell to zero. RSS fell from 426 to 162 MiB, and V8 heap usage was 77.7 MiB. These measurements apply to the Node and Happy DOM worker. Native desktop memory has separate qualification.

### Repeat the renderer workloads

From the repository root, install the locked UI dependencies using the project's normal `npm ci` workflow in `ui/`. The runner copies the checkout's UI into a new temporary directory, uses its existing Vitest and Happy DOM installation, and refuses an existing output filename. Each variant uses deterministic synthetic records and the test-only transport. No accounts, local model, microphone or open project are used. These fixtures run independently of the ordinary UI suite. [Runner](../../../scripts/qualification/ui-endurance.mjs) · [Workloads](../../../scripts/qualification/ui-endurance.fixture.tsx)

```sh
node scripts/qualification/ui-endurance.mjs library 3600 library-60m.jsonl
node scripts/qualification/ui-endurance.mjs room 720 room-12m.jsonl
```

The second argument is a whole number of seconds from 1 through the displayed duration for each variant. Each run may finish its current cycle and pacing delay. The trace contains elapsed time, completed cycles, mounts, injected recoveries, process CPU time, RSS, and median and p95 cycle latency. An eight-second Library smoke and a six-second room smoke exercised both entry points at `d4e36c1`. The runner rejected an excessive duration and an existing trace. Interrupting an active runner removed its disposable source directory.

All three completed workload processes exited successfully. The disposable UI source copies, local screenshot host and compiler caches created for these checks were removed after the traces and sanitized screenshots were verified.
