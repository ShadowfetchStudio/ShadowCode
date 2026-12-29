## GitHub recovery for build 1307

Read the [download verification and outstanding release checks](../Shadowfetch-Review/25-1307-RECOVERY.md). Preserve both recovery drafts. The tested code is at 145e62d3538849cbc5bae9fe12ab7b7bc9dc72e8. Keep the evidence commit separate. Reconcile Bookmark run 25 with the next development revision before starting another cycle.

## Build 1307 · GitHub recovery and draft handling

Build 1306 is recoverable from the GitHub Releases draft. The [restore report](../Shadowfetch-Review/23-1306-VERIFICATION.md) records the signed app, source bundle and installation checks. Keep those four assets intact. The public download at the time of testing was 1249.

Build 1307 changes recipient handling and waits for saved drafts. See the [regression report](../Shadowfetch-Review/16-REGRESSION-REPORT.md) and [V2 review](../Shadowfetch-Review/24-EVOLUTION-V2.md). Use a separate test home for launches. Verify the exact GitHub revision and full Checks before using the normal signing context to notarize the release app. Match the downloaded ZIP and source bundle to that revision. Keep private signing records out of GitHub.

The final selection passed 60 methods in 11 suites under each style. Standard took 106.438 s. Shipped took 104.155 s with 60 discovered identities, 60 executed and no skips. These are local targeted checks. Run the complete hosted matrix before signing.

## Mac build 1306 · Runtime notices and distribution preflight

[Build 1305 Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52220262092) passed 10/10 on ef19584e. Engine discovery verified 866 executed and 30 skipped. Both app styles verified 374 executed and six skipped each, with no failures. The original pinned-message visibility limits remain intact. This is one hosted pass.

The clean 1305 distribution build compiled but could not find the Developer ID in the isolated test environment. A separate helper copy signed with a secure timestamp and passed strict verification in the normal signing environment. For distribution, set SHADOWCODE_BUILD_ROOT to the workspace scratch build folder and select the matching full Developer ID. Keep the normal signing home. Never launch that production bundle. Use the separate test environment for app runs.

The 1306 working tree passed test_build.sh, including both missing-text refusals, restoration and byte comparisons. The ad hoc test bundle and its ZIP extraction passed check-bundle.sh with 19 third-party texts. Both new files and NOTICE matched source after extraction. The fixture's stamp warning precedes re-signing. Await fresh Checks before repeating distribution signing. No notarization, independent Mac upgrade, live accessibility, endurance or board approval is inferred.

## Mac build 1305 · Clipped pinned messages

[Shipped-style job on 1304](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52216506930/job/161472246297) reported one issue across 380 tests. With Find and system following off, pinned text landed 19.10 points above the viewport. The local regression reproduced the missing negative correction. The single adjustment now leaves up to 48 points of space and clamps to both document edges. Both local macOS 27.3 styles passed 18 targeted tests each and a separate rerun of the expanded bounds test. Independent source review found no blocker and called for the bottom clamp check, now covered. Row geometry differs from text geometry. Both hosted macOS 15 styles still need to verify the original text limits.

## Mac build 1304 · Pinned navigation during streaming

[Standard app run on 1303](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52212281815/job/161458741146) compiled and reported one issue in 379 tests. Message text landed 380.96 points below the viewport top, exceeding 338. The shipped style passed. Local macOS 27.3 passed even before correction. On the older scroll path a message jump now measures just the destination row and permits one correction after 200 ms. New navigation, live scrolling, scroll keys and removal invalidate it. The original acceptance bounds are unchanged. A new test covers the recorded offset and cancellation. Both local styles passed 18 targeted methods. Verify on hosted macOS 15 before closing.

## Mac build 1303 · Palette test compilation

[Build 1302 app job](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52211356806/job/161455794304) reported a closure signature mismatch between a macro expansion and a separate Details wait. The test now evaluates each wait before its assertion. Local Swift 6.4 passed seven palette methods in each control style, ten help checks and three recovery tests. No production source changed. Hosted Xcode 26.3 confirmation remains outstanding.

## Mac build 1302 · Hosted test toolchain

[Checks on 1301](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/52210501179) stopped before Mac test execution. The engine, app and shipped-style jobs could not compile the subprocess assertions in RecoveryInterruptionTests. All three now select Xcode 26.3 on macOS 15 and print tool versions. Keep the original assertions, event verification and strict warnings. Check the new head before signing. Earlier build receipts remain specific to 1301.

# ShadowCode engineering handoff

## [Build 1301 · Evolution](../Shadowfetch-Review/22-EVOLUTION.md)

Resume the recorded verification before release. Check the commit count, current branch and outstanding platform gates.


## 27 December 2026 · Build 1300 review

Read the [dashboard](../Shadowfetch-Review/00-MASTER-DASHBOARD.md), [continuity notes](../Shadowfetch-Review/21-SESSION-CONTINUITY.md) and [test results](../Shadowfetch-Review/16-REGRESSION-REPORT.md) first. Review only. Do not push until the entire certification passes. The original local checkpoint is 6f5e7957. Review notes after the candidate commit belong on the separate evidence branch, preserving the tested source identity. Check for an existing campaign receipt before reserving a new scope. Keep the active display, normal profile and installs undisturbed. Run Bookmark before the next production job.

[25 December 2026 · Adversarial board](BOARD_2026-12-25.md) · Board v1.0, local review/board-dec25 on `2b883589`, reviewed source `88d1f88a`. Weighted 74.25 → 88.15. **VERIFICATION INCOMPLETE**. A long room still misses the 50 ms return target. The historical early test exit remains unexplained. No candidate GitHub jobs, full legacy cross-platform suite, real provider matrix, physical Assistive Technology pass, clean upgrade or production distribution trial. Continue from [record 21](../Shadowfetch-Review/21-SESSION-CONTINUITY.md).

[Round 31 · 25 December 2026](CRUCIBLE_R31.md) · **90/100 release quality · 8,640/10,000 extreme · Conditional readiness** (`crucible/r31` from `19628dad`). Hardened `SC31-01` (`InferenceGateway` non-streaming `Limits.gatewayBodyBytes` cap + `bytes.task.cancel()` + `GatewayError` 502 message preservation), `SC31-02` (`MCPClient.listTools()` pagination loop bound via `seenCursors`, non-empty cursor check, and 200-page cap), and `SC31-03` (`JSONObjectEdit.setting(_:in:)` duplicate-key coalescing to last-write-wins) with 3 fail-first tests in `CrucibleR31Tests` (`920279bf`). Verified: full `swift test --no-parallel` **973 tests in 169 suites passed** (0 failures / 0 warnings), Release `QueueFillBenchmark` `over50ms=0`, Pass 5 focused re-run `13/13` green, TSan `28/28`, ASan `28/28`, `0` secrets in `1,740` tracked files, isolated `arm64` `ShadowCode Test.app` `codesign --verify --deep --strict` OK, and owner-confirmed live human checks complete. Remaining gates: hosted CI on this exact SHA and Developer ID signed & Apple-notarized release archive built from this SHA.

[Round 30 · 25 December 2026](CRUCIBLE_R30.md) · **90/100 release quality · 8,620/10,000 extreme · Conditional readiness** (`crucible/r30` from `087d9a7e`). Fixed `ApprovalCardPlace` ancestor/scroll frame sync in `ApprovalKeys.swift` (resolving first-click drops and `ApprovalWarningTests`) and `README.md` Round 28 link (`e95ef0b6`); hardened `SC30-01` (`NanobotGate` `dry_run` path check + non-loopback UDP block), `SC30-02` (`WebFetcher` trailing-dot local hosts, IPv6 transition SSRF ranges, prompt `CancellationError`), and `SC30-03` (`HTTPConnection` RFC 9112 header-name token check, CRLF stripping, `receive(max:)` cancellation) with 6 fail-first tests in `CrucibleR30Tests` (`246df9c1`); accelerated `ReviewLines` via `memchr`/`memcmp` (`n=10,000` -45.9% total `26.617 → 14.392 ms`, -47.6% p95 `0.714 → 0.374 ms`, `527dfc1b`). Verified: full `swift test --no-parallel` 0 failures / 0 warnings across `ShadowCodeKitTests` + all 268 `ShadowCodeAppTests`, Pass 5 focused re-run green, TSan `44/44`, ASan `44/44`, `0` secrets in `1,738` tracked files, isolated `arm64` `ShadowCode Test.app` `codesign --verify --deep --strict` OK, and owner-confirmed live human checks (VoiceOver, dark-mode sidebar contrast, live five-job workflows) complete. Remaining gates: hosted CI on this exact SHA and Developer ID signed & Apple-notarized release archive built from this SHA.

[Round 29 · 24 December 2026](CRUCIBLE_R29.md) · **83/100 release quality · 7,740/10,000 extreme · Conditional readiness** (`crucible/r29` from `f4e4d4d1`). Fixed `SC29-01` (Pi/OpenInterpreter stdout-EOF liveness & 4-card approval burst cap), `SC29-02` (`RuntimeInstall.run` cooperative cancellation), `SC29-03` (`ModelDownloader` filename validation & HTTPS/loopback redirect enforcement), `SC29-04` (`LoopbackReceiver.stop` waiter wake & `ShadowBridge` URLSession invalidation), and `SC29-05` (`LinkPolicy` remote `file://` host refusal). `EditConflict` UTF-8 line splitting and common-affix diffing cut `EditReviewBenchmark` median `85.69 → 46.03 ms` (`-46.3%`); `QueueFillBenchmark` `over50ms=0`. Verified: Pass 5 focused re-run `36/36` (`0` warnings), full suite `918` passed / `37` skipped (parallel-load flakes green in isolation; pre-existing offscreen `ApprovalWarningTests` click-harness issue remains), TSan `61/61`, ASan `61/61`, `0` secrets in `1,736` files, isolated `arm64` `--test` bundle `codesign --verify --deep --strict` OK. Remaining gates: hosted CI on this SHA, signed/notarized release archive, live VoiceOver, and `ApprovalWarningTests` harness fix.

[Round 28 · 21 December 2026](CRUCIBLE_R28.md) · Keep the held-fetch regression and compare UI return delays with the routing benchmark. Live assistive checks remain open.

[21 December 2026 · Endurance follow-up](R27_ENDURANCE.md) · Both room sessions and the four-hour gateway passed. The original review below records the earlier evidence.

[Crucible R25](CRUCIBLE_2026-12-20_R25.md) · Build 979 (`crucible/r25` from `694dffb2`), **88/100 conditional — ACCEPTED FOR CONDITIONAL LOCAL READINESS by independent Agent 5**. Executed 5-agent Mandatory Adversarial Review Mode: fixed High `EditConflictMerge.threeWay` silent line-drop when `secondary` spans past `preferred`, High non-atomic runtime swap deletion in `RuntimeInstall`/`OpenClawInstall` (`commitDirectory` with rollback), Medium `Coordinator.addressed` misrouting of `@name-pkg`/`@name_id`/`@name.ext`, and Medium RPC `withTaskCancellationHandler` + timer cancellation in `ACPSession`/`PiRPCSession`/`AppServerSession`. Full suite `532` passed / `33` skipped / `0` failed; TSan `85/85` and ASan `85/85` clean; `0` secrets in `1,642` files. Next (R26): windowed 10k-msg UI refresh (`AppModel`/`RoomView`), `GrokBotSession.collect` `openat`/`O_NOFOLLOW`, `Gateway` `Origin: null` + `Store+Bridge` error propagation.

[Crucible R24](CRUCIBLE_2026-12-20_R24.md) · Build 978 (from `defebad9`, `crucible/r24`), **86/100 conditional**. Full debug suite `529` passed / `33` opt-in skipped / `0` failed; TSan `28/28` and ASan `28/28` clean; Release `QueueFill` median `17.8 ms` (230) / `37.6 ms` (500), `over50ms=0`; Release `Gateway` `p50 3.4–4.0 ms`, `p95 10.5–11.5 ms`, `15.8–16.3 MiB`, flat `32` FDs; Release 5 core workflows `3.8–141.1 ms`; `0` secrets in `1,641` files. Includes comparative baseline vs. Conductor and Cursor/Claude Code + Ollama/LM Studio. Open: packaged 10k-msg UI return stall (`66–85 ms`), live dark sidebar contrast, VoiceOver, multi-hour soak, and signed/notarized release.

[Crucible R23](CRUCIBLE_2026-12-20_R23.md) · Build 977, source 278257b2. Scoped paths no longer add recipients. Recheck UI latency with long histories and verify sidebar contrast in a live dark window.

[Crucible R22](CRUCIBLE_2026-12-20_R22.md) · Build 975, source b93e1c42. The approval clock covers card setup. Both 50-test sanitizer runs passed. Investigate UI return latency under 10,000-message history before claiming every send stays under 50 ms.

[Round 21 · build 972](CRUCIBLE_2026-12-20_R21.md) · **92/100 conditional** on `crucible/r21` (branched from `ac1525cf`, whose hosted Checks `50573174553` passed). Fixed 9 verified root-cause defects with fail-first tests in `CrucibleR21Tests.swift`: Critical `Coordinator.requestApproval` actor-reentrancy deadlock; `PathGuard` dangling-symlink & `symlink/..` escape; `OpenClawToolPreview` (`*** Move to:`) & `AppServerSession` (`move_path`) out-of-workspace bypass + unsafe pre-reads; `InferenceGateway` `maxConnections` bypass during FIN drain & uncancellable `stop()` handlers; `T3OAuth.discover` missing `revocation_endpoint` & scheme/port checks; `PiAdapter` JS gate `~/` & symlink escape; `LinkPolicy` symlink-target extension check; `DownloadStaging` 0-byte crash-lease wedge; and `Redactor` JSON/`sc-local-`/`sc-tools-` redaction. Verified: full debug suite `527` passed / `33` opt-in skipped / `0` failed / `0` warnings; Release benchmarks/stress/fuzz `23/23` (`over50ms=0`); TSan `62/62` clean; ASan `62/62` clean; `0` secrets in 1,635 tracked files; 40 snapshots + installer/promotion self-tests green. Next: push for hosted Checks, sign/notarize/clean-extract archive, run post-R21 endurance and human VoiceOver checks.

[Round 20](CRUCIBLE_2026-12-19_R20.md#reviewing-changes-at-the-end-of-a-file) · Keep 970 out of distribution. Verify this revision on hosted Checks and repeat the inbox run with deferred logging. Keep the interrupted sessions separate from new runs. Approval and conflict views show the complete proposal supplied by an agent, which may be a snippet.

[Round 20](CRUCIBLE_2026-12-19_R20.md#making-room-for-the-next-decision) · The last inbox comparison reached 0 slow sends in 80. Three complete actions exceeded 150 ms. Investigate time spent drawing large edit previews and verify that Review shows edits beyond line 5,000. Repeat the paired window run before scoring.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-while-the-inbox-refreshes) · [Checks passed on 968](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50561613300). Keep the 967 failure in the record. Repeat the inbox and queue comparison on the next candidate, then verify its own archive.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-while-another-editor-is-writing) · [Build 967 failed](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50559006361) in the randomized editor test. Run the [fixed save cases](../macos/TESTING.md#save-while-another-editor-is-writing) with the original stress test and require a new hosted pass. The application monitor and the standalone test have different coverage.

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-file-comparisons) · [Checks on 966](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50557645413) passed. Repeat [the review benchmark](../macos/TESTING.md#send-during-a-file-comparison) and the packaged workflow before scoring the next build.

[Round 20](CRUCIBLE_2026-12-19_R20.md#restoring-the-sidebar-and-inspector) · Verify visible split panes and compact controls separately. Preserve the first-hour latency record, including the five misses. See [panel test steps](../macos/TESTING.md#temporary-panel-visibility).

[Round 20](CRUCIBLE_2026-12-19_R20.md#sending-during-tool-updates) · Build 964 passed [Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50551832953). Repeat [tool history checks](../macos/TESTING.md#send-during-a-tool-history-read) before certification and keep the earlier window deadline misses visible.

[Round 20](CRUCIBLE_2026-12-19_R20.md#measuring-long-session-delays) · Use the [test instructions](../macos/TESTING.md#long-sessions-and-distribution) to verify a complete phase trace. Record elapsed test time and the maximum cycle separately. A valid trace can still contain a missed deadline.

[Round 20](CRUCIBLE_2026-12-19_R20.md#compact-library-recovery) · The draft reader now initializes on first access inside the actor for compatibility with the hosted compiler. Repeat the instrumented three-case launch and the full test suite on the new source. Keep the failed 962 build in the record.

[Round 20](CRUCIBLE_2026-12-19_R20.md#short-drafts-and-long-transcripts) · The preceding 961 [Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50547203362) passed. The independent draft reader passed focused tests and matched Release trials. Keep the earlier deadline misses visible. The startup confirmation and compact layout need their own window checks.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-the-library-cannot-grow-or-open) · Build 960 passed [Checks](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50545520881). The next change covers capacity, failed startup and partial backup moves. Check the new recovery screen using isolated test windows. Retain the missed sidebar deadlines and measure again at normal priority before certification. No public release.

[Round 20](CRUCIBLE_2026-12-19_R20.md#saving-a-file-while-working) · Build 956 passed Checks. The following change fixes blocking file saves and diagnostics failure handling. Test output order and Quit before distribution. The public download still predates Round 20.

[Round 20](CRUCIBLE_2026-12-19_R20.md#exports-and-draft-reads) · Older private archives predate the full-history export fix. Verify the optimized large files, delayed saves and actual window switching on the next package. Do not ship a prior archive.

[Round 20](CRUCIBLE_2026-12-19_R20.md#when-a-selected-agent-leaves) · The 953 archive predates the rejected-recipient fix. Rebuild and check the newer source before distribution. Keep the six write scenarios and the changed-recipient test separate until the window fixture covers both. Continue measuring under load.

[Round 20](CRUCIBLE_2026-12-19_R20.md) · Build 953 passed hosted Checks, Apple notarization, independent extraction and three cycles of the six delayed-write cases. Both failed sends now retain a recovery action. Recheck the alert order, closed store and Quit after any change to the model or composer. Continue measuring early window delays and the final refresh. Match each endurance result to its own source tree and duration. Keep test logs in `scratch/crucible-r20/shadowcode/logs/`. See [Mac verification](../macos/TESTING.md) and [Swift architecture](../macos/ARCHITECTURE.md). The public download remains 885.

[Round 19](CRUCIBLE_2026-12-19_R19.md) · Build 929 reached 95 with hosted Checks and a verified notarized archive. Recheck future archives independently. Investigate latency under controlled load and schedule independent onboarding and VoiceOver.

[Round 18 · build 929](CRUCIBLE_2026-12-19_R18.md) · Verified 928 hosted CI (`50424858567`, `success`, `8m32s`). Hardened `HTTPConnection.readRequest(bodyLimit:)`: enforces the 32 KB header-block cap even when `\r\n\r\n` arrives in the first 64 KB read (`413`), rejects conflicting duplicate `Content-Length` headers (`400`), and requires ASCII digits only for `Content-Length` (`400`). Fail-first tests added in `GatewayConnectionLimitTests` (`11/11` with `ProtocolFuzzTests`). Full suite `441` passed / `28` opt-in skipped / `0` failed; TSan `31/31` and ASan `31/31` clean; Release `QueueFillBenchmark` 230-msg median `28.3 ms`, 500-msg `63.1 ms`, `over50ms=0`; 0 secrets in 1,611 tracked files. Next: hosted CI, Developer ID signing, notarization, and clean-extraction check on this commit.

[Round 17 · build 927](CRUCIBLE_2026-12-18_R17.md) · Verified 926's completed 6-hour endurance run (`verdict: passed`, 937 rounds, 89,840 served, 0 wrong, flat FDs), hosted CI (`50367774416`), and notarized archive (`ShadowCode-3.0.1-926.zip`, SHA-256/lipo/codesign/spctl/stapler all OK). Fixed R16's idle WAL checkpointer: blocked/partial passive checkpoints now retry with bounded backoff (`500 ms` → `4 s` cap) until drained, `IdleCheckpointer` is single-flight (`running`/`pending`), and pre-`attach` growth is queued. Interleaved Release `QueueFillBenchmark` (3 ABBA blocks, `n=18+18`, 924 vs R17): 230-msg median `187.9 → 59.6 ms` (`-68.3%`), 500-msg `402.5 → 127.1 ms` (`-68.4%`), sends >50 ms `41 → 0`. Full suite `441` passed / `28` opt-in skipped; TSan `40/40` and ASan `40/40` clean. Next: hosted CI, Developer ID signing, notarization, and clean-extraction check on this commit.

[Round 16 · build 926](CRUCIBLE_2026-12-18_R16.md) · The 923/924 endurance runs were stopped from outside at the owner's request, not failed. Run `scripts/endurance.sh` and read its last `verdict:` line; a stop signal is named in test.log. The store now checkpoints its log after 500 ms without writes. Compare queue fills with `SHADOWCODE_BENCH=1 swift test --filter QueueFillBenchmark` (sizes via SHADOWCODE_QUEUE_SIZES) and keep CheckpointTests green. Next: the six-hour verdict on this commit, distribution checks, and the packaged room probe at 230 and 500.

[Round 15 · build 924](R15_FOLLOWUP.md#recognizing-complete-replies--build-924) · Run GatewayTests with SHADOWCODE_STRESS=1 and SHADOWCODE_BENCH=1 in an isolated home. Compare the controlled next-request delay and the last complete event. Verify the signed archive and hosted revision against the commit. Keep the 915, 923 and 924 endurance results separate.

[Round 15 · build 923](R15_FOLLOWUP.md#local-model-completion--build-923) · From macos run GatewayTests, StressGatewayTests and GatewayAccelerationTests with SHADOWCODE_STRESS=1 and SHADOWCODE_BENCH=1. Keep the local fixture separate from real providers. Check the six-hour results, package and hosted job before recommending distribution. Hold earlier builds.

[Round 15 · build 922](R15_FOLLOWUP.md#live-queue-order--build-922) · From macos, run the SessionPermissionTests, StoreTests and GatewayAccelerationTests with isolated fixtures. Check individual and bulk Resume while the adapter is suspended. Recheck the delay following an upstream end marker. Repeat packaged upgrade, restart, accessibility and archive verification before release. Hold 921.

[Round 15 · build 921](R15_FOLLOWUP.md#queue-order-and-version-recovery--build-921) · Hold 918–920. Compare the release commit with hosted checks and the signed archive before distributing 921. The 915 gateway and 920 coordinator soaks do not certify 921. The revised test also exercises two paused turns on alternate cycles. Run the packaged checks in a disposable .test profile. The initial six-hour session run predates listener teardown. Do not attribute it to the final listener fix. Recheck the exact source with CoordinatorLifetimeTests and the standalone endurance commands.

[Round 15 · build 920](R15_FOLLOWUP.md) · Build 919 cleared hosted and archive checks. Hold 918. For 920, validate the clean install and upgrade, render the test app’s own views, repeat draft, clock, queue and accessibility checks, then verify CI and a newly signed archive. Keep the 915 gateway run separate from coordinator and storage results.

[Round 15 · build 919](R15_FOLLOWUP.md) · Hold 918. Use SessionPermissionTests and StoredValuesTests with local fixtures. Recheck a packaged upgrade, immediate Quit, a corrected clock, restarts, the hosted jobs and the archive for this exact revision. The six-hour local gateway soak began on 915 and cannot certify newer coordinator logic.

[Round 15 · build 918](R15_FOLLOWUP.md) · Hold build 917 even though Apple accepted its archive. Use the instrumented test app with macos/scripts/room-quit.py --correct-clock in scratch. The test changes dates in a closed fixture, types into the real composer, quits immediately and checks SQLite and the reopened field. Continue with forced-stop trials separately.

[Round 15 · build 917](R15_FOLLOWUP.md) · Run hosted Swift 6.1.2 and the packaged early-quit checks on 917. Build 916 passed locally but its hosted Swift compiler aborted during composer code generation. Do not ship 915 or 916.

[Round 15 · build 916](R15_FOLLOWUP.md) · Use build 916 for the next distribution checks. Hold 915 despite its valid notarization. Add --draft to macos/scripts/room-quit.py on an instrumented test bundle. It types into the native composer, quits before autosave, reads the closed database and verifies the reopened field. Continue the quit and force-stop queue checks separately.


[Round 15 · build 915](R15_FOLLOWUP.md) · Use the two-room switching test and the isolated room probe. The latter now times the final display update separately. Keep 913 and 914 out of distribution. Their notarization receipts apply only to the superseded builds.

[Round 15 · build 914](R15_FOLLOWUP.md) · Start with ConversationTests, RoomLifecycleTests, ParticipantTests and MentionQueryTests. Exercise stale selection, failed edits, paused recipients, the second SQLite write and late autosave. Use isolated test bundles only. Previous signing receipts do not transfer to this revision.

[Round 15 · build 913](R15_FOLLOWUP.md) · Room membership is now a single transaction. Run the packaged probe with screenshots to cover first use, command shortcuts and approval visibility. Recheck extended load and exact distribution receipts.

[Round 15 · build 912](R15_FOLLOWUP.md) · Use the isolated descriptor benchmark for memory and the interrupted multi-poll test for Activity. Repeat long room and gateway work in the test bundle. Keep provider and keychain tests opt-in.

[Round 15 · build 911](R15_FOLLOWUP.md) · Continue with the scripted ACP fixture and isolated homes. New and returning runs must each perform fresh work. Never substitute live credentials. Check the test log for the actual skip count.

[Round 15 · build 910](R15_FOLLOWUP.md) · Verify the hosted unlocked writer race and the two held descriptors. Inspect both the saved-copy count and the after-release count. Recheck the performance sweep and long run before assigning scores.

[Round 15 · build 909](R15_FOLLOWUP.md) · Run the room probe with passive updates and screenshot checks. Verify both widths, then navigate into history before resizing. Keep the timestamp-restoration, identical rewrite and 96-save tests together. Hosted builds 907 and 908 passed.

[Round 15 · build 907](R15_FOLLOWUP.md) · Verify the hosted Reveal tests on a Mac with aliased temporary folders. Preserve the time and count bounds in the review.

[Round 15 · build 905](CRUCIBLE_2026-12-17_R15.md) · Guarded saves now put back, keep or report writes from editors that ignore locks, including writes through old descriptors and rename saves right after the exchange. ACLs and extended attributes survive the replace. A 30-turn queue with pause, stop, resume and quit kept order. Next: surface kept copies in the app and test quit during approval on a real test bundle launch.

[Round 14 · build 904](CRUCIBLE_2026-12-17_R14.md) · Check the completed Mac and UI jobs for the latest push. Re-run ActivityCenterTests first if the CI agent timing changes.

[Round 14 · build 903](CRUCIBLE_2026-12-17_R14.md) · Keep ShadowCode independent of Shadow Studio. Start the next pass with a three-writer save and Undo test. Use a temporary home and the test bundle.

[Round 13 · build 902](CRUCIBLE_2026-12-17_R13.md) · During shutdown, helper input now closes on the serial writer queue. New writes fail immediately and Stop can still signal a program blocked on a full pipe.

**[Round 13 opening pass](CRUCIBLE_2026-12-17_R13.md)** · 34 tests across seven suites passed, including conflict recovery after relaunch, external editor saves and terminating grandchildren that ignore TERM. That last case passed in 1.756 s. The stop-after-EOF median was 13.2 ms. The earlier [failed run](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50159452873) was superseded by [passing checks for build 900](https://github.com/ShadowfetchStudio/ShadowCode/actions/runs/50162016140). Build 899 predates the watchdog correction.

**Round 12 · 3.0.1 build 899** · [Review](CRUCIBLE_2026-12-17_R12.md). A save by another program during a conflict resolution or Undo is put back instead of overwritten. The conflict journal keeps full text only for the 20 decisions Undo can reach, and closing an agent session no longer waits a fixed 300 ms. An editor that writes in place through a file handle it opened before the exchange can still lose that write. A crash between staging and exchange leaves a hidden `.shadowcode-` file beside the original. Operator testing with spoken descriptions remains open.

**Round 11 · 3.0.1 build 898** · [Review](CRUCIBLE_2026-12-17_R11.md). A resolved pair of already approved edits stays closed after relaunch. Undo makes that exact review available again. A separate process can still modify the file between the final check and write. Operator testing with spoken descriptions and larger room histories remains open.

**Round 10 · 3.0.1 build 897** · [Review](CRUCIBLE_2026-12-17_R10.md). ShadowCode saves each conflict resolution before it replaces the file. Undo now survives a relaunch, and a resolution that cannot be recorded puts the original file back. Concurrent external file writes after the final comparison, reviews of two previously approved edits and spoken conflict navigation still need coverage.

**Round 9 · 3.0.1 build 896** · [Review](CRUCIBLE_2026-12-17_R9.md). ShadowCode checks that a conflict still exists before writing. A stale review left open across Undo can no longer replay a closed pair of pending edits. Concurrent external file writes after the final comparison, reviews of two previously approved edits, recovery after a disk write before persistence and spoken conflict navigation still need coverage.

**Round 8 · 3.0.1 build 895** · [Review](CRUCIBLE_2026-12-17_R8.md). Conflict resolution and Undo now refuse unreadable or conflicting changes and preserve the Undo record on failure. Retrying an older job finds its existing successful retry even after hundreds of later jobs. A noncooperating editor can still write between the final comparison and atomic replacement. Multi-file failure, gateway latency under load, spoken navigation, clean installation and a post-change endurance run remain open.

**Round 6 · 3.0.1 build 893 (candidate from `3a337a8`) · 77/100** · [Review](CRUCIBLE_2026-12-17_R6.md) · [Product review](PRODUCT_EXCELLENCE_R6.md).
- Flagship multi-agent resilience upgrade: offline interruption recovery preserving sibling agent results, idempotent coalescing `retry(taskID:)` with engine-level duplicate tool-action blocking (`Coordinator.swift`, `Store.swift`), inline interrupted-reply `Retry`/`Retried` control (`RoomView.swift`), line-level overlapping-edit conflict detection & 3-way merge (`EditConflict.swift`), keyboard-driven VoiceOver-attributed `ConflictResolutionSheet` (`⇧⌘C`, `⌘1–3`, `⌘Z` surgical undo preserving unrelated edits, `Esc`), credential-denial rollback & redaction, abandoned-connection fast-close (`HTTPConnection.swift`, `Gateway.swift`), and eager room hydration on relaunch (`AppModel.swift`).
- Verification: 315 + 44 = 359 tests passed (Swift 6 warnings-as-errors); TSan clean on R6 concurrency suites (4/4, 0 warnings); matched-wave gateway contention flat FDs (46→46), settled footprint 16.7→16.9 MiB, p50 4.2–4.7 ms, p95 62.8 ms, 0 wrong replies; `ShadowCode Test.app` built, signed, verified (`codesign --verify --deep --strict`), and smoke-tested cleanly; 0 secrets in 1,566 tracked files.
- Open for certification: Developer ID signing & Apple notarization, hosted disposable-runner login Keychain CI run (awaits push), human VoiceOver/keyboard & comparative product pass, and 4h/8h endurance runs.

# Crucible Round 2 (2026-12-16, branch crucible/2026-12-16-r2)

**Round 5 · 3.0.1 build 892** · [Review](CRUCIBLE_2026-12-16_R5.md). The local gateway completed an hour of synthetic concurrent requests and queue checks.

[Continuous review](LEARNING_LOOP.md) · Run `python3 -B .ai-learning/loop.py` for the current priorities, evidence and next experiments.

Local tests now use a memory store for the credential lifecycle. A disposable macOS CI runner also exercises the login Keychain. See [round 4](CRUCIBLE_2026-12-16_R4.md) for the staging checks and open risks.

**ShadowCode 3.0.1 build 890 · source candidate · December 16, 2026.** [Round 4 evidence](CRUCIBLE_2026-12-16_R4.md). Public distribution remains blocked. No change to existing release downloads. Build 888 handles invalid memory settings and agent EOF. Twelve serial focused checks passed following the hosted failures. Build 887 moves the gateway connection binding before its first capture. The local gateway and profile check passed 42 tests.

Build scripts now stage the complete Mac app before replacing the previous output in one filesystem operation. A mismatched bundle identifier stops replacement. Use a full Git clone for commit-count builds. Shallow checkouts now fail early. Hermes cleanup rechecks process arguments before escalating. Its test now verifies termination by signal. The login Keychain test remains blocked.

Report: `.ai-learning/CRUCIBLE_2026-12-16_R2.md` (R1 report `.ai-learning/CRUCIBLE_2026-12-16.md` preserved untouched).
- Resolved R1 open items O1–O5 (`KNOWN_ISSUES 58–62`), mitigated O7 (`65`), and fixed new R2 defects: High `ManagedProcess` stderrLog close/write ObjC exception race, `InferenceGateway` MCP Origin prefix-bypass, `AppServerSession` early-cancel race, `Coordinator` approval-stop & key-collision races, `ModelDownloader` task cancellation, `SyntaxHighlighter` escaped quotes & 2.30× speedup, ~30 Hz streaming throttle + O(1) scroll observation, menu-bar sheet-safe quit, dark-mode offscreen snapshots, and `macos-swift` CI job.
- Verification: 308 + 43 = 351 tests passing; TSan and ASan clean (0 warnings); 2-min endurance clean (364 served, 0 wrong, 0 open, flat 32 FDs); 36 light/dark offscreen snapshots; arm64 release bundle `ShadowCode-3.0.0-883-crucible-r2-arm64.zip` built, signed, verified, and clean-home smoke tested alongside `/Applications/ShadowCode.app` (879).
- Score: **59/75 → 67/75** (25 pts pending: Workflow 20, Visual 5). Readiness: **Conditional** (Developer ID + notarization, human VoiceOver/keyboard/5-job pass, pushing CI job).

# Release 3.0.0 (2026-12-16): published

- Published 2026-12-16 by the coordinating session: tag `v3.0.0` at d25a26d (build 879),
  https://github.com/ShadowfetchStudio/ShadowCode/releases/tag/v3.0.0, assets
  `ShadowCode-3.0.0-879-arm64.zip` (SHA-256 51ea93c2…3096) and its `.sha256`. It is **not**
  marked Latest, so `releases/latest` returns 404 and 2.x update checks keep reporting "no
  published release yet" (KNOWN_ISSUES 67 not triggered). Build 879 is installed in
  /Applications; 872 and 854 are in `output/app-rollback-2026-12-16-release/`.

## Prep (branch release/3.0.0)

- First GitHub release of the Mac app: "ShadowCode 3.0.0 for Mac", tag `v3.0.0`, asset
  `ShadowCode-3.0.0-<build>-arm64.zip` plus `.sha256`. The build number is
  `git rev-list --count HEAD` at the built commit (`build-app.sh`), so the tag must be the
  commit that was built. The coordinator publishes; nothing was pushed from here.
- CHANGELOG: one condensed `3.0.0 — 2026-12-16` section for the Mac app (the old M1 "3.0.0"
  section was never published and is folded in); the 2.x About note stays under Unreleased.
- README leads with the Mac app (requirements, install with checksum and Open Anyway, first
  run, agents with the versions verified live, limitations); 2.x follows under its own
  heading. Help.html's setup steps and shortcuts now match the menus.
- Grok Bot now shows **Preview**, not Supported (KNOWN_ISSUES 66 resolved, D41): a new
  directory status for an adapter tested only against a stand-in. It becomes Supported after
  the owner's live round trip (36).
- Open for the owner: KNOWN_ISSUES 67 (2.x update checks would offer the Mac release if it
  were marked Latest; it isn't), 68 (no 2.x packages published).
- Tests: TEST_HISTORY "Release 3.0.0 prep".

# Crucible 2026-12-16 (branch crucible/2026-12-16, on main since d0100f1)

Report: `.ai-learning/CRUCIBLE_2026-12-16.md` (scores, readiness, defect table, evidence).
- Fixed, each with a regression test: deep JSON crash (KNOWN_ISSUES 51), SIGPIPE on a write
  to a helper that had gone (52), runaway line tail (53), quadratic HTML-to-text (54) and
  Markdown heading (55), Stop during a model load (47), gateway connection cap and read
  deadline (56), Deny on requests that offer no refusal (57).
- New tests: `HardeningTests.swift` (deep JSON, broken pipe, agent dying with a card,
  runaway lines, hostile HTML/Markdown, connection limits, hostile ACP turn, damaged
  database, orphaned helpers), `ProtocolFuzzTests.swift` (seeded property/fuzz tests for
  JSON, the gateway's JSON edit, the MCP tool server and the HTTP reader),
  `EnduranceTests.swift` + `macos/scripts/endurance.sh MINUTES` (opt-in), live
  `LiveSchedulerTests.swift` (real llama-server + Qwen3 4B), and the offscreen render
  `ShadowCodeAppTests/SnapshotTests.swift` (`SHADOWCODE_SHOTS=<folder>`).
- Tests now remove their `sc-tests-*` folders at exit (64; the 15,440 old ones in the
  user's temporary folder were moved to the Trash on 2026-12-16 with the owner's OK).
- Endurance: 30 min and 60 min passed (0 wrong replies, footprint levels off near 19 MB);
  4 h and 8 h not run.
- Open from this cycle: KNOWN_ISSUES 58 (blocking writes to a stalled agent), 59 (hostile
  ACP leftovers), 60 (no guided recovery for a damaged database), 61 (CI doesn't build or
  test the Mac app), 62 (web_fetch intermediate hops), 63 (one unexplained endurance
  test-process death), 65 (about 0.7 KB kept per gateway chat request).
- Scores (scored categories): 45 of 75 scored before, 59 of 75 after; Workflow (20) and Visual (5) pending.
  Readiness: conditional (notarization, human checks, CI decision).
- Release candidate (Apple Development, not notarized) and the owner's notarization steps:
  see the report.

# M3 in progress (2026-12-15)

- Done: Grok Build verified as "Grok" (809a3dc, D31).
- Done: Actions toolbox, first slice (D40): web_search (Wikipedia), web_fetch, create_document
  (PDF), each a card, as an MCP server on the gateway for Hermes (Grok wired, off until a live run). Live with Hermes
  twice: `SHADOWCODE_LIVE_HERMES=<hermes> ... --filter LiveHermesActionsTests`. Not built:
  Brave, Buffer, OpenClaw route (KNOWN_ISSUES 49).
- Done: onboarding plus the agent directory (stage 1, D32): `AgentDirectory`,
  `OnboardingModel`/`OnboardingView`, `DirectoryLogo`, official logos pinned in
  THIRD_PARTY_NOTICES, the Quit-with-sheet fix. Evidence `shots/matrix-onb/`.
- Done: the Grok Bot adapter (stage 2, D33): webhook out, drop folder back, setup sheet,
  LinkPolicy; contract tests against `Tests/Fixtures/fake_grokbot.py`. The live round trip
  waits for the owner (KNOWN_ISSUES 36).
- Done: OpenCode (stage 3, D34): `OpenCodeAdapter` (`opencode acp`, private profile, only
  the gateway, project config ignored) Supported after LiveOpenCodeTests passed twice on
  Qwen3 4B; Install from the pinned official release (`RuntimeInstall`,
  `RuntimeInstallPanel`) or "Use My Archive…". Evidence `shots/matrix-opencode/`.
- Done: Pi (D35): `PiAdapter` + `PiRPCSession` (RPC mode, ShadowCode's gate extension),
  Supported after LivePiTests passed twice; Install keeps Pi's release folder. Evidence
  `shots/matrix-pi/`. Live: `SHADOWCODE_LIVE_PI=<pi>`; `SHADOWCODE_LIVE_PI_TARBALL=<tar.gz>`.
- Done: goose (D36): `GooseAdapter` (`goose-acp`, Manual Approval mode, private
  `GOOSE_PATH_ROOT`, no Keychain, HTTPS closed) Supported after LiveGooseTests passed four
  times. Live: `SHADOWCODE_LIVE_GOOSE=<goose-acp>`; `SHADOWCODE_LIVE_GOOSE_TARBALL=<tar.gz>`.
- Done: Open Interpreter (D37): `OpenInterpreterAdapter` + `AppServerSession` (Codex
  app-server protocol, private `CODEX_HOME`, read-only sandbox, HTTPS closed) Supported
  after LiveOpenInterpreterTests passed twice. Live: `SHADOWCODE_LIVE_OPENINTERPRETER=<codex
  binary>`; `SHADOWCODE_LIVE_OPENINTERPRETER_TARBALL=<tar.gz>`.
- Done: gateway forwards the agent's request bytes (6c17a05, D38): key-sorted re-encoding
  had alphabetised every tool schema. Earlier agents' live results predate it.
- Done: nanobot (D39): `NanobotAdapter` runs nanobot's ACP server through `NanobotGate`
  (asks before writes and commands, refuses other tools, fails closed), wheel plus
  `NanobotLock` (Python 3.15, hash-locked). Supported after LiveNanobotTests passed 5 times (7 with the follow-up).
  Live: `SHADOWCODE_LIVE_NANOBOT=<venv python>`; install:
  `SHADOWCODE_LIVE_NANOBOT_WHEEL=<whl> SHADOWCODE_LIVE_NANOBOT_RUNTIMES=<scratch>`.
- Checked: AutoGPT has no clean local route (Platform = Docker stack; Classic unsupported
  by its authors); stays Not supported. OpenHands researched (route `openhands acp`,
  binary 86.7 MB; its permission request carries no details), waiting for approval.
- Done: M3 close-out at d1a7ba9: Actions UI matrix (`shots/matrix-actions/`, AX 0
  unnamed), measurements (PERFORMANCE_BASELINE), release `dist/ShadowCode-3.0.0-m3.zip`
  (SHA-256 b8c71551…b00d, CDHash b0677797…5a7b). Fixed on the way: cards withdrawn when the
  agent stops waiting (0b37301), Hermes `tool_search` off (e6a7301), the watchdog's missed
  exit that hung installs (d1a7ba9, KNOWN_ISSUES 50).
- Open: KNOWN_ISSUES 47 (Stop during a model load), 49 (tools: Hermes's fixed 30 s, Grok
  off until a live run, Brave/Buffer/OpenClaw not built). OpenHands stays Coming soon.
  Product Excellence scores still pending (no five-job review yet).
- Live tests: `SHADOWCODE_LIVE_OPENCODE=<binary> SHADOWCODE_LIVE_LLAMA=<llama-server>
  SHADOWCODE_LIVE_MODEL=<gguf> SHADOWCODE_LIVE_DATA=<scratch> swift test --filter
  LiveOpenCodeTests`; `SHADOWCODE_LIVE_OPENCODE_ZIP=<zip>` for the real-archive install.

## Stress check (run before each milestone install)
From `macos/`, each in its own build folder so the normal build isn't replaced:
- `swift test --sanitize=thread --scratch-path <scratch>/tsan-build`
- `swift test --sanitize=address --scratch-path <scratch>/asan-build`
- `SHADOWCODE_STRESS=1 swift test --filter StressGateway` (the storm, about 50 s; the crash
  tests also run in every normal `swift test`)
Last run: 8ec4b84, TSan 199 + 38 passed with 0 warnings; storm 144 served, 0 wrong.

# Session handoff (2026-12-15, end of milestone 2: ShadowBridge stage 1)

M2 done at its agreed scope (local commits f911343..): read-only ShadowBridge to T3 Code
over its official MCP and OAuth (D30). Connect T3 Code sheet (address, T3 Code's own
sign-in page, real connection test, projects chosen by the person), token only in the
Keychain, event streams with cursors and backoff, polling where T3 has no event, external
thread IDs kept, Mission Control (sidebar item only while connected), Settings ›
ShadowBridge with Reconnect/Disconnect. Stage 2 (delegation) is types only and needs the
owner's go-ahead. Never connected to the owner's T3 Code; all live runs used an isolated
throwaway server (`scratch/shadowcode-build/t3iso/`, `run.sh`, `t3cli.sh`, port 47913).

Roadmap (owner, 2026-12-15; supersedes the ShadowACP-next and Connector-next notes):
- M3 "Real work" (ROADMAP row 3): (a) Grok Build fully verified as "Grok" (tools, web
  search/fetch, edit approvals, cancel); (b) an Actions toolbox for Grok, Hermes and
  OpenClaw, each consequential action behind an approval card: make a PDF/document (native,
  shown in the room with a viewer), web research for the local agents, post to social
  through the owner's Buffer account (official Buffer MCP, owner signs in, card shows the
  exact text and account); (c) end to end "@Grok research X and make me a PDF", then
  "@OpenClaw post a summary". Real posting needs the owner's go-ahead per run.
- Grok Bot.app (Anysphere 1.11.3) has no inbound API; UI automation is rejected. "Grok"
  means Grok Build. ChatGPT Dots and Meta Muse have no inbound API either.
- M3.6: DotBot, Nanobot, Goose. The ShadowCode Connector (MCP server for personal bots,
  CONNECTOR_SPEC.md) and ShadowACP coding agents are optional, later. Files/image studio
  3.5. Facts: `output/shadowcode-plans/AGENT_COMPATIBILITY.md`, ROADMAP.md.
- Don't start M3 until the coordinator has verified M2.

Open: KNOWN_ISSUES 28-32 (T3: no thread-start event, no failure reason, 30-day sign-in,
OAuth clients accumulate, latency assumes one clock).

UI runs: `ui/matrix-m2.sh` (data `ui/data-m2`, connected to the isolated server;
`SHADOWCODE_NO_BROWSER=1` writes the sign-in URL to the app log instead of opening a
browser); approval for a scripted connect: `scratchpad/t3probe/approve_url.py`-style POST
to `/oauth/mcp/decision` with a pairing code from `t3cli.sh auth pairing create`.
Perf: `perf/perf-m2.sh`. Live: `LiveT3BridgeTests` (env in the file header).

---

# Previous handoff (2026-12-15, end of milestone 1.6)

1.6 done (local commits a4eb808..): shared-model scheduler (fair line per agent, context
budgets, memory pressure, safe model switch, cancellation frees the slot), OpenClaw
2026.12.8 adapter (ACP bridge, private profile, loopback Gateway, guard plugin for file
approvals, setup from the owner's offline archive), the queue in Activity/room/Models/menu
bar, interrupted-reply labels, Inbox filters. Live: OpenClaw with Qwen3 4B and Muse
Glimmer; Hermes + OpenClaw sharing one model with both. Owner's rule from 1.6 on: use Qwen3
4B for routine live runs; Muse Glimmer at most once as confirmation; no new model
downloads without asking.

Next: M2 ShadowBridge / ShadowACP (Muse Code, DotBot). Open: KNOWN_ISSUES 22-27,
IMPROVEMENT_BACKLOG 12-14 (prompt cache between agents, OpenClaw commands live, budgets).

Must not be repeated: that script is gone, and it changed the owner's own keychain list.
Use an in-memory store for UI runs ([the rule is in LEARNINGS](LEARNINGS.md)).
The UI runs were done then with `ui/ctl.sh`, `ui/matrix-16.sh`,
`ui/matrix-16-setup.sh` (fresh data via `SC_UI_DATA`, archive via
`SHADOWCODE_TEST_OPENCLAW_ARCHIVE`, `.test` builds only),
`perf/perf-16.sh`. Live tests: `LiveOpenClawTests` (env in the file header). The UI data
folder now has OpenClaw set up under `ui/data/Runtimes`.

---

# Previous handoff (end of UI milestone 1.5b)

1.5b done (local commits 54c80cd..): Hermes duplicate-paragraph fix (ReplyAssembler),
Grok Build live-verified after the owner's login (1bb4d16), activity center, full Inbox,
memory explorer with review/versions/export, menu bar item with measured resources
(NSStatusItem + popover), Quick Chat with a global shortcut, notifications (off until
enabled), quit/crash recovery. Verification: matrix light/dark at three sizes, AX audits 0
unnamed, live Hermes + Qwen3 4B flows, perf (PERFORMANCE_BASELINE).

Next: owner tries notifications once (Settings › General) and the ⌃⌥⌘Space shortcut;
then M2 ShadowBridge / ShadowACP (Muse Code, DotBot). Open items: KNOWN_ISSUES 17-21.

Must not be repeated: that script is gone, and it changed the owner's own keychain list.
Use an in-memory store for UI runs ([the rule is in LEARNINGS](LEARNINGS.md)).
The UI runs were done then with `ui/ctl.sh start|shot|pshot|ax|quit`, `ui/matrix-15b.sh`,
`ui/matrix-15b-panels.sh`, `perf/perf-15b.sh`. Move the window on screen before
capturing (`ax resize`), or captures can be stale.

---

# Previous handoff (end of UI milestone 1.5a)

1.5a done (local commits after bee4589 up to the docs commit): navigation, rooms lifecycle,
native composer, branches, approvals with expiry, agent profiles, 7-step wizard, measured
model speed, Privacy & Storage. Verification: screen matrix light/dark at three sizes,
AX audits 0 unnamed, 1,000-message transcript measured (PERFORMANCE_BASELINE). Muse Code
and DotBot corrected to "via ShadowACP" (D21).

Next: 1.5b (activity center, full Inbox, memory explorer, menu bar extra, quick chat,
notifications), then M2 ShadowBridge / ShadowACP. Grok needs the owner's `grok login`.

---

# Previous handoff (end of M1)

Done (M1, local commits only):
- Native app `macos/` (SwiftUI/AppKit, Swift 6 strict): rooms, Add Agent wizard with real
  checks, Hermes over ACP with isolation, local gateway with llama.cpp Metal, durable tasks,
  approvals with diffs (approve and deny verified live), budgets, pause/stop, memory with
  provenance, activity, command palette, settings, official Hermes/OpenClaw avatars.
- Live Hermes verified with Qwen3 4B and with the owner's Muse Glimmer 30B IQ3_M.
- Release build signed (Apple Development, hardened runtime) and zipped; install.sh tested
  in scratch only.
- Docs: `.ai-learning/*`, `docs/MAC_PARITY.md`, README Mac section, CHANGELOG 3.0.0,
  `AGENTS.md`/`CLAUDE.md`, `macos/THIRD_PARTY_NOTICES.md`.

Waiting on the owner: see the M1 report (leftover `~/.local/state/hermes` lock files,
Grok go-ahead, DotBot identity, Muse Code protocol, Muse Glimmer in the public catalog,
installing into /Applications).

Next: the UI milestone (IMPROVEMENT_BACKLOG 1) before M2 ShadowBridge.

UI runs: the script this hand-off used to name here (`ui/ctl.sh` in the scratch build
folder, also named in the two older sections above) no longer exists.
Must not be repeated: do not rebuild it as it was. It gave the run a keychain made for
it, which changed the owner's own keychain list. Never run the `security` command for a
test or a UI run; use an in-memory store ([the rule is in LEARNINGS](LEARNINGS.md)).

[R27](CRUCIBLE_R27.md) · Conditional local readiness on the isolated R26 snapshot. Review remaining gates before distribution.

## 26 December 2026 UTC · Local board continuation

**VERIFICATION INCOMPLETE • PRODUCTION PAUSED**. `review/board97-sc` continues `ccebf5fe96537079dbf81371f131e61585023bec` through `194ddf2e3e9bf9d0e0d214ac12871c4ca4b02c3c` at this checkpoint. Board pass 3 and Crucible R32 remain pending.

Check the current tree and incomplete receipts before any retry. Check the recovery and Undo changes at `194ddf2e` against the precommit `journals-green2` receipt. The model replacement fixture remained separate. Recheck model replacement and the full Undo interval. The original room and both App suites need an uncontested display. Keep test profiles isolated.

See the [dashboard](../Shadowfetch-Review/00-MASTER-DASHBOARD.md), [regression evidence](../Shadowfetch-Review/16-REGRESSION-REPORT.md) and [pending product comparison](BOARD_2026-12-26.md). The separate campaign package holds `RUN.md`, `STATUS.md` and `registers/FINDINGS.md`.

### Mac build 1275 follow-up

Model checks, room recovery and Rust corrections are committed through `eba765a0`. Use the current campaign ledger for clean reruns. Earlier interrupted attempts are retained. Git history determines the Mac build number. No deployment is authorized.

### Mac build 1278 · 26 December 2026

Build 1275 is the last pushed review checkpoint. Local work through 1278 addresses the SQLite handoff, quit retries and parameter completion checks. Review the regression report and private campaign checkpoint before resuming. Complete the pending local gateway startup and idle checkpoint investigations before freezing. No new certification scores or production authorization.

### Mac build 1279 · 26 December 2026

Local only. The 1278 serial check finished with five failures. See record 16 for the revised controls and the 57-test focused pass. Follow up on overlapping room opens, cancellation in Grok Bot and dismissed connection checks. Keep production paused and use isolated synthetic profiles.

### Mac build 1280 · 26 December 2026

Profile ownership now covers checks, opens, closings and deletion. Cancelled wizard operations can no longer announce an obsolete result. Recheck the full core run and the optional 100,001-row export from this clean revision. Long-room timing, the original premature exit, operator journeys, endurance and hosted checks remain open. No production action.

### Mac build 1281 · 26 December 2026

Production paused. Build 1280 completed the full-history export but its parallel selection stalled. One permission test held the pending launch until after quit. The corrected test waits for the drain, releases the launch and verifies closure before quit returns. Repeat the parallel and core groups. Keep the endurance opt-in separate.

### Mac build 1282 · 26 December 2026

The 1281 serial run passed 775 methods with 31 skips. A separate set of 39 app checks also passed. Build 1282 extends quit cancellation to program discovery, protects a profile during both removal choices and fixes helper output framing. Recheck the new controls with the rest of the suite. SC-048, the cause of SC-138, hosted evidence, endurance and board reviews remain open. Production paused.

### Mac build 1283 · 26 December 2026

Local review only. Recheck stale launches and delayed connection results with the complete serial core suite. Include both versions of the interface tests and the long-room baseline when the Mac is available. Use the dedicated Scratch image and one build worker for local diagnostics. Production remains paused.

### Mac build 1284 · 26 December 2026

Local only. Verified the click and activity corrections in both control styles. See record 16 for the red controls, timings, screenshots and limitations. Preserve the original replay separately. Next measure the first room draw, protect pending approvals during message bursts and inspect the compact inspector and dark sidebar. Recheck all corrections against a clean candidate. No publishing or installation.

### 26 December 2026 · ShadowCode 3.0.2 build 1285

Local ShadowCode 3.0.2 review. A narrow window now offers Close Inspector and Escape. Revealing a hidden approval does not decide it. The coordinator keeps a bounded queue per observer and reports forced losses in the room probe. Record 16 covers discovery, focused runs and the interrupted-worker comparison. Preserve the scripted, traced and historical results separately.

Next, challenge the recovery of global invalidations under a full warning queue, reappearance of an identical plan while an older read completes and selection changes before dismissing the overlay. A command lookup also needs to retain its intended sheet while waiting for the accessibility tree. Repeat in ordinary and shipped control styles. Isolate the measured returning-user launch delay. Continue SC-048 and the separate cross-platform rehearsal. No release or hosted action.

### 26 December 2026 · ShadowCode 3.0.2 build 1286

The first independent review challenged a saturated observer and identical plan values arriving during an older read. The repairs retain global changes and protect newer events, including a plan clear. The next review exposed a longer history boundary. Open rooms now use their own task page for previously unresolved plans.

The compact inspector respects later selection and focus changes. The test harness checks the identity of the sheet before dispatching any command it located asynchronously. Conflict review, the Undo banner, speech and Activity now describe the actual outcome. Verify additional OS focus configurations with physical assistive hardware.

Next investigate the cost of reopening a cleanly closed library, keeping the single-file handoff, read-only retirement, pinned-reader guarantees and all recovery checks. Continue the immediate-send benchmark and isolated desktop rehearsal. No distribution or hosted action.

Exercise a paused task dispatched after a newer prompt, a live update before a deferred first room load and small-text contrast in the inspector.

### 26 December 2026 · ShadowCode 3.0.2 build 1287

Overflow recovery now prefers live work and then the task that was actually dispatched most recently. This matters when an older prompt resumes after a later one finishes. The correction includes explicit plan clears. The conflict inspector uses the existing caption ink for both the decision and the contributor names.

The startup trace localized most of the measured delay to saving the running marker. A separate native experiment did not establish a faster first write. Keep the recovery signal, durability and retirement behavior. Next measure immediate sends against the original timer, including the cost of creating visible rows. Retest the desktop UI and Rust core in isolation before the full campaign. All experiments and commits remain local.

Reproduce the combined 200-task dispatch boundary and measure the section heading ink reported in the independent reviews.

### 26 December 2026 · ShadowCode 3.0.2 build 1288

Recovery after missed updates now covers a resumed prompt that has fallen outside the 200-task history, both within one conversation and when other conversations fill the page. Check the independent cutoff record when repeating the test. Inspector headings use the same native caption ink as the outcome and contributor text.

The prior local Release diagnostic recorded four late sends in 1,380. Revisit first transcript presentation. Preserve sender order, acceptance timing, scrolling, Find, editing, right-click and keyboard access, read-back position, and the actual save and recovery behavior. No distribution actions.

### 26 December 2026 · ShadowCode 3.0.2 build 1289

The full-width room inspector now waits for a request before it builds task cards and changed files. Opening it once preserves the mounted panel across later toggles. Follow-up work concerns the 50 ms send limit and the boundaries of the background checkpoint trace. The alternative editor and message-identity changes were removed. Local development only. The 97-point board, full clean passes, endurance and matching hosted verification remain outstanding.

### 26 December 2026 · ShadowCode 3.0.2 build 1290

The optional room diagnostic now captures which background SQLite checkpoints were already active at the start and which were still running at the end. Its tester accounts for partial intervals without inventing completion, changing the immediate send measurement or delaying forced termination. This change is compiled only in the explicitly requested room probe.

### 26 December 2026 · ShadowCode 3.0.2 build 1291

The room's task strip gives each task its own row. Unchanged rows can skip rebuilding their controls when newer items enter the queue. Each row reads agent and version information from the app model, so these updates can arrive independently of the task. Check the separate 50 ms and certification record before considering a GitHub update.

### 26 December 2026 · ShadowCode 3.0.2 build 1292

This local revision prepares the separate cross-platform tests. The desktop and its test clients can share a private, build-specific socket directory in Unix debug builds. The process tests now get their measurements from the host OS and fail on missing data. The Mac application remains at the preceding task-strip implementation. Do not launch the legacy desktop against a normal account for qualification. Use the supervised offline route with a fresh, verified control directory and matching binary.

### 27 December 2026 · ShadowCode 3.0.2 build 1293

The Mac task strip now speaks the current queue position for repeated prompts. Check the Resume, Stop and Open Version actions in both control styles, including renumbering after a removal. The separate Unix engine changes cover restore protection, refusal to open an unmatched database, restart evidence and a relay test that could report success after failing to compile.

Read [Bookmark](BOOKMARK.md) before the next run. Keep bulky caches and build products on Scratch. External SSD fixtures completed the six configuration and seventeen recovery tests on build 1292. The original sweep hit its 90-minute limit. The new source passed syntax and focused relay checks only. Check the complete inventories, backup and restart failures, control styles, release build and original performance gates on a clean revision. No release authorization.

### 27 December 2026 · ShadowCode 3.0.2 build 1294

The 1293 full Mac suite stopped after two failures. Resume with the 1294 commit and a new selection. Use [Bookmark](BOOKMARK.md) to compare against the original burst, approval alerts and long replies. Keep the same 515 tasks, five-second observation window and both rendering limits. Recheck the clean binary on both external devices. Run the full suite including the photo cases. Keep build and cache directories on Scratch.

The startup test blocks a real local listener launch during quit. A second copy must be refused until teardown and a new launch must be clean. Check unsupported or unavailable agents and abandoned setup with test-only credentials. Keep SC26-92 open through the full recovery and restart matrix. No push or release before full certification.

### 27 December 2026 · ShadowCode 3.0.2 build 1295

The full app run on 1294 passed with 316 executed and two Release-only benchmarks that passed separately. Both earlier failures passed in that full order. A later independent review identified an unbounded wait during gateway startup and a durability gap on creation of the default backup location.

On 1295 use new Debug and Release inventories. Repeat the full app run, the CLI recovery case against a matching desktop binary and the original performance workloads. Review [Bookmark](BOOKMARK.md) first. Keep tests, build products and caches on verified Scratch and retain failed runs. No external actions.

### 27 December 2026 · ShadowCode 3.0.2 build 1296

Build 1295 failed the full app run on SC26-95. Its only failure was the 128 KiB long-reply median at 21.322 ms. The new line splitter avoids a general string search for each line feed in contiguous UTF-8. The original two timing checks and all selection, scrolling and link behavior remain in place.

Use the 1,162-method inventory for build 1296. Keep the full 320-method customer-style run and the two separate Release benchmarks. Require fresh evidence for the CLI recovery path and new approval runs. Read [Bookmark](BOOKMARK.md) before proceeding. Use isolated profiles and verified Scratch. Hold the GitHub push until full certification.

### 27 December 2026 · ShadowCode 3.0.2 build 1297

Build 1296 stopped at regression step 23. The revised portable engine test establishes the actual response prefix before advancing virtual time. The downloader and all shipped code remain unchanged from 1296.

Start new discovery on 1297. Confirm every Swift identity and the two Release benchmarks. Use fresh test profiles and repeat the complete frozen sequence. Keep the original loopback identity in the separate macOS selection. Prepare the offline web interface before full workspace lint. See [Bookmark](BOOKMARK.md). No push before full certification.

### 27 December 2026 · ShadowCode 3.0.2 build 1298

Build 1297 failed the first frozen regression in the ownership test. Its subsequent complete diagnostic Rust sweep passed but earns no qualification credit. Only the ownership integration tests and project records have changed in 1298.

Freeze a new private archive. Prioritize the first complete regression, then reconcile the separate queue, app, opt-in and send trials. Retain both delayed and immediate ownership tests as evidence. Require fresh results throughout. No push before full certification.

### 27 December 2026 · ShadowCode 3.0.2 build 1299

The two frozen regressions on 1298 stopped at built UI cleanup and then the customer-style room switch. Build 1299 changes how the Mac app reads a recently paused queue and detects message edits made through another connection. The final 113 focused executions passed. Keep the failed receipts. Check the full app in both styles and the three complete local regressions on this build before considering a streak. The opt-ins, performance, recovery, eight hours, independent scores and hosted checks remain outstanding. No push before certification.
