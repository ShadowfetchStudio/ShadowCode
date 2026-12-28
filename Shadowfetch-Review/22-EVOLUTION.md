# Mac 3.0.2 · Evolution 20×20

Baseline is the interrupted candidate atop 92c39ab4 (1300), before this iteration. GitHub latest 1249 is a distribution reference only. The initial Swift 6.4 Debug selection passed 31 TwoCopies and 8 RecipientPreview tests on macOS 27.3 arm64. The serialized 250-repeat approval test separately emitted seven errors. Count recorded issues even when the last repetition passes. Tests use temporary homes, paused rooms and scripted agents.

|Category|Baseline measure|Target|
|---|---|---|
|Functionality|Plain edit discards 1 reviewed audience|0 lost|
|Performance|14.712 s for 250 handoffs|Monitor elapsed time, prioritize correctness|
|Reliability|7/250 immediate reopen errors|0|
|Stability|1 of 1 stress batches failed|Two clean batches|
|UI|Earlier Settings contrast 3.37 in light mode before candidate|Keep 4 appearance checks passing at 4.5 or higher|
|UX|1 changed-audience bypass after editing|0|
|Accessibility|1 unsupported retry guarantee|0|
|Code quality|3 late mutation paths rely on SQL failure|0 unsafe entry points among these three|
|Architecture|0 explicit retirement checks on those paths|Check at store boundary|
|Maintainability|0 launch-during-install fixture cases|1 automated case|
|Security and privacy|1 instruction to bypass Gatekeeper|0|
|Automated testing|39 focused methods|Add meaningful regression assertions|
|Error handling|1 aborted upgrade destroys prior backup|0|
|Resource efficiency|1 extra backup copy per replacement|Avoid extra copy if recovery remains safe|
|Compatibility|macOS 15 minimum, one host tested|Keep minimum, test other hosts when available|
|Data integrity|1 of 2 app generations intact on refusal|2/2|
|Documentation|3 outdated release URLs|0|
|Dependencies|0 external Swift packages|Retain 0|
|Installation|0/1 documented checksum filename matches|1/1|
|Production readiness|0 certified passes for candidate|3 passes and 8 active hours plus board gates|

The metrics overlap. Do not average them or treat added test counts as product quality. Zero baselines have no relative increase. For bounded failures require zero even when a smaller reduction would exceed 20%.

## Results from the corrected source

The before and after numbers refer to the metrics in the same rows above. The first two suites are focused diagnostics. The application passed an isolated install, replacement and two new-library launch checks in a modified-source test build. That build is ineligible for distribution.

|Category|After|Measured change or limitation|
|---|---|---|
|Functionality|0 lost audiences in the plain edit scenario|100% fewer losses in this fixture|
|Performance|13.718 and 13.948 s per 250 handoffs|Mean 13.833 s, 6.0% lower. Load varied. No app-wide speed claim|
|Reliability|0/500 reopen errors|Observed failure rate fell from 2.8% to zero. Further soak required|
|Stability|0/2 failed batches|100% observed reduction, small sample|
|UI|Earlier candidate passed 4 appearance cases|Retest rendered controls in both runner styles and inspect the packaged window|
|UX|0/2 unsafe sends after editing vs 2/2|100% fewer in the main and Quick Chat reproduction|
|Accessibility|0 unsupported retry promises in the identified hint|100% reduction for one hint. VoiceOver pending|
|Code quality|0 of 3 late mutations reach SQL|100% reduction in those paths. Cancellation tests required|
|Architecture|3 explicit guards and a restricted connection|Absolute gain of 3. Read-only display and backup connections unchanged|
|Maintainability|1 launch race and 1 activation failure fixture|Two scenarios added, no ratio from zero|
|Security and privacy|0 Gatekeeper bypass instructions on the Mac install path|100% reduction for that instruction. Public 1249 ticket verified|
|Automated testing|42 focused tests passed|3 more methods, 7.7% increase. Not line coverage|
|Error handling|0 lost backups for the reproduced launch refusal|100% reduction in this fixture|
|Resource efficiency|1 backup copy per replacement|0%. Keep the independent copy for rollback. Removed 658,231,296 allocated bytes of unused diagnostic output separately|
|Compatibility|macOS 15 minimum, one macOS 27.3 host|No increase. Older OS and second machine pending|
|Data integrity|2/2 generations intact after refusal|100% increase from one. Also checked injected swap failure|
|Documentation|0 outdated links among the three install references|100% reduction. Release procedure corrected too|
|Dependencies|0 external Swift packages|Unchanged. Pinned llama.cpp b13331 built with Metal|
|Installation|1/1 matching checksum filename|Verified by downloading build 1249 and checking SHA-256. No ratio from zero|
|Production readiness|0 certified passes|No release credit. Secure timestamp option added. Real signing and distribution remain unverified|

## Engineering and review evidence

- The original 250-repetition run showed seven issue events while its final Swift summary said passed. Guarding three write paths alone left 16 issue events. Closing the writer first still produced one. A query-only diagnostic recorded none. The final SQL authorizer allows four read-only metadata queries and rejects assignments. Both final runs had one suite and 250 method starts, matching ends and zero issue events each. No database errors were retried or suppressed.
- The old connection uses an existing-file descriptor compatible with the new writer’s WAL locks. Query-only mode and authorization restrict SQL, including attempts to turn off query-only mode. This does not promise that SQLite never touches a side file. Test pinned readers, failed writer handoff, cancelled turns and repeated library opens as a group.
- Independent review reproduced an audience risk by source inspection. The paused-room test then failed twice per composer before correction. The red and green logs were checked independently. A plain draft’s inspection lasts only for the session. Edit Message directly resends and is distinct from a new draft.
- The installer originally left two copies of generation 2 when an app started during staging. The corrected fixture preserves 2 and 1. The second fixture injects a failed activation. A second reviewer checked both. Abrupt power loss between separate filesystem exchanges remains unproven.
- The earlier L-to-N isolated resolver measurements for 10,000 repeated mentions were 48.369 to 7.391 ms (five-sample medians, 84.7% less). The N coordinator source matches this candidate. The separate comparison exercised 16,224 inputs. These diagnostics predate the Evolution baseline and do not contribute to its percentage.
- The current public archive passed its published SHA-256, deep strict signature check and stapled ticket validation. Its receipt cannot be applied to the candidate. On the build host CMake reported missing ccache and OpenMP, and no embedded web UI. The server intentionally excludes the web UI. The stamp test warns about invalidating the fixture signature before signing.
- The last eleven provisional source scores, in CTO through support order, were 70, 75, 80, 57, 77, 37, 76, 65, 76, 80 and chair 63. Weighted 68.85. Three partial follow-ups do not form another board vote. These figures apply to the earlier L snapshot only. No independent approval of this package, normalized Product Excellence score or new Crucible score.

## Validation record

- The core verifier matched 896 identities. It counted 865 executed and 31 skipped. Eleven opt-in methods subsequently executed and passed in isolated runs. These included a 100,001-message export, queues of 230 and 500 behind 10,000 messages, overlapping file reviews, guarded save, gateway marker, download, separate tool history, event overflow, mixed traffic, gateway endurance and a long session. Twenty live or environment-dependent methods remain outside this coverage.
- Debug queue totals were 26.6 and 59.2 ms, with zero individual sends above 50 ms. The mixed-traffic run served 153 requests. Nine endurance rounds served 863 in 197.922 s with no wrong replies or leftover connections. Descriptor count remained 21. Footprint went from 17.8 to 18.6 MB. Do not extrapolate three minutes to eight hours. The session test completed 2,221 rooms, 6,663 turns and 556 undos, with a 7.7 s outlier during competing work.
- The first app run failed a release-label expectation and stopped when a detached mention row accessed an uninstalled environment object. The stamped run on that binary was interrupted deliberately. The corrected release label, explicit directory for the mention row, and related routing checks passed 20 methods. No assertions were removed.
- 67 Python tests across seven drivers passed. The launch fixture, 1,000 exchanges, rollback and signing checks passed. A direct invocation of a subordinate fixture lacked arguments. Its supported parent supplied both and passed. The test-only Mac bundle verified 17 third-party license files.
- Legacy client checks used a disposable tracked snapshot. The web unit suite passed 877/877 in 154 files. The web build completed with a chunk-size warning. The unmodified Chromium suite passed 129/136 on macOS. Seven failures used Control shortcuts. Isolated platform-key diagnostics passed eight editor cases and the workspace selection case with Command shortcuts. The diagnostic copies are outside Git and do not replace Linux validation. Node reported 43/74, with 31 Linux authentication fixture failures due to Bash 3.2 rejecting associative arrays. A portable subset passed 15/15. Linux needs Bash with associative arrays, GNU utilities and OpenSSL 3.
- Mac developer identity discovery passed. The optional saved notarization profile was absent. The Xcode workflow checks account access during upload. No production installation, model or account was used by tests.

## Next verification

Use the matching receipt and Git count for any frozen build. Verify all test events against Swift discovery and repeat both app runners if the source changes. Confirm hosted Checks, exact signed archive, notarization and staple, independent installation and upgrade on another Mac, minimum supported OS, accessibility, three consecutive passes, endurance and independent release votes before tagging. The 53 historical review entries are carried forward without wholesale closure.

## Follow-up evidence before source freeze

- One of the 371 executed application methods failed in the first rebuilt run (370 passed, six additional skips). Clicking a memory in another project did not satisfy the combined destination and Details-sheet condition. Six fresh runner processes then passed both click and Return. The isolated result did not reproduce the full run. See the final reruns below. The check now reports selection, workspace, load, search, click frame and sheet state without relaxing the ten-second deadline. This was investigated again under the full workload.
- The new last-attachment check confirms both clearing orders discard the reviewed audience when a draft becomes empty. All 17 recipient and palette methods passed in both control styles before the final copy changes. Reviewers separately inspected the reset and session-only limitation.
- EVO-06. A distribution reviewer found that the top-level NOTICE was missing from Mac packages. The build now copies it, and the fixture rejects missing and empty files. The release checker requires valid signatures, the configured team, Developer ID Application, a secure timestamp and hardened runtime for the app and both helpers. The ad hoc fixture was rejected. An independent reviewer confirmed previous release 1249 passed the signature check and an incorrect team failed. This does not verify a signed 1301.
- EVO-07. The 32,001-character draft preview incorrectly blamed participants. Both wording assertions failed before the change. The corrected accessible text explains the maximum. A trimmed 32,000-character draft resolves normally. EVO-08. Activity no longer describes every retry as interrupted. Exactly one general and one interrupted status appeared in a two-control test. Six methods passed. Independent privacy and accessibility reviewers checked the logs. Inspector uses the same control and still needs a live check.
- Two opt-in snapshot passes generated 84 general and 20 setup images using the shipped SDK stamp. Sampled compact welcome, dark room, light Settings, dark Permissions and model download. Welcome offers two entry points. The empty room identifies the missing agent. Permissions explains external tools and the model panel shows byte progress. The renderer omits the toolbar and paints the Settings tab strip black. Check the live tab strip and compact Inspector dismissal, keyboard focus and Send. These renders predate the last two text changes.
- The second long session ran 180.155 s with 2,665 rooms, 7,995 turns, 667 undos and a 655.11 ms maximum. The earlier outlier occurred under competing compilation. Different load prevents a controlled improvement claim. Additional recovery copies from older schemas may exceed three. Preserve them until successful upgrade provenance is known.
- Locked offline Rust run with the companion executable, short temporary path, target layout and two test threads passed 1,506 with 20 ignored across 94 result summaries. Earlier timeouts remain relevant under contention. After testing, removed the isolated Cargo target (13,374,284 KiB allocated), browser binaries, installed web dependencies and web build outputs (434,284 KiB). These figures describe directory allocation before removal, not guaranteed free-space gains.

## Release boundary

The repository builds 3.0.2 with its Git commit count. Build 1301 is a review candidate only. Use the [release procedure](../docs/RELEASING.md) and [change summary](../CHANGELOG.md). Keep licensing clearance, tested-commit Checks, Apple acceptance, signed and stapled distribution, independent upgrade and installation, live workflows and the review board gates separate. An available Developer ID cannot provide GitHub approval. The public build remains [1249](https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v3.0.2-1249) until a new release has actually been published and verified.

## Palette validation before the rendering correction

|Runner|Executed and passed|Skipped|Failures|Duration|
|---|---:|---:|---:|---:|
|Swift core, unchanged since this run|865|31|0|265.265 s|
|App, standard Swift runner|373|6|0|1062.839 s|
|App, shipped style, concurrent|372|6|1|1062.765 s|
|App, shipped style, serial repeat|373|6|0|1062.847 s|

Each app run exercised the same 379 identities. Do not add duplicate runs. The core and both green app traces matched Swift discovery. Subsequent Swift changes were confined to the app UI and app tests.

EVO-09. Three standard runs failed to open the cross-project result. On the instrumented run the palette was still attached, Memory was unselected and the click targeted the middle of an 18-point row. A full-width borderless result button now gives at least 24 points of height (at least 33% more). A reviewer confirmed the single click, ten-second deadline and target were preserved. Both styles passed the complete navigation test, including the serial repeat. The evidence does not isolate styling from geometry or establish behavior on another Mac.

The 128 KiB reply benchmark on the palette revision measured 3.760 ms in the standard runner. The concurrent stamped runner measured 21.542 ms, exceeding 20 ms. Serial stamped median was 19.562 ms, worst sample 45.387 ms. It passed both the absolute and one-eighth-of-whole-reply gates. Thread CPU time includes other work on the main thread. Concurrency alone does not explain the difference. Keep the original failure and investigate repeated excursions.

Local source checks are independent of hosted Checks. Build 1301 has no certified streak, no eight-hour receipt and no fresh eleven-person release score. The 53 inherited entries are still subject to independent disposition. The ten Evolution records describe candidate corrections and can overlap inherited findings. They do not represent formal release closures.

## Final rendering and regression evidence

EVO-10 (P2). Three solo stamped trials failed the absolute 20 ms budget with medians of 21.058, 20.798 and 21.599 ms. This rejects load alone as an explanation. Smaller groups produced limited gains and per-group vertical sizing failed again. Both experiments were reverted. Keep 32 blocks per group and create the URL action inside each equatable group. A shared binding retains one message-level refusal. All Markdown links still pass through LinkPolicy.

The final stamped trial medians were 4.459, 4.509 and 4.403 ms. The median of the three run medians fell from 21.058 to 4.459 ms (78.8% lower). Each trial appended 30 words to a 128 KiB reply. The worst final sample was 11.335 ms. These are main-thread CPU measurements in the Debug test host. They cannot predict whole-app throughput or battery life. An independent performance pass verified the calculation. The privacy pass checked the decision and redaction paths. Four focused checks passed, including spoken feedback and paragraph retention. Inline activation across group boundaries needs further coverage.

|Final local source|Passed|Skipped|Failed|Elapsed|Reply median|
|---|---:|---:|---:|---:|---:|
|Core, unchanged|865|31|0|265.265 s|N/A|
|App, standard|373|6|0|1064.094 s|2.334 ms|
|App, shipped style|373|6|0|1062.178 s|3.169 ms|

Both complete app processes and the discovery verifiers returned zero. Both exercised the corrected memory click and the original reply budgets. No hosted, signed-package or cross-device result is inferred. Reproduce from macos using swift test --no-parallel with a disposable home, then scripts/shipped-style-tests.sh in another temporary home. For the isolated benchmark use --filter oneMoreWordInALongReplyIsCheap on the shipped-style script three times after building tests.
