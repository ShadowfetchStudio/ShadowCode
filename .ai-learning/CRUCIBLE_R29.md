# ShadowCode · R29 · 24 December 2026

**Conditional readiness. Hold public distribution.** Source `db409379`, `ca8b74a6`, `9736c72b` and `ee55d371` on `crucible/r29`, branched from `f4e4d4d1` (`review/remaining-14`). This round fixed five reliability and security defects (`SC29-01`–`SC29-05`), accelerated conflict line splitting and diffing, and added fail-first regression tests (`CrucibleR29Tests`). No public release, notarized archive, hosted CI run, or live VoiceOver session was completed for this commit. Installed and downloadable builds predate these changes.

## Baseline & Commits

| Reference | Commit | Scope |
|---|---|---|
| Baseline (`review/remaining-14`) | `f4e4d4d1` | Starting tree before R29 |
| Session EOF/bursts, install cancel, OAuth stop | `db409379` | `SC29-01`, `SC29-02`, `SC29-04` |
| Download filename/redirect & `LinkPolicy` file hosts | `ca8b74a6` | `SC29-03`, `SC29-05`, `CrucibleR29Tests` |
| `EditConflict` UTF-8 split & common-affix diff | `9736c72b` | `EditConflict.swift` performance |
| Unbuffered stdin reader in burst test fixtures | `ee55d371` | `CrucibleR29Tests` fixture determinism |

## Defect Inventory

| ID | Severity | Status | Root Cause | Fix & Verification |
|---|---|---|---|---|
| SC29-01 | High | Verified | `PiRPCSession` and `AppServerSession` checked only `process.isRunning` for `isAlive` and did not guard `prompt(_:)` after stdout EOF, allowing follow-up prompts to hang while a child process remained alive; approval requests were also unbounded and allowed duplicate IDs before preview construction. | Track `readerEnded` in `processEnded()`, gate `isAlive` and `prompt(_:)` on `!readerEnded`, and cap outstanding approval requests to `4` while rejecting duplicates before building previews (`PiRPCSession.swift`, `AppServerSession.swift`). Verified by fail-first burst + EOF tests in `CrucibleR29Tests` (`piSessionBoundsApprovalBurstAndDetectsEOFBeforeExit`, `appServerSessionBoundsApprovalBurstAndDetectsEOFBeforeExit`). |
| SC29-02 | Medium | Verified | `RuntimeInstall.run` awaited `child.waitForExit()` without a task cancellation handler, leaving the installer child process running until timeout when the enclosing Swift task was cancelled. | Added `try Task.checkCancellation()` at entry and exit and wrapped `child.waitForExit()` in `withTaskCancellationHandler` calling `child.stop()` (`RuntimeInstall.swift`). Verified by `runtimeInstallRunStopsChildPromptlyOnTaskCancellation` (< 3 s vs 6 s sleep / 10 s timeout). |
| SC29-03 | High | Verified | `ModelDownloader.download` accepted untrusted `fileName` values (including traversal/separators/NUL) before touching disk, and `FileTransfer` did not re-validate HTTP redirects, permitting HTTPS-to-HTTP downgrade redirects to non-loopback hosts. | Added `ModelDownloader.isAllowedURL(_:)` and strict `fileName` validation throwing `ShadowError.invalidInput`, plus `URLSessionTaskDelegate.urlSession(_:task:willPerformHTTPRedirection:...)` enforcing `isAllowedURL` on every redirect (`ModelDownloader.swift`). Verified by `modelDownloaderRefusesPathTraversalInFileName` and `modelDownloaderRefusesRedirectToNonLoopbackHTTP`. |
| SC29-04 | Medium | Verified | `LoopbackReceiver.stop()` cancelled the `NWListener` without resuming a suspended `waitForCallback` continuation, stalling `cancelSignIn()` until the full callback timeout; `ShadowBridge` also did not invalidate its `URLSession` on `deinit`. | Atomically resolve `delivered` and resume `waiter` with `CancellationError()` inside `LoopbackReceiver.stop()` (`T3OAuth.swift`), and call `session.invalidateAndCancel()` in `ShadowBridge.deinit` (`ShadowBridge.swift`). Verified by `loopbackReceiverStopWakesWaiterPromptly` (< 2 s vs 4 s timeout). |
| SC29-05 | Medium | Verified | `LinkPolicy.decide` checked only `url.standardizedFileURL.resolvingSymlinksInPath().path` for `file://` URLs, ignoring a non-local `url.host` component (e.g., `file://evil.example/...`). | Reject any `file://` URL whose non-empty host is not `localhost` (`LinkPolicy.swift`). Verified by `linkPolicyRefusesRemoteFileHost`. |

## Performance Benchmarks

`EditConflict.splitLines` replaced `NSString.components(separatedBy: "\n")` with pure Swift UTF-8 `0x0A` scanning, and `EditConflictDetector.computeLineEdits` now trims common prefix/suffix lines before `CollectionDifference` and uses dense `[Bool]` / `[String?]` arrays instead of `Set`/`Dictionary`.

| Benchmark | Before (R29 baseline) | After (`9736c72b`) | Delta |
|---|---:|---:|---:|
| `EditReviewBenchmark` (median) | 85.69 ms | 46.03 ms | -46.3% |
| `QueueFillBenchmark` (`over50ms`) | — | `over50ms=0` | 0 sends > 50 ms |

*Note:* R28's long-room (10,000-message) UI return stall was not re-profiled or modified in R29 and remains open.

## Verification Evidence

- **Independent Pass 5 focused re-run**: `swift test --filter "CrucibleR29Tests|EditConflict"` in isolated `HOME`/`SHADOWCODE_HOME` passed **36/36 tests in 2 suites** (`CrucibleR29Tests` 7/7, `EditConflictTests` 29/29) in 10.634 s with **0 failures and 0 compiler warnings**.
- **Full test suite**: **918 passed, 37 opt-in skipped** across **964 tests in 167 suites**. Parallel-load timing flakes observed during full-suite concurrency passed cleanly when re-run in isolation. A **pre-existing offscreen `ApprovalWarningTests` click-harness issue** (outside R29's diff) remains unresolved and is counted honestly in the deductions below.
- **Sanitizers**: Thread Sanitizer (TSan) **61/61** passed; Address Sanitizer (ASan) **61/61** passed.
- **Secret scan (Pass 5 re-verified)**: `node scripts/check-secrets.mjs` reported **0 secrets in 1,736 tracked files**.
- **Signing & isolated bundle (Pass 5 re-verified)**:
  - Keychain identity present: `Developer ID Application: Robert Corbin (MJ53Q33F9P)` (plus `Apple Development`).
  - Isolated bundle `scratch/crucible-r29/shadowcode/build/dist/ShadowCode Test.app` passed `codesign --verify --deep --strict` (`OK`) and `lipo -info` confirmed single-arch `arm64`.
  - `/Applications` and Dock were untouched.

## Independent Pass 5 Audit Notes

- All 7 modified source files and `CrucibleR29Tests.swift` were audited line-by-line against `f4e4d4d1..ee55d371`.
- No swallowed errors, no weakened assertions, and no hidden regressions were found in the diff.
- `EditConflict.splitLines` edge cases (empty string, trailing newline, consecutive newlines, multi-byte UTF-8) match the prior `NSString` behavior, and `ArraySlice.difference(from:)` 0-based offsets align with `prefix + startB ..< prefix + b`.
- `LoopbackReceiver.stop()` and `deliver(_:)` share `lock` and guard `delivered == nil`, preventing double-resume of `CheckedContinuation`.
- `FileTransfer.urlSession(_:task:willPerformHTTPRedirection:...)` runs on `URLSession`'s serial delegate queue, consistent with existing `failure` handling and TSan-clean.

## Certification Scores

### Release Quality Standard (100-point scale)

**83 / 100** — *Conditional readiness* (R28 was 77/100).

| Category | Score | Evidence & Deductions |
|---|---:|---|
| Reliability and stability | 23/25 | `SC29-01`, `SC29-02`, `SC29-04` fixed & fail-first verified; TSan 61/61, ASan 61/61. `-2`: no multi-hour endurance soak on this SHA; sleep/wake & live outage untested. |
| Performance and efficiency | 17/20 | `EditReviewBenchmark` 85.69 ms → 46.03 ms (-46.3%); `QueueFillBenchmark` `over50ms=0`. `-3`: 10k-msg UI return stall still open; no cold-launch/energy study. |
| Workflow and usability | 16/20 | Automated cancellation, burst-cap, conflict-review, and OAuth-stop coverage green. `-4`: no live five-job human study; pre-existing offscreen `ApprovalWarningTests` click harness unresolved. |
| Testing and regression protection | 13/15 | 36/36 focused Pass 5 re-run (0 warnings); 918/964 full suite (37 skipped); TSan/ASan 61/61. `-2`: hosted CI pending push; pre-existing `ApprovalWarningTests` harness; no coverage/mutation metrics. |
| Security and data integrity | 9/10 | `SC29-03`, `SC29-05`, `SC29-01` flood cap; 0 secrets in 1,736 files. `-1`: live external provider credential/OAuth flows untested. |
| Distribution readiness | 2/5 | Developer ID identity present; isolated `arm64` `--test` bundle `codesign --verify --deep --strict` OK. `-3`: no signed/notarized/clean-extracted release archive for this SHA. |
| Visual quality and accessibility | 3/5 | No UI regressions introduced. `-2`: live VoiceOver and dark-mode sidebar contrast remain pending human verification. |

### Extreme Scoring System (10,000-point scale)

**7,740 / 10,000** (R28 was 6,930/10,000).

| Category | Score | Max | Primary Deductions |
|---|---:|---:|---|
| Reliability & stability | 1,040 | 1,200 | No R29 multi-hour endurance soak; sleep/wake & live outages untested |
| Performance & efficiency | 820 | 1,000 | 10k-msg UI return stall open; no cold-launch/energy study |
| Workflow & usability | 760 | 1,000 | No human five-job evaluation; pre-existing `ApprovalWarningTests` harness |
| Testing & regression protection | 1,020 | 1,200 | Hosted CI pending push; pre-existing `ApprovalWarningTests` harness; no coverage/mutation data |
| Functional / real-world completeness | 1,220 | 1,500 | Scripted fixtures only; live provider integrations untested on R29 |
| Architecture | 820 | 1,000 | Targeted fixes across 7 files; broader concurrency/dependency audit out of scope |
| Maintainability | 590 | 700 | Clean surgical fixes; pre-existing UI test-harness fragility remains |
| Visual quality | 520 | 800 | No new visual capture pass or live dark-mode contrast audit in R29 |
| Accessibility | 420 | 700 | Live VoiceOver walkthrough pending |
| Distribution & installation readiness | 200 | 500 | No signed/notarized/clean-extracted archive for this exact SHA |
| Documentation & setup | 330 | 400 | R29 docs updated; clean-machine onboarding walkthrough not repeated |

Product Excellence remains pending until first-time and returning human five-job evidence is collected.

## Independent Pass 5 Verdict & Remaining Gates

**Verdict: Conditional readiness.** Acceptable for local/branch advancement on `crucible/r29`; **hold public distribution** until the following external/human gates are satisfied:

1. **Hosted CI run**: Push `crucible/r29` and confirm green GitHub Actions `Checks` on the hosted Swift compiler.
2. **Signed & notarized archive**: Build, Developer ID sign, Apple-notarize, staple, and clean-extract a release archive for this exact commit SHA.
3. **Live accessibility & visual check**: Perform a human VoiceOver walkthrough and dark-mode sidebar contrast verification.
4. **Pre-existing test harness**: Resolve the offscreen `ApprovalWarningTests` click-harness failure so the full suite runs cleanly without harness caveats.
