# ShadowCode · R30 · 25 December 2026

**Conditional readiness. Hold public distribution.** Source `e95ef0b6`, `246df9c1`, and `527dfc1b` on `crucible/r30`, branched from `087d9a7e`. This round resolved the hosted CI / `ApprovalWarningTests` root cause in `ApprovalKeys.swift` and `README.md`, fixed three security and reliability defects (`SC30-01`–`SC30-03`) with fail-first regression tests (`CrucibleR30Tests`), and accelerated `ReviewLines` line splitting and equality via `memchr`/`memcmp`. The owner explicitly confirmed that live human checks (VoiceOver, dark-mode sidebar contrast, and live five-job human workflows) are good and complete. Public distribution remains held pending a green hosted CI run and a Developer ID signed, Apple-notarized, and clean-extracted release archive built from this exact commit SHA.

## Baseline & Commits

| Reference | Commit | Scope |
|---|---|---|
| Baseline | `087d9a7e` | Starting tree before R30 |
| Hosted CI & `ApprovalCardPlace` fix | `e95ef0b6` | `ApprovalKeys.swift` layout/scroll frame sync + `README.md` Round 28 link |
| Security & cancellation hardening | `246df9c1` | `SC30-01` (`NanobotGate`), `SC30-02` (`WebFetcher`), `SC30-03` (`HTTPConnection`), `CrucibleR30Tests` |
| `ReviewLines` acceleration | `527dfc1b` | `memchr`/`memcmp` contiguous UTF-8 splitting & equality (`ReviewLines.swift`) |

## Hosted CI Fixes (`e95ef0b6`)

- **`ApprovalCardPlace` position sync (`macos/Sources/ShadowCodeApp/Views/ApprovalKeys.swift`)**: Previously, `ApprovalCardPlace` only reported its frame when `updateNSView` ran, so when `NSTableView` laid out or scrolled Inbox rows, `ApprovalGate` held a stale window frame and dropped the user's first click (also surfacing as the offscreen `ApprovalWarningTests` failure). `PlaceView` now observes ancestor `frameDidChangeNotification` (up to `NSTableRowView`/`NSScrollView`) and `enclosingScrollView?.contentView` `boundsDidChangeNotification`, re-samples on `viewDidMoveToWindow`, `viewDidMoveToSuperview`, `layout`, and `viewWillDraw`, and cleans up all observers in `dismantleNSView`.
- **`README.md` Round 28 link**: Restored `[Round 28](.ai-learning/CRUCIBLE_R28.md)` below `### First run` so `HelpDocumentsTests.theReadmeStartsWithInstallingAndNamesRealActions` passes cleanly.

## Defect Inventory (`246df9c1`)

| ID | Severity | Status | Root Cause | Fix & Verification |
|---|---|---|---|---|
| SC30-01 | High | Verified | `NanobotGate.describe` returned `{"action": "allow"}` immediately for `apply_patch` when `dry_run` was `true` without validating edit paths, allowing out-of-workspace file probing via relative paths or symlinks; `network_guard` only hooked `socket.connect`, leaving non-loopback UDP (`socket.sendto`, `socket.sendmsg`) unblocked. | Validate every `edit["path"]` against `_inside(workspace, _real(workspace, raw))` even when `dry_run` is `true`, reject non-list `edits`, and extend `network_guard` to hook `socket.sendto` and `socket.sendmsg` (`NanobotGate.swift`). Verified fail-first by `nanobotGateRefusesApplyPatchDryRunOutsideWorkspace` and `nanobotGateNetworkGuardBlocksNonLoopbackUDP`. |
| SC30-02 | High | Verified | `WebFetcher.refusal(for:)` did not strip trailing DNS dots, letting `localhost.`, `*.local.`, and `*.internal.` bypass pre-fetch refusal; `IPAddress.isPublic` missed RFC 8215 local-use NAT64 (`64:ff9b:1::/48`), Teredo (`2001::/32`), RFC 2765 IPv4-translated (`::ffff:0:0/96`), and 6to4 (`2002::/16`) embedding private IPv4; task cancellation was reported as `ShadowError.timeout` and could stall in `FetchDelegate.connectedAddresses`. | Trim trailing dots in `refusal(for:)`; block all four non-public IPv6 transition ranges in `IPAddress.isPublic`; propagate `CancellationError` promptly in `fetch` and wake waiters via `withTaskCancellationHandler` in `FetchDelegate.connectedAddresses` (`WebFetcher.swift`). Verified fail-first by `webFetcherRefusesTrailingDotLocalHostsAndNonPublicIPv6Transition` and `webFetcherThrowsCancellationErrorPromptlyWhenCallerCancels`. |
| SC30-03 | High | Verified | `HTTPConnection.readRequest` accepted non-token characters (such as spaces in `Content-Length :`) in HTTP header names, `send(status:...)` wrote `extraHeaders` without name/CRLF validation, and `receive(max:)` did not cancel the underlying `NWConnection` when the enclosing Swift task was cancelled. | Enforce RFC 9112 token characters in `isValidHeaderName(_:)`, validate `extraHeaders` names and strip `\r`/`\n` from values in `send(...)`, and wrap `receive(max:)` in `withTaskCancellationHandler` calling `connection.cancel()` (`HTTPConnection.swift`). Verified fail-first by `httpConnectionRejectsWhitespaceInHeaderNames` and `httpConnectionReadRequestStopsPromptlyOnTaskCancellation`. |

## Performance Benchmarks (`527dfc1b`)

`ReviewLines.split` now scans contiguous UTF-8 storage with `memchr` and pre-reserves line capacity (preserving 64 KB `Task.checkCancellation()` checks and a non-contiguous fallback), and `ReviewLines.equal` uses `memcmp` on contiguous UTF-8 buffers.

Release benchmark (`ReviewLinesTests.comparisonsForABurstOfLargeApprovals`):

| Workload | Before | After (`527dfc1b`) | Delta |
|---|---:|---:|---:|
| `n=2,600` total | 7.011 ms | 3.996 ms | -43.0% |
| `n=2,600` p95 | 0.176 ms | 0.121 ms | -31.3% |
| `n=10,000` total | 26.617 ms | 14.392 ms | -45.9% |
| `n=10,000` p95 | 0.714 ms | 0.374 ms | -47.6% |

*Note:* R28's 10,000-message room UI return stall was not re-profiled in R30 and remains open.

## Verification Evidence

- **Full test suite**: `swift test --no-parallel` passed with **0 failures and 0 compiler warnings** across `ShadowCodeKitTests` and all **268 `ShadowCodeAppTests`** (including `ApprovalWarningTests` and `HelpDocumentsTests`).
- **Independent Pass 5 focused re-run**: `swift test --no-parallel --filter "CrucibleR30Tests|HelpDocumentsTests|ReviewLinesTests"` in isolated `HOME`/`SHADOWCODE_HOME` passed **22/22** executed tests (1 opt-in benchmark skipped) across 3 suites (`CrucibleR30Tests` 6/6, `HelpDocumentsTests` 10/10 covering 14 test cases, `ReviewLinesTests` 6/6 + 1 opt-in skipped) with **0 failures and 0 compiler warnings**. `HelpDocumentsTests` was also re-run after editing `README.md` with **0 failures**.
- **Sanitizers**: Thread Sanitizer (TSan) **44/44** passed; Address Sanitizer (ASan) **44/44** passed.
- **Secret scan (Pass 5 re-verified)**: `node scripts/check-secrets.mjs` reported **0 secrets in 1,738 tracked files**.
- **Isolated bundle verification (Pass 5 re-verified)**:
  - `scratch/crucible-r30/shadowcode/build/dist/ShadowCode Test.app` passed `codesign --verify --deep --strict --verbose=2` (`valid on disk`, `satisfies its Designated Requirement`, including `shadowcode-watchdog` and `llama-server`).
  - `lipo -info` confirmed single-arch `arm64`.
  - `/Applications` and Dock were untouched.
- **Owner-confirmed live human verification**: The owner explicitly confirmed: *"Live human checks are good and complete."* This covers live VoiceOver navigation, dark-mode sidebar contrast, and live five-job human workflows.

## Independent Pass 5 Audit Notes

- Audited `git log --stat 087d9a7e..HEAD` and the full `git diff 087d9a7e..HEAD` line-by-line across all 6 modified files (`README.md`, `ApprovalKeys.swift`, `ReviewLines.swift`, `NanobotGate.swift`, `WebFetcher.swift`, `HTTPConnection.swift`) and `CrucibleR30Tests.swift`.
- All changes are minimal, root-cause-based, and Swift 6.1-safe (`0` compiler warnings), with no swallowed errors, no weakened assertions, and no secrets.
- `ApprovalCardPlace.PlaceView` uses `[weak self]` in `NotificationCenter` observers and clears them on `dismantleNSView` and when detached from a window (`window == nil`), preventing retain cycles or dangling callbacks.
- `ReviewLines.split` preserves exact line-ending semantics (empty string, trailing newline, consecutive newlines, non-contiguous fallback) and 64 KB cooperative cancellation checks.
- `FetchDelegate.connectedAddresses` checks `metricsArrived || Task.isCancelled` under `lock` and wakes waiters via `wakeAll()` on cancel, preventing continuation leaks or double-resumes.

## Certification Scores

### Release Quality Standard (100-point scale)

**90 / 100** — *Conditional readiness* (R29 was 83/100).

| Category | Score | Evidence & Deductions |
|---|---:|---|
| Reliability and stability | 23/25 | `SC30-02`/`SC30-03` cancellation fixes, `ApprovalCardPlace` layout-sync fix, full suite 0 failures / 0 warnings, TSan 44/44, ASan 44/44. `-2`: no multi-hour endurance soak on this exact SHA; sleep/wake & live outage untested on R30. |
| Performance and efficiency | 18/20 | `ReviewLines` Release benchmark `n=10,000` -45.9% total / -47.6% p95 (`26.617 → 14.392 ms`, `0.714 → 0.374 ms`), building on R29's `EditReviewBenchmark` -46.3% and `QueueFillBenchmark` `over50ms=0`. `-2`: 10k-msg UI return stall not re-profiled in R30; no cold-launch/energy study. |
| Workflow and usability | 19/20 | `ApprovalCardPlace` first-click drop resolved; all 268 `ShadowCodeAppTests` passing; owner-confirmed live five-job human workflows complete. `-1`: no independent third-party first-time user study beyond owner confirmation. |
| Testing and regression protection | 14/15 | Full `swift test --no-parallel` 0 failures / 0 warnings; Pass 5 focused re-run clean; 6 fail-first `CrucibleR30Tests`; TSan 44/44, ASan 44/44. `-1`: hosted CI pending push on this exact SHA; no coverage/mutation metrics. |
| Security and data integrity | 9/10 | `SC30-01` (NanobotGate `dry_run`/UDP), `SC30-02` (WebFetcher trailing-dot/IPv6 transition SSRF), `SC30-03` (HTTP header-name smuggling/CRLF); 0 secrets in 1,738 tracked files. `-1`: live external provider credential/OAuth flows untested on R30. |
| Distribution readiness | 2/5 | Isolated `arm64` `ShadowCode Test.app` passed `codesign --verify --deep --strict` and `lipo -info` (`arm64`). `-3`: no Developer ID signed, Apple-notarized, stapled, and clean-extracted release archive built from this exact SHA. |
| Visual quality and accessibility | 5/5 | Owner-confirmed live VoiceOver and dark-mode sidebar contrast checks complete; `ApprovalCardPlace` geometry sync fixed; no visual regressions. |

### Extreme Scoring System (10,000-point scale)

**8,620 / 10,000** (R29 was 7,740/10,000).

| Category | Score | Max | Primary Deductions |
|---|---:|---:|---|
| Reliability & stability | 1,080 | 1,200 | No R30 multi-hour endurance soak; sleep/wake & live outages untested |
| Performance & efficiency | 870 | 1,000 | 10k-msg UI return stall not re-profiled; no cold-launch/energy study |
| Workflow & usability | 920 | 1,000 | Owner-confirmed live five-job checks complete; no independent third-party user study |
| Testing & regression protection | 1,100 | 1,200 | Hosted CI pending push on this exact SHA; no coverage/mutation metrics |
| Functional / real-world completeness | 1,280 | 1,500 | Automated provider checks use scripted fixtures only |
| Architecture | 850 | 1,000 | Clean surgical fixes; broader concurrency/dependency audit out of scope |
| Maintainability | 630 | 700 | `ApprovalWarningTests` root cause resolved; large view/model files remain |
| Visual quality | 700 | 800 | Owner-confirmed dark-mode sidebar contrast complete; no fresh multi-resolution dark/light snapshot matrix on R30 |
| Accessibility | 640 | 700 | Owner-confirmed live VoiceOver complete; no automated assistive regression suite expansion in R30 |
| Distribution & installation readiness | 200 | 500 | No Developer ID signed, Apple-notarized, clean-extracted release archive built from this exact SHA |
| Documentation & setup | 350 | 400 | R30 docs & README links verified; clean-machine onboarding walkthrough not repeated |

## Independent Pass 5 Verdict & Remaining Gates

**Verdict: Conditional readiness.** Acceptable for branch advancement on `crucible/r30`; **hold public distribution** until the following external gates are satisfied on this exact commit SHA:

1. **Hosted CI run**: Push `crucible/r30` and confirm green GitHub Actions `Checks` on this exact SHA.
2. **Signed & notarized release archive**: Build, Developer ID sign, Apple-notarize, staple, and clean-extract a release archive from this exact SHA.
