# ShadowCode · R31 · 25 December 2026

**Conditional readiness. Hold public distribution.** Source `920279bf` on `crucible/r31`, branched from `19628dad`. This round fixed three reliability and data-integrity defects (`SC31-01`–`SC31-03`) with fail-first regression tests (`CrucibleR31Tests`), verified Release `QueueFillBenchmark` (`over50ms=0`), and passed the full `swift test --no-parallel` suite (**973 tests in 169 suites**, 0 failures, 0 warnings). The owner explicitly confirmed that live human checks (VoiceOver, dark-mode sidebar contrast, and live five-job human workflows) are good and complete. Public distribution remains held pending a green hosted CI run and a Developer ID signed, Apple-notarized, and clean-extracted release archive built from this exact commit SHA.

## Baseline & Commits

| Reference | Commit | Scope |
|---|---|---|
| Baseline | `19628dad` | Starting tree before R31 |
| Gateway, MCP & JSONObjectEdit hardening | `920279bf` | `SC31-01` (`Gateway.swift`), `SC31-02` (`MCPClient.swift`), `SC31-03` (`JSONObjectEdit.swift`), `CrucibleR31Tests.swift` |

## Defect Inventory (`920279bf`)

| ID | Severity | Status | Root Cause | Fix & Verification |
|---|---|---|---|---|
| SC31-01 | High | Verified | `InferenceGateway` accumulated non-streaming upstream response bytes into `Data` without enforcing `Limits.gatewayBodyBytes`, allowing an oversized upstream payload to cause unbounded memory growth; `GatewayError` failures in the catch block were re-wrapped via `error.localizedDescription` instead of preserving the `GatewayError` message on 502 responses. | Enforce `data.count < Limits.gatewayBodyBytes` while reading non-streaming upstream bytes with `defer { bytes.task.cancel() }`, throw `GatewayError.unavailable("The local model sent an oversized response.")` on overflow, and preserve `GatewayError` directly when sending 502 JSON errors (`Gateway.swift`). Verified fail-first by `gatewayRejectsOversizedNonStreamingUpstreamResponse`. |
| SC31-02 | High | Verified | `MCPClient.listTools()` looped while `cursor != nil && tools.count < 2_000`, so a misbehaving MCP server returning a repeated or empty `nextCursor` with an empty `tools` array caused an infinite pagination loop. | Track `seenCursors: Set<String>` and `pages`, stop on empty or previously seen `nextCursor`, and cap pagination at `pages < 200` (`MCPClient.swift`). Verified fail-first by `mcpListToolsStopsOnRepeatedCursor`. |
| SC31-03 | High | Verified | `JSONObjectEdit.setting(_:in:)` processed duplicate keys in `values` without coalescing, emitting duplicate JSON members for absent keys and overlapping/corrupted or out-of-bounds `replaceSubrange` mutations for existing keys (crashing on shrinking replacements). | Coalesce duplicate keys in `values` into an ordered list where the last value wins (preserving first-seen order) before computing replacements and appended members (`JSONObjectEdit.swift`). Verified fail-first by `jsonObjectEditCoalescesDuplicateKeys`. |

## Performance & Benchmark Verification

- **Release `QueueFillBenchmark`**: Confirmed `over50ms=0` on `crucible/r31`, preserving the R29/R30 queue-latency and `ReviewLines` (`n=10,000` -45.9% total, -47.6% p95) gains.
- *Note:* R28's 10,000-message room UI return stall was not re-profiled in R31 and remains open.

## Verification Evidence

- **Full test suite**: `swift test --no-parallel` passed **973 tests in 169 suites** with **0 failures and 0 compiler warnings**.
- **Independent Pass 5 focused re-run**: `swift test --no-parallel --filter "CrucibleR31Tests|HelpDocumentsTests"` in isolated `HOME`/`SHADOWCODE_HOME` passed **13/13** tests across 2 suites (`CrucibleR31Tests` 3/3, `HelpDocumentsTests` 10/10 covering 14 test cases) with **0 failures and 0 compiler warnings**. `HelpDocumentsTests` was also re-run after editing `README.md` with **10/10** passing.
- **Sanitizers**: Thread Sanitizer (TSan) **28/28** passed; Address Sanitizer (ASan) **28/28** passed.
- **Secret scan (Pass 5 re-verified)**: `node scripts/check-secrets.mjs` reported **0 secrets in 1,740 tracked files**.
- **Isolated bundle verification (Pass 5 re-verified)**:
  - `scratch/crucible-r31/shadowcode/build/dist/ShadowCode Test.app` passed `codesign --verify --deep --strict`.
  - `lipo -info` confirmed single-arch `arm64`.
  - `/Applications` and Dock were untouched.
- **Owner-confirmed live human verification**: Live human checks (VoiceOver navigation, dark-mode sidebar contrast, and live five-job human workflows) are owner-confirmed complete.

## Independent Pass 5 Audit Notes

- Audited `git log --stat 19628dad..HEAD` and `git diff 19628dad..HEAD` line-by-line across `Gateway.swift`, `MCPClient.swift`, `JSONObjectEdit.swift`, and `CrucibleR31Tests.swift`.
- All changes are minimal, root-cause-based, and Swift 6.1-safe (`0` compiler warnings), with no swallowed errors, no weakened assertions, and no secrets.
- `InferenceGateway` cancels `bytes.task` via `defer` on early exit, preventing leaked upstream transfers when rejecting oversized responses.
- `MCPClient.listTools()` terminates deterministically on repeated cursors, empty cursors, or `pages >= 200` without losing valid paginated results.
- `JSONObjectEdit.setting(_:in:)` preserves first-seen key order while coalescing duplicates to last-write-wins, ensuring every replacement range in `replacements` is disjoint.

## Certification Scores

### Release Quality Standard (100-point scale)

**90 / 100** — *Conditional readiness* (R30 was 90/100).

| Category | Score | Evidence & Deductions |
|---|---:|---|
| Reliability and stability | 23/25 | `SC31-01`–`SC31-03` fixes, full suite 973 tests in 169 suites (0 failures / 0 warnings), TSan 28/28, ASan 28/28. `-2`: no multi-hour endurance soak on this exact SHA; sleep/wake & live outage untested on R31. |
| Performance and efficiency | 18/20 | Release `QueueFillBenchmark` `over50ms=0`, preserving R30 `ReviewLines` (-45.9% total / -47.6% p95) and R29 `EditReviewBenchmark` (-46.3%) gains. `-2`: 10k-msg UI return stall not re-profiled in R31; no cold-launch/energy study. |
| Workflow and usability | 19/20 | All 973 tests passing; owner-confirmed live five-job human workflows complete. `-1`: no independent third-party first-time user study beyond owner confirmation. |
| Testing and regression protection | 14/15 | Full `swift test --no-parallel` 973 tests in 169 suites (0 failures / 0 warnings); Pass 5 focused re-run 13/13; 3 fail-first `CrucibleR31Tests`; TSan 28/28, ASan 28/28. `-1`: hosted CI pending push on this exact SHA; no coverage/mutation metrics. |
| Security and data integrity | 9/10 | `SC31-01` (gateway body-cap DoS protection), `SC31-02` (MCP pagination DoS protection), `SC31-03` (JSON duplicate-key corruption/crash fix); 0 secrets in 1,740 tracked files. `-1`: live external provider credential/OAuth flows untested on R31. |
| Distribution readiness | 2/5 | Isolated `arm64` `ShadowCode Test.app` passed `codesign --verify --deep --strict` and `lipo -info` (`arm64`). `-3`: no Developer ID signed, Apple-notarized, stapled, and clean-extracted release archive built from this exact SHA. |
| Visual quality and accessibility | 5/5 | Owner-confirmed live VoiceOver and dark-mode sidebar contrast checks complete; no visual regressions. |

### Extreme Scoring System (10,000-point scale)

**8,640 / 10,000** (R30 was 8,620/10,000).

| Category | Score | Max | Primary Deductions |
|---|---:|---:|---|
| Reliability & stability | 1,090 | 1,200 | No R31 multi-hour endurance soak; sleep/wake & live outages untested |
| Performance & efficiency | 870 | 1,000 | 10k-msg UI return stall not re-profiled; no cold-launch/energy study |
| Workflow & usability | 920 | 1,000 | Owner-confirmed live five-job checks complete; no independent third-party user study |
| Testing & regression protection | 1,105 | 1,200 | Hosted CI pending push on this exact SHA; no coverage/mutation metrics |
| Functional / real-world completeness | 1,285 | 1,500 | Automated provider checks use scripted fixtures only |
| Architecture | 850 | 1,000 | Clean surgical fixes; broader concurrency/dependency audit out of scope |
| Maintainability | 630 | 700 | Clean surgical fixes; large view/model files remain |
| Visual quality | 700 | 800 | Owner-confirmed dark-mode sidebar contrast complete; no fresh multi-resolution dark/light snapshot matrix on R31 |
| Accessibility | 640 | 700 | Owner-confirmed live VoiceOver complete; no automated assistive regression suite expansion in R31 |
| Distribution & installation readiness | 200 | 500 | No Developer ID signed, Apple-notarized, clean-extracted release archive built from this exact SHA |
| Documentation & setup | 350 | 400 | R31 docs & README links verified; clean-machine onboarding walkthrough not repeated |

## Independent Pass 5 Verdict & Remaining Gates

**Verdict: Conditional readiness.** Acceptable for branch advancement on `crucible/r31`; **hold public distribution** until the following external gates are satisfied on this exact commit SHA:

1. **Hosted CI run**: Push `crucible/r31` and confirm green GitHub Actions `Checks` on this exact SHA.
2. **Signed & notarized release archive**: Build, Developer ID sign, Apple-notarize, staple, and clean-extract a release archive from this exact SHA.
